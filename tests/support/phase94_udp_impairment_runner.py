#!/usr/bin/env python3
"""Run the Phase-94 ENet test through a deterministic localhost UDP impairment relay."""

from __future__ import annotations

import heapq
import json
import os
import platform
import select
import socket
import subprocess
import sys
import threading
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any


PROFILES = {
    "mild": {"drop_every": 15, "long_delay_msec": 120, "short_delays_msec": (8, 18, 28)},
    "moderate": {"drop_every": 9, "long_delay_msec": 140, "short_delays_msec": (8, 23, 13)},
    "heavy": {"drop_every": 7, "long_delay_msec": 160, "short_delays_msec": (20, 35, 45)},
}
DIRECTIONS = ("host_to_guest", "guest_to_host")
METRICS = ("packets", "bytes", "delivered", "dropped", "delayed", "reordered")


class UdpImpairmentRelay:
    def __init__(self, upstream_port: int, proxy_port: int, control_port: int) -> None:
        self.upstream = ("127.0.0.1", upstream_port)
        self.data_socket = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.data_socket.bind(("127.0.0.1", proxy_port))
        self.data_socket.setblocking(False)
        self.control_socket = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.control_socket.bind(("127.0.0.1", control_port))
        self.control_socket.setblocking(False)
        self.client: tuple[str, int] | None = None
        self.enabled = False
        self.stopping = False
        self.queue: list[tuple[float, int, str, str, int, bytes, tuple[str, int]]] = []
        self.queue_order = 0
        self.profile = "moderate"
        self.profile_started: dict[str, float] = {}
        self.profile_elapsed_msec: dict[str, int] = {}
        self.packet_index: dict[tuple[str, str], int] = {}
        self.last_delivered_index: dict[tuple[str, str], int] = {}
        self.stats: dict[str, int] = {}
        self._reset_stats()
        self.thread = threading.Thread(target=self._run, name="phase94-udp-relay", daemon=True)

    def _reset_stats(self) -> None:
        self.queue.clear()
        self.queue_order = 0
        self.profile = "moderate"
        self.profile_started = {}
        self.profile_elapsed_msec = {}
        self.packet_index = {
            (profile, direction): 0
            for profile in PROFILES
            for direction in DIRECTIONS
        }
        self.last_delivered_index = dict(self.packet_index)
        self.stats = {
            f"{profile}_{direction}_{metric}": 0
            for profile in PROFILES
            for direction in DIRECTIONS
            for metric in METRICS
        }

    def _select_profile(self, profile: str) -> bool:
        if profile not in PROFILES:
            return False
        now = time.monotonic()
        if self.enabled and self.profile in self.profile_started:
            self.profile_elapsed_msec[self.profile] = int(
                (now - self.profile_started[self.profile]) * 1000
            )
        self.profile = profile
        self.profile_started[profile] = now
        for direction in DIRECTIONS:
            self.packet_index[(profile, direction)] = 0
            self.last_delivered_index[(profile, direction)] = 0
        return True

    def start(self) -> None:
        self.thread.start()

    def stop(self) -> None:
        self.stopping = True
        self.thread.join(timeout=2.0)
        self.data_socket.close()
        self.control_socket.close()

    def _reply(self, address: tuple[str, int], payload: dict[str, Any]) -> None:
        self.control_socket.sendto(json.dumps(payload).encode("utf-8"), address)

    def _handle_control(self, packet: bytes, address: tuple[str, int]) -> None:
        command = packet.decode("utf-8", errors="replace").strip()
        if command == "enable":
            self._reset_stats()
            self.enabled = True
            self._select_profile("moderate")
            self._reply(address, {"ok": True, "state": "enabled"})
        elif command == "disable":
            if self.profile in self.profile_started:
                self.profile_elapsed_msec[self.profile] = int(
                    (time.monotonic() - self.profile_started[self.profile]) * 1000
                )
            self.enabled = False
            self._reply(address, {"ok": True, "state": "disabled"})
        elif command.startswith("profile:"):
            selected = self._select_profile(command.partition(":")[2])
            self._reply(address, {"ok": selected, "profile": self.profile})
        elif command == "stats":
            metrics: dict[str, Any] = dict(self.stats)
            metrics.update(
                {
                    f"{profile}_duration_msec": duration
                    for profile, duration in self.profile_elapsed_msec.items()
                }
            )
            if self.enabled and self.profile in self.profile_started:
                metrics[f"{self.profile}_duration_msec"] = int(
                    (time.monotonic() - self.profile_started[self.profile]) * 1000
                )
            for profile in PROFILES:
                duration_msec = max(int(metrics.get(f"{profile}_duration_msec", 0)), 1)
                for direction in DIRECTIONS:
                    key = f"{profile}_{direction}_"
                    metrics[key + "bytes_per_sec"] = int(
                        self.stats[key + "bytes"] * 1000 / duration_msec
                    )
            self._reply(
                address,
                {"ok": True, "enabled": self.enabled, "profile": self.profile, **metrics},
            )
        else:
            self._reply(address, {"ok": False, "error": "unknown command"})

    def _schedule_impaired_packet(
        self, packet: bytes, destination: tuple[str, int], direction: str
    ) -> None:
        profile = self.profile
        config = PROFILES[profile]
        packet_key = (profile, direction)
        self.packet_index[packet_key] += 1
        index = self.packet_index[packet_key]
        prefix = f"{profile}_{direction}_"
        self.stats[prefix + "packets"] += 1
        self.stats[prefix + "bytes"] += len(packet)
        # Each deterministic profile drops a fixed fraction. A periodic long
        # delay followed by short delays creates out-of-order UDP arrivals.
        if index % int(config["drop_every"]) == 0:
            self.stats[prefix + "dropped"] += 1
            return
        if index % 4 == 1:
            delay_msec = int(config["long_delay_msec"])
        else:
            short_delays = config["short_delays_msec"]
            delay_msec = int(short_delays[index % len(short_delays)])
        self.stats[prefix + "delayed"] += 1
        self.queue_order += 1
        heapq.heappush(
            self.queue,
            (
                time.monotonic() + delay_msec / 1000.0,
                self.queue_order,
                profile,
                direction,
                index,
                packet,
                destination,
            ),
        )

    def _handle_data(self, packet: bytes, address: tuple[str, int]) -> None:
        if address == self.upstream:
            if self.client is None:
                return
            if self.enabled:
                self._schedule_impaired_packet(packet, self.client, "host_to_guest")
            else:
                self.data_socket.sendto(packet, self.client)
            return

        self.client = address
        if self.enabled:
            self._schedule_impaired_packet(packet, self.upstream, "guest_to_host")
        else:
            self.data_socket.sendto(packet, self.upstream)

    def _deliver_due(self) -> None:
        now = time.monotonic()
        while self.queue and self.queue[0][0] <= now:
            _deadline, _order, profile, direction, index, packet, destination = (
                heapq.heappop(self.queue)
            )
            self.data_socket.sendto(packet, destination)
            prefix = f"{profile}_{direction}_"
            packet_key = (profile, direction)
            self.stats[prefix + "delivered"] += 1
            if index < self.last_delivered_index[packet_key]:
                self.stats[prefix + "reordered"] += 1
            self.last_delivered_index[packet_key] = max(
                self.last_delivered_index[packet_key], index
            )

    def _run(self) -> None:
        while not self.stopping:
            self._deliver_due()
            try:
                ready, _, _ = select.select(
                    [self.data_socket, self.control_socket], [], [], 0.005
                )
            except (OSError, ValueError):
                break
            for sock in ready:
                try:
                    packet, address = sock.recvfrom(65535)
                except (BlockingIOError, OSError):
                    continue
                if sock is self.control_socket:
                    self._handle_control(packet, address)
                else:
                    self._handle_data(packet, address)
        # Flush already scheduled datagrams when the test has completed.
        self._deliver_due()


def _free_udp_port(used: set[int]) -> int:
    while True:
        sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        sock.bind(("127.0.0.1", 0))
        port = int(sock.getsockname()[1])
        sock.close()
        if port not in used:
            used.add(port)
            return port


def _query_stats(control_port: int) -> dict[str, Any]:
    client = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    client.settimeout(1.0)
    try:
        client.sendto(b"stats", ("127.0.0.1", control_port))
        response, _ = client.recvfrom(4096)
        return json.loads(response.decode("utf-8"))
    finally:
        client.close()


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: phase94_udp_impairment_runner.py GODOT_BIN", file=sys.stderr)
        return 2
    used: set[int] = set()
    host_port = _free_udp_port(used)
    proxy_port = _free_udp_port(used)
    control_port = _free_udp_port(used)
    relay = UdpImpairmentRelay(host_port, proxy_port, control_port)
    relay.start()
    environment = os.environ.copy()
    environment.update(
        {
            "COOP_TEST_HOST_PORT": str(host_port),
            "COOP_TEST_PROXY_PORT": str(proxy_port),
            "COOP_TEST_CONTROL_PORT": str(control_port),
        }
    )
    command = [sys.argv[1], "--headless", "--path", ".", "res://tests/phase94_test.tscn"]
    godot_output = ""
    try:
        result = subprocess.run(
            command,
            env=environment,
            check=False,
            timeout=165,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
        )
        godot_output = result.stdout
        print(godot_output, end="")
    except subprocess.TimeoutExpired as error:
        godot_output = error.stdout or ""
        if isinstance(godot_output, bytes):
            godot_output = godot_output.decode("utf-8", errors="replace")
        print(godot_output, end="")
        print("[P94-RELAY] Godot test timed out", file=sys.stderr)
        return_code = 124
    else:
        return_code = result.returncode
    # Let the relay drain intentionally delayed datagrams before collecting counters.
    time.sleep(0.2)
    try:
        stats = _query_stats(control_port)
    except (OSError, json.JSONDecodeError) as error:
        print(f"[P94-RELAY] unable to read relay metrics: {error}", file=sys.stderr)
        return_code = return_code or 1
        stats = {}
    finally:
        relay.stop()
    print(f"[P94-RELAY] metrics: {json.dumps(stats, sort_keys=True)}")
    required = tuple(
        f"{profile}_{direction}_{metric}"
        for profile in PROFILES
        for direction in DIRECTIONS
        for metric in ("packets", "bytes", "bytes_per_sec", "dropped", "delayed", "reordered")
    )
    durations_ok = all(
        int(stats.get(f"{profile}_duration_msec", 0)) >= 9500 for profile in PROFILES
    )
    if not durations_ok or not all(int(stats.get(key, 0)) > 0 for key in required):
        print("[P94-RELAY] impairment sweep missed a profile or required direction metric")
        return_code = return_code or 1

    profile_metrics: list[dict[str, Any]] = []
    for line in godot_output.splitlines():
        marker = "[P94-SOAK-JSON] "
        if marker not in line:
            continue
        try:
            profile_metrics.append(json.loads(line.partition(marker)[2]))
        except json.JSONDecodeError as error:
            print(f"[P94-RELAY] invalid structured profile metric: {error}", file=sys.stderr)
            return_code = return_code or 1
    if return_code == 0 and {item.get("profile") for item in profile_metrics} != set(PROFILES):
        print("[P94-RELAY] successful Godot run did not emit metrics for all profiles")
        return_code = 1

    metrics_path = os.environ.get("PHASE94_METRICS_PATH")
    if metrics_path:
        report = {
            "schema_version": 1,
            "run": {
                "github_run_id": os.environ.get("GITHUB_RUN_ID"),
                "github_run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
                "git_sha": os.environ.get("GITHUB_SHA"),
                "runner_os": os.environ.get("RUNNER_OS", platform.system()),
                "runner_image": os.environ.get("ImageOS", "unknown"),
                "runner_image_version": os.environ.get("ImageVersion", "unknown"),
                "godot_version": os.environ.get("GODOT_VERSION"),
                "repeat_index": int(os.environ.get("PHASE94_REPEAT_INDEX", "0")),
                "captured_at_utc": datetime.now(timezone.utc).isoformat(),
            },
            "test_exit_code": return_code,
            "godot_profiles": profile_metrics,
            "relay": stats,
        }
        try:
            path = Path(metrics_path)
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8")
            print(f"[P94-RELAY] machine-readable metrics written: {path}")
        except OSError as error:
            print(f"[P94-RELAY] unable to write metrics artifact: {error}", file=sys.stderr)
            return_code = return_code or 1
    return return_code


if __name__ == "__main__":
    raise SystemExit(main())

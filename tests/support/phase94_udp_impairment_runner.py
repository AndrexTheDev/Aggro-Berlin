#!/usr/bin/env python3
"""Run the Phase-94 ENet test through a deterministic localhost UDP impairment relay."""

from __future__ import annotations

import heapq
import json
import os
import select
import socket
import subprocess
import sys
import threading
import time
from typing import Any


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
        self.queue: list[tuple[float, int, str, int, bytes, tuple[str, int]]] = []
        self.queue_order = 0
        self.packet_index: dict[str, int] = {}
        self.last_delivered_index: dict[str, int] = {}
        self.stats: dict[str, int] = {}
        self._reset_stats()
        self.thread = threading.Thread(target=self._run, name="phase94-udp-relay", daemon=True)

    def _reset_stats(self) -> None:
        self.queue.clear()
        self.queue_order = 0
        self.packet_index = {"host_to_guest": 0, "guest_to_host": 0}
        self.last_delivered_index = {"host_to_guest": 0, "guest_to_host": 0}
        self.stats = {
            f"{direction}_{metric}": 0
            for direction in ("host_to_guest", "guest_to_host")
            for metric in ("packets", "delivered", "dropped", "delayed", "reordered")
        }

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
            self._reply(address, {"ok": True, "state": "enabled"})
        elif command == "disable":
            self.enabled = False
            self._reply(address, {"ok": True, "state": "disabled"})
        elif command == "stats":
            self._reply(address, {"ok": True, "enabled": self.enabled, **self.stats})
        else:
            self._reply(address, {"ok": False, "error": "unknown command"})

    def _schedule_impaired_packet(
        self, packet: bytes, destination: tuple[str, int], direction: str
    ) -> None:
        self.packet_index[direction] += 1
        index = self.packet_index[direction]
        prefix = f"{direction}_"
        self.stats[prefix + "packets"] += 1
        # Deterministic 1-in-9 datagram loss. Long and short deadlines cause
        # actual ENet datagrams to overtake one another in each direction.
        if index % 9 == 0:
            self.stats[prefix + "dropped"] += 1
            return
        if index % 4 == 1:
            delay_msec = 140
        else:
            delay_msec = (8, 23, 13)[index % 3]
        self.stats[prefix + "delayed"] += 1
        self.queue_order += 1
        heapq.heappush(
            self.queue,
            (
                time.monotonic() + delay_msec / 1000.0,
                self.queue_order,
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
            _deadline, _order, direction, index, packet, destination = heapq.heappop(
                self.queue
            )
            self.data_socket.sendto(packet, destination)
            prefix = f"{direction}_"
            self.stats[prefix + "delivered"] += 1
            if index < self.last_delivered_index[direction]:
                self.stats[prefix + "reordered"] += 1
            self.last_delivered_index[direction] = max(
                self.last_delivered_index[direction], index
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
        print(result.stdout, end="")
    except subprocess.TimeoutExpired as error:
        output = error.stdout or ""
        if isinstance(output, bytes):
            output = output.decode("utf-8", errors="replace")
        print(output, end="")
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
        f"{direction}_{metric}"
        for direction in ("host_to_guest", "guest_to_host")
        for metric in ("packets", "dropped", "delayed", "reordered")
    )
    if not all(int(stats.get(key, 0)) > 0 for key in required):
        print("[P94-RELAY] bidirectional UDP loss, delay, and reordering were not observed")
        return_code = return_code or 1
    return return_code


if __name__ == "__main__":
    raise SystemExit(main())

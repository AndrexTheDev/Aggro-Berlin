#!/usr/bin/env python3
"""Validate repeated Phase-94 reports and summarize cross-runner distributions."""

from __future__ import annotations

import json
import math
import statistics
import sys
from pathlib import Path
from typing import Any

PROFILES = ("mild", "moderate", "heavy")
METRICS = {
    "p95_convergence_msec": "p95 convergence ms",
    "p95_steady_error": "p95 settled error m",
    "p95_transient_error": "p95 transient error m",
    "final_error": "final error m",
    "max_step": "maximum correction step m",
    "average_process_msec": "mean process frame ms",
    "p95_process_msec": "p95 process frame ms",
    "max_process_msec": "maximum process frame ms",
}
RELAY_METRICS = (
    "host_to_guest_bytes_per_sec",
    "guest_to_host_bytes_per_sec",
)


def _read_reports(root: Path) -> list[dict[str, Any]]:
    reports: list[dict[str, Any]] = []
    for path in sorted(root.rglob("*.json")):
        report = json.loads(path.read_text(encoding="utf-8"))
        if report.get("schema_version") != 1:
            raise ValueError(f"{path}: unsupported schema_version")
        if report.get("test_exit_code") != 0:
            raise ValueError(f"{path}: Phase-94 exit code was {report.get('test_exit_code')}")
        metadata = report.get("run", {})
        if not metadata.get("runner_image") or metadata["runner_image"] == "unknown":
            raise ValueError(f"{path}: missing runner image metadata")
        if not isinstance(metadata.get("repeat_index"), int) or metadata["repeat_index"] < 1:
            raise ValueError(f"{path}: invalid repetition index")
        profiles = report.get("godot_profiles", [])
        if len(profiles) != len(PROFILES) or {item.get("profile") for item in profiles} != set(PROFILES):
            raise ValueError(f"{path}: expected one metric row for each impairment profile")
        for profile_row in profiles:
            average_frame = _number(
                profile_row.get("average_process_msec"),
                f"{path}/{profile_row.get('profile')}/average_process_msec",
            )
            maximum_frame = _number(
                profile_row.get("max_process_msec"),
                f"{path}/{profile_row.get('profile')}/max_process_msec",
            )
            p95_frame = _number(
                profile_row.get("p95_process_msec"),
                f"{path}/{profile_row.get('profile')}/p95_process_msec",
            )
            if average_frame <= 0.0 or p95_frame <= 0.0 or maximum_frame < max(average_frame, p95_frame):
                raise ValueError(f"{path}: invalid process-frame time metrics for {profile_row.get('profile')}")
            if not bool(profile_row.get("proxy_valid", False)):
                raise ValueError(f"{path}: co-op peer link/proxy was lost for {profile_row.get('profile')}")
            if int(profile_row.get("unsettled_targets", 0)) != 0 or int(profile_row.get("settled_targets", 0)) < 8:
                raise ValueError(f"{path}: insufficient settled correction targets for {profile_row.get('profile')}")
            convergence = _number(profile_row.get("p95_convergence_msec"), "p95_convergence_msec")
            steady_error = _number(profile_row.get("p95_steady_error"), "p95_steady_error")
            final_error = _number(profile_row.get("final_error"), "final_error")
            max_step = _number(profile_row.get("max_step"), "max_step")
            if convergence < 0.0 or convergence > 1500.0:
                raise ValueError(f"{path}: convergence p95 exceeds 1500 ms for {profile_row.get('profile')}")
            if steady_error < 0.0 or steady_error > 0.1 or final_error < 0.0 or final_error > 0.15:
                raise ValueError(f"{path}: correction error threshold exceeded for {profile_row.get('profile')}")
            if max_step >= 1.5 or int(profile_row.get("inputs_sent", 0)) < 100:
                raise ValueError(f"{path}: movement/correction guard failed for {profile_row.get('profile')}")
            if int(profile_row.get("duration_msec", 0)) < 19500:
                raise ValueError(f"{path}: soak duration is below 19500 ms for {profile_row.get('profile')}")
        relay = report.get("relay", {})
        for profile in PROFILES:
            if int(relay.get(f"{profile}_duration_msec", 0)) < 19500:
                raise ValueError(f"{path}: {profile} duration is below 19500 ms")
            for direction_metric in RELAY_METRICS:
                if int(relay.get(f"{profile}_{direction_metric}", 0)) <= 0:
                    raise ValueError(f"{path}: missing relay rate {profile}_{direction_metric}")
        report["_source"] = str(path)
        reports.append(report)
    if not reports:
        raise ValueError(f"no JSON reports found under {root}")
    return reports


def _number(value: Any, label: str) -> float:
    number = float(value)
    if not math.isfinite(number):
        raise ValueError(f"non-finite metric {label}: {value}")
    return number


def _summarize(values: list[float]) -> tuple[float, float, float]:
    return statistics.median(values), min(values), max(values)


def build_summary(reports: list[dict[str, Any]]) -> tuple[dict[str, Any], str]:
    grouped: dict[str, list[dict[str, Any]]] = {}
    for report in reports:
        grouped.setdefault(report["run"]["runner_image"], []).append(report)

    expected_repetitions = {1, 2, 3}
    for image, image_reports in grouped.items():
        repeats = [report["run"]["repeat_index"] for report in image_reports]
        if len(repeats) != len(expected_repetitions) or set(repeats) != expected_repetitions:
            raise ValueError(f"runner image {image}: expected exactly repetitions 1, 2, 3; got {repeats}")
    if len(grouped) != 2:
        raise ValueError(f"expected exactly two runner images; found {sorted(grouped)}")

    summary: dict[str, Any] = {
        "schema_version": 1,
        "report_count": len(reports),
        "runner_images": {},
    }
    lines = [
        "# Phase-94 co-op soak cross-runner summary",
        "",
        f"Validated {len(reports)} passing reports across {len(grouped)} runner images.",
        "Values below show median [minimum, maximum] across three independent repetitions.",
        "",
        "| Runner image | Profile | Metric | Median [min, max] |",
        "|---|---|---|---:|",
    ]
    for image in sorted(grouped):
        image_reports = sorted(grouped[image], key=lambda report: report["run"]["repeat_index"])
        image_summary: dict[str, Any] = {"repetitions": len(image_reports), "profiles": {}}
        for profile in PROFILES:
            rows = [
                next(row for row in report["godot_profiles"] if row["profile"] == profile)
                for report in image_reports
            ]
            profile_summary: dict[str, Any] = {}
            for key, label in METRICS.items():
                values = [_number(row[key], f"{image}/{profile}/{key}") for row in rows]
                median, minimum, maximum = _summarize(values)
                profile_summary[key] = {"median": median, "min": minimum, "max": maximum}
                lines.append(f"| {image} | {profile} | {label} | {median:.3f} [{minimum:.3f}, {maximum:.3f}] |")
            relay_summary: dict[str, Any] = {}
            for direction_metric in RELAY_METRICS:
                values = [
                    _number(report["relay"][f"{profile}_{direction_metric}"], direction_metric)
                    for report in image_reports
                ]
                median, minimum, maximum = _summarize(values)
                relay_summary[direction_metric] = {"median": median, "min": minimum, "max": maximum}
                label = direction_metric.replace("_", " ")
                lines.append(f"| {image} | {profile} | {label} | {median:.1f} [{minimum:.1f}, {maximum:.1f}] |")
            image_summary["profiles"][profile] = {"godot": profile_summary, "relay": relay_summary}
        summary["runner_images"][image] = image_summary

    lines.extend(
        [
            "",
            "These localhost relay results are diagnostic. This report does not define production budgets or characterize public Internet paths.",
        ]
    )
    for image in sorted(grouped):
        for profile in PROFILES:
            values = summary["runner_images"][image]["profiles"][profile]
            convergence = values["godot"]["p95_convergence_msec"]
            steady_error = values["godot"]["p95_steady_error"]
            average_frame = values["godot"]["average_process_msec"]
            p95_frame = values["godot"]["p95_process_msec"]
            maximum_frame = values["godot"]["max_process_msec"]
            rates = values["relay"]
            print(
                "::notice::[P94-AGGREGATE] "
                f"image={image} profile={profile} "
                f"convergence_p95_ms={convergence['median']:.1f} "
                f"range_ms=[{convergence['min']:.1f},{convergence['max']:.1f}] "
                f"steady_error_p95_m={steady_error['median']:.4f} "
                f"range_m=[{steady_error['min']:.4f},{steady_error['max']:.4f}] "
                f"mean_frame_ms={average_frame['median']:.3f} "
                f"p95_frame_ms={p95_frame['median']:.3f} "
                f"max_frame_ms={maximum_frame['median']:.3f} "
                f"host_to_guest_Bps={rates['host_to_guest_bytes_per_sec']['median']:.1f} "
                f"guest_to_host_Bps={rates['guest_to_host_bytes_per_sec']['median']:.1f}"
            )
    return summary, "\n".join(lines) + "\n"


def main() -> int:
    if len(sys.argv) != 3:
        print("usage: phase94_soak_aggregate.py REPORT_DIRECTORY OUTPUT_JSON", file=sys.stderr)
        return 2
    try:
        reports = _read_reports(Path(sys.argv[1]))
        summary, markdown = build_summary(reports)
        output = Path(sys.argv[2])
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(json.dumps(summary, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        summary_path = Path(__import__("os").environ.get("GITHUB_STEP_SUMMARY", ""))
        if str(summary_path) not in ("", "."):
            with summary_path.open("a", encoding="utf-8") as stream:
                stream.write(markdown)
        print(markdown, end="")
        print(f"[P94-AGGREGATE] wrote {output}")
    except (OSError, ValueError, KeyError, TypeError, json.JSONDecodeError, StopIteration) as error:
        print(f"[P94-AGGREGATE] FAIL: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

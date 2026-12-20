"""Checks with a severity, and a JSON report whose result is CONTINUE, ALERT or HALT."""

import json
from collections.abc import Callable
from dataclasses import dataclass
from pathlib import Path

SEVERITIES = ("INFO", "WARNING", "CRITICAL")


@dataclass(frozen=True)
class Outcome:
    passed: bool
    detail: str
    skipped: bool = False


@dataclass(frozen=True)
class Check:
    name: str
    severity: str
    run: Callable[..., Outcome]


def overall(results: list[dict]) -> str:
    failed = [r for r in results if not r["passed"] and not r["skipped"]]
    if any(r["severity"] == "CRITICAL" for r in failed):
        return "HALT"
    if any(r["severity"] == "WARNING" for r in failed):
        return "ALERT"
    return "CONTINUE"


def run_checks(checks: list[Check], context: dict, report_path: Path) -> dict:
    results = []
    for check in checks:
        outcome = check.run(context)
        results.append(
            {
                "name": check.name,
                "severity": "INFO" if outcome.skipped else check.severity,
                "passed": outcome.passed,
                "skipped": outcome.skipped,
                "detail": outcome.detail,
            }
        )
    report = {"result": overall(results), "checks": results}
    report_path.write_text(json.dumps(report, indent=2) + "\n")
    return report

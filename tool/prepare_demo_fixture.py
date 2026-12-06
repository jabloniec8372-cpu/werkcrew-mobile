"""Prepare or inspect the dedicated Anna M2 demo fixture.

This script imports the backend's existing canonical repository. It does not
modify backend source files and it never inserts directly into M2 tables.
"""

from __future__ import annotations

import argparse
import json
import os
import sqlite3
import sys
from datetime import date, datetime, timedelta, timezone
from pathlib import Path


WORKSPACE_ROOT = Path(__file__).resolve().parents[1]
DATABASE_PATH = WORKSPACE_ROOT / ".demo-db" / "werkcrew-demo.db"
BACKEND_ROOT = Path(os.environ.get("WERKCREW_AI_ROOT", WORKSPACE_ROOT.parent / "werkcrew"))
BACKEND_SOURCE = BACKEND_ROOT / "src"

WORKER_ID = "anna-fischer"
PLAN_DAY_ID = "demo-anna-2026-09-14"
BUSINESS_DATE = date(2026, 9, 14)
BERLIN_OFFSET = timezone(timedelta(hours=2))
PLAN_START = datetime(2026, 9, 14, 7, 0, tzinfo=BERLIN_OFFSET)


def _load_backend_types():
    if not BACKEND_SOURCE.is_dir():
        raise SystemExit(f"Backend source directory not found: {BACKEND_SOURCE}")
    sys.path.insert(0, str(BACKEND_SOURCE))
    from werkcrew_ai.field import (  # noqa: PLC0415
        M2DurableRepository,
        M2NotFoundError,
        PlanDayRoot,
        PlanDayStatus,
        WorkerIdentityRegistry,
    )

    return (
        M2DurableRepository,
        M2NotFoundError,
        PlanDayRoot,
        PlanDayStatus,
        WorkerIdentityRegistry,
    )


def _reset_database() -> None:
    expected_parent = (WORKSPACE_ROOT / ".demo-db").resolve()
    resolved_database = DATABASE_PATH.resolve()
    if resolved_database.parent != expected_parent:
        raise SystemExit("Refusing to reset a database outside .demo-db")
    for path in (
        resolved_database,
        Path(f"{resolved_database}-wal"),
        Path(f"{resolved_database}-shm"),
    ):
        if path.exists():
            path.unlink()


def _counts() -> dict[str, int]:
    with sqlite3.connect(DATABASE_PATH) as connection:
        return {
            "inbox": connection.execute(
                "SELECT count(*) FROM m2_input_inbox"
            ).fetchone()[0],
            "receipts": connection.execute(
                "SELECT count(*) FROM m2_input_inbox "
                "WHERE input_namespace='FIELD_EVENT' "
                "AND appended_receipt_json IS NOT NULL"
            ).fetchone()[0],
            "outbox": connection.execute(
                "SELECT count(*) FROM m2_effect_outbox"
            ).fetchone()[0],
        }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--reset",
        action="store_true",
        help="Delete only the dedicated demo DB and create a fresh fixture.",
    )
    parser.add_argument(
        "--verify",
        action="store_true",
        help="Inspect canonical persisted state without preparing it.",
    )
    args = parser.parse_args()
    if args.reset and args.verify:
        parser.error("--reset and --verify cannot be combined")

    if args.reset:
        _reset_database()
    DATABASE_PATH.parent.mkdir(parents=True, exist_ok=True)

    (
        M2DurableRepository,
        M2NotFoundError,
        PlanDayRoot,
        PlanDayStatus,
        WorkerIdentityRegistry,
    ) = _load_backend_types()
    repository = M2DurableRepository(DATABASE_PATH)
    repository.initialize(now=PLAN_START)

    expected_registry = WorkerIdentityRegistry((WORKER_ID,))
    expected_plan = PlanDayRoot(
        PLAN_DAY_ID,
        WORKER_ID,
        BUSINESS_DATE,
        PLAN_START,
        PlanDayStatus.ACTIVE,
    )

    if not args.verify:
        try:
            registry = repository.get_worker_registry()
        except M2NotFoundError:
            registry = repository.create_worker_registry(expected_registry)
        if registry != expected_registry:
            raise SystemExit(
                "Dedicated fixture DB contains a different worker registry. "
                "Stop the backend and rerun with --reset."
            )

        try:
            plan = repository.get_plan_day_root(PLAN_DAY_ID)
        except M2NotFoundError:
            plan = repository.create_plan_day_root(expected_plan)
    else:
        try:
            registry = repository.get_worker_registry()
            plan = repository.get_plan_day_root(PLAN_DAY_ID)
        except M2NotFoundError as error:
            raise SystemExit(f"Fixture is not prepared: {error}") from error

    if registry.worker_ids != (WORKER_ID,) or plan.worker_id != WORKER_ID:
        raise SystemExit("Canonical fixture identities do not match Anna")
    if plan.business_date != BUSINESS_DATE or plan.status is not PlanDayStatus.ACTIVE:
        raise SystemExit("Canonical fixture PlanDay does not match the fixed demo day")

    state = "READY" if plan.worker_available and plan.plan_day_revision == 0 else "CONSUMED"
    print(
        json.dumps(
            {
                "fixture_state": state,
                "database_path": str(DATABASE_PATH.resolve()),
                "worker_id": WORKER_ID,
                "plan_day_id": PLAN_DAY_ID,
                "business_date": BUSINESS_DATE.isoformat(),
                "plan_status": plan.status.value,
                "worker_available": plan.worker_available,
                "plan_day_revision": plan.plan_day_revision,
                "durable_counts": _counts(),
            },
            indent=2,
            sort_keys=True,
        )
    )
    if not args.verify and state != "READY":
        print(
            "Fixture has already received an event. Stop the backend and rerun with --reset.",
            file=sys.stderr,
        )
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

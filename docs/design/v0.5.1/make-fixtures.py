"""Print synthetic history for a disposable simulator. Never seed a real device."""
import json
import sys
from datetime import date, datetime, time, timedelta, timezone
from uuid import NAMESPACE_URL, uuid5

TODAY = date.today()
REFERENCE = datetime(2001, 1, 1, tzinfo=timezone.utc)


def identifier(key):
    return str(uuid5(NAMESPACE_URL, f"doavoid-051/{key}"))


def stamp(day):
    return int(day.strftime("%Y%m%d"))


def cycle(name, start, target, marks, completed=False):
    metadata = {"start": stamp(start), "target": target}
    if completed:
        end = start + timedelta(days=29)
        metadata.update(closedOn=stamp(end), trophy={"earnedOn": stamp(end), "acknowledgedOn": stamp(end)})
    entries = [
        {"id": identifier(f"{name}/{start}/{n}"), "day": stamp(start + timedelta(days=n)), "isMarked": True}
        for n in range(marks)
    ]
    return {"lifecycle": metadata, "entries": entries}


def item(name, target, marks, trophies=0, kind="doItem"):
    current = TODAY - timedelta(days=marks)
    first = current - timedelta(days=30 * trophies)
    instant = datetime.combine(first, time(hour=12), tzinfo=timezone.utc)
    return {
        "id": identifier(name), "title": name, "kind": kind, "isRetired": False,
        "createdAt": (instant - REFERENCE).total_seconds(), "createdDay": stamp(first),
        **cycle(name, current, target, marks),
        "pastLifecycles": [cycle(name, first + timedelta(days=30 * n), 30, 30, True) for n in range(trophies)]
    }


fixtures = {
    "migration": [item("Read a chapter", 60, 30), item("Walk at lunch", 90, 16)],
    "cycles": [item("Read a chapter", 30, 30), item("Practice piano", 30, 16, trophies=2),
               item("Evening screen time", 30, 6, kind="avoidItem")],
    "empty": [],
}
print(json.dumps({"version": 2, "items": fixtures[sys.argv[1]]}))

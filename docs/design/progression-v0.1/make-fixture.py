"""Print synthetic P0.4 history. Seed only a disposable iOS simulator."""
import json
import sys
from datetime import date, datetime, time, timedelta, timezone
from uuid import NAMESPACE_URL, uuid5

TODAY = date.today()
REFERENCE = datetime(2001, 1, 1, tzinfo=timezone.utc)


def identifier(key):
    return str(uuid5(NAMESPACE_URL, f"doavoid-p04/{key}")).upper()


def stamp(day):
    return int(day.strftime("%Y%m%d"))


def entry(title, day, marked=False, confirmed=None):
    result = {"id": identifier(f"{title}/{day}"), "day": stamp(day), "isMarked": marked}
    if confirmed is not None:
        result["avoidConfirmed"] = confirmed
    return result


def item(title, kind, age, target=60, marks=None, confirmations=None):
    created = TODAY - timedelta(days=age)
    instant = datetime.combine(created, time(hour=12), tzinfo=timezone.utc)
    entries = [
        entry(title, created + timedelta(days=offset), True) for offset in marks or []
    ] + [
        entry(title, created + timedelta(days=offset), confirmed=True)
        for offset in confirmations or []
    ]
    return {
        "id": identifier(title),
        "title": title,
        "kind": kind,
        "createdAt": (instant - REFERENCE).total_seconds(),
        "createdDay": stamp(created),
        "isRetired": False,
        "entries": sorted(entries, key=lambda record: record["day"]),
        "lifecycle": {"start": stamp(created), "target": target},
        "pastLifecycles": [],
    }


wide = [
    item("Sketch each day", "doItem", age=4, marks=range(4)),
    item("Walk before lunch", "doItem", age=13, marks=range(13)),
    item("Late caffeine", "avoidItem", age=28, confirmations=range(23)),
    item("Read ten pages", "doItem", age=37, marks=range(37)),
    item("Skip added sugar", "avoidItem", age=43, confirmations=range(43)),
    item("Write after breakfast", "doItem", age=57, marks=range(57)),
    item("Stretch", "doItem", age=30, target=30, marks=range(30)),
]

narrow = [
    item("Scroll in bed", "avoidItem", age=2, confirmations=range(2)),
    item("Late coffee", "avoidItem", age=12, confirmations=range(9)),
    item("Phone at the table", "avoidItem", age=24, confirmations=range(24)),
    item("Snacking after dinner", "avoidItem", age=37, confirmations=range(37)),
    item("Unplanned purchases", "avoidItem", age=42, confirmations=range(42)),
    item("Sugary drinks", "avoidItem", age=53, confirmations=range(21)),
    item("Soda with lunch", "avoidItem", age=30, target=30, confirmations=range(25)),
]

if len(sys.argv) != 2 or sys.argv[1] not in ("wide", "narrow"):
    raise SystemExit("Usage: make-fixture.py wide|narrow")
print(json.dumps({"version": 2, "items": wide if sys.argv[1] == "wide" else narrow}, indent=2))

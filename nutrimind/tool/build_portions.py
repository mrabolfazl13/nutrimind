"""Builds assets/seed_data/portions.json from food_units.csv.

Every food in the source data carries its own household measures ("پیمانه",
"عدد", "قاشق", "لیوان", ...). The CSV stores them as multipliers of a 100 g
unit, so `grams = multiplier * 100`. This script normalises those labels,
assigns a stable `kind` so the UI can group and icon them, and drops
duplicates and nonsense rows. The Flutter app never parses the CSV at
runtime; it reads the compact JSON produced here.

Run: python tool/build_portions.py
"""

from __future__ import annotations

import csv
import json
import re
import unicodedata
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FOODS_CSV = ROOT / "foods.csv"
UNITS_CSV = ROOT / "food_units.csv"
OUT = ROOT / "assets" / "seed_data" / "portions.json"

MAX_GRAMS = 6000.0
MIN_GRAMS = 0.5

# Label -> kind. First match wins, so specific patterns come before generic.
KIND_RULES: list[tuple[str, str]] = [
    (r"کفگیر|ملاقه|بشقاب|پرس|سهم|ظرف|بشقابچه|دیس", "serving"),
    (r"قوطی کبریت|کف دست|کفِ دست", "piece"),
    (r"قاشق غذاخوری|ق\.غ|قاشق بزرگ", "spoon"),
    (r"قاشق چای|قاشق مربا|قاشق کوچک|ق\.چ", "teaspoon"),
    (r"لیوان|استکان|فنجان|پیمانه|اسکوپ|پیاله|ماگ", "cup"),
    (r"عدد|دانه|حبه|پر|تیکه|قطعه|برش|ورق|سیخ|فیله|بسته|ساشه|قرص|اسلایس|واحد|راسته|شاخه|برگ", "piece"),
    (r"میلی ?لیتر|سی ?سی", "volume"),
]

# Orthographic noise that should not create two units for the same thing.
LABEL_FIXES: list[tuple[str, str]] = [
    ("قاشق چای خوری", "قاشق چای‌خوری"),
    ("قاشق چای‌ خوری", "قاشق چای‌خوری"),
    ("قاشق مربا خوری", "قاشق مرباخوری"),
    ("لیوان خردشده", "لیوان خرد شده"),
    ("پیمانه خردشده", "پیمانه خرد شده"),
    ("قوطی کبریت", "قوطی کبریت"),
]

SKIP_LABELS = {"گرم", "100 گرم", "صد گرم", "گرم خوراکی", "کیلوگرم", "کیلو"}


def normalize_label(raw: str) -> str:
    text = unicodedata.normalize("NFC", raw).strip()
    text = text.replace("\u200c", " ").replace("\u200f", "")
    text = re.sub(r"\s+", " ", text)
    for source, target in LABEL_FIXES:
        if text == source.replace("\u200c", " ") or text == source:
            text = target
    return text


def dedupe_key(label: str) -> str:
    """Keys that only differ by a leading "یک" are the same measure."""
    key = label.replace("یک ", "").replace("۱ ", "").strip()
    return key.replace(" ", "")


def kind_for(label: str) -> str:
    for pattern, kind in KIND_RULES:
        if re.search(pattern, label):
            return kind
    return "other"


def load_food_ids_by_name() -> dict[int, str]:
    """CSV id -> Persian name. The app seeds by name, so the payload is keyed
    by name: ids differ between the JSON seed and the unit table."""
    with FOODS_CSV.open(encoding="utf-8-sig", newline="") as handle:
        return {
            int(row["id"]): (row["name"] or "").strip()
            for row in csv.DictReader(handle)
            if row.get("id") and row.get("name")
        }


def main() -> None:
    ids_by_name = load_food_ids_by_name()
    portions: dict[int, list[dict]] = defaultdict(list)
    seen: dict[int, set[str]] = defaultdict(set)
    skipped = Counter()

    with UNITS_CSV.open(encoding="utf-8-sig", newline="") as handle:
        rows = list(csv.DictReader(handle))

    for row in rows:
        raw_label = (row.get("name") or "").strip()
        if not raw_label or raw_label in SKIP_LABELS:
            skipped["label"] += 1
            continue
        try:
            food_id = int(row["food_id"])
            unit_id = int(row["unit_id"])
            grams = float(row["multiplier"]) * 100.0
        except (KeyError, TypeError, ValueError):
            skipped["parse"] += 1
            continue
        if not (MIN_GRAMS <= grams <= MAX_GRAMS):
            skipped["range"] += 1
            continue

        label = normalize_label(raw_label)
        if not re.search(r"[\u0600-\u06FF]", label):
            skipped["foreign"] += 1
            continue
        key = dedupe_key(label)
        if key in seen[food_id]:
            skipped["duplicate"] += 1
            continue
        seen[food_id].add(key)

        portions[food_id].append(
            {
                "label": label,
                "grams": round(grams, 1),
                "kind": kind_for(label),
                "unitId": unit_id,
            }
        )

    # Stable ordering: biggest structural units first so the default portion is
    # the most natural one for logging (a plate of rice, not 1 g).
    order = {"serving": 0, "cup": 1, "piece": 2, "spoon": 3, "teaspoon": 4,
             "volume": 5, "other": 6}
    by_name: dict[str, list[dict]] = {}
    merged = 0
    for food_id, items in portions.items():
        name = ids_by_name.get(food_id)
        if not name:
            skipped["unknown_food"] += 1
            continue
        items.sort(key=lambda item: (order.get(item["kind"], 9), -item["grams"]))
        bucket = by_name.setdefault(name, [])
        keys = {dedupe_key(item["label"]) for item in bucket}
        for item in items:
            if dedupe_key(item["label"]) in keys:
                merged += 1
                continue
            bucket.append(item)
            keys.add(dedupe_key(item["label"]))
    by_name = {name: items for name, items in by_name.items() if items}

    payload = {
        "version": 1,
        "note": "Household measures per food, normalised from the source unit "
                "table. grams is the weight of one unit.",
        "foodCount": len(by_name),
        "portionCount": sum(len(items) for items in by_name.values()),
        "portions": by_name,
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(
        json.dumps(payload, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8",
    )

    kinds = Counter(
        item["kind"] for items in by_name.values() for item in items
    )
    print(f"foods={len(by_name)} portions={payload['portionCount']}")
    print(f"kinds={dict(kinds)}")
    print(f"merged_duplicates={merged} skipped={dict(skipped)}")
    print(f"size={OUT.stat().st_size / 1024 / 1024:.2f} MB -> {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()

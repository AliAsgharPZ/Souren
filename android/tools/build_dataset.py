#!/usr/bin/env python3
"""Build Souren and Ario's shared dataset from the canonical 616-entry dictionary."""
import json
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "data"))
from ario_curriculum import level_dictionary, build_curriculum

with open("../dictionary.json", encoding="utf-8") as source_file:
    canonical = json.load(source_file)["dictionary"]

words = [entry["arabic"] for entry in canonical]
assert len(words) == 616, len(words)
assert len(set(words)) == len(words), "canonical dictionary contains duplicate Arabic entries"
for entry in canonical:
    assert entry["arabic"].strip(), "empty Arabic entry"
    assert entry.get("meanings"), f"missing Persian equivalents: {entry['arabic']}"

entries = [
    {"ar": entry["arabic"], "fa": entry["meanings"], "concept": entry.get("concept", "")}
    for entry in canonical
]
with open("assets/db/categories.json", encoding="utf-8") as category_file:
    categories = json.load(category_file)["cats"]

entries = level_dictionary(entries, categories)
level_by_word = {entry["ar"]: entry for entry in entries}
for item in canonical:
    levelled = level_by_word[item["arabic"]]
    for field in ("level", "frequencyRankEstimate", "difficultyScore", "frequencyMethod", "frequencyBand"):
        assert item.get(field) == levelled[field], (
            item["arabic"], field, item.get(field), levelled[field]
        )

curriculum = build_curriculum(entries)
assert len(entries) == 616
assert {entry["level"] for entry in entries} == set(range(1, 101))
assert len(curriculum["stages"]) == (len(entries) + 4) // 5
covered = [
    word
    for stage in curriculum["stages"]
    for unit in stage["units"]
    for lesson in unit["lessons"]
    for section in lesson["sections"]
    if section["type"] == "learn"
    for word in section["entryIds"]
]
assert len(covered) == 616 and len(set(covered)) == 616

out = {
    "version": 5,
    "levelingVersion": 2,
    "source": "Canonical 616-entry dictionary with estimated frequency and lexical-difficulty levels; Ario uses the same entries.",
    "arabicCount": len(entries),
    "pairCount": len(entries),
    "entries": entries,
}
for output_path in ("data/dataset.json", "assets/db/dataset.json"):
    with open(output_path, "w", encoding="utf-8") as output_file:
        json.dump(out, output_file, ensure_ascii=False, indent=1)
with open("assets/db/ario_curriculum.json", "w", encoding="utf-8") as curriculum_file:
    json.dump(curriculum, curriculum_file, ensure_ascii=False, indent=1)

print(f"OK: {len(entries)} Arabic words leveled 1-100; {len(curriculum['stages'])} stages; all entries covered exactly once")

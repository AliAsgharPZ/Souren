#!/usr/bin/env python3
"""Exercise the shipped Dey model against the app's real Ganjoor v1/v4 pack.

The model is loaded from the exact release ZIP. The Ganjoor index and pack are
downloaded from the same release endpoints used by the Android app. A minimal
derived cache is constructed from the app's bundled word database so that a
meaning query exercises Dey's real intent/slot/agent/tool path without building
the full multi-gigabyte verse-search cache in CI.
"""
from __future__ import annotations

import argparse
import importlib.util
import json
import sqlite3
import sys
from pathlib import Path


def load_bridge(path: Path):
    spec = importlib.util.spec_from_file_location("souren_dey_bridge_test", path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Cannot load Dey bridge: {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def build_ready_cache(cache_path: Path, word_db_path: Path, model_root: Path) -> None:
    sys.path.insert(0, str(model_root))
    from dey_persian.normalize import loose_key

    con = sqlite3.connect(cache_path)
    con.executescript("""
        CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT);
        CREATE TABLE poets(id INTEGER PRIMARY KEY, slug TEXT, name TEXT, nickname TEXT);
        CREATE TABLE poems(id INTEGER PRIMARY KEY, cat_id INTEGER, poet_id INTEGER,
                           title TEXT, full_title TEXT, full_url TEXT, path TEXT);
        CREATE TABLE couplets(id INTEGER PRIMARY KEY, poem_id INTEGER,
                              couplet_index INTEGER, text TEXT, loose TEXT);
        CREATE TABLE tokens(token TEXT PRIMARY KEY, df INTEGER, length INTEGER);
        CREATE TABLE postings(token TEXT, couplet_id INTEGER);
        CREATE TABLE word_keys(word_id INTEGER, loose TEXT, length INTEGER);
    """)
    con.execute("INSERT INTO meta VALUES('couplets', '1')")
    con.execute("INSERT INTO poets VALUES(1, 'fixture', 'آزمایشی', '')")
    con.execute(
        "INSERT INTO poems VALUES(1, 1, 1, 'آزمایش', 'آزمایشی » آزمایش', "
        "'/fixture/test', 'poets/fixture/1.json')"
    )
    con.execute("INSERT INTO couplets VALUES(1, 1, 0, 'بیت آزمایشی', 'بیت آزمایشی')")
    con.execute("INSERT INTO tokens VALUES('آزمایشی', 1, 7)")
    con.execute("INSERT INTO postings VALUES('آزمایشی', 1)")

    words = sqlite3.connect(word_db_path)
    rows = []
    for word_id, normalized in words.execute("SELECT id, normalized FROM words"):
        key = loose_key(normalized or "")
        if key:
            rows.append((int(word_id), key, len(key)))
    words.close()
    con.executemany("INSERT INTO word_keys VALUES(?,?,?)", rows)
    con.commit()
    con.close()
    if not rows:
        raise AssertionError("App word database produced no word_keys")


class NoChunkAccessExpected:
    """A meaning query should not decompress a poem frame."""

    def decompress(self, _data, _raw_length):
        raise AssertionError("Meaning query unexpectedly attempted Ganjoor chunk decompression")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--model-root", type=Path, required=True)
    parser.add_argument("--index", type=Path, required=True)
    parser.add_argument("--pack", type=Path, required=True)
    parser.add_argument("--dataset", type=Path, required=True)
    parser.add_argument("--bridge", type=Path, required=True)
    args = parser.parse_args()

    index = json.loads(args.index.read_text(encoding="utf-8"))
    assert index.get("format") == 1, index.get("format")
    assert int(index.get("schema_version", 0)) >= 4, index.get("schema_version")
    assert isinstance(index.get("files"), dict) and index["files"]
    assert isinstance(index.get("chunks"), list) and index["chunks"]
    assert int(index["pack_bytes"]) == args.pack.stat().st_size

    tmp = args.dataset.parent / ".dey-runtime-regression"
    tmp.mkdir(exist_ok=True)
    word_db = tmp / "dey-words.sqlite"
    cache = tmp / "dey-search-cache.sqlite"
    word_db.unlink(missing_ok=True)
    cache.unlink(missing_ok=True)

    bridge = load_bridge(args.bridge)
    bridge._BRAIN = None
    bridge._BRAIN_KEY = None
    bridge._build_word_db(str(args.dataset), str(word_db), str(args.model_root))
    build_ready_cache(cache, word_db, args.model_root)

    encoded = bridge.run(
        "معنی صنعت چیست؟",
        str(args.model_root),
        str(args.index),
        str(args.pack),
        str(args.dataset),
        str(word_db),
        str(cache),
        NoChunkAccessExpected(),
    )
    result = json.loads(encoded)

    assert result.get("intent") == "meaning", result
    assert result.get("slot") == "صنعت", result.get("slot")
    calls = result.get("tool_calls") or []
    assert any("souren_words.search_word" in str(call) for call in calls), calls
    answer = str(result.get("answer") or "")
    assert "پیشه‌وری" in answer, answer
    row = sqlite3.connect(word_db).execute(
        "SELECT id FROM words WHERE normalized='صنعت' LIMIT 1"
    ).fetchone()
    assert row is not None, "Expected headword is absent from the app word database"
    assert str(row[0]) in answer, (row[0], answer)

    # Second phase: no prebuilt cache. The bridge must build its light
    # cache (poets + word keys, not the ~1.46 GB couplet/postings cache)
    # and a poem-by-poet query must read the real Ganjoor pack.
    import subprocess

    class ZstdCliBridge:
        def decompress(self, data, raw_length):
            return subprocess.run(
                ["zstd", "-d", "-q", "-c"], input=bytes(data),
                capture_output=True, check=True).stdout

    bridge._BRAIN = None
    bridge._BRAIN_KEY = None
    cache.unlink(missing_ok=True)
    encoded = bridge.run(
        "شعری از حافظ بخوان",
        str(args.model_root),
        str(args.index),
        str(args.pack),
        str(args.dataset),
        str(word_db),
        str(cache),
        ZstdCliBridge(),
    )
    poem = json.loads(encoded)
    assert poem.get("intent") == "poem_by_poet", poem
    assert poem.get("slot") == "حافظ", poem.get("slot")
    poem_calls = poem.get("tool_calls") or []
    assert any("souren_ganjoor.poem_by_poet" in str(call)
               for call in poem_calls), poem_calls
    poem_answer = str(poem.get("answer") or "")
    assert "از حافظ" in poem_answer, poem_answer
    cache_bytes = cache.stat().st_size
    assert cache_bytes < 10_000_000, cache_bytes
    print(f"DEY_LIGHT_CACHE_BYTES={cache_bytes}")
    print(f"DEY_POEM_INTENT={poem['intent']}")
    print(f"DEY_POEM_TOOL_CALLS={json.dumps(poem_calls, ensure_ascii=False)}")
    print(f"DEY_POEM_ANSWER={poem_answer[:400]}")


    # Third phase: upgrade scenario. Downgrade the real downloaded
    # index header to pre-format-1/schema-v3 (files/chunks unchanged,
    # as left on a phone by an older app version). The bridge must
    # migrate it from the same downloaded pack -- no re-download, no
    # fallback -- and both a meaning question and a Ganjoor poetry
    # question must be answered by the model from the full database.
    old_index = tmp / "old-ganjoor-index.json"
    downgraded = dict(index)
    downgraded["format"] = 0
    downgraded["schema_version"] = 3
    old_index.write_text(json.dumps(downgraded), encoding="utf-8")
    bridge._BRAIN = None
    bridge._BRAIN_KEY = None
    encoded = bridge.run(
        "معنی صنعت چیست؟",
        str(args.model_root),
        str(old_index),
        str(args.pack),
        str(args.dataset),
        str(word_db),
        str(cache),
        NoChunkAccessExpected(),
    )
    old = json.loads(encoded)
    assert old.get("intent") == "meaning", old
    assert old.get("slot") == "صنعت", old.get("slot")
    old_calls = old.get("tool_calls") or []
    assert any("souren_words.search_word" in str(c) for c in old_calls), old_calls
    old_answer = str(old.get("answer") or "")
    assert "پیشه‌وری" in old_answer, old_answer
    assert old.get("ganjoor_status") == "migrated", old
    migrated = json.loads(old_index.read_text(encoding="utf-8"))
    assert migrated["format"] == 1 and migrated["schema_version"] == 4, migrated
    print("GANJOOR_OLD_INDEX_MIGRATION=PASS")
    print("GANJOOR_STATUS=migrated")
    print(f"MODEL_EXECUTED task=معنی صنعت چیست؟ intent={old['intent']} slot={old['slot']}")
    print(f"MODEL_ANSWER={old_answer}")

    bridge._BRAIN = None
    bridge._BRAIN_KEY = None
    encoded = bridge.run(
        "شعری از حافظ بخوان",
        str(args.model_root),
        str(old_index),
        str(args.pack),
        str(args.dataset),
        str(word_db),
        str(cache),
        ZstdCliBridge(),
    )
    old_poem = json.loads(encoded)
    assert old_poem.get("intent") == "poem_by_poet", old_poem
    assert old_poem.get("slot") == "حافظ", old_poem.get("slot")
    old_poem_calls = old_poem.get("tool_calls") or []
    assert any("souren_ganjoor.poem_by_poet" in str(c)
               for c in old_poem_calls), old_poem_calls
    old_poem_answer = str(old_poem.get("answer") or "")
    assert "از حافظ" in old_poem_answer, old_poem_answer
    print(f"MODEL_EXECUTED task=شعری از حافظ بخوان intent={old_poem['intent']} slot={old_poem['slot']}")
    print(f"MODEL_ANSWER={old_poem_answer[:400]}")

    print("DEY_GANJOOR_REGRESSION=PASS")
    print(f"GANJOOR_INDEX_FORMAT={index['format']}")
    print(f"GANJOOR_SCHEMA_VERSION={index['schema_version']}")
    print(f"GANJOOR_PACK_BYTES={args.pack.stat().st_size}")
    print(f"MODEL_INTENT={result['intent']}")
    print(f"MODEL_SLOT={result['slot']}")
    print(f"MODEL_TOOL_CALLS={json.dumps(calls, ensure_ascii=False)}")
    print(f"APP_WORD_ID={row[0]}")
    print(f"MODEL_ANSWER={answer}")


if __name__ == "__main__":
    main()

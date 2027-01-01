#!/usr/bin/env python3
"""Exercise the shipped Dey model against the app's real databases.

The model is loaded from the exact release ZIP. The Ganjoor index and pack
are downloaded from the same release endpoints used by the Android app, and
the word database is the whole downloaded Souren word database
(1,117,282 words, reassembled from the same three SHA-256-verified parts
the app downloads) -- never the bundled 552-entry dataset. A stale light
cache left over from that bundled dataset must be rebuilt, and the
meaning answer must carry the real Souren word id (صنعت = 116436).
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


def build_stale_cache(cache_path: Path) -> None:
    """A light cache as left by the old bundled-dataset word database."""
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
    con.executemany("INSERT INTO meta VALUES(?,?)", [
        ("dey_cache_version", json.dumps("light-v1")),
        ("words", json.dumps(552)),
        ("couplets", json.dumps(2)),
    ])
    con.execute("INSERT INTO poets VALUES(1, 'fixture', 'آزمایشی', '')")
    con.execute("INSERT INTO word_keys VALUES(-1, 'صنعت', 4)")
    con.commit()
    con.close()


class ZstdCliBridge:
    """Real zstd decompression, as the Android zstd-jni bridge does."""

    def decompress(self, data, raw_length):
        import subprocess

        return subprocess.run(
            ["zstd", "-d", "-q", "-c"], input=bytes(data),
            capture_output=True, check=True).stdout


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--model-root", type=Path, required=True)
    parser.add_argument("--index", type=Path, required=True)
    parser.add_argument("--pack", type=Path, required=True)
    parser.add_argument("--word-db", type=Path, required=True)
    parser.add_argument("--bridge", type=Path, required=True)
    args = parser.parse_args()

    index = json.loads(args.index.read_text(encoding="utf-8"))
    assert index.get("format") == 1, index.get("format")
    assert int(index.get("schema_version", 0)) >= 4, index.get("schema_version")
    assert isinstance(index.get("files"), dict) and index["files"]
    assert isinstance(index.get("chunks"), list) and index["chunks"]
    assert int(index["pack_bytes"]) == args.pack.stat().st_size

    word_db = args.word_db
    assert word_db.stat().st_size == 768765952, word_db.stat().st_size
    tmp = word_db.parent / ".dey-runtime-regression"
    tmp.mkdir(exist_ok=True)
    cache = tmp / "dey-search-cache.sqlite"
    cache.unlink(missing_ok=True)
    # Upgrade leftovers: a light cache built over the old bundled
    # 552-entry dataset. The bridge must rebuild it over the whole
    # downloaded word database instead of reusing it.
    build_stale_cache(cache)

    bridge = load_bridge(args.bridge)
    bridge._BRAIN = None
    bridge._BRAIN_KEY = None
    words, meanings = bridge._validate_word_db(str(word_db))
    assert words == 1117282, words
    assert meanings == 627234, meanings
    print(f"WORD_DATABASE words={words} meanings={meanings} bytes={word_db.stat().st_size}")

    encoded = bridge.run(
        "معنی صنعت چیست؟",
        str(args.model_root),
        str(args.index),
        str(args.pack),
        str(word_db),
        str(cache),
        ZstdCliBridge(),
    )
    result = json.loads(encoded)

    assert result.get("intent") == "meaning", result
    assert result.get("slot") == "صنعت", result.get("slot")
    calls = result.get("tool_calls") or []
    assert any("souren_words.search_word" in str(call) for call in calls), calls
    answer = str(result.get("answer") or "")
    assert "پیشه" in answer, answer
    assert result.get("word_db_words") == 1117282, result.get("word_db_words")
    row = sqlite3.connect(word_db).execute(
        "SELECT id FROM words WHERE normalized='صنعت' LIMIT 1"
    ).fetchone()
    assert row is not None, "Expected headword is absent from the full word database"
    assert row[0] == 116436, row[0]
    assert "116436" in answer, answer
    cache_meta = dict(sqlite3.connect(cache).execute("SELECT key, value FROM meta"))
    assert json.loads(cache_meta["words"]) == 1117282, cache_meta.get("words")
    print("STALE_WORD_CACHE_REBUILT=PASS")

    # Second phase: a poem-by-poet query must read the real Ganjoor pack
    # through the rebuilt light cache (poets + word keys for all
    # 1,117,282 words, not the ~1.46 GB couplet/postings cache).
    bridge._BRAIN = None
    bridge._BRAIN_KEY = None
    encoded = bridge.run(
        "شعری از حافظ بخوان",
        str(args.model_root),
        str(args.index),
        str(args.pack),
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
    assert cache_bytes < 120_000_000, cache_bytes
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
        str(word_db),
        str(cache),
        ZstdCliBridge(),
    )
    old = json.loads(encoded)
    assert old.get("intent") == "meaning", old
    assert old.get("slot") == "صنعت", old.get("slot")
    old_calls = old.get("tool_calls") or []
    assert any("souren_words.search_word" in str(c) for c in old_calls), old_calls
    old_answer = str(old.get("answer") or "")
    assert "پیشه" in old_answer, old_answer
    assert "116436" in old_answer, old_answer
    assert old.get("word_db_words") == 1117282, old.get("word_db_words")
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

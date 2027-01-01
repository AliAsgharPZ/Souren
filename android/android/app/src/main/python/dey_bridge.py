import hashlib
import json
import os
import sqlite3
import sys
import threading

_BRAIN = None
_BRAIN_KEY = None
_LOCK = threading.Lock()

def _build_word_db(dataset_path, word_db_path, model_root):
    sys.path.insert(0, model_root)
    from dey_persian.normalize import loose_key
    with open(dataset_path, "rb") as f:
        raw = f.read()
    dataset_hash = hashlib.sha256(raw).hexdigest()
    data = json.loads(raw.decode("utf-8"))
    con = sqlite3.connect(word_db_path)
    con.executescript("""
      CREATE TABLE IF NOT EXISTS words(
        id INTEGER PRIMARY KEY, origin TEXT NOT NULL, normalized TEXT NOT NULL,
        display TEXT NOT NULL, pronunciation TEXT, tags TEXT, category TEXT,
        UNIQUE(origin, normalized));
      CREATE TABLE IF NOT EXISTS meanings(
        id INTEGER PRIMARY KEY AUTOINCREMENT, word_id INTEGER NOT NULL,
        source TEXT NOT NULL, meaning TEXT NOT NULL, example TEXT,
        license TEXT, cc_by_sa INTEGER);
      CREATE TABLE IF NOT EXISTS meta(key TEXT PRIMARY KEY, value TEXT);
    """)
    old = con.execute("SELECT value FROM meta WHERE key='souren_dataset_sha256'").fetchone()
    if old and old[0] == dataset_hash:
        con.close()
        return
    origin = "souren_dataset_v4"
    con.execute("DELETE FROM meanings WHERE word_id IN (SELECT id FROM words WHERE origin=?)", (origin,))
    con.execute("DELETE FROM words WHERE origin=?", (origin,))
    used_ids = {int(r[0]): str(r[1]) for r in con.execute("SELECT id, normalized FROM words")}
    rows = sorted(data.get("entries", []), key=lambda r: loose_key(str(r.get("ar") or "")))
    for row in rows:
        display = str(row.get("ar") or "").strip()
        normalized = loose_key(display)
        if not normalized:
            continue
        digest = hashlib.sha256((origin + "\0" + normalized).encode("utf-8")).digest()
        word_id = -(int.from_bytes(digest[:8], "big") & ((1 << 63) - 1) or 1)
        while word_id in used_ids and used_ids[word_id] != normalized:
            word_id -= 1
        used_ids[word_id] = normalized
        con.execute(
            "INSERT OR IGNORE INTO words(id,origin,normalized,display,pronunciation,tags,category) VALUES(?,?,?,?,?,?,?)",
            (word_id, origin, normalized, display, None, None, "general"))
        actual_id = con.execute(
            "SELECT id FROM words WHERE origin=? AND normalized=?",
            (origin, normalized)).fetchone()[0]
        seen = set()
        for meaning in row.get("fa") or []:
            value = str(meaning).strip()
            if value and value not in seen:
                seen.add(value)
                con.execute(
                    "INSERT INTO meanings(word_id,source,meaning,example,license,cc_by_sa) VALUES(?,?,?,?,?,?)",
                    (actual_id, "souren_dataset_v4", value, None, None, None))
    con.execute("INSERT OR REPLACE INTO meta(key,value) VALUES('souren_dataset_sha256',?)", (dataset_hash,))
    con.commit()
    con.close()

def _patch_zstd(zstd_bridge):
    from dey_persian.souren_tools import GanjoorPack
    def load_chunk(self, cid):
        if self._chunk_id == cid:
            return self._chunk
        chunk = self.index["chunks"][cid]
        with open(self.pack_path, "rb") as f:
            f.seek(chunk["compressed_offset"])
            comp = f.read(chunk["compressed_length"])
        raw = bytes(zstd_bridge.decompress(comp, int(chunk["raw_length"])))
        if len(raw) != chunk["raw_length"] or hashlib.sha256(raw).hexdigest() != chunk["sha256"]:
            raise ValueError("Ganjoor chunk integrity check failed: %s" % cid)
        self._chunk_id, self._chunk = cid, raw
        return raw
    GanjoorPack._load_chunk = load_chunk

_LIGHT_CACHE_VERSION = "light-v1"

def _cache_ready(path, pack=None):
    if not os.path.isfile(path) or os.path.getsize(path) == 0:
        return False
    try:
        con = sqlite3.connect("file:" + path + "?mode=ro", uri=True)
        tables = {r[0] for r in con.execute("SELECT name FROM sqlite_master WHERE type='table'")}
        if not {"meta", "poets", "poems", "couplets", "tokens", "postings", "word_keys"}.issubset(tables):
            con.close()
            return False
        meta = {}
        for key, value in con.execute("SELECT key, value FROM meta"):
            try:
                meta[key] = json.loads(value)
            except Exception:
                meta[key] = value
        if meta.get("dey_cache_version") == _LIGHT_CACHE_VERSION:
            # Light cache: poets + word keys only. It must match the
            # currently downloaded Ganjoor pack revision.
            revision_ok = True
            if pack is not None:
                revision_ok = (
                    meta.get("ganjoor_source_revision") ==
                    str(pack.index.get("source_revision")))
            ready = (
                revision_ok and
                con.execute("SELECT COUNT(*) FROM poets").fetchone()[0] > 0 and
                con.execute("SELECT COUNT(*) FROM word_keys").fetchone()[0] > 0
            )
            con.close()
            return ready
        ready = (
            con.execute("SELECT COUNT(*) FROM couplets").fetchone()[0] > 0 and
            con.execute("SELECT COUNT(*) FROM postings").fetchone()[0] > 0 and
            con.execute("SELECT COUNT(*) FROM word_keys").fetchone()[0] > 0 and
            con.execute("SELECT COUNT(*) FROM meta").fetchone()[0] > 0
        )
        con.close()
        return ready
    except Exception:
        return False

def _build_light_cache(pack, word_db_path, cache_path):
    """Build the small derived cache Dey needs on a phone.

    The brain pack's build_index() materialises every couplet text and
    ~23M token postings (~1.46 GB) before the first answer. That is not
    acceptable on the user's phone, and meaning/POS/poem-by-poet queries
    do not need it: they need the poet list and the word loose keys.
    Verse search scans the app pack directly (see _patch_tools), so no
    couplet/posting copy is stored at all. All data still comes from
    the Souren app databases; this cache holds no data of its own.
    """
    from dey_persian.normalize import loose_key
    for suffix in ("", "-journal", "-wal", "-shm"):
        try:
            os.remove(cache_path + suffix)
        except FileNotFoundError:
            pass
    con = sqlite3.connect(cache_path)
    con.executescript("""
        PRAGMA journal_mode=OFF; PRAGMA synchronous=OFF;
        CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT);
        CREATE TABLE poets(id INTEGER PRIMARY KEY, slug TEXT, name TEXT,
                           nickname TEXT);
        CREATE TABLE poems(id INTEGER PRIMARY KEY, cat_id INTEGER,
                           poet_id INTEGER, title TEXT, full_title TEXT,
                           full_url TEXT, path TEXT);
        CREATE TABLE couplets(id INTEGER PRIMARY KEY, poem_id INTEGER,
                              couplet_index INTEGER, text TEXT, loose TEXT);
        CREATE TABLE tokens(token TEXT PRIMARY KEY, df INTEGER,
                            length INTEGER);
        CREATE TABLE postings(token TEXT, couplet_id INTEGER);
        CREATE TABLE word_keys(word_id INTEGER, loose TEXT, length INTEGER);
    """)
    poet_rows = []
    for path in pack.sorted_paths():
        if path.startswith("poets/") and path.endswith("/poet.json"):
            d = pack.read_json(path)
            poet_rows.append((d["Id"], path.split("/")[1],
                              d.get("Name", ""), d.get("Nickname", "")))
    con.executemany("INSERT INTO poets VALUES (?,?,?,?)", poet_rows)
    wcon = sqlite3.connect("file:" + word_db_path + "?mode=ro", uri=True)
    wk = []
    for wid, normalized in wcon.execute("SELECT id, normalized FROM words"):
        lk = loose_key(normalized or "")
        if lk:
            wk.append((wid, lk, len(lk)))
    word_count = wcon.execute("SELECT count(*) FROM words").fetchone()[0]
    wcon.close()
    con.executemany("INSERT INTO word_keys VALUES (?,?,?)", wk)
    con.executescript("""
        CREATE INDEX word_keys_loose ON word_keys(loose);
        CREATE INDEX word_keys_length ON word_keys(length);
    """)
    meta = {
        "dey_cache_version": _LIGHT_CACHE_VERSION,
        "ganjoor_source_revision": str(pack.index.get("source_revision")),
        "ganjoor_schema_version": str(pack.index.get("schema_version")),
        "poets": len(poet_rows),
        "words": word_count,
        # SourenTools reads meta['couplets'] for IDF; verse search is
        # patched below and does not use it. Keep a valid placeholder.
        "couplets": 2,
    }
    # SourenTools json-decodes every meta value, like build_index does.
    con.executemany(
        "INSERT INTO meta VALUES (?,?)",
        [(k, json.dumps(v, ensure_ascii=False)) for k, v in meta.items()])
    con.commit()
    con.close()

def _poem_dict(pack, path, poet_row):
    d = pack.read_json(path)
    groups = {}
    for v in d.get("Verses") or []:
        groups.setdefault(v.get("CoupletIndex", 0), []).append(v)
    couplets = [" / ".join(v["Text"] for v in sorted(
        groups[ci], key=lambda v: v.get("VOrder", 0)) if v.get("Text"))
        for ci in sorted(groups)]
    return {"poet": poet_row[3] or poet_row[2],
            "poet_name": poet_row[2], "poet_id": poet_row[0],
            "full_title": d.get("FullTitle", ""), "title": d.get("Title", ""),
            "full_url": d.get("FullUrl", ""), "path": path,
            "poem_id": d["Id"], "cat_id": d.get("CatId"),
            "couplets": [c for c in couplets if c]}

def _patch_tools():
    """Poem/verse tools over the light cache, reading the app pack.

    poem_by_poet: first poem file of the poet slug in the pack index,
    read back from the pack itself with its real Ganjoor ids.
    search_verse: scan the pack on query (no 1.46 GB stored cache);
    exact-phrase and token-coverage scoring, verse text and ids from
    the pack records themselves.
    """
    from dey_persian.normalize import loose_key
    from dey_persian.souren_tools import SourenTools, verse_tokens, _is_poem_path

    def poem_by_poet(self, poet):
        q = loose_key(poet)
        row = None
        for r in self.cache.execute(
                "SELECT id, slug, name, nickname FROM poets"):
            if q in (loose_key(r["name"] or ""),
                     loose_key(r["nickname"] or "")):
                row = (r["id"], r["slug"], r["name"], r["nickname"])
                break
        if row is None or not row[1]:
            return None
        prefix = "poets/" + row[1] + "/"
        paths = sorted(
            p for p in self.pack.index["files"]
            if p.startswith(prefix) and _is_poem_path(p))
        # Prefer a real poem inside a category over front matter such
        # as poets/hafez/dibache.json (the divan introduction).
        in_category = [p for p in paths if p.count("/") >= 3]
        if in_category:
            paths = in_category
        if not paths:
            return None
        return _poem_dict(self.pack, paths[0], row)

    def search_verse(self, phrase, limit=3, min_confidence=0.75):
        from dey_persian.agent import weighted_edit
        qtokens = list(dict.fromkeys(verse_tokens(phrase)))
        if not qtokens:
            return []
        qconcat = loose_key(phrase)
        poets_by_slug = {}
        for r in self.cache.execute(
                "SELECT id, slug, name, nickname FROM poets"):
            poets_by_slug[r["slug"]] = r
        scored = []
        for path in self.pack.sorted_paths():
            if not _is_poem_path(path):
                continue
            entry = self.pack.index["files"][path]
            raw = self.pack._load_chunk(entry["chunk"])
            d = json.loads(
                raw[entry["offset"]:entry["offset"] + entry["length"]])
            groups = {}
            for v in d.get("Verses") or []:
                groups.setdefault(v.get("CoupletIndex", 0), []).append(v)
            for ci in sorted(groups):
                parts = [v["Text"] for v in sorted(
                    groups[ci], key=lambda v: v.get("VOrder", 0))
                    if v.get("Text")]
                if not parts:
                    continue
                text = " / ".join(parts)
                loose = loose_key(text)
                if not any(q in loose or q[:3] in loose for q in qtokens):
                    continue
                if qconcat and len(qconcat) >= 6 and qconcat in loose:
                    conf = 1.0
                else:
                    vset = set(verse_tokens(text))
                    conf = 0.0
                    for qt in qtokens:
                        if qt in vset:
                            conf += 1.0
                            continue
                        quality = 0.0
                        for vt in vset:
                            if abs(len(vt) - len(qt)) <= 1:
                                quality = max(
                                    quality,
                                    1.0 - weighted_edit(qt, vt, cap=1.0))
                            if len(qt) >= 3 and len(vt) >= 3 and (
                                    qt in vt or vt in qt):
                                quality = max(
                                    quality,
                                    min(len(qt), len(vt)) /
                                    max(len(qt), len(vt)))
                        conf += quality
                    conf /= len(qtokens)
                if conf >= min_confidence and conf > 0:
                    slug = path.split("/")[1]
                    prow = poets_by_slug.get(slug)
                    scored.append((conf, {
                        "text": text,
                        "poet": (prow["nickname"] or prow["name"])
                                if prow else slug,
                        "poet_name": prow["name"] if prow else slug,
                        "poet_id": prow["id"] if prow else None,
                        "full_title": d.get("FullTitle", ""),
                        "title": d.get("Title", ""),
                        "full_url": d.get("FullUrl", ""),
                        "path": path,
                        "poem_id": d["Id"], "cat_id": d.get("CatId"),
                        "couplet_index": ci,
                        "confidence": round(conf, 4),
                    }))
        scored.sort(key=lambda x: (-x[0], x[1]["poet_name"] or "",
                                   x[1]["text"]))
        return [hit for _conf, hit in scored[:limit]]

    SourenTools.poem_by_poet = poem_by_poet
    SourenTools.search_verse = search_verse


class _IncompatibleGanjoorPack:
    """Empty pack stand-in used only when the installed Ganjoor index is
    old/incompatible and auto-refresh already failed in the app layer.
    It holds no poem data; poem/verse tools find nothing, while the
    word-database tools keep working. The status is stated explicitly
    in every answer produced in this mode (no hidden fallback)."""

    def __init__(self, detail):
        self.detail = detail
        self.index = {"format": 1, "schema_version": 4, "files": {},
                      "chunks": [], "source_revision": "incompatible"}
        self._chunk_id = None
        self._chunk = None

    def sorted_paths(self):
        return []

    def paths(self):
        return []

    def read_json(self, path):
        raise KeyError(path)


def _build_word_only_cache(word_db_path, cache_path):
    """Light cache with word keys only (no poets) for incompatible mode."""
    from dey_persian.normalize import loose_key
    for suffix in ("", "-journal", "-wal", "-shm"):
        try:
            os.remove(cache_path + suffix)
        except FileNotFoundError:
            pass
    con = sqlite3.connect(cache_path)
    con.executescript("""
        PRAGMA journal_mode=OFF; PRAGMA synchronous=OFF;
        CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT);
        CREATE TABLE poets(id INTEGER PRIMARY KEY, slug TEXT, name TEXT,
                           nickname TEXT);
        CREATE TABLE poems(id INTEGER PRIMARY KEY, cat_id INTEGER,
                           poet_id INTEGER, title TEXT, full_title TEXT,
                           full_url TEXT, path TEXT);
        CREATE TABLE couplets(id INTEGER PRIMARY KEY, poem_id INTEGER,
                              couplet_index INTEGER, text TEXT, loose TEXT);
        CREATE TABLE tokens(token TEXT PRIMARY KEY, df INTEGER,
                            length INTEGER);
        CREATE TABLE postings(token TEXT, couplet_id INTEGER);
        CREATE TABLE word_keys(word_id INTEGER, loose TEXT, length INTEGER);
    """)
    wcon = sqlite3.connect("file:" + word_db_path + "?mode=ro", uri=True)
    wk = []
    for wid, normalized in wcon.execute("SELECT id, normalized FROM words"):
        lk = loose_key(normalized or "")
        if lk:
            wk.append((wid, lk, len(lk)))
    wcon.close()
    con.executemany("INSERT INTO word_keys VALUES (?,?,?)", wk)
    con.executescript("""
        CREATE INDEX word_keys_loose ON word_keys(loose);
        CREATE INDEX word_keys_length ON word_keys(length);
    """)
    meta = {"dey_cache_version": "word-only-v1", "poets": 0,
            "words": len(wk), "couplets": 2}
    con.executemany(
        "INSERT INTO meta VALUES (?,?)",
        [(k, json.dumps(v, ensure_ascii=False)) for k, v in meta.items()])
    con.commit()
    con.close()


def _ganjoor_index_detail(ganjoor_index, ganjoor_pack):
    """Return (compatible, detail) for the installed index file."""
    try:
        with open(ganjoor_index, encoding="utf-8") as f:
            index = json.load(f)
    except Exception as e:
        return False, "شاخص گنجور خوانا نیست: %s" % e
    fmt = index.get("format")
    schema = index.get("schema_version")
    if fmt != 1 or not isinstance(schema, (int, float)) or schema < 4 \
            or not index.get("files") or not index.get("chunks"):
        return False, ("شاخص گنجور پشتیبانی نمی‌شود؛ قالب موجود "
                       "format %s و schema v%s است و قالب مورد انتظار "
                       "سورن format 1 و schema v4 است" % (fmt, schema))
    try:
        pack_bytes = int(index.get("pack_bytes"))
    except Exception:
        return False, "شاخص گنجور اندازهٔ پک ندارد"
    actual = os.path.getsize(ganjoor_pack) if os.path.isfile(ganjoor_pack) else -1
    if pack_bytes != actual:
        return False, ("اندازهٔ پک گنجور با شاخص آن یکسان نیست "
                       "(index: %s، pack: %s بایت)" % (pack_bytes, actual))
    return True, "format 1 schema v%s" % int(schema)


def _make_tools_thread_safe(tools, word_db_path, cache_path):
    """Reopen the pack tool DB connections for cross-thread use.

    MainActivity runs every query on a fresh Thread, while the brain
    (and its sqlite3 connections) is cached in _BRAIN. sqlite3
    connections are thread-bound by default, so the second query died
    in SourenTools.poets() with a ProgrammingError. Reopen read-only
    with check_same_thread=False; run() serialises queries with _LOCK.
    """
    for attr, path in (("words", word_db_path), ("cache", cache_path)):
        try:
            getattr(tools, attr).close()
        except Exception:
            pass
        con = sqlite3.connect(
            "file:" + path + "?mode=ro", uri=True, check_same_thread=False)
        con.row_factory = sqlite3.Row
        setattr(tools, attr, con)

def run(task, model_root, ganjoor_index, ganjoor_pack, dataset_path, word_db, cache, zstd_bridge, ganjoor_status="ok", ganjoor_detail=""):
    with _LOCK:
        return _run_locked(task, model_root, ganjoor_index, ganjoor_pack,
                           dataset_path, word_db, cache, zstd_bridge,
                           ganjoor_status, ganjoor_detail)

def _run_locked(task, model_root, ganjoor_index, ganjoor_pack, dataset_path, word_db, cache, zstd_bridge, ganjoor_status="ok", ganjoor_detail=""):
    global _BRAIN, _BRAIN_KEY
    sys.path.insert(0, model_root)
    # The bridge re-checks the index itself: an old/incompatible index
    # must never kill the whole query, even if the app layer missed it.
    compatible, detail = _ganjoor_index_detail(ganjoor_index, ganjoor_pack)
    if not compatible:
        ganjoor_status = "incompatible"
        if not ganjoor_detail:
            ganjoor_detail = detail
    elif ganjoor_status not in ("ok", "refreshed"):
        ganjoor_status = "ok"
        ganjoor_detail = detail
    try:
        st = os.stat(ganjoor_index)
        fingerprint = (st.st_size, st.st_mtime_ns)
    except OSError:
        fingerprint = (0, 0)
    key = (ganjoor_status, fingerprint, model_root)
    if _BRAIN is None or _BRAIN_KEY != key:
        _build_word_db(dataset_path, word_db, model_root)
        _patch_zstd(zstd_bridge)
        _patch_tools()
        if compatible:
            from dey_persian.souren_tools import GanjoorPack
            pack = GanjoorPack(ganjoor_index, ganjoor_pack)
            if not _cache_ready(cache, pack):
                _build_light_cache(pack, word_db, cache)
            from dey_brain import load_brain
            _BRAIN = load_brain(ganjoor_index, ganjoor_pack, word_db, cache)
            _make_tools_thread_safe(_BRAIN.tools, word_db, cache)
        else:
            # Explicit word-database-only mode: the brain still runs
            # (intent/slot/tools), meaning answers come from the Souren
            # word database, and the Ganjoor status is appended to the
            # answer below instead of being hidden.
            word_cache = cache + ".word-only"
            _build_word_only_cache(word_db, word_cache)
            from dey_persian.brain import DeyBrain
            from dey_persian.intent import IntentClassifier
            from dey_persian.slot import SlotExtractor
            from dey_persian.souren_tools import SourenTools
            tools = SourenTools(_IncompatibleGanjoorPack(ganjoor_detail),
                                word_db, word_cache)
            models = os.path.join(model_root, "models")
            _BRAIN = DeyBrain(
                tools,
                intent_model=IntentClassifier.load(
                    os.path.join(models, "intent_model15.npz")),
                slot_model=SlotExtractor.load(
                    os.path.join(models, "slot_model7.npz")))
            _make_tools_thread_safe(_BRAIN.tools, word_db, word_cache)
        _BRAIN_KEY = key
    result = _BRAIN.run(task)
    result["ganjoor_status"] = ganjoor_status
    result["ganjoor_detail"] = ganjoor_detail
    if ganjoor_status == "incompatible":
        note = ("وضعیت گنجور: ناسازگار — %s. این پاسخ فقط از دیتابیس "
                "کلمات سورن است و جست‌وجوی شعر گنجور تا تازه‌سازی پک "
                "در دسترس نیست." % ganjoor_detail)
        result["answer"] = (str(result.get("answer") or "").rstrip()
                            + "\n" + note)
        plan = result.get("plan")
        if isinstance(plan, list):
            plan.append("ganjoor_status=incompatible (word-database only)")
    elif ganjoor_status == "refreshed":
        note = "وضعیت گنجور: %s." % ganjoor_detail
        result["answer"] = (str(result.get("answer") or "").rstrip()
                            + "\n" + note)
    return json.dumps(result, ensure_ascii=False)

import hashlib
import json
import os
import sqlite3
import sys

_BRAIN = None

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

def _patch_zstd(model_root):
    from java import jclass
    from dey_persian.souren_tools import GanjoorPack
    Zstd = jclass("com.github.luben.zstd.Zstd")
    def load_chunk(self, cid):
        if self._chunk_id == cid:
            return self._chunk
        chunk = self.index["chunks"][cid]
        with open(self.pack_path, "rb") as f:
            f.seek(chunk["compressed_offset"])
            comp = f.read(chunk["compressed_length"])
        raw = bytes(Zstd.decompress(comp, int(chunk["raw_length"])))
        if len(raw) != chunk["raw_length"] or hashlib.sha256(raw).hexdigest() != chunk["sha256"]:
            raise ValueError("Ganjoor chunk integrity check failed: %s" % cid)
        self._chunk_id, self._chunk = cid, raw
        return raw
    GanjoorPack._load_chunk = load_chunk

def _cache_ready(path):
    if not os.path.isfile(path) or os.path.getsize(path) == 0:
        return False
    try:
        con = sqlite3.connect("file:" + path + "?mode=ro", uri=True)
        tables = {r[0] for r in con.execute("SELECT name FROM sqlite_master WHERE type='table'")}
        if not {"meta", "poets", "poems", "couplets", "tokens", "postings", "word_keys"}.issubset(tables):
            con.close()
            return False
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

def run(task, model_root, ganjoor_index, ganjoor_pack, dataset_path, word_db, cache):
    global _BRAIN
    if not os.path.isfile(ganjoor_index) or not os.path.isfile(ganjoor_pack):
        raise RuntimeError("Ganjoor app database is missing")
    if _BRAIN is None:
        sys.path.insert(0, model_root)
        _build_word_db(dataset_path, word_db, model_root)
        _patch_zstd(model_root)
        from dey_persian.souren_tools import GanjoorPack, build_index
        pack = GanjoorPack(ganjoor_index, ganjoor_pack)
        if not _cache_ready(cache):
            for suffix in ("", "-journal", "-wal", "-shm"):
                try:
                    os.remove(cache + suffix)
                except FileNotFoundError:
                    pass
            build_index(pack, word_db, cache)
        from dey_brain import load_brain
        _BRAIN = load_brain(ganjoor_index, ganjoor_pack, word_db, cache)
    return json.dumps(_BRAIN.run(task), ensure_ascii=False)

# Souren word database (text DB)

Unified Souren word database, delivered 2026-12-29 and placed on this
branch (`data/word-database`) on 2026-12-30 at the owner's request.

This is the **text database only**. The audio database is separate and
lives on the `audio/open-source-voices` branch; text and audio are linked
only by word/meaning IDs.

## Contents

- `souren-merged.sqlite.zst` split into 3 parts (GitHub's 100 MB file
  limit): `souren-merged.sqlite.zst.part-00`, `-01`, `-02`.
- Whole compressed file: 137,626,228 bytes (132 MB).
- Uncompressed SQLite: 734 MB.
- **1,117,282 words, 627,234 meanings** in this snapshot.

> Note: this is the snapshot the Leader held. The main database later
> grew to 1,123,584 words / 701,005 meanings via the Sam wiki merge;
> that newer build is **not** what is stored here yet.

## Schema

- `words(id, origin, normalized, display, pronunciation, tags, category,
  UNIQUE(origin, normalized))`
- `meanings(id, word_id, source, meaning, example, license, cc_by_sa)`
- `aside_words` — set-aside words (16,404), preserved, not deleted
- `excluded`

## SHA256

Whole file `souren-merged.sqlite.zst`:

```
f77fb8000bb59684c8b565833ee801c729a4c618d76bd6dc46bd3683f969c6a5
```

Parts:

```
3bbe3e280208741cc822f1ba06db1f606b28868d653bb2b859621f03afdff486  souren-merged.sqlite.zst.part-00  (47,185,920 bytes)
270638188ca1893ec994c2d544b5f58274f8c1de9847cfa75b81e7a51b69784c  souren-merged.sqlite.zst.part-01  (47,185,920 bytes)
4b0a5cbc69bd24ce125fa0e9391168bb2e70fe9f39b0a9d65b72f598c28aaa87  souren-merged.sqlite.zst.part-02  (43,254,388 bytes)
```

## Reassemble and decompress

```bash
cat souren-merged.sqlite.zst.part-00 \
    souren-merged.sqlite.zst.part-01 \
    souren-merged.sqlite.zst.part-02 \
  > souren-merged.sqlite.zst

sha256sum souren-merged.sqlite.zst
# must print f77fb8000bb59684c8b565833ee801c729a4c618d76bd6dc46bd3683f969c6a5

zstd -d souren-merged.sqlite.zst -o souren-merged.sqlite
```

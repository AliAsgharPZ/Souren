# Word audio assets

Place one MP3 per Arabic dictionary entry in this directory.

**Exact filename pattern:** `<word-id>.mp3`

**Exact asset path:** `assets/audio/words/<word-id>.mp3`

The word ID is the entry's exact `ar` string in `assets/db/dataset.json`.
For example, the entry `{"ar":"صبر"}` uses
`assets/audio/words/صبر.mp3`.

Use UTF-8 filenames and MP3 audio. Do not include the `.mp3` suffix in
the word ID. Audio files are supplied separately; this directory intentionally
contains no generated audio. If an asset is absent, the app silently skips
playback and all non-audio exercises continue to work.

import json
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from build_ganjoor_seekable_pack import build


@unittest.skipUnless(shutil.which("zstd"), "zstd CLI is required")
class SeekablePackTests(unittest.TestCase):
    def test_indexed_files_round_trip_in_independent_frames(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = root / "source"
            output = root / "output"
            (source / "poets" / "test-poet").mkdir(parents=True)
            (source / "manifest.json").write_text(
                json.dumps({"SchemaVersion": 4, "GeneratedAtUtc": "2026-11-20T14:18:42Z", "PersonIndexShardSize": 500, "Poets": [{"Name": "\u0622\u0632\u0645\u0627\u06cc\u0634\u06cc"}]}), encoding="utf-8"
            )
            (source / "poets" / "test-poet" / "poet.json").write_text(
                json.dumps({"Id": 1, "Name": "\u0622\u0632\u0645\u0627\u06cc\u0634\u06cc"}), encoding="utf-8"
            )
            (source / "poets" / "test-poet" / "_cat.json").write_text(
                json.dumps({"Id": 2, "PoetId": 1, "Title": "\u062f\u06cc\u0648\u0627\u0646", "FullUrl": "test-poet/cat"}),
                encoding="utf-8",
            )
            (source / "literary-devices.json").write_text(
                json.dumps([{"Id": 1, "Name": "\u062a\u0634\u0628\u06cc\u0647", "Slots": []}], ensure_ascii=False),
                encoding="utf-8",
            )
            (source / "literary-concepts.json").write_text(
                json.dumps([{"Id": 1, "Name": "\u0645\u0627\u0647"}], ensure_ascii=False),
                encoding="utf-8",
            )
            (source / "people.json").write_text(
                json.dumps([{"Id": 1, "Name": "\u062d\u0627\u0641\u0638"}], ensure_ascii=False),
                encoding="utf-8",
            )
            for name in (
                "literary-sources.json", "locations.json",
                "person-relations.json", "person-affiliations.json",
            ):
                (source / name).write_text("[]", encoding="utf-8")
            (source / "geotags.json").write_text(
                json.dumps([{"PoemId": 3, "CoupletIndex": 0, "LocationId": 1, "LunarYear": 700}]),
                encoding="utf-8",
            )
            (source / "index" / "person-tags").mkdir(parents=True)
            (source / "index" / "literary-tags").mkdir(parents=True)
            (source / "index" / "poets-by-id.json").parent.mkdir(parents=True, exist_ok=True)
            (source / "index" / "poets-by-id.json").write_text('{"1":"/test-poet"}', encoding="utf-8")
            (source / "index" / "person-tags" / "0.json").write_text(
                json.dumps({"1": [{"PoemId": 3, "CoupletIndex": 0, "PersonMention": "Participant"}]}),
                encoding="utf-8",
            )
            (source / "index" / "literary-tags" / "1.json").write_text("[]", encoding="utf-8")
            poem = {"Id": 3, "Title": "\u0634\u0639\u0631 \u0622\u0632\u0645\u0627\u06cc\u0634\u06cc", "Verses": [{"Text": "\u0628\u06cc\u062a \u0627\u0648\u0644"}]}
            (source / "poets" / "test-poet" / "3.json").write_text(
                json.dumps(poem, ensure_ascii=False), encoding="utf-8"
            )

            report = build(source, output, chunk_mib=8, max_total_mib=20)
            self.assertEqual(report["chunk_mib"], 8)
            self.assertEqual(report["compression"], "zstandard")
            self.assertEqual(report["compression_level"], 22)
            self.assertLessEqual(report["max_frame_raw_bytes"], 8 * 1024 * 1024)
            self.assertTrue(all(c["raw_length"] <= 8 * 1024 * 1024 for c in json.loads(subprocess.run(
                ["zstd", "-q", "-d", "-c", str(output / "souren-ganjoor-index.json.zst")],
                check=True, capture_output=True,
            ).stdout.decode("utf-8"))["chunks"]))
            self.assertTrue(report["all_frames_round_trip_verified"])
            self.assertTrue(report["all_source_ranges_sha256_verified"])

            decoded_index = subprocess.run(
                ["zstd", "-q", "-d", "-c", str(output / "souren-ganjoor-index.json.zst")],
                check=True, capture_output=True,
            ).stdout
            index = json.loads(decoded_index.decode("utf-8"))
            self.assertIn("poets/test-poet/3.json", index["files"])
            self.assertIn("catalog/books.json", index["files"])
            self.assertIn("catalog/poem-context.json", index["files"])
            context_record = index["files"]["catalog/poem-context.json"]
            context_chunk = index["chunks"][context_record["chunk"]]
            with (output / "souren-ganjoor-pack.bin").open("rb") as pack:
                pack.seek(context_chunk["compressed_offset"])
                frame = pack.read(context_chunk["compressed_length"])
            frame_path = root / "context-frame.zst"
            frame_path.write_bytes(frame)
            raw = subprocess.run(
                ["zstd", "-q", "-d", "-c", str(frame_path)],
                check=True, capture_output=True,
            ).stdout
            context_json = raw[
                context_record["offset"]:context_record["offset"] + context_record["length"]
            ]
            context = json.loads(context_json.decode("utf-8"))
            self.assertEqual(context["3:0"]["people"][0]["PersonId"], 1)
            self.assertEqual(context["3:0"]["places"][0]["LocationId"], 1)
            self.assertIn("literary-devices.json", index["files"])
            self.assertIn("literary-concepts.json", index["files"])
            self.assertIn("people.json", index["files"])
            self.assertEqual(index["format"], 2)
            self.assertEqual(index["schema_version"], 4)
            self.assertEqual(index["generated_at_utc"], "2026-11-20T14:18:42Z")


if __name__ == "__main__":
    unittest.main()

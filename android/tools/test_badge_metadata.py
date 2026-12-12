import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
MAIN = ROOT / "lib" / "main.dart"
STORE = ROOT / "lib" / "data" / "store.dart"


def _string_list(source: str, name: str) -> list[str]:
    match = re.search(
        rf"const\\s+{re.escape(name)}\\s*=\\s*<String>\\s*\\[(.*?)\\];",
        source,
        re.DOTALL,
    )
    if match is None:
        raise AssertionError(f"Could not find String list declaration: {name}")
    return re.findall(r"'([^']+)'", match.group(1))


def _string_map_keys(source: str, name: str) -> set[str]:
    match = re.search(
        rf"(?:static\\s+)?const\\s+{re.escape(name)}\\s*=\\s*"
        rf"<String,\\s*[^>]+>\\s*\\{{(.*?)^\\s*\\}};",
        source,
        re.DOTALL | re.MULTILINE,
    )
    if match is None:
        raise AssertionError(f"Could not find String-keyed map declaration: {name}")
    return set(re.findall(r"^\\s*'([^']+)'\\s*:", match.group(1), re.MULTILINE))


class BadgeMetadataTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.main_source = MAIN.read_text()
        cls.store_source = STORE.read_text()

    def test_every_badge_id_has_display_metadata(self):
        badge_ids = _string_list(self.store_source, "badgeIds")
        metadata_ids = _string_map_keys(self.main_source, "_badgeMeta")
        missing = sorted(set(badge_ids) - metadata_ids)
        self.assertFalse(
            missing,
            f"Every badgeIds entry needs _badgeMeta; missing metadata for: {missing}",
        )

    def test_badge_ids_are_unique(self):
        badge_ids = _string_list(self.store_source, "badgeIds")
        duplicates = sorted({badge_id for badge_id in badge_ids if badge_ids.count(badge_id) > 1})
        self.assertFalse(duplicates, f"Duplicate badge ids: {duplicates}")

    def test_category_order_has_metadata_for_every_category(self):
        category_ids = _string_list(self.main_source, "catOrder")
        metadata_ids = _string_map_keys(self.main_source, "catMeta")
        missing = sorted(set(category_ids) - metadata_ids)
        self.assertFalse(
            missing,
            f"Every catOrder entry needs catMeta; missing metadata for: {missing}",
        )


if __name__ == "__main__":
    unittest.main()

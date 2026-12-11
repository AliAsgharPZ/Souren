import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCE = (ROOT / "android" / "lib" / "main.dart").read_text()


class ArioPortalNavigationTests(unittest.TestCase):
    def test_exact_six_tabs_and_page_order(self):
        self.assertIn(
            "? <Widget>[_arioHome(d), _arioActivities(d), _arioWorkshop(d), _arioShop(), _arioProfile(d), _arioSettings()]",
            SOURCE,
        )
        expected = [
            "(Symbols.home_rounded, '\u067e\u06cc\u0634\u06af\u0627\u0647')",
            "(Symbols.event_note_rounded, '\u0641\u0639\u0627\u0644\u06cc\u062a‌\u0647\u0627')",
            "(Symbols.science_rounded, '\u06a9\u0627\u0631\u06af\u0627\u0647')",
            "(LucideIcons.shoppingCart, 'فروشگاه')",
            "(Symbols.person_rounded, '\u0646\u0645\u0627\u06cc\u0647')",
            "(Symbols.settings_rounded, '\u067e\u06cc\u06a9\u0631\u0628\u0646\u062f\u06cc')",
        ]
        start = SOURCE.index("Widget _navBar()")
        end = SOURCE.index("Widget navItem(int i)", start)
        nav = SOURCE[start:end].split(": <(IconData, String)>", 1)[0]
        positions = [nav.index(item) for item in expected]
        self.assertEqual(positions, sorted(positions))
        self.assertEqual(nav.count("(Symbols.") + nav.count("(LucideIcons.shoppingCart"), 6)

    def test_learning_is_a_route_not_a_tab(self):
        self.assertIn("_open(_arioLearning(d))", SOURCE)
        self.assertIn("_arioPageShell('\u0645\u0633\u06cc\u0631 \u06cc\u0627\u062f\u06af\u06cc\u0631\u06cc'", SOURCE)
        pages = SOURCE.split("final pages = arioMode", 1)[1].split(": <Widget>", 1)[0]
        self.assertNotIn("_arioLearning(d)", pages)

    def test_home_uses_curriculum_path_and_workshop_daily_word(self):
        start = SOURCE.index("Widget _arioHome(Dictionary d)")
        end = SOURCE.index("Widget _arioLearning(Dictionary d)", start)
        home = SOURCE[start:end]
        self.assertIn("\\u0645\\u0633\\u06cc\\u0631 \\u06cc\\u0627\\u062f\\u06af\\u06cc\\u0631\\u06cc", home)
        self.assertIn("_nextArioLesson(lessonCount)", home)
        self.assertIn("_openArioLesson(d, currentLesson + i)", home)
        self.assertIn("\\u0646\\u0645\\u0627\\u06cc\\u0634 \\u0647\\u0645\\u0647\\u0654 \\u0645\\u0631\\u062d\\u0644\\u0647\\u200c\\u0647\\u0627", home)
        workshop_start = SOURCE.index("Widget _arioWorkshop(Dictionary d)")
        workshop_end = SOURCE.index("List<Entry> _arioLabDictionary", workshop_start)
        workshop = SOURCE[workshop_start:workshop_end]
        self.assertIn("dailyWordFor(d.entries, DateTime.now())", workshop)
        self.assertIn("\\u0648\\u0627\\u0698\\u0647\\u0654 \\u0627\\u0645\\u0631\\u0648\\u0632", workshop)
        self.assertIn("_showDailyWordSheet(d, daily)", workshop)

    def test_workshop_contains_independent_practice_and_review(self):
        start = SOURCE.index("Widget _arioWorkshop(Dictionary d)")
        end = SOURCE.index("Widget _arioPractice(", start)
        workshop = SOURCE[start:end]
        self.assertIn("\u062a\u0645\u0631\u06cc\u0646 \u0622\u0632\u0627\u062f \u0648\u0627\u0698\u06af\u0627\u0646", workshop)
        self.assertIn("\u0645\u0631\u0648\u0631 \u0622\u0645\u0648\u062e\u062a\u0647‌\u0647\u0627", workshop)
        for feature in (
            "\u0645\u0631\u0648\u0631 \u0647\u0648\u0634\u0645\u0646\u062f",
            "\u0686\u0627\u0644\u0634 \u062a\u0631\u06a9\u06cc\u0628\u06cc",
            "\u0641\u0644\u0634‌\u06a9\u0627\u0631\u062a \u0648\u0627\u0698\u06af\u0627\u0646",
            "\u06a9\u0627\u0648\u0634\u06af\u0631 \u0648\u0627\u0698\u06af\u0627\u0646",
            "\u06af\u0631\u0648\u0647‌\u0628\u0646\u062f\u06cc \u0645\u0648\u0636\u0648\u0639\u06cc",
            "\u0641\u0627\u0631\u0633\u06cc‌\u0646\u0648\u06cc\u0633\u06cc \u0648 \u0627\u062f\u0628\u06cc\u0627\u062a",
        ):
            self.assertIn(feature, workshop)

    def test_laboratory_is_persisted_locally_and_has_no_remote_dependency(self):
        self.assertIn("import 'data/ario_lab.dart';", SOURCE)
        self.assertIn("'lab': arioLab.toJson()", SOURCE)
        self.assertIn("ArioLabState.fromJson(ario?['lab'])", SOURCE)
        ui = (ROOT / "android" / "lib" / "ario_lab.dart").read_text()
        model = (ROOT / "android" / "lib" / "data" / "ario_lab.dart").read_text()
        for forbidden in ("HttpClient", "AccountApi", "Uri.parse", "workers.dev", "http://", "https://"):
            self.assertNotIn(forbidden, ui)
            self.assertNotIn(forbidden, model)

    def test_no_social_tab_or_social_feature_remains(self):
        for forbidden in ("_arioCommunity", "_arioTopic(", "Ghost Challenge", "\u0627\u062c\u062a\u0645\u0627\u0639", "\u06af\u0631\u0648\u0647‌\u0647\u0627\u06cc \u0645\u0648\u0636\u0648\u0639\u06cc", "ghostMode"):
            self.assertNotIn(forbidden, SOURCE)

    def test_gamification_and_ghost_challenge_are_local_only(self):
        model = (ROOT / "android" / "lib" / "data" / "ario_gamification.dart").read_text()
        start = SOURCE.index("enum ArioChallengeMode")
        end = SOURCE.index("class ArioLogo", start)
        challenge = SOURCE[start:end]
        self.assertIn("arioGame.toJson()", SOURCE)
        self.assertIn("_openArioGhostBattle", SOURCE)
        self.assertIn("initialBattleTrack: arioGame.battleBestTrack", SOURCE)
        self.assertIn("onBattleCompleted: _recordArioGhostBattle", SOURCE)
        self.assertIn("\u0686\u0627\u0644\u0634 \u0634\u0628\u062d", SOURCE)
        for forbidden in ("HttpClient", "AccountApi", "Uri.parse", "workers.dev", "http://", "https://"):
            self.assertNotIn(forbidden, model)
            self.assertNotIn(forbidden, challenge)

    def test_offline_missions_reports_events_topics_and_avatar_are_connected(self):
        self.assertIn("arioGame.dailyMissions(today)", SOURCE)
        self.assertIn("arioGame.weeklySummary()", SOURCE)
        self.assertIn("arioGame.monthlySummary()", SOURCE)
        self.assertIn("arioGame.offlineEvent()", SOURCE)
        self.assertIn("topicPractice: true", SOURCE)
        self.assertIn("_arioAvatarPicker()", SOURCE)
        self.assertIn("arioGame.setAvatar", SOURCE)


if __name__ == "__main__":
    unittest.main()

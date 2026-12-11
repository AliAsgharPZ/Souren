package ir.souren.souren

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SourenWidgetContentTest {
    private fun todayKey(): String =
        java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US).format(java.util.Date())

    private fun weekStartKey(): String {
        val calendar = java.util.Calendar.getInstance()
        val mondayOffset = (calendar.get(java.util.Calendar.DAY_OF_WEEK) + 5) % 7
        calendar.add(java.util.Calendar.DAY_OF_MONTH, -mondayOffset)
        return java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US).format(calendar.time)
    }

    @Test fun wordOfDayUsesLocalSnapshotAndPersianNumbers() {
        val copy = SourenWidgetContent.build(
            "word_day",
            mapOf("wordDayArabic" to "\u0643\u062a\u0627\u0628", "wordDayMeaning" to "\u06a9\u062a\u0627\u0628")
        )
        assertEquals("\u0648\u0627\u0698\u0647\u0654 \u0631\u0648\u0632", copy.title)
        assertEquals("\u0643\u062a\u0627\u0628", copy.body)
        assertEquals("\u06a9\u062a\u0627\u0628", copy.detail)
        assertEquals("word_day", copy.action)
    }

    @Test fun wordDayIndexIsStableForLocalCalendarDate() {
        val size = 7
        val expected = Math.floorMod(2026 * 372 + 11 * 31 + 16, size)
        assertEquals(expected, SourenWidgetContent.wordDayIndex(size, 2026, 11, 16))
        assertEquals(-1, SourenWidgetContent.wordDayIndex(0, 2026, 11, 16))
    }

    @Test fun wordDayWidgetSelectsFromTheCachedLocalDictionary() {
        val calendar = java.util.Calendar.getInstance()
        val index = SourenWidgetContent.wordDayIndex(
            2,
            calendar.get(java.util.Calendar.YEAR),
            calendar.get(java.util.Calendar.MONTH) + 1,
            calendar.get(java.util.Calendar.DAY_OF_MONTH)
        )
        val words = listOf(
            mapOf("arabic" to "\u0643\u062a\u0627\u0628", "meaning" to "\u06a9\u062a\u0627\u0628"),
            mapOf("arabic" to "\u0642\u0644\u0645", "meaning" to "\u0642\u0644\u0645")
        )
        val copy = SourenWidgetContent.build("word_day", mapOf("wordCatalog" to words))
        assertEquals(words[index]["arabic"], copy.body)
        assertEquals(words[index]["meaning"], copy.detail)
    }

    @Test fun dailyAndWeeklyWidgetsResetWhenTheSavedPeriodIsOld() {
        val goal = SourenWidgetContent.build(
            "daily_goal",
            mapOf(
                "snapshotDate" to "1900-01-01",
                "dailyGoalProgress" to 3,
                "dailyGoalTarget" to 3,
                "dailyGoalNext" to "\u0647\u0645\u0647 \u06a9\u0627\u0645\u0644 \u0634\u062f\u0646\u062f"
            )
        )
        assertEquals("\u06f0 \u0627\u0632 \u06f3 \u0645\u0623\u0645\u0648\u0631\u06cc\u062a", goal.body)
        assertEquals("\u06cc\u06a9 \u0642\u062f\u0645 \u062f\u06cc\u06af\u0631 \u0628\u0631\u062f\u0627\u0631", goal.footer)

        val weekly = SourenWidgetContent.build(
            "weekly_report",
            mapOf(
                "snapshotWeekStart" to "1900-01-01",
                "weeklyActiveDays" to 6,
                "weeklyLessons" to 9,
                "weeklyAnswers" to 80,
                "weeklyCorrectAnswers" to 70
            )
        )
        assertEquals("\u06f0 \u0631\u0648\u0632 \u0641\u0639\u0627\u0644 · \u06f0 \u062f\u0631\u0633", weekly.body)
        assertEquals("\u06f0 \u067e\u0627\u0633\u062e · \u06f0 \u067e\u0627\u0633\u062e \u062f\u0631\u0633\u062a", weekly.detail)
    }

    @Test fun lessonWidgetShowsProgressAndPersianDigits() {
        val copy = SourenWidgetContent.build(
            "continue_lesson",
            mapOf(
                "continueLessonTitle" to "\u0636\u0645\u06cc\u0631\u0647\u0627",
                "continueLessonNumber" to 12,
                "completedLessons" to 4,
                "lessonCount" to 20,
                "lessonProgress" to 20
            )
        )
        assertEquals("\u0636\u0645\u06cc\u0631\u0647\u0627", copy.body)
        assertEquals("\u062f\u0631\u0633 \u06f1\u06f2 · \u06f4 \u0627\u0632 \u06f2\u06f0 \u062f\u0631\u0633", copy.detail)
        assertEquals(20, copy.progress)
    }

    @Test fun recordsWidgetIncludesBothStreakTypesAndAchievements() {
        val copy = SourenWidgetContent.build(
            "records",
            mapOf(
                "lastActiveDay" to todayKey(),
                "currentStreak" to 3,
                "bestStreak" to 8,
                "bestAnswerStreak" to 14,
                "bestBattleScore" to 20,
                "achievementCount" to 4
            )
        )
        assertTrue(copy.body.contains("\u06f3 \u0631\u0648\u0632"))
        assertTrue(copy.body.contains("\u06f8"))
        assertTrue(copy.detail.contains("\u06f1\u06f4"))
        assertTrue(copy.detail.contains("\u06f2\u06f0"))
        assertTrue(copy.footer.contains("\u06f4"))
    }

    @Test fun dailyGoalAndActiveEventClampProgress() {
        val goal = SourenWidgetContent.build(
            "daily_goal",
            mapOf(
                "snapshotDate" to todayKey(),
                "dailyGoalProgress" to 4,
                "dailyGoalTarget" to 3,
                "dailyGoalNext" to "\u0647\u0645\u0647 \u06a9\u0627\u0645\u0644 \u0634\u062f\u0646\u062f",
            )
        )
        assertEquals(100, goal.progress)
        assertEquals("\u06f4 \u0627\u0632 \u06f3 \u0645\u0623\u0645\u0648\u0631\u06cc\u062a", goal.body)

        val event = SourenWidgetContent.build(
            "active_event",
            mapOf(
                "snapshotWeekStart" to weekStartKey(),
                "eventTitle" to "\u0647\u0641\u062a\u0647\u0654 \u062f\u0642\u062a",
                "eventProgress" to 7,
                "eventTarget" to 5,
                "eventPercent" to 1.4,
            )
        )
        assertEquals(100, event.progress)
        assertEquals("\u0647\u0641\u062a\u0647\u0654 \u062f\u0642\u062a", event.body)
    }

    @Test fun unknownWidgetHasSafeFallbackAndSizingIsResponsive() {
        val copy = SourenWidgetContent.build("unknown", emptyMap())
        assertEquals("\u0633\u0648\u0631\u0646", copy.title)
        assertEquals("home", copy.action)
        assertTrue(SourenWidgetContent.supportsExpandedDetails(200, 140))
        assertFalse(SourenWidgetContent.supportsExpandedDetails(150, 140))
        assertFalse(SourenWidgetContent.supportsExpandedDetails(200, 100))
        assertEquals(100, SourenWidgetContent.compactProgress(140))
        assertEquals(0, SourenWidgetContent.compactProgress(-1))
    }
}

package ir.souren.souren

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class CorrectorTest {
    private val dict = mapOf(
        "\u0633\u0648\u0627\u0644" to listOf("\u067e\u0631\u0633\u0634"),
        "\u062c\u0648\u0627\u0628" to listOf("\u067e\u0627\u0633\u062e"),
        "\u0627\u062d\u062a\u0631\u0627\u0645" to listOf("\u06af\u0631\u0627\u0645\u06cc\u062f\u0627\u0634\u062a", "\u0627\u0631\u062c")
    )

    @Test fun normalizesArabicAlefMaqsura() {
        assertEquals("\u06cc", Corrector.normalizeLetters("\u0649"))
    }

    @Test fun normalizesArabicIndicDigits() {
        assertEquals("\u06f1\u06f2\u06f3\u06f4\u06f5\u06f6\u06f7\u06f8\u06f9\u06f0", Corrector.normalizeLetters("\u0661\u0662\u0663\u0664\u0665\u0666\u0667\u0668\u0669\u0660"))
    }

    @Test fun contextualTimeQuestion() {
        assertEquals(8 to "\u0686\u0647 \u0632\u0645\u0627\u0646\u06cc", Corrector.fixBeforeSeparator("\u0633\u0627\u0639\u062a \u0686\u0646\u062f", emptyMap(), true))
        assertEquals("\u0686\u0647 \u0632\u0645\u0627\u0646\u06cc\u061f", Corrector.fixBeforeSeparator("\u0633\u0627\u0639\u062a \u0686\u0646\u062f\u061f", emptyMap(), true)?.second)
    }

    @Test fun sourceEquivalentKeepsPriority() {
        val d = mapOf("\u062d\u0631\u06a9\u062a" to listOf("\u062d\u0631\u06a9\u062a", "\u062c\u0646\u0628\u0634"))
        val fix = Corrector.correctWord("\u062d\u0631\u06a9\u062a", d)
        assertEquals("\u062d\u0631\u06a9\u062a", fix.fixed)
        assertEquals(listOf("\u062d\u0631\u06a9\u062a", "\u062c\u0646\u0628\u0634"), fix.suggestions)
    }

    @Test fun ownerExamples() {
        assertEquals("\u0645\u06cc‌\u062e\u0648\u0627\u0645", Corrector.correctWord("\u0645\u06cc\u062e\u0627\u0645").fixed)
        assertEquals("\u0645\u06cc‌\u062e\u0648\u0627\u0645", Corrector.correctWord("\u0645\u06cc\u062e\u0648\u0627\u0645").fixed)
        assertEquals(9 to "\u0647\u0645\u0647\u0654 \u0627\u0641\u0631\u0627\u062f",
            Corrector.fixBeforeSeparator("\u0647\u0645\u0647 \u0627\u0641\u0631\u0627\u062f", emptyMap(), true))
        assertEquals("\u067e\u0631\u0633\u0634", Corrector.correctWord("\u0633\u0648\u0627\u0644", dict).fixed)
        assertEquals("\u067e\u0627\u0633\u062e", Corrector.correctWord("\u062c\u0648\u0627\u0628", dict).fixed)
    }

    @Test fun suffixRules() {
        assertEquals("\u0639\u0627\u0644\u06cc‌\u062a\u0631\u06cc\u0646", Corrector.correctWord("\u0639\u0627\u0644\u06cc\u062a\u0631\u06cc\u0646").fixed)
        assertEquals("\u0628\u0632\u0631\u06af‌\u062a\u0631\u06cc\u0646", Corrector.correctWord("\u0628\u0632\u0631\u06af\u062a\u0631\u06cc\u0646").fixed)
        assertEquals("\u06af\u0631\u0645‌\u062a\u0631", Corrector.correctWord("\u06af\u0631\u0645\u062a\u0631").fixed)
        assertEquals("\u0628\u0647\u062a\u0631\u06cc\u0646", Corrector.correctWord("\u0628\u0647\u062a\u0631\u06cc\u0646").fixed)
        assertEquals("\u0628\u06cc\u0634\u062a\u0631", Corrector.correctWord("\u0628\u06cc\u0634\u062a\u0631").fixed)
        assertEquals("\u062f\u062e\u062a\u0631", Corrector.correctWord("\u062f\u062e\u062a\u0631").fixed)
        assertEquals("\u06a9\u062a\u0627\u0628‌\u0647\u0627", Corrector.correctWord("\u06a9\u062a\u0627\u0628\u0647\u0627").fixed)
        assertEquals("\u062a\u0646\u0647\u0627", Corrector.correctWord("\u062a\u0646\u0647\u0627").fixed)
        assertEquals("\u0631\u0641\u062a\u0647‌\u0627\u0645", Corrector.correctWord("\u0631\u0641\u062a\u0647\u0627\u0645").fixed)
        assertEquals("\u062e\u0627\u0646\u0647‌\u0627\u0634", Corrector.correctWord("\u062e\u0627\u0646\u0647\u0627\u0634").fixed)
        assertEquals("\u06a9\u0634\u062a\u06cc‌\u0634\u0627\u0646", Corrector.correctWord("\u06a9\u0634\u062a\u06cc\u0634\u0627\u0646").fixed)
        assertEquals("\u06af\u0645‌\u0634\u062f\u0647", Corrector.correctWord("\u06af\u0645\u0634\u062f\u0647").fixed)
        assertEquals("\u0628\u06cc‌\u0646\u0647\u0627\u06cc\u062a", Corrector.correctWord("\u0628\u06cc\u0646\u0647\u0627\u06cc\u062a").fixed)
    }

    @Test fun miGuard() {
        assertEquals("\u0645\u06cc\u062f\u0627\u0646", Corrector.correctWord("\u0645\u06cc\u062f\u0627\u0646").fixed)
        assertEquals("\u0645\u06cc\u0631\u0627\u062b", Corrector.correctWord("\u0645\u06cc\u0631\u0627\u062b").fixed)
        assertEquals("\u0645\u06cc‌\u0631\u0645", Corrector.correctWord("\u0645\u06cc\u0631\u0645").fixed)
        assertEquals("\u0646\u0645\u06cc‌\u0634\u0647", Corrector.correctWord("\u0646\u0645\u06cc\u0634\u0647").fixed)
    }

    @Test fun haMerge() {
        val fix = Corrector.fixBeforeSeparator("\u06a9\u062a\u0627\u0628 \u0647\u0627", emptyMap(), true)
        assertEquals(3, fix?.first)
        assertEquals("‌\u0647\u0627", fix?.second)
    }

    @Test fun arabicLettersAndMulti() {
        assertEquals("\u06cc\u06a9", Corrector.correctWord("\u064a\u0643").fixed)
        // Owner order 2026-10-25: with several equivalents, the FIRST
        // single-word one replaces; the rest stay as suggestions.
        val f = Corrector.correctWord("\u0627\u062d\u062a\u0631\u0627\u0645", dict)
        assertEquals("\u06af\u0631\u0627\u0645\u06cc\u062f\u0627\u0634\u062a", f.fixed)
        assertEquals(listOf("\u06af\u0631\u0627\u0645\u06cc\u062f\u0627\u0634\u062a", "\u0627\u0631\u062c"), f.suggestions)
    }

    @Test fun expandedLists() {
        assertEquals("\u0645\u06cc‌\u062a\u0631\u0633\u0645", Corrector.correctWord("\u0645\u06cc\u062a\u0631\u0633\u0645").fixed)
        assertEquals("\u0645\u06cc‌\u0646\u0634\u06cc\u0646\u0645", Corrector.correctWord("\u0645\u06cc\u0646\u0634\u06cc\u0646\u0645").fixed)
        assertEquals("\u0628\u06cc‌\u0642\u0631\u0627\u0631", Corrector.correctWord("\u0628\u06cc\u0642\u0631\u0627\u0631").fixed)
        assertEquals("\u0628\u06cc‌\u06af\u0646\u0627\u0647", Corrector.correctWord("\u0628\u06cc\u06af\u0646\u0627\u0647").fixed)
        assertEquals("\u06a9\u0628\u0648\u062a\u0631", Corrector.correctWord("\u06a9\u0628\u0648\u062a\u0631").fixed)
        assertEquals("\u0622\u0646\u0647\u0627", Corrector.correctWord("\u0622\u0646\u0647\u0627").fixed)
        assertEquals("\u062e\u0627\u0646\u0647‌\u0645", Corrector.correctWord("\u062e\u0627\u0646\u0647\u0645").fixed)
        assertEquals("\u0647\u0645\u0647\u0654", Corrector.correctWord("\u0647\u0645\u0647\u06cc").fixed)
        assertEquals("\u0631\u0641\u062a\u0647‌\u0627\u0633\u062a", Corrector.correctWord("\u0631\u0641\u062a\u0647\u0627\u0633\u062a").fixed)
        assertEquals("\u0645\u06cc\u062f\u0627\u0646", Corrector.correctWord("\u0645\u06cc\u062f\u0627\u0646").fixed)
        assertEquals("\u0628\u06cc\u0645\u0627\u0631", Corrector.correctWord("\u0628\u06cc\u0645\u0627\u0631").fixed)
        assertEquals("\u0628\u06cc\u0627\u0646", Corrector.correctWord("\u0628\u06cc\u0627\u0646").fixed)
    }

    @Test fun contextualLearningRanksTheUserPreferredMeaning() {
        val dictionary = mapOf("\u0633\u0627\u0639\u062a" to listOf("\u0632\u0645\u0627\u0646‌\u0633\u0646\u062c", "\u06af\u0627\u0647"))
        val key = Corrector.learningKey("\u0633\u0627\u0639\u062a", "\u0686\u0647", "", "\u06af\u0627\u0647")
        val suggestions = Corrector.suggestionsFor(
            "\u0633\u0627\u0639\u062a", dictionary, emptyMap(), emptyList(),
            leftContext = "\u0686\u0647",
            rightContext = "",
            learnedPairs = mapOf(key to 5)
        )
        assertEquals("\u06af\u0627\u0647", suggestions.first())
    }

    @Test fun punctuationDoesNotBlockReplacement() {
        val d2 = mapOf("\u0627\u062a\u0641\u0627\u0642" to listOf("\u0631\u0648\u06cc\u062f\u0627\u062f", "\u067e\u06cc\u0634\u0627\u0645\u062f"))
        assertEquals(6 to "\u0631\u0648\u06cc\u062f\u0627\u062f\u060c",
            Corrector.fixBeforeSeparator("\u0627\u062a\u0641\u0627\u0642\u060c", d2, true))
        assertEquals("\u0631\u0648\u06cc\u062f\u0627\u062f",
            Corrector.correctWord("\u0627\u062a\u0641\u0627\u0642", d2).fixed)
    }

    @Test fun noChangeNoFix() {
        assertNull(Corrector.fixBeforeSeparator("\u0633\u0644\u0627\u0645", emptyMap(), true))
    }
}

package ir.souren.souren

/** Mirror of the Dart correction engine v2 (lib/engine/corrector.dart).
 *  Keep the two in sync — the same cases are unit-tested in both. */
object Corrector {
    const val ZWNJ = "\u200C"
    const val HAMZA = "\u0654"

    private val letterFix = mapOf(
        '\u064a' to "\u06cc", '\u0649' to "\u06cc", '\u0643' to "\u06a9", '\u0629' to "\u0647", '\u06c0' to "\u0647\u0654",
        '\u0623' to "\u0627", '\u0625' to "\u0627", '\u0671' to "\u0627", '\u0624' to "\u0648",
        // Arabic-Indic digits become Persian digits for consistent Farsi text.
        '\u0660' to "\u06f0", '\u0661' to "\u06f1", '\u0662' to "\u06f2", '\u0663' to "\u06f3", '\u0664' to "\u06f4",
        '\u0665' to "\u06f5", '\u0666' to "\u06f6", '\u0667' to "\u06f7", '\u0668' to "\u06f8", '\u0669' to "\u06f9"
    )

    private val stemFix = mapOf("\u062e\u0627\u0645" to "\u062e\u0648\u0627\u0645", "\u062e\u0627\u062f" to "\u062e\u0648\u0627\u0647\u062f", "\u062e\u0627\u0646" to "\u062e\u0648\u0627\u0646")

    private val miExceptions = setOf(
        "\u0645\u06cc\u062f\u0627\u0646", "\u0645\u06cc\u062f\u0648\u0646", "\u0645\u06cc\u062e\u06a9", "\u0645\u06cc\u0647\u0646", "\u0645\u06cc\u0627\u0646", "\u0645\u06cc\u0648\u0647", "\u0645\u06cc\u0631\u0627\u062b"
    )

    private val verbStemStarts = listOf(
        "\u062e\u0648\u0627\u0647", "\u062e\u0648\u0627", "\u0622\u06cc", "\u0622\u0648\u0631", "\u0622\u0641\u0631\u06cc\u0646", "\u0627\u0641\u06a9\u0646", "\u0641\u06a9\u0646", "\u0627\u0646\u062f\u0627\u0632", "\u0627\u0646\u06af\u06cc\u0632",
        "\u062f\u0648\u0646", "\u062f\u0627\u0646", "\u062a\u0648\u0646", "\u062a\u0648\u0627\u0646", "\u0628\u06cc\u0646", "\u06af\u06cc\u0631", "\u0630\u0627\u0631", "\u0632\u0627\u0631", "\u06af\u0630\u0627\u0631", "\u06af\u0632\u0627\u0631",
        "\u062e\u0648\u0631", "\u062e\u0631", "\u0646\u0648\u06cc\u0633", "\u0646\u0648\u0634", "\u0646\u0634\u06cc\u0646", "\u062e\u0646\u062f", "\u06af\u0631\u06cc", "\u06af\u0631\u06cc\u0632", "\u0641\u0647\u0645", "\u0633\u0648\u0632",
        "\u0633\u0648\u0632\u0627\u0646", "\u062e\u0648\u0646", "\u0633\u0627\u0632", "\u067e\u0631\u0633", "\u067e\u0631\u0633\u062a", "\u06af\u0631\u062f", "\u06af\u0634\u0627", "\u0632\u0646", "\u06af\u0648", "\u06af\u0648\u06cc",
        "\u0634\u0648", "\u06a9\u0646", "\u062f\u0647", "\u0646\u0647", "\u062f\u0648", "\u0631\u0645", "\u0631\u0648", "\u0631\u0648\u06cc", "\u0631\u0633", "\u0631\u0647", "\u0634\u0647",
        "\u06af\u0647", "\u067e\u0631", "\u062c\u0647", "\u0628\u0627\u0631", "\u0628\u0627\u0641", "\u0628\u0646\u062f", "\u0628\u0631", "\u0628\u0648\u0633", "\u067e\u0627\u0634", "\u067e\u0630\u06cc\u0631",
        "\u067e\u0648\u0634", "\u067e\u06cc\u0686", "\u062a\u0627\u0628", "\u062a\u0631\u0627\u0634", "\u062a\u0631\u0633", "\u062c\u0648\u0634", "\u0686\u0631\u062e", "\u0686\u0633\u0628", "\u0686\u06cc\u0646",
        "\u062f\u0627\u0631", "\u062f\u0645", "\u062f\u0648\u0634", "\u0631\u0627\u0646", "\u0631\u0642\u0635", "\u0631\u06cc\u0632", "\u0633\u062a\u0627\u0646", "\u0633\u0631\u0627", "\u0634\u062a\u0627\u0628",
        "\u0634\u06a9\u0627\u0641", "\u0634\u0645\u0627\u0631", "\u0634\u0646\u0627\u0633", "\u0637\u0644\u0628", "\u063a\u0644\u062a", "\u0641\u0631\u0633\u062a", "\u0641\u0631\u0648\u0634", "\u0641\u0634\u0627\u0631",
        "\u06a9\u0627\u0631", "\u06a9\u0634", "\u06a9\u0648\u0634", "\u06a9\u0648\u0628", "\u0644\u0631\u0632", "\u0645\u0627\u0646", "\u0645\u0627\u0644", "\u0645\u06a9", "\u0646\u0627\u0644"
    )

    private val fusedComparatives = setOf(
        "\u0628\u0647\u062a\u0631", "\u06a9\u0645\u062a\u0631", "\u0628\u06cc\u0634\u062a\u0631", "\u0645\u0647\u062a\u0631", "\u06a9\u0647\u062a\u0631",
        "\u0628\u0647\u062a\u0631\u06cc\u0646", "\u06a9\u0645\u062a\u0631\u06cc\u0646", "\u0628\u06cc\u0634\u062a\u0631\u06cc\u0646", "\u0645\u0647\u062a\u0631\u06cc\u0646", "\u06a9\u0647\u062a\u0631\u06cc\u0646",
        "\u062f\u062e\u062a\u0631", "\u0644\u06cc\u062a\u0631", "\u0628\u0627\u062e\u062a\u0631", "\u06a9\u0628\u0648\u062a\u0631", "\u0627\u0646\u06af\u0634\u062a\u0631"
    )

    private val haExceptions = setOf("\u062a\u0646\u0647\u0627", "\u0622\u0646\u0647\u0627", "\u0627\u06cc\u0646\u0647\u0627")

    private val cliticStems = setOf(
        "\u062e\u0627\u0646\u0647", "\u0633\u0627\u06cc\u0647", "\u0635\u0641\u062d\u0647", "\u0646\u0627\u0645\u0647", "\u0648\u0627\u0698\u0647", "\u062c\u0645\u0644\u0647", "\u0642\u0635\u0647", "\u0644\u062d\u0638\u0647", "\u0647\u0641\u062a\u0647",
        "\u067e\u0646\u062c\u0631\u0647", "\u062e\u0627\u0637\u0631\u0647", "\u0645\u0633\u0626\u0644\u0647", "\u0628\u0647\u0627\u0646\u0647", "\u0646\u0634\u0627\u0646\u0647", "\u06a9\u0634\u062a\u06cc", "\u0647\u0645\u0647", "\u0645\u062f\u0631\u0633\u0647",
        "\u062c\u0639\u0628\u0647", "\u0633\u0631\u0645\u0627\u06cc\u0647", "\u067e\u0631\u062f\u0647", "\u0632\u0645\u06cc\u0646\u0647", "\u0633\u062a\u0627\u0631\u0647", "\u0634\u06cc\u0634\u0647", "\u0633\u06a9\u0647", "\u062a\u06a9\u0647",
        "\u062d\u0627\u062f\u062b\u0647", "\u0641\u0627\u062c\u0639\u0647", "\u0648\u0627\u0642\u0639\u0647", "\u0635\u062d\u0646\u0647", "\u0646\u063a\u0645\u0647", "\u0634\u0639\u0644\u0647", "\u0642\u0637\u0631\u0647", "\u0646\u0645\u0631\u0647",
        "\u0646\u0642\u0634\u0647", "\u0686\u0647\u0631\u0647", "\u062c\u0644\u0648\u0647", "\u0632\u0627\u0648\u06cc\u0647", "\u0642\u0647\u0648\u0647", "\u0645\u06cc\u0648\u0647", "\u067e\u0627\u06cc\u0647", "\u0645\u0627\u06cc\u0647",
        "\u0631\u0648\u06cc\u0647", "\u0644\u0627\u06cc\u0647", "\u06a9\u0648\u0686\u0647", "\u0628\u0648\u062a\u0647", "\u063a\u0646\u0686\u0647", "\u062c\u0648\u0627\u0646\u0647", "\u06a9\u0631\u0627\u0646\u0647", "\u062a\u0631\u0627\u0646\u0647",
        "\u0627\u0641\u0633\u0627\u0646\u0647", "\u067e\u06cc\u0645\u0627\u0646\u0647", "\u0634\u06a9\u0648\u0641\u0647", "\u062e\u0627\u0644\u0647", "\u0639\u0645\u0647", "\u0635\u0646\u062f\u0644\u06cc", "\u0628\u0627\u0632\u06cc", "\u0645\u0627\u0647\u06cc",
        "\u06af\u0627\u0631\u06cc", "\u062f\u0627\u06cc\u06cc", "\u0646\u06cc\u0645\u0647", "\u062f\u0647\u0647", "\u06af\u0648\u0646\u0647"
    )

    private val clitics = listOf(
        "\u0634\u0627\u0646", "\u062a\u0627\u0646", "\u0645\u0627\u0646", "\u0634\u0648\u0646", "\u062a\u0648\u0646", "\u0645\u0648\u0646", "\u0627\u0634", "\u0627\u0645", "\u0627\u062a", "\u0645", "\u062a", "\u0634"
    )

    private val biStems = setOf(
        "\u0622\u0628\u0631\u0648", "\u0627\u0628\u0631\u0648", "\u0646\u0647\u0627\u06cc\u062a", "\u067e\u0627\u06cc\u0627\u0646", "\u0641\u0631\u0647\u0646\u06af", "\u0627\u062f\u0628", "\u0627\u0646\u0635\u0627\u0641", "\u0633\u0648\u0627\u062f",
        "\u0634\u0645\u0627\u0631", "\u0627\u0646\u062f\u0627\u0632\u0647", "\u0631\u062d\u0645", "\u0645\u0632\u0647", "\u062e\u0628\u0631", "\u0646\u0627\u0645", "\u0646\u0634\u0627\u0646", "\u0631\u0646\u06af", "\u0628\u0648",
        "\u062d\u06cc\u0627", "\u0634\u0631\u0645", "\u0639\u0642\u0644", "\u0627\u062d\u062a\u06cc\u0627\u0637", "\u0627\u062e\u062a\u06cc\u0627\u0631", "\u0627\u0631\u0627\u062f\u0647", "\u0627\u0639\u062a\u0645\u0627\u062f", "\u0627\u0645\u0627\u0646",
        "\u0628\u0627\u06a9", "\u0628\u0627\u0648\u0631", "\u0628\u0647\u0631\u0647", "\u067e\u0631\u0648\u0627", "\u067e\u0631\u062f\u0647", "\u067e\u0648\u0644", "\u062a\u0627\u0628", "\u062a\u062c\u0631\u0628\u0647",
        "\u062a\u0631\u062f\u06cc\u062f", "\u062a\u06a9\u0644\u0641", "\u062a\u0648\u062c\u0647", "\u062b\u0628\u0627\u062a", "\u062c\u0627", "\u0686\u0627\u0631\u0647", "\u062d\u0627\u0635\u0644", "\u062d\u0627\u0644",
        "\u062d\u0633\u0627\u0628", "\u062d\u0633", "\u062e\u0627\u0646\u0645\u0627\u0646", "\u062e\u0648\u0627\u0628", "\u062e\u0648\u062f", "\u062f\u0631\u062f", "\u062f\u0631\u06cc\u063a", "\u062f\u0644\u06cc\u0644",
        "\u062f\u06cc\u0646", "\u0631\u0642\u06cc\u0628", "\u0631\u0648\u062d", "\u0631\u06cc\u0627", "\u0632\u0628\u0627\u0646", "\u0633\u0627\u0628\u0642\u0647", "\u0633\u0631\u067e\u0631\u0633\u062a", "\u0633\u0644\u06cc\u0642\u0647",
        "\u0633\u0648\u062f", "\u0634\u0639\u0648\u0631", "\u0634\u06a9", "\u0635\u0627\u062d\u0628", "\u0635\u0628\u0631", "\u0635\u062f\u0627", "\u0636\u0631\u0631", "\u0637\u0631\u0641", "\u0637\u0627\u0642\u062a",
        "\u0639\u0627\u0637\u0641\u0647", "\u0639\u0631\u0636\u0647", "\u0639\u0644\u0627\u0642\u0647", "\u0639\u06cc\u0628", "\u063a\u0631\u0636", "\u0641\u0627\u06cc\u062f\u0647", "\u0642\u0627\u0639\u062f\u0647", "\u0642\u0631\u0627\u0631",
        "\u0642\u06cc\u062f", "\u06a9\u0627\u0631", "\u06a9\u0633", "\u06af\u0646\u0627\u0647", "\u0644\u0637\u0641", "\u0645\u062d\u0627\u0628\u0627", "\u0645\u0633\u0626\u0648\u0644\u06cc\u062a", "\u0645\u0639\u0631\u0641\u062a",
        "\u0645\u0639\u0646\u06cc", "\u0645\u063a\u0632", "\u0645\u0644\u0627\u062d\u0638\u0647", "\u0645\u0646\u0637\u0642", "\u0645\u0648\u0642\u0639", "\u0646\u0638\u0645", "\u0646\u0635\u06cc\u0628", "\u0646\u0642\u0627\u0628",
        "\u0646\u0638\u06cc\u0631", "\u0646\u0648\u0627", "\u0646\u06cc\u0627\u0632", "\u0647\u062f\u0641", "\u0647\u0645\u062a\u0627", "\u0647\u0646\u0631", "\u0647\u0648\u0627", "\u0647\u0648\u0634",
        "\u0648\u0627\u0633\u0637\u0647", "\u0648\u0641\u0627", "\u0648\u0642\u0641\u0647", "\u0633\u0631"
    )

    val ezafeHeads = setOf(
        "\u0647\u0645\u0647", "\u062e\u0627\u0646\u0647", "\u0635\u0641\u062d\u0647", "\u0646\u0627\u0645\u0647", "\u0633\u0627\u06cc\u0647", "\u067e\u0646\u062c\u0631\u0647", "\u0647\u0641\u062a\u0647", "\u0644\u062d\u0638\u0647",
        "\u0646\u06a9\u062a\u0647", "\u0648\u0627\u0698\u0647", "\u062c\u0645\u0644\u0647", "\u0642\u0635\u0647", "\u062e\u0627\u0637\u0631\u0647", "\u0645\u0633\u0626\u0644\u0647", "\u0628\u0647\u0627\u0646\u0647", "\u0646\u0634\u0627\u0646\u0647",
        "\u0645\u062f\u0631\u0633\u0647", "\u0686\u0647\u0631\u0647", "\u062c\u0644\u0648\u0647", "\u0632\u0627\u0648\u06cc\u0647", "\u0642\u0647\u0648\u0647", "\u0645\u06cc\u0648\u0647", "\u067e\u0627\u06cc\u0647", "\u0645\u0627\u06cc\u0647",
        "\u0644\u0627\u06cc\u0647", "\u0631\u0648\u06cc\u0647", "\u06a9\u0648\u0686\u0647", "\u0628\u0648\u062a\u0647", "\u063a\u0646\u0686\u0647", "\u062c\u0648\u0627\u0646\u0647", "\u06a9\u0631\u0627\u0646\u0647", "\u062a\u0631\u0627\u0646\u0647",
        "\u0627\u0641\u0633\u0627\u0646\u0647", "\u067e\u06cc\u0645\u0627\u0646\u0647", "\u0634\u06a9\u0648\u0641\u0647", "\u062d\u0627\u062f\u062b\u0647", "\u0641\u0627\u062c\u0639\u0647", "\u0648\u0627\u0642\u0639\u0647", "\u0635\u062d\u0646\u0647",
        "\u0646\u063a\u0645\u0647", "\u0634\u0639\u0644\u0647", "\u0642\u0637\u0631\u0647", "\u0646\u0645\u0631\u0647", "\u0646\u0642\u0634\u0647", "\u0633\u06a9\u0647", "\u062a\u06a9\u0647", "\u0634\u06cc\u0634\u0647",
        "\u0633\u062a\u0627\u0631\u0647", "\u0632\u0645\u06cc\u0646\u0647", "\u067e\u0631\u062f\u0647", "\u0633\u0631\u0645\u0627\u06cc\u0647", "\u062c\u0639\u0628\u0647", "\u0646\u06cc\u0645\u0647", "\u06a9\u0644\u06cc\u0647", "\u0639\u062f\u0647",
        "\u062f\u0647\u0647", "\u0633\u062f\u0647", "\u06af\u0648\u0646\u0647", "\u0631\u062f\u0647", "\u0645\u0631\u062d\u0644\u0647", "\u0646\u0627\u062d\u06cc\u0647", "\u0642\u0627\u0631\u0647", "\u062c\u0632\u06cc\u0631\u0647"
    )

    fun normalizeLetters(s: String): String {
        val sb = StringBuilder()
        for (c in s) sb.append(letterFix[c] ?: c.toString())
        return sb.toString()
    }

    data class WordFix(val fixed: String, val suggestions: List<String>)

    private fun splitBefore(w: String, suffix: String): String =
        w.dropLast(suffix.length) + ZWNJ + suffix

    fun correctWord(
        word: String,
        dictionary: Map<String, List<String>> = emptyMap(),
        replaceArabic: Boolean = true
    ): WordFix {
        var w = normalizeLetters(word)

        if (w.endsWith("\u0647‌\u06cc")) {
            w = w.dropLast(2) + "\u0647" + HAMZA
        }
        // Handle an attached ezafe marker after a known heh-final head.
        if (w.length > 2 && w.endsWith("\u06cc") && !w.contains(HAMZA)) {
            val stem = w.dropLast(1)
            if (stem in ezafeHeads) w = stem + HAMZA
        }

        // Handle the mi/nemi prefix plus a verb stem (guarded).
        if (w !in miExceptions) {
            for (prefix in listOf("\u0646\u0645\u06cc", "\u0645\u06cc")) {
                if (w.startsWith(prefix) && w.length > prefix.length + 1 && !w.contains(ZWNJ)) {
                    val rest = w.substring(prefix.length)
                    val stemmed = stemFix[rest]
                        ?: if (verbStemStarts.any { rest.startsWith(it) }) rest else null
                    if (stemmed != null) w = prefix + ZWNJ + stemmed
                    break
                }
            }
        }
        val parts = w.split(ZWNJ)
        if (parts.size == 2 && (parts[0] == "\u0645\u06cc" || parts[0] == "\u0646\u0645\u06cc")) {
            stemFix[parts[1]]?.let { w = parts[0] + ZWNJ + it }
        }

        // Handle comparative and superlative suffixes.
        if (w !in fusedComparatives && !w.contains(ZWNJ)) {
            if (w.endsWith("\u062a\u0631\u06cc\u0646") && w.length > 5) {
                w = splitBefore(w, "\u062a\u0631\u06cc\u0646")
            } else if (w.endsWith("\u062a\u0631") && w.length > 4) {
                w = splitBefore(w, "\u062a\u0631")
            }
        }

        // Handle an attached plural suffix.
        if (w !in haExceptions && w.endsWith("\u0647\u0627") && w.length > 3 && !w.contains(ZWNJ)) {
            w = splitBefore(w, "\u0647\u0627")
        }

        // Handle past-perfect endings after heh.
        if (!w.contains(ZWNJ)) {
            for (ending in listOf("\u0627\u0633\u062a", "\u0627\u06cc\u0645", "\u0627\u06cc\u062f", "\u0627\u0646\u062f", "\u0627\u0645", "\u0627\u06cc")) {
                if (w.endsWith(ending)) {
                    val stem = w.dropLast(ending.length)
                    if (stem.endsWith("\u0647") && stem.length >= 3) {
                        w = stem + ZWNJ + ending
                    }
                    break
                }
            }
        }

        // possessive clitics
        if (!w.contains(ZWNJ)) {
            for (c in clitics) {
                if (w.endsWith(c) && w.length > c.length + 2) {
                    val stem = w.dropLast(c.length)
                    if (stem in cliticStems) {
                        w = stem + ZWNJ + c
                        break
                    }
                }
            }
        }

        // Handle compounds with the past participle shode.
        if (w.endsWith("\u0634\u062f\u0647") && w.length - 3 >= 2 && !w.contains(ZWNJ)) {
            w = splitBefore(w, "\u0634\u062f\u0647")
        }

        // Handle the bi- prefix.
        if (w.startsWith("\u0628\u06cc") && w.length > 4 && !w.contains(ZWNJ)) {
            val rest = w.substring(2)
            if (rest in biStems) w = "\u0628\u06cc" + ZWNJ + rest
        }

        val suggestions = mutableListOf<String>()
        val eq = dictionary[w] ?: dictionary[word] ?: dictionary[normalizeLetters(word)]
        if (!eq.isNullOrEmpty()) {
            suggestions.addAll(eq)
            if (replaceArabic) {
                // First single-word equivalent wins (the old rule needed
                // exactly one equivalent, so multi-equivalent words like
                // the word for “event” was never replaced at all).
                val preferred = eq.firstOrNull {
                    !it.contains(' ') && !it.contains('\u060c')
                }
                if (preferred != null && preferred != w) w = preferred
            }
        }
        return WordFix(w, suggestions)
    }

    /** Fix to apply right before the cursor when a separator is typed.
     *  Returns (charsToDelete, replacement) or null. */
    fun fixBeforeSeparator(
        before: String,
        dictionary: Map<String, List<String>>,
        replaceArabic: Boolean
    ): Pair<Int, String>? {
        if (before.isEmpty()) return null
        val words = before.split(' ')
        val rawLast = words.last()
        if (rawLast.isEmpty()) return null
        // Strip trailing punctuation for the lookup; it is re-attached
        // to the replacement (the punctuated form of “event” previously matched nothing).
        var punct = ""
        var last = rawLast
        while (last.length > 1 && last.last() in "\u060c.\u061f!\u061b:") {
            punct = last.last() + punct
            last = last.dropLast(1)
        }

        if ((last == "\u0647\u0627" || last == "\u0647\u0627\u06cc" || last == "\u0647\u0627\u06cc\u06cc") && words.size >= 2) {
            val prev = words[words.size - 2]
            if (prev.isNotEmpty()) {
                return (last.length + 1) to (ZWNJ + last)
            }
        }

        if (words.size >= 2 && words[words.size - 2] == "\u0633\u0627\u0639\u062a" && last == "\u0686\u0646\u062f") {
            return (words[words.size - 2].length + 1 + rawLast.length) to ("\u0686\u0647 \u0632\u0645\u0627\u0646\u06cc" + punct)
        }

        val fix = correctWord(last, dictionary, replaceArabic)
        val newLast = fix.fixed + punct

        if (words.size >= 2) {
            val prev = words[words.size - 2]
            val prevBare = prev.replace(HAMZA, "")
            if (prev.endsWith('\u0647') && prevBare in ezafeHeads && last.length >= 2) {
                return (prev.length + 1 + rawLast.length) to (prev + HAMZA + " " + newLast)
            }
        }
        if (newLast != rawLast) return rawLast.length to newLast
        return null
    }

    fun learningKey(from: String, left: String, right: String, candidate: String): String =
        listOf(from, left, right, candidate)
            .map { normalizeLetters(it) }
            .joinToString("\u001F")

    fun suggestionsFor(
        word: String,
        dictionary: Map<String, List<String>>,
        learnedCounts: Map<String, Int>,
        vocab: List<String>,
        leftContext: String = "",
        rightContext: String = "",
        learnedPairs: Map<String, Int> = emptyMap()
    ): List<String> {
        if (word.isEmpty()) return emptyList()
        val out = mutableListOf<String>()
        val fix = correctWord(word, dictionary, replaceArabic = false)
        if (fix.fixed != word) out.add(fix.fixed)
        dictionary[word]?.let { out.addAll(it) }
        val completions = vocab
            .filter { it.startsWith(word) && it != word }
            .sortedByDescending { learnedCounts[it] ?: 0 }
            .take(3)
        out.addAll(completions)
        return out.distinct()
            .withIndex()
            .sortedWith(compareByDescending<IndexedValue<String>> {
                learnedPairs[learningKey(word, leftContext, rightContext, it.value)] ?: 0
            }.thenBy { it.index })
            .map { it.value }
            .take(4)
    }
}

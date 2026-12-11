/// Souren correction engine v2 (Dart mirror of the Android IME engine).
///
/// Orthography rules (researched from Persian orthography references —
/// academy-style ZWNJ rules):
///  1. Normalize Arabic-script letters to their Persian equivalents.
///  2. Join the mi/nemi prefixes to verb stems with a ZWNJ, guarded by a stem list so
///     nouns are left unchanged.
///  3. Add a ZWNJ before superlative and comparative suffixes.
///     Keep the five lexicalized exceptions and their superlative forms attached.
///
///  4. Separate attached plural suffixes with a ZWNJ, except for listed exceptions.
///  5. Separate past-perfect endings after heh-final stems with a ZWNJ.
///  6. Separate possessive clitics after heh- or yeh-final stems with a ZWNJ.
///
///  7. Separate compounds containing the past participle shode with a ZWNJ.
///  8. Add a ZWNJ after the bi- prefix before recognized stems.
///  9. Merge standalone plural suffixes with the preceding word using a ZWNJ.
/// 10. Add the ezafe mark after heh-final heads when followed by a noun.
/// 11. Optional Arabic→Persian replacement from the dictionary.
library;

const String zwnj = '\u200C';
const String hamzaAbove = '\u0654'; // Combining hamza above.

const Map<String, String> _letterFix = {
  '\u064a': '\u06cc', '\u0649': '\u06cc', '\u0643': '\u06a9', '\u0629': '\u0647', '\u06c0': '\u0647\u0654',
  '\u0623': '\u0627', '\u0625': '\u0627', '\u0671': '\u0627', '\u0624': '\u0648',
  // Arabic-Indic digits typed through imported layouts become Persian digits.
  '\u0660': '\u06f0', '\u0661': '\u06f1', '\u0662': '\u06f2', '\u0663': '\u06f3', '\u0664': '\u06f4',
  '\u0665': '\u06f5', '\u0666': '\u06f6', '\u0667': '\u06f7', '\u0668': '\u06f8', '\u0669': '\u06f9',
};

String normalizeLetters(String s) {
  var out = s;
  _letterFix.forEach((k, v) => out = out.replaceAll(k, v));
  return out;
}

const Map<String, String> _stemFix = {
  '\u062e\u0627\u0645': '\u062e\u0648\u0627\u0645', '\u062e\u0627\u062f': '\u062e\u0648\u0627\u0647\u062f', '\u062e\u0627\u0646': '\u062e\u0648\u0627\u0646',
};

/// Words beginning with mi/nemi that are not verbs.
const Set<String> miExceptions = {
  '\u0645\u06cc\u062f\u0627\u0646', '\u0645\u06cc\u062f\u0648\u0646', '\u0645\u06cc\u062e\u06a9', '\u0645\u06cc\u0647\u0646', '\u0645\u06cc\u0627\u0646', '\u0645\u06cc\u0648\u0647', '\u0645\u06cc\u0631\u0627\u062b',
};

/// Present-tense verb-stem beginnings used to recognize mi/nemi verbs.
const List<String> verbStemStarts = [
  '\u062e\u0648\u0627\u0647', '\u062e\u0648\u0627', '\u0622\u06cc', '\u0622\u0648\u0631', '\u0622\u0641\u0631\u06cc\u0646', '\u0627\u0641\u06a9\u0646', '\u0641\u06a9\u0646', '\u0627\u0646\u062f\u0627\u0632', '\u0627\u0646\u06af\u06cc\u0632',
  '\u062f\u0648\u0646', '\u062f\u0627\u0646', '\u062a\u0648\u0646', '\u062a\u0648\u0627\u0646', '\u0628\u06cc\u0646', '\u06af\u06cc\u0631', '\u0630\u0627\u0631', '\u0632\u0627\u0631', '\u06af\u0630\u0627\u0631', '\u06af\u0632\u0627\u0631',
  '\u062e\u0648\u0631', '\u062e\u0631', '\u0646\u0648\u06cc\u0633', '\u0646\u0648\u0634', '\u0646\u0634\u06cc\u0646', '\u062e\u0646\u062f', '\u06af\u0631\u06cc', '\u06af\u0631\u06cc\u0632', '\u0641\u0647\u0645', '\u0633\u0648\u0632',
  '\u0633\u0648\u0632\u0627\u0646', '\u062e\u0648\u0646', '\u0633\u0627\u0632', '\u067e\u0631\u0633', '\u067e\u0631\u0633\u062a', '\u06af\u0631\u062f', '\u06af\u0634\u0627', '\u0632\u0646', '\u06af\u0648', '\u06af\u0648\u06cc',
  '\u0634\u0648', '\u06a9\u0646', '\u062f\u0647', '\u0646\u0647', '\u062f\u0648', '\u0631\u0645', '\u0631\u0648', '\u0631\u0648\u06cc', '\u0631\u0633', '\u0631\u0647', '\u0634\u0647',
  '\u06af\u0647', '\u067e\u0631', '\u062c\u0647', '\u0628\u0627\u0631', '\u0628\u0627\u0641', '\u0628\u0646\u062f', '\u0628\u0631', '\u0628\u0648\u0633', '\u067e\u0627\u0634', '\u067e\u0630\u06cc\u0631',
  '\u067e\u0648\u0634', '\u067e\u06cc\u0686', '\u062a\u0627\u0628', '\u062a\u0631\u0627\u0634', '\u062a\u0631\u0633', '\u062c\u0648\u0634', '\u0686\u0631\u062e', '\u0686\u0633\u0628', '\u0686\u06cc\u0646',
  '\u062f\u0627\u0631', '\u062f\u0645', '\u062f\u0648\u0634', '\u0631\u0627\u0646', '\u0631\u0642\u0635', '\u0631\u06cc\u0632', '\u0633\u062a\u0627\u0646', '\u0633\u0631\u0627', '\u0634\u062a\u0627\u0628',
  '\u0634\u06a9\u0627\u0641', '\u0634\u0645\u0627\u0631', '\u0634\u0646\u0627\u0633', '\u0637\u0644\u0628', '\u063a\u0644\u062a', '\u0641\u0631\u0633\u062a', '\u0641\u0631\u0648\u0634', '\u0641\u0634\u0627\u0631',
  '\u06a9\u0627\u0631', '\u06a9\u0634', '\u06a9\u0648\u0634', '\u06a9\u0648\u0628', '\u0644\u0631\u0632', '\u0645\u0627\u0646', '\u0645\u0627\u0644', '\u0645\u06a9', '\u0646\u0627\u0644',
];

/// Fused comparatives that must NOT be split (academy rule).
const Set<String> fusedComparatives = {
  '\u0628\u0647\u062a\u0631', '\u06a9\u0645\u062a\u0631', '\u0628\u06cc\u0634\u062a\u0631', '\u0645\u0647\u062a\u0631', '\u06a9\u0647\u062a\u0631',
  '\u0628\u0647\u062a\u0631\u06cc\u0646', '\u06a9\u0645\u062a\u0631\u06cc\u0646', '\u0628\u06cc\u0634\u062a\u0631\u06cc\u0646', '\u0645\u0647\u062a\u0631\u06cc\u0646', '\u06a9\u0647\u062a\u0631\u06cc\u0646',
  '\u062f\u062e\u062a\u0631', '\u0644\u06cc\u062a\u0631', '\u0628\u0627\u062e\u062a\u0631', '\u06a9\u0628\u0648\u062a\u0631', '\u0627\u0646\u06af\u0634\u062a\u0631',
};

const Set<String> haExceptions = {'\u062a\u0646\u0647\u0627', '\u0622\u0646\u0647\u0627', '\u0627\u06cc\u0646\u0647\u0627'};

/// Heh- or yeh-final stems whose possessive clitics are separated with a ZWNJ.
const Set<String> cliticStems = {
  '\u062e\u0627\u0646\u0647', '\u0633\u0627\u06cc\u0647', '\u0635\u0641\u062d\u0647', '\u0646\u0627\u0645\u0647', '\u0648\u0627\u0698\u0647', '\u062c\u0645\u0644\u0647', '\u0642\u0635\u0647', '\u0644\u062d\u0638\u0647', '\u0647\u0641\u062a\u0647',
  '\u067e\u0646\u062c\u0631\u0647', '\u062e\u0627\u0637\u0631\u0647', '\u0645\u0633\u0626\u0644\u0647', '\u0628\u0647\u0627\u0646\u0647', '\u0646\u0634\u0627\u0646\u0647', '\u06a9\u0634\u062a\u06cc', '\u0647\u0645\u0647', '\u0645\u062f\u0631\u0633\u0647',
  '\u062c\u0639\u0628\u0647', '\u0633\u0631\u0645\u0627\u06cc\u0647', '\u067e\u0631\u062f\u0647', '\u0632\u0645\u06cc\u0646\u0647', '\u0633\u062a\u0627\u0631\u0647', '\u0634\u06cc\u0634\u0647', '\u0633\u06a9\u0647', '\u062a\u06a9\u0647',
  '\u062d\u0627\u062f\u062b\u0647', '\u0641\u0627\u062c\u0639\u0647', '\u0648\u0627\u0642\u0639\u0647', '\u0635\u062d\u0646\u0647', '\u0646\u063a\u0645\u0647', '\u0634\u0639\u0644\u0647', '\u0642\u0637\u0631\u0647', '\u0646\u0645\u0631\u0647',
  '\u0646\u0642\u0634\u0647', '\u0686\u0647\u0631\u0647', '\u062c\u0644\u0648\u0647', '\u0632\u0627\u0648\u06cc\u0647', '\u0642\u0647\u0648\u0647', '\u0645\u06cc\u0648\u0647', '\u067e\u0627\u06cc\u0647', '\u0645\u0627\u06cc\u0647',
  '\u0631\u0648\u06cc\u0647', '\u0644\u0627\u06cc\u0647', '\u06a9\u0648\u0686\u0647', '\u0628\u0648\u062a\u0647', '\u063a\u0646\u0686\u0647', '\u062c\u0648\u0627\u0646\u0647', '\u06a9\u0631\u0627\u0646\u0647', '\u062a\u0631\u0627\u0646\u0647',
  '\u0627\u0641\u0633\u0627\u0646\u0647', '\u067e\u06cc\u0645\u0627\u0646\u0647', '\u0634\u06a9\u0648\u0641\u0647', '\u062e\u0627\u0644\u0647', '\u0639\u0645\u0647', '\u0635\u0646\u062f\u0644\u06cc', '\u0628\u0627\u0632\u06cc', '\u0645\u0627\u0647\u06cc',
  '\u06af\u0627\u0631\u06cc', '\u062f\u0627\u06cc\u06cc', '\u0646\u06cc\u0645\u0647', '\u062f\u0647\u0647', '\u06af\u0648\u0646\u0647',
};

const List<String> clitics = [
  '\u0634\u0627\u0646', '\u062a\u0627\u0646', '\u0645\u0627\u0646', '\u0634\u0648\u0646', '\u062a\u0648\u0646', '\u0645\u0648\u0646', '\u0627\u0634', '\u0627\u0645', '\u0627\u062a', '\u0645', '\u062a', '\u0634',
];

/// Stems that take a ZWNJ after the bi- prefix.
const Set<String> biStems = {
  '\u0622\u0628\u0631\u0648', '\u0627\u0628\u0631\u0648', '\u0646\u0647\u0627\u06cc\u062a', '\u067e\u0627\u06cc\u0627\u0646', '\u0641\u0631\u0647\u0646\u06af', '\u0627\u062f\u0628', '\u0627\u0646\u0635\u0627\u0641', '\u0633\u0648\u0627\u062f',
  '\u0634\u0645\u0627\u0631', '\u0627\u0646\u062f\u0627\u0632\u0647', '\u0631\u062d\u0645', '\u0645\u0632\u0647', '\u062e\u0628\u0631', '\u0646\u0627\u0645', '\u0646\u0634\u0627\u0646', '\u0631\u0646\u06af', '\u0628\u0648',
  '\u062d\u06cc\u0627', '\u0634\u0631\u0645', '\u0639\u0642\u0644', '\u0627\u062d\u062a\u06cc\u0627\u0637', '\u0627\u062e\u062a\u06cc\u0627\u0631', '\u0627\u0631\u0627\u062f\u0647', '\u0627\u0639\u062a\u0645\u0627\u062f', '\u0627\u0645\u0627\u0646',
  '\u0628\u0627\u06a9', '\u0628\u0627\u0648\u0631', '\u0628\u0647\u0631\u0647', '\u067e\u0631\u0648\u0627', '\u067e\u0631\u062f\u0647', '\u067e\u0648\u0644', '\u062a\u0627\u0628', '\u062a\u062c\u0631\u0628\u0647',
  '\u062a\u0631\u062f\u06cc\u062f', '\u062a\u06a9\u0644\u0641', '\u062a\u0648\u062c\u0647', '\u062b\u0628\u0627\u062a', '\u062c\u0627', '\u0686\u0627\u0631\u0647', '\u062d\u0627\u0635\u0644', '\u062d\u0627\u0644',
  '\u062d\u0633\u0627\u0628', '\u062d\u0633', '\u062e\u0627\u0646\u0645\u0627\u0646', '\u062e\u0648\u0627\u0628', '\u062e\u0648\u062f', '\u062f\u0631\u062f', '\u062f\u0631\u06cc\u063a', '\u062f\u0644\u06cc\u0644',
  '\u062f\u06cc\u0646', '\u0631\u0642\u06cc\u0628', '\u0631\u0648\u062d', '\u0631\u06cc\u0627', '\u0632\u0628\u0627\u0646', '\u0633\u0627\u0628\u0642\u0647', '\u0633\u0631\u067e\u0631\u0633\u062a', '\u0633\u0644\u06cc\u0642\u0647',
  '\u0633\u0648\u062f', '\u0634\u0639\u0648\u0631', '\u0634\u06a9', '\u0635\u0627\u062d\u0628', '\u0635\u0628\u0631', '\u0635\u062f\u0627', '\u0636\u0631\u0631', '\u0637\u0631\u0641', '\u0637\u0627\u0642\u062a',
  '\u0639\u0627\u0637\u0641\u0647', '\u0639\u0631\u0636\u0647', '\u0639\u0644\u0627\u0642\u0647', '\u0639\u06cc\u0628', '\u063a\u0631\u0636', '\u0641\u0627\u06cc\u062f\u0647', '\u0642\u0627\u0639\u062f\u0647', '\u0642\u0631\u0627\u0631',
  '\u0642\u06cc\u062f', '\u06a9\u0627\u0631', '\u06a9\u0633', '\u06af\u0646\u0627\u0647', '\u0644\u0637\u0641', '\u0645\u062d\u0627\u0628\u0627', '\u0645\u0633\u0626\u0648\u0644\u06cc\u062a', '\u0645\u0639\u0631\u0641\u062a',
  '\u0645\u0639\u0646\u06cc', '\u0645\u063a\u0632', '\u0645\u0644\u0627\u062d\u0638\u0647', '\u0645\u0646\u0637\u0642', '\u0645\u0648\u0642\u0639', '\u0646\u0638\u0645', '\u0646\u0635\u06cc\u0628', '\u0646\u0642\u0627\u0628',
  '\u0646\u0638\u06cc\u0631', '\u0646\u0648\u0627', '\u0646\u06cc\u0627\u0632', '\u0647\u062f\u0641', '\u0647\u0645\u062a\u0627', '\u0647\u0646\u0631', '\u0647\u0648\u0627', '\u0647\u0648\u0634',
  '\u0648\u0627\u0633\u0637\u0647', '\u0648\u0641\u0627', '\u0648\u0642\u0641\u0647', '\u0633\u0631',
};

/// Words ending in heh that take an ezafe mark before a following noun.
const Set<String> ezafeHeads = {
  '\u0647\u0645\u0647', '\u062e\u0627\u0646\u0647', '\u0635\u0641\u062d\u0647', '\u0646\u0627\u0645\u0647', '\u0633\u0627\u06cc\u0647', '\u067e\u0646\u062c\u0631\u0647', '\u0647\u0641\u062a\u0647', '\u0644\u062d\u0638\u0647',
  '\u0646\u06a9\u062a\u0647', '\u0648\u0627\u0698\u0647', '\u062c\u0645\u0644\u0647', '\u0642\u0635\u0647', '\u062e\u0627\u0637\u0631\u0647', '\u0645\u0633\u0626\u0644\u0647', '\u0628\u0647\u0627\u0646\u0647', '\u0646\u0634\u0627\u0646\u0647',
  '\u0645\u062f\u0631\u0633\u0647', '\u0686\u0647\u0631\u0647', '\u062c\u0644\u0648\u0647', '\u0632\u0627\u0648\u06cc\u0647', '\u0642\u0647\u0648\u0647', '\u0645\u06cc\u0648\u0647', '\u067e\u0627\u06cc\u0647', '\u0645\u0627\u06cc\u0647',
  '\u0644\u0627\u06cc\u0647', '\u0631\u0648\u06cc\u0647', '\u06a9\u0648\u0686\u0647', '\u0628\u0648\u062a\u0647', '\u063a\u0646\u0686\u0647', '\u062c\u0648\u0627\u0646\u0647', '\u06a9\u0631\u0627\u0646\u0647', '\u062a\u0631\u0627\u0646\u0647',
  '\u0627\u0641\u0633\u0627\u0646\u0647', '\u067e\u06cc\u0645\u0627\u0646\u0647', '\u0634\u06a9\u0648\u0641\u0647', '\u062d\u0627\u062f\u062b\u0647', '\u0641\u0627\u062c\u0639\u0647', '\u0648\u0627\u0642\u0639\u0647', '\u0635\u062d\u0646\u0647',
  '\u0646\u063a\u0645\u0647', '\u0634\u0639\u0644\u0647', '\u0642\u0637\u0631\u0647', '\u0646\u0645\u0631\u0647', '\u0646\u0642\u0634\u0647', '\u0633\u06a9\u0647', '\u062a\u06a9\u0647', '\u0634\u06cc\u0634\u0647',
  '\u0633\u062a\u0627\u0631\u0647', '\u0632\u0645\u06cc\u0646\u0647', '\u067e\u0631\u062f\u0647', '\u0633\u0631\u0645\u0627\u06cc\u0647', '\u062c\u0639\u0628\u0647', '\u0646\u06cc\u0645\u0647', '\u06a9\u0644\u06cc\u0647', '\u0639\u062f\u0647',
  '\u062f\u0647\u0647', '\u0633\u062f\u0647', '\u06af\u0648\u0646\u0647', '\u0631\u062f\u0647', '\u0645\u0631\u062d\u0644\u0647', '\u0646\u0627\u062d\u06cc\u0647', '\u0642\u0627\u0631\u0647', '\u062c\u0632\u06cc\u0631\u0647',
};

class WordFix {
  final String fixed;
  final List<String> suggestions;
  const WordFix(this.fixed, [this.suggestions = const []]);
}

String _splitBefore(String w, String suffix) =>
    '${w.substring(0, w.length - suffix.length)}$zwnj$suffix';

String correctionLearningKey(
  String from,
  String left,
  String right,
  String candidate,
) => [from, left, right, candidate].map(normalizeLetters).join('\u001F');

WordFix correctWord(
  String word, {
  Map<String, List<String>> dictionary = const {},
  bool replaceArabic = true,
  Map<String, int> learnedPairs = const {},
  String leftContext = '',
  String rightContext = '',
}) {
  var w = normalizeLetters(word);
  final suggestions = <String>[];

  // Normalize the heh-yeh sequence to heh plus the ezafe mark.
  if (w.endsWith('\u0647‌\u06cc')) {
    w = '${w.substring(0, w.length - 2)}\u0647$hamzaAbove';
  }
  // Handle an attached ezafe marker after a known heh-final head.
  if (w.length > 2 && w.endsWith('\u06cc') && !w.contains(hamzaAbove)) {
    final stem = w.substring(0, w.length - 1);
    if (ezafeHeads.contains(stem)) w = '$stem$hamzaAbove';
  }

  // Handle the mi/nemi prefix plus a verb stem (guarded).
  if (!miExceptions.contains(w)) {
    for (final prefix in ['\u0646\u0645\u06cc', '\u0645\u06cc']) {
      if (w.startsWith(prefix) &&
          w.length > prefix.length + 1 &&
          !w.contains(zwnj)) {
        final rest = w.substring(prefix.length);
        final stemmed = _stemFix.containsKey(rest)
            ? _stemFix[rest]
            : (verbStemStarts.any((s) => rest.startsWith(s)) ? rest : null);
        if (stemmed != null) w = '$prefix$zwnj$stemmed';
        break;
      }
    }
  }
  // Correct a stem inside an existing ZWNJ-separated form.
  final parts = w.split(zwnj);
  if (parts.length == 2 && (parts[0] == '\u0645\u06cc' || parts[0] == '\u0646\u0645\u06cc')) {
    final stem = _stemFix[parts[1]];
    if (stem != null) w = '${parts[0]}$zwnj$stem';
  }

  // Handle superlative and comparative suffixes.
  if (!fusedComparatives.contains(w) && !w.contains(zwnj)) {
    if (w.endsWith('\u062a\u0631\u06cc\u0646') && w.length > 5) {
      w = _splitBefore(w, '\u062a\u0631\u06cc\u0646');
    } else if (w.endsWith('\u062a\u0631') && w.length > 4) {
      w = _splitBefore(w, '\u062a\u0631');
    }
  }

  // Handle an attached plural suffix.
  if (!haExceptions.contains(w) &&
      w.endsWith('\u0647\u0627') &&
      w.length > 3 &&
      !w.contains(zwnj)) {
    w = _splitBefore(w, '\u0647\u0627');
  }

  // Handle past-perfect endings after heh-final stems.
  if (!w.contains(zwnj)) {
    for (final ending in ['\u0627\u0633\u062a', '\u0627\u06cc\u0645', '\u0627\u06cc\u062f', '\u0627\u0646\u062f', '\u0627\u0645', '\u0627\u06cc']) {
      if (w.endsWith(ending)) {
        final stem = w.substring(0, w.length - ending.length);
        if (stem.endsWith('\u0647') && stem.length >= 3) {
          w = '$stem$zwnj$ending';
        }
        break;
      }
    }
  }

  // Handle possessive clitics after known heh- or yeh-final stems.
  if (!w.contains(zwnj)) {
    for (final c in clitics) {
      if (w.endsWith(c) && w.length > c.length + 2) {
        final stem = w.substring(0, w.length - c.length);
        if (cliticStems.contains(stem)) {
          w = '$stem$zwnj$c';
          break;
        }
      }
    }
  }

  // Handle compounds with the past participle shode.
  if (w.endsWith('\u0634\u062f\u0647') && w.length - 3 >= 2 && !w.contains(zwnj)) {
    w = _splitBefore(w, '\u0634\u062f\u0647');
  }

  // Handle the bi- prefix before recognized stems.
  if (w.startsWith('\u0628\u06cc') && w.length > 4 && !w.contains(zwnj)) {
    final rest = w.substring(2);
    if (biStems.contains(rest)) w = '\u0628\u06cc$zwnj$rest';
  }

  // Dictionary: Arabic word → Persian equivalents. Replacement used to
  // require exactly ONE equivalent, so any word with two or more
  // equivalents for “event” (occurrence/incident) were never replaced. Now the
  // first single-word equivalent wins; phrasal ones stay suggestions.
  final eq = dictionary[w] ?? dictionary[word] ?? dictionary[normalizeLetters(word)];
  if (eq != null && eq.isNotEmpty) {
    final ranked = eq.asMap().entries.toList()
      ..sort((a, b) {
        final scoreA = learnedPairs[correctionLearningKey(
              word, leftContext, rightContext, a.value)] ??
            0;
        final scoreB = learnedPairs[correctionLearningKey(
              word, leftContext, rightContext, b.value)] ??
            0;
        final byScore = scoreB.compareTo(scoreA);
        return byScore != 0 ? byScore : a.key.compareTo(b.key);
      });
    suggestions.addAll(ranked.map((entry) => entry.value));
    if (replaceArabic) {
      final candidates = ranked
          .where((entry) =>
              !entry.value.contains(' ') && !entry.value.contains('\u060c'))
          .toList();
      final preferred = candidates.isEmpty ? '' : candidates.first.value;
      if (preferred.isNotEmpty && preferred != w) w = preferred;
    }
  }
  return WordFix(w, suggestions);
}

/// Correct a full [text]: word fixes, plural-suffix merging, ezafe, and spacing.
String correctText(
  String text, {
  Map<String, List<String>> dictionary = const {},
  bool replaceArabic = true,
  Map<String, int> learnedPairs = const {},
}) {
  var t = normalizeLetters(text);
  // In a time question, the phrase “what hour” means “when”.
  t = t.replaceAll(RegExp('\u0633\u0627\u0639\u062a\\s+\u0686\u0646\u062f'), '\u0686\u0647 \u0632\u0645\u0627\u0646\u06cc');
  t = t.replaceAllMapped(
    RegExp('\\s+([\u060c.\u061f!\u061b:])'),
    (m) => m.group(1)!,
  );
  final tokens = t.split(' ');
  final out = <String>[];
  for (var i = 0; i < tokens.length; i++) {
    var tok = tokens[i];
    if (tok.isEmpty) continue;
    if ((tok == '\u0647\u0627' || tok == '\u0647\u0627\u06cc' || tok == '\u0647\u0627\u06cc\u06cc') && out.isNotEmpty) {
      out[out.length - 1] = '${out.last}$zwnj$tok';
      continue;
    }

    // Keep punctuation outside the dictionary lookup.
    var punct = '';
    while (tok.length > 1 && '\u060c.\u061f!\u061b:'.contains(tok[tok.length - 1])) {
      punct = tok[tok.length - 1] + punct;
      tok = tok.substring(0, tok.length - 1);
    }

    final leftContext = i > 0
        ? tokens[i - 1].replaceAll(RegExp('[\u060c.\u061f!\u061b:]+$'), '')
        : '';
    final rightContext = i + 1 < tokens.length
        ? tokens[i + 1].replaceAll(RegExp('^[\u060c.\u061f!\u061b:]+|[\u060c.\u061f!\u061b:]+$'), '')
        : '';
    final fix = correctWord(
      tok,
      dictionary: dictionary,
      replaceArabic: replaceArabic,
      learnedPairs: learnedPairs,
      leftContext: leftContext,
      rightContext: rightContext,
    );
    tok = fix.fixed + punct;

    if (out.isNotEmpty) {
      final prev = out.last;
      final prevBare = prev.replaceAll(hamzaAbove, '');
      if (prev.endsWith('\u0647') &&
          ezafeHeads.contains(prevBare) &&
          tok.length >= 2) {
        out[out.length - 1] = '$prev$hamzaAbove';
      }
    }
    out.add(tok);
  }
  return out.join(' ');
}
), '')
        : '';
    final rightContext = i + 1 < tokens.length
        ? tokens[i + 1].replaceAll(RegExp(r'^[\u060c.\u061f!\u061b:]+|[\u060c.\u061f!\u061b:]+$'), '')
        : '';
    final fix = correctWord(
      tok,
      dictionary: dictionary,
      replaceArabic: replaceArabic,
      learnedPairs: learnedPairs,
      leftContext: leftContext,
      rightContext: rightContext,
    );
    tok = fix.fixed + punct;

    if (out.isNotEmpty) {
      final prev = out.last;
      final prevBare = prev.replaceAll(hamzaAbove, '');
      if (prev.endsWith('\u0647') &&
          ezafeHeads.contains(prevBare) &&
          tok.length >= 2) {
        out[out.length - 1] = '$prev$hamzaAbove';
      }
    }
    out.add(tok);
  }
  return out.join(' ');
}
), '')
        : '';
    final fix = correctWord(
      tok,
      dictionary: dictionary,
      replaceArabic: replaceArabic,
      learnedPairs: learnedPairs,
      leftContext: leftContext,
      rightContext: rightContext,
    );
    tok = fix.fixed + punct;

    if (out.isNotEmpty) {
      final prev = out.last;
      final prevBare = prev.replaceAll(hamzaAbove, '');
      if (prev.endsWith('\u0647') &&
          ezafeHeads.contains(prevBare) &&
          tok.length >= 2) {
        out[out.length - 1] = '$prev$hamzaAbove';
      }
    }
    out.add(tok);
  }
  return out.join(' ');
}
), '')
        : '';
    final rightContext = i + 1 < tokens.length
        ? tokens[i + 1].replaceAll(RegExp(r'^[\u060c.\u061f!\u061b:]+|[\u060c.\u061f!\u061b:]+$'), '')
        : '';
    final fix = correctWord(
      tok,
      dictionary: dictionary,
      replaceArabic: replaceArabic,
      learnedPairs: learnedPairs,
      leftContext: leftContext,
      rightContext: rightContext,
    );
    tok = fix.fixed + punct;

    if (out.isNotEmpty) {
      final prev = out.last;
      final prevBare = prev.replaceAll(hamzaAbove, '');
      if (prev.endsWith('\u0647') &&
          ezafeHeads.contains(prevBare) &&
          tok.length >= 2) {
        out[out.length - 1] = '$prev$hamzaAbove';
      }
    }
    out.add(tok);
  }
  return out.join(' ');
}

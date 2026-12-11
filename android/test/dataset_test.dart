import 'package:flutter_test/flutter_test.dart';
import 'package:souren/data/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled dictionary matches the canonical 586-word source', () async {
    final dictionary = await Dictionary.load();

    expect(dictionary.entries, hasLength(586));
    expect(dictionary.pairCount, 586);
    expect(dictionary.entries.every((entry) => entry.level >= 1 && entry.level <= 100), isTrue);
    expect(dictionary.entries.map((entry) => entry.ar).toSet(), hasLength(586));

    final byWord = {for (final entry in dictionary.entries) entry.ar: entry};
    expect(byWord['\u0643\u062a\u0627\u0628']?.fa, ['\u06a9\u062a\u0627\u0628', '\u062f\u0641\u062a\u0631']);
    expect(byWord['\u0645\u062f\u0631\u0633\u0629']?.fa, ['\u0645\u062f\u0631\u0633\u0647', '\u0622\u0645\u0648\u0632\u0634\u06af\u0627\u0647']);
    expect(byWord['\u0637\u0627\u0644\u0628']?.fa, ['\u062f\u0627\u0646\u0634‌\u0622\u0645\u0648\u0632', '\u0645\u062d\u0635\u0644', '\u0637\u0644\u0628‌\u06a9\u0646\u0646\u062f\u0647']);
    expect(byWord['\u0645\u0639\u0644\u0645']?.fa, ['\u0645\u0639\u0644\u0645', '\u0622\u0645\u0648\u0632\u06af\u0627\u0631']);
    expect(byWord['\u0633\u0644\u0627\u0645']?.fa, ['\u0633\u0644\u0627\u0645', '\u062f\u0631\u0648\u062f', '\u0635\u0644\u062d']);
    expect(byWord['\u0637\u06cc\u0627\u0631\u0647']?.fa, ['\u0647\u0648\u0627\u067e\u06cc\u0645\u0627']);
    expect(byWord['\u0634\u064a\u0621']?.fa, ['\u0686\u06cc\u0632']);
    expect(byWord['\u0623\u0628']?.fa, ['\u067e\u062f\u0631']);
    expect(byWord['\u0623\u0645']?.fa, ['\u0645\u0627\u062f\u0631']);
    expect(byWord['\u0628\u064a\u062a']?.fa, ['\u062e\u0627\u0646\u0647']);
    expect(byWord['\u0648\u0642\u062a']?.fa, ['\u0647\u0646\u06af\u0627\u0645', '\u06af\u0627\u0647']);
    expect(byWord['\u062d\u0631\u06a9\u062a']?.fa, ['\u062c\u0646\u0628\u0634']);
    expect(byWord['\u0643\u062a\u0627\u0628']?.concept, isNotEmpty);
  });

  test('every Arabic entry has a real, non-placeholder Persian equivalent', () async {
    final dictionary = await Dictionary.load();
    final placeholder = RegExp(
      '\u0628\u0631\u0627\u0628\u0631 \u0641\u0627\u0631\u0633\u06cc \u062b\u0628\u062a \u0646\u0634\u062f\u0647|\u062b\u0628\u062a \u0646\u0634\u062f\u0647|\u0646\u0627\u0645\u0634\u062e\u0635|\u0646\u0627\u0645\u0648\u062c\u0648\u062f|placeholder',
      caseSensitive: false,
    );

    expect(dictionary.entries, isNotEmpty);
    expect(
      dictionary.entries.every(
        (entry) => entry.fa.isNotEmpty &&
            entry.fa.every(
              (meaning) =>
                  meaning.trim().isNotEmpty && !placeholder.hasMatch(meaning),
            ),
      ),
      isTrue,
    );
  });
}

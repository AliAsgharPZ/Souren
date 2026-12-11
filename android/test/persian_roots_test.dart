import 'package:flutter_test/flutter_test.dart';
import 'package:souren/data/store.dart';
import 'package:souren/data/persian_roots.dart';

void main() {
  test('Persian morphology index is built from Persian equivalents only', () {
    const dictionary = Dictionary([
      Entry('\u0645\u062f\u062e\u0644\u06f1', ['\u06a9\u062a\u0627\u0628‌\u0647\u0627', '\u062f\u0627\u0646\u0634']),
      Entry('\u0645\u062f\u062e\u0644\u06f2', ['\u06a9\u062a\u0627\u0628', '\u0622\u06af\u0627\u0647\u06cc']),
    ], 1, false);

    final rows = PersianRoots.index(dictionary);
    expect(rows.map((e) => e.word), ['\u06a9\u062a\u0627\u0628\u0647\u0627']);
    expect(rows.single.base, '\u06a9\u062a\u0627\u0628');
    expect(PersianRoots.baseOf('\u062f\u0627\u0646\u0634'), '\u062f\u0627\u0646\u0634');
    expect(rows.any((e) => e.word == '\u062f\u0627\u0646\u0634' || e.word == '\u0622\u06af\u0627\u0647\u06cc'), isFalse);
  });

  test('Persian search finds both a word and its structural base', () {
    const dictionary = Dictionary([
      Entry('\u0648\u0627\u0698\u0647\u06f1', ['\u06a9\u062a\u0627\u0628‌\u0647\u0627']),
      Entry('\u0648\u0627\u0698\u0647\u06f2', ['\u06a9\u062a\u0627\u0628']),
    ], 1, false);
    final rows = PersianRoots.index(dictionary);
    final matches = PersianRoots.search(rows, '\u06a9\u062a\u0627\u0628');
    expect(matches.length, 1);
    expect(matches.single.word, '\u06a9\u062a\u0627\u0628\u0647\u0627');
  });
}

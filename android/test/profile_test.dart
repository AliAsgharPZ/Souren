import 'package:flutter_test/flutter_test.dart';
import 'package:souren/data/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('profile score & levels', () {
    test('score weights', () {
      expect(
          profileScore(
              favorites: 2, likes: 3, learnedWords: 4, corrections: 5),
          2 * 3 + 3 * 2 + 4 * 2 + 5);
    });
    test('levels by threshold', () {
      expect(levelFor(0), '\u062a\u0627\u0632\u0647‌\u0648\u0627\u0631\u062f');
      expect(levelFor(24), '\u062a\u0627\u0632\u0647‌\u0648\u0627\u0631\u062f');
      expect(levelFor(25), '\u0648\u0627\u0698\u0647‌\u062c\u0648');
      expect(levelFor(80), '\u0648\u0627\u0698\u0647‌\u0622\u0645\u0648\u0632');
      expect(levelFor(160), '\u062f\u0631\u0633\u062a‌\u0646\u0648\u06cc\u0633');
      expect(levelFor(999), '\u0627\u0633\u062a\u0627\u062f \u0648\u0627\u0698\u0647');
      expect(nextLevelAt(0), 25);
      expect(nextLevelAt(299), 300);
      expect(nextLevelAt(300), isNull);
    });
    test('badges', () {
      expect(
          badgeEarned('member',
              loggedIn: false,
              favorites: 0,
              likes: 0,
              corrections: 0,
              score: 0),
          isFalse);
      expect(
          badgeEarned('member',
              loggedIn: true,
              favorites: 0,
              likes: 0,
              corrections: 0,
              score: 0),
          isTrue);
      expect(
          badgeEarned('firstLike',
              loggedIn: false,
              favorites: 0,
              likes: 1,
              corrections: 0,
              score: 2),
          isTrue);
      expect(
          badgeEarned('tenBookmarks',
              loggedIn: false,
              favorites: 10,
              likes: 0,
              corrections: 0,
              score: 30),
          isTrue);
      expect(
          badgeEarned('threeHundred',
              loggedIn: false,
              favorites: 0,
              likes: 0,
              corrections: 0,
              score: 300),
          isTrue);
      expect(
          badgeEarned('liker',
              loggedIn: false,
              favorites: 0,
              likes: 10,
              corrections: 0,
              score: 20),
          isTrue);
      expect(
          badgeEarned('collector',
              loggedIn: false,
              favorites: 24,
              likes: 0,
              corrections: 0,
              score: 72),
          isFalse);
    });
  });

  group('categories integrity', () {
    test('every categorized word exists in the dataset, no duplicates',
        () async {
      final cats = await Categories.load();
      final dict = await Dictionary.load();
      final arSet = dict.entries.map((e) => e.ar).toSet();
      expect(cats.cats.length, greaterThanOrEqualTo(10));
      final seen = <String>{};
      for (final words in cats.cats.values) {
        for (final w in words) {
          expect(arSet.contains(w), isTrue, reason: '«$w» \u062f\u0631 \u062f\u06cc\u062a\u0627\u0633\u062a \u0646\u06cc\u0633\u062a');
          expect(seen.add(w), isTrue, reason: '«$w» \u062f\u0631 \u062f\u0648 \u062f\u0633\u062a\u0647 \u0622\u0645\u062f\u0647');
        }
      }
      // General = complement; non-empty and disjoint.
      final general = cats.inCategory(dict, Categories.generalId);
      expect(general, isNotEmpty);
      expect(general.any((e) => seen.contains(e.ar)), isFalse);
      // a known word lands in its category
      expect(cats.categoryOf('\u0637\u0628\u06cc\u0628'), 'health');
      expect(cats.categoryOf('\u062a\u062c\u0627\u0631\u062a'), 'money');
    });
  });
}

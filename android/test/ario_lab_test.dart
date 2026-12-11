import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:souren/ario_lab.dart';
import 'package:souren/data/ario_lab.dart';
import 'package:souren/data/store.dart';

void main() {
  group('Ario spaced review', () {
    final now = DateTime(2026, 11, 16, 9);

    test('new words are due immediately and a good answer schedules the next day', () {
      final state = ArioLabState();
      state.ensureWords(['\u0643\u062a\u0627\u0628', '\u0645\u062f\u0631\u0633\u0629'], now: now);

      expect(state.dueWordIds(['\u0643\u062a\u0627\u0628', '\u0645\u062f\u0631\u0633\u0629'], now: now), ['\u0643\u062a\u0627\u0628', '\u0645\u062f\u0631\u0633\u0629']);

      state.rateWord('\u0643\u062a\u0627\u0628', ArioReviewRating.good, now: now);

      expect(state.dueWordIds(['\u0643\u062a\u0627\u0628', '\u0645\u062f\u0631\u0633\u0629'], now: now), ['\u0645\u062f\u0631\u0633\u0629']);
      expect(
        state.dueWordIds(['\u0643\u062a\u0627\u0628'], now: now.add(const Duration(hours: 23))),
        isEmpty,
      );
      expect(
        state.dueWordIds(['\u0643\u062a\u0627\u0628'], now: now.add(const Duration(days: 1))),
        ['\u0643\u062a\u0627\u0628'],
      );
      expect(state.cards['\u0643\u062a\u0627\u0628']!.intervalMinutes, 1440);
      expect(state.cards['\u0643\u062a\u0627\u0628']!.repetitions, 1);
    });

    test('again schedules a short retry and tracks a lapse', () {
      final state = ArioLabState();
      state.ensureWords(['\u0642\u0644\u0645'], now: now);
      state.rateWord('\u0642\u0644\u0645', ArioReviewRating.again, now: now);

      final card = state.cards['\u0642\u0644\u0645']!;
      expect(card.intervalMinutes, 10);
      expect(card.lapses, 1);
      expect(card.repetitions, 0);
      expect(state.dueWordIds(['\u0642\u0644\u0645'], now: now), isEmpty);
      expect(
        state.dueWordIds(['\u0642\u0644\u0645'], now: now.add(const Duration(minutes: 10))),
        ['\u0642\u0644\u0645'],
      );
    });

    test('hard and easy ratings adjust the ease factor in opposite directions', () {
      final state = ArioLabState();
      state.ensureWords(['\u0628\u0627\u0628', '\u0628\u064a\u062a'], now: now);
      state.rateWord('\u0628\u0627\u0628', ArioReviewRating.hard, now: now);
      state.rateWord('\u0628\u064a\u062a', ArioReviewRating.easy, now: now);

      expect(state.cards['\u0628\u0627\u0628']!.easeFactor, lessThan(2.5));
      expect(state.cards['\u0628\u064a\u062a']!.easeFactor, greaterThan(2.5));
      expect(state.cards['\u0628\u0627\u0628']!.intervalMinutes, 720);
      expect(state.cards['\u0628\u064a\u062a']!.intervalMinutes, 5760);
    });

    test('review schedules and laboratory counters survive JSON round-trip', () {
      final state = ArioLabState();
      state.ensureWords(['\u0646\u0648\u0631'], now: now);
      state.rateWord('\u0646\u0648\u0631', ArioReviewRating.easy, now: now);
      state.recordQuiz(answers: 10, correct: 7, mixed: false);
      state.recordQuiz(answers: 12, correct: 9, mixed: true);
      state.recordQuiz(answers: 12, correct: 8, mixed: true);
      state.recordFlashcardReview();
      state.recordExplorerSearch();

      final restored = ArioLabState.fromJson(state.toJson());

      expect(restored.cards['\u0646\u0648\u0631']!.dueAt, state.cards['\u0646\u0648\u0631']!.dueAt);
      expect(restored.cards['\u0646\u0648\u0631']!.reviews, 1);
      expect(restored.freePracticeSessions, 1);
      expect(restored.mixedChallengeAttempts, 2);
      expect(restored.bestMixedScore, 75);
      expect(restored.flashcardsReviewed, 1);
      expect(restored.explorerSearches, 1);
    });

    test('malformed saved state falls back safely', () {
      final state = ArioLabState.fromJson({
        'cards': {'broken': 'not a card'},
        'bestMixedScore': 900,
        'freePracticeSessions': -4,
      });

      expect(state.cards['broken']!.wordId, 'broken');
      expect(state.bestMixedScore, 100);
      expect(state.freePracticeSessions, 0);
    });
  });

  testWidgets('free practice completes a local round and reports its answers', (tester) async {
    final entries = [
      const Entry('\u0643\u062a\u0627\u0628', ['\u06a9\u062a\u0627\u0628']),
      const Entry('\u0645\u062f\u0631\u0633\u0629', ['\u0645\u062f\u0631\u0633\u0647']),
      const Entry('\u0642\u0644\u0645', ['\u0642\u0644\u0645']),
    ];
    var answered = 0;
    var finishedAnswers = 0;
    var finishedCorrect = -1;
    var mixed = true;

    await tester.pumpWidget(MaterialApp(
      home: ArioLabQuizPage(
        entries: entries,
        title: '\u062a\u0645\u0631\u06cc\u0646 \u0622\u0632\u0627\u062f \u0648\u0627\u0698\u06af\u0627\u0646',
        onAnswered: (_, __) => answered++,
        onFinished: (answers, correct, isMixed) async {
          finishedAnswers = answers;
          finishedCorrect = correct;
          mixed = isMixed;
        },
        backgroundColor: Colors.white,
        cardColor: const Color(0xffeeeeee),
        pillColor: const Color(0xffdddddd),
        textColor: Colors.black,
        mutedColor: Colors.grey,
        selectedColor: Colors.blue,
        accentColor: Colors.red,
        dividerColor: Colors.black12,
      ),
    ));

    await tester.tap(find.text('\u0634\u0631\u0648\u0639 \u062a\u0645\u0631\u06cc\u0646'));
    await tester.pumpAndSettle();

    for (var index = 0; index < entries.length; index++) {
      await tester.tap(find.byType(OutlinedButton).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(index + 1 == entries.length ? '\u062f\u06cc\u062f\u0646 \u0646\u062a\u06cc\u062c\u0647' : '\u067e\u0631\u0633\u0634 \u0628\u0639\u062f\u06cc'));
      await tester.pumpAndSettle();
    }

    expect(answered, entries.length);
    expect(finishedAnswers, entries.length);
    expect(finishedCorrect, inInclusiveRange(0, entries.length));
    expect(mixed, isFalse);
    expect(find.text('\u0646\u062a\u06cc\u062c\u0647\u0654 \u062f\u0648\u0631'), findsOneWidget);
  });

  testWidgets('smart review reveals the local card and applies the selected rating', (tester) async {
    final now = DateTime.now();
    final state = ArioLabState()..ensureWords(['\u0643\u062a\u0627\u0628'], now: now);
    ArioReviewRating? selectedRating;

    await tester.pumpWidget(MaterialApp(
      home: ArioLabReviewPage(
        entries: const [Entry('\u0643\u062a\u0627\u0628', ['\u06a9\u062a\u0627\u0628'], concept: '\u0645\u062c\u0645\u0648\u0639\u0647‌\u0627\u06cc \u0627\u0632 \u0628\u0631\u06af\u0647‌\u0647\u0627\u06cc \u0646\u0648\u0634\u062a\u0647‌\u0634\u062f\u0647.')],
        reviewState: state,
        onRated: (wordId, rating) async {
          expect(wordId, '\u0643\u062a\u0627\u0628');
          selectedRating = rating;
          state.rateWord(wordId, rating, now: now);
        },
        backgroundColor: Colors.white,
        cardColor: const Color(0xffeeeeee),
        textColor: Colors.black,
        mutedColor: Colors.grey,
        selectedColor: Colors.blue,
        accentColor: Colors.red,
        dividerColor: Colors.black12,
      ),
    ));

    expect(find.text('\u0643\u062a\u0627\u0628'), findsOneWidget);
    expect(find.text('\u06a9\u062a\u0627\u0628'), findsNothing);
    await tester.tap(find.text('\u0646\u0645\u0627\u06cc\u0634 \u067e\u0627\u0633\u062e'));
    await tester.pumpAndSettle();
    expect(find.text('\u06a9\u062a\u0627\u0628'), findsOneWidget);

    await tester.tap(find.text('\u062e\u0648\u0628'));
    await tester.pumpAndSettle();

    expect(selectedRating, ArioReviewRating.good);
    expect(find.text('\u0645\u0631\u0648\u0631 \u0627\u06cc\u0646 \u0646\u0648\u0628\u062a \u062a\u0645\u0627\u0645 \u0634\u062f.'), findsOneWidget);
  });
}

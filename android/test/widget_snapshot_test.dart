import 'package:flutter_test/flutter_test.dart';
import 'package:souren/data/ario_gamification.dart';
import 'package:souren/data/ario_lab.dart';
import 'package:souren/data/widget_snapshot.dart';

void main() {
  group('Souren Android widget snapshot', () {
    final date = DateTime(2026, 11, 16, 12);

    test('builds a stable offline word of the day and lesson shortcut', () {
      final game = ArioGamificationState();
      final snapshot = SourenWidgetSnapshot.build(
        words: const [
          (arabic: '\u0643\u062a\u0627\u0628', meaning: '\u06a9\u062a\u0627\u0628'),
          (arabic: '\u0642\u0644\u0645', meaning: '\u0642\u0644\u0645'),
        ],
        nextLesson: 2,
        nextLessonTitle: '\u0636\u0645\u06cc\u0631\u0647\u0627',
        completedLessons: 2,
        lessonCount: 10,
        bestAnswerStreak: 0,
        knownWords: {},
        reviewWords: {},
        game: game,
        lab: ArioLabState(),
        theme: 'light',
        now: date,
      ).toJson();

      final index = (date.year * 372 + date.month * 31 + date.day) % 2;
      expect(snapshot['wordDayArabic'], index == 0 ? '\u0643\u062a\u0627\u0628' : '\u0642\u0644\u0645');
      expect(snapshot['continueLessonNumber'], 3);
      expect(snapshot['continueLessonTitle'], '\u0636\u0645\u06cc\u0631\u0647\u0627');
      expect(snapshot['lessonProgress'], 20);
      expect(snapshot['theme'], 'light');
    });

    test('uses the due smart-review card as the flashcard widget content', () {
      final lab = ArioLabState();
      lab.ensureWords(['\u0642\u0644\u0645', '\u0643\u062a\u0627\u0628'], now: date.subtract(const Duration(days: 1)));
      lab.rateWord('\u0642\u0644\u0645', ArioReviewRating.good, now: date);
      final snapshot = SourenWidgetSnapshot.build(
        words: const [
          (arabic: '\u0642\u0644\u0645', meaning: '\u0646\u0648\u0634\u062a‌\u0627\u0641\u0632\u0627\u0631'),
          (arabic: '\u0643\u062a\u0627\u0628', meaning: '\u06a9\u062a\u0627\u0628'),
        ],
        nextLesson: 0,
        nextLessonTitle: '\u0622\u063a\u0627\u0632',
        completedLessons: 0,
        lessonCount: 10,
        bestAnswerStreak: 0,
        knownWords: {'\u0642\u0644\u0645'},
        reviewWords: {'\u0642\u0644\u0645', '\u0643\u062a\u0627\u0628'},
        game: ArioGamificationState(),
        lab: lab,
        theme: 'dark',
        now: date,
      ).toJson();

      expect(snapshot['reviewDueCount'], 1);
      expect(snapshot['flashcardArabic'], '\u0643\u062a\u0627\u0628');
      expect(snapshot['flashcardMeaning'], '\u06a9\u062a\u0627\u0628');
      expect(snapshot['theme'], 'dark');
    });

    test('derives daily goal, streak, weekly report and active offline event', () {
      final game = ArioGamificationState();
      final streakDate = DateTime(2026, 11, 17, 12);
      game.recordActivity(streakDate.subtract(const Duration(days: 1)), answers: 2, correctAnswers: 2);
      game.recordActivity(streakDate, lessons: 1, answers: 5, correctAnswers: 4);
      game.refreshAchievements(knownWords: 50, completedLessons: 1);
      final snapshot = SourenWidgetSnapshot.build(
        words: const [(arabic: '\u0646\u0648\u0631', meaning: '\u0631\u0648\u0634\u0646\u0627\u06cc\u06cc')],
        nextLesson: 0,
        nextLessonTitle: '\u0622\u063a\u0627\u0632',
        completedLessons: 1,
        lessonCount: 4,
        bestAnswerStreak: 9,
        knownWords: {},
        reviewWords: {},
        game: game,
        lab: ArioLabState(),
        theme: 'dark',
        now: streakDate,
      ).toJson();

      expect(snapshot['dailyGoalProgress'], 2);
      expect(snapshot['dailyGoalTarget'], 3);
      expect(snapshot['currentStreak'], 2);
      expect(snapshot['bestStreak'], 2);
      expect(snapshot['bestAnswerStreak'], 9);
      expect(snapshot['achievementCount'], greaterThan(0));
      expect(snapshot['weeklyActiveDays'], 2);
      expect(snapshot['weeklyLessons'], 1);
      expect(snapshot['weeklyAnswers'], 7);
      expect(snapshot['weeklyCorrectAnswers'], 6);
      expect(snapshot['eventTitle'], isNotEmpty);
      expect(snapshot['eventTarget'], greaterThan(0));
      expect(snapshot['eventPercent'], inInclusiveRange(0.0, 1.0));
    });

    test('handles an empty dictionary without invalid widget content', () {
      final snapshot = SourenWidgetSnapshot.build(
        words: const [],
        nextLesson: 0,
        nextLessonTitle: '\u0647\u0646\u0648\u0632 \u062f\u0631\u0633\u06cc \u0645\u0648\u062c\u0648\u062f \u0646\u06cc\u0633\u062a',
        completedLessons: 0,
        lessonCount: 0,
        bestAnswerStreak: 0,
        knownWords: {},
        reviewWords: {},
        game: ArioGamificationState(),
        lab: ArioLabState(),
        theme: 'light',
        now: date,
      ).toJson();

      expect(snapshot['wordDayArabic'], '');
      expect(snapshot['flashcardArabic'], '');
      expect(snapshot['lessonProgress'], 0);
      expect(snapshot['dailyGoalTarget'], 3);
    });
  });
}

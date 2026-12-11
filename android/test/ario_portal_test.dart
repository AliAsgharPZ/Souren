import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:souren/data/store.dart';
import 'package:souren/main.dart';

void main() {
  testWidgets('Ario speed challenge starts, scores, and finishes a timed round', (tester) async {
    var bestStreak = 0;
    await tester.pumpWidget(MaterialApp(
      home: ArioSpeedChallengePage(
        entries: const [
          Entry('\u0643\u062a\u0627\u0628', ['\u06a9\u062a\u0627\u0628']),
          Entry('\u0642\u0644\u0645', ['\u062e\u0648\u062f\u06a9\u0627\u0631']),
          Entry('\u0628\u064a\u062a', ['\u062e\u0627\u0646\u0647']),
          Entry('\u0645\u0627\u0621', ['\u0622\u0628']),
        ],
        onBestStreak: (value) => bestStreak = value,
      ),
    ));

    expect(find.text('\u0646\u0628\u0631\u062f \u0633\u0631\u0639\u062a\u06cc'), findsOneWidget);
    await tester.tap(find.text('\u0634\u0631\u0648\u0639 \u0646\u0628\u0631\u062f'));
    await tester.pump();
    expect(find.text('\u0645\u0639\u0646\u06cc \u062f\u0631\u0633\u062a \u0627\u06cc\u0646 \u0648\u0627\u0698\u0647 \u06a9\u062f\u0627\u0645 \u0627\u0633\u062a\u061f'), findsOneWidget);

    await tester.tap(find.text('\u06a9\u062a\u0627\u0628'));
    await tester.pump();
    expect(find.text('\u062f\u0631\u0633\u062a \u0628\u0648\u062f!'), findsOneWidget);
    expect(bestStreak, 1);

    await tester.pump(const Duration(seconds: 30));
    expect(find.text('\u067e\u0627\u06cc\u0627\u0646 \u0646\u0628\u0631\u062f'), findsOneWidget);
    expect(find.text('\u0627\u0645\u062a\u06cc\u0627\u0632: \u06f1'), findsOneWidget);
  });

  testWidgets('Ghost Battle records its completed run', (tester) async {
    var recordedScore = -1;
    await tester.pumpWidget(MaterialApp(
      home: ArioSpeedChallengePage(
        entries: const [
          Entry('\u0643\u062a\u0627\u0628', ['\u06a9\u062a\u0627\u0628']),
          Entry('\u0642\u0644\u0645', ['\u062e\u0648\u062f\u06a9\u0627\u0631']),
          Entry('\u0628\u064a\u062a', ['\u062e\u0627\u0646\u0647']),
          Entry('\u0645\u0627\u0621', ['\u0622\u0628']),
        ],
        mode: ArioChallengeMode.ghostBattle,
        initialBattleTrack: const [1, 2, 3, 4],
        onBattleCompleted: (track) => recordedScore = track.last,
      ),
    ));

    expect(find.text('\u0646\u0628\u0631\u062f \u0634\u0628\u062d'), findsOneWidget);
    expect(find.text('\u0631\u06a9\u0648\u0631\u062f \u0642\u0628\u0644\u06cc \u062e\u0648\u062f\u062a: \u06f4'), findsOneWidget);
    await tester.tap(find.text('\u0634\u0631\u0648\u0639 \u0646\u0628\u0631\u062f \u0634\u0628\u062d'));
    await tester.pump();
    await tester.tap(find.text('\u06a9\u062a\u0627\u0628'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 30));

    expect(find.text('\u067e\u0627\u06cc\u0627\u0646 \u0646\u0628\u0631\u062f \u0634\u0628\u062d'), findsOneWidget);
    expect(find.text('\u0627\u0645\u062a\u06cc\u0627\u0632: \u06f1'), findsOneWidget);
    expect(recordedScore, 1);
  });

  testWidgets('Ghost Battle compares each answer with the saved personal run', (tester) async {
    List<int>? savedTrack;
    await tester.pumpWidget(MaterialApp(
      home: ArioSpeedChallengePage(
        entries: const [
          Entry('\u0643\u062a\u0627\u0628', ['\u06a9\u062a\u0627\u0628']),
          Entry('\u0642\u0644\u0645', ['\u062e\u0648\u062f\u06a9\u0627\u0631']),
          Entry('\u0628\u064a\u062a', ['\u062e\u0627\u0646\u0647']),
          Entry('\u0645\u0627\u0621', ['\u0622\u0628']),
        ],
        mode: ArioChallengeMode.ghostBattle,
        initialBattleTrack: const [1, 2, 3],
        onBattleCompleted: (track) => savedTrack = track,
      ),
    ));

    expect(find.text('\u0646\u0628\u0631\u062f \u0634\u0628\u062d'), findsOneWidget);
    expect(find.text('\u0631\u06a9\u0648\u0631\u062f \u0642\u0628\u0644\u06cc \u062e\u0648\u062f\u062a: \u06f3'), findsOneWidget);
    expect(find.textContaining('\u062f\u0631 \u06f3\u06f0 \u062b\u0627\u0646\u06cc\u0647 \u067e\u0627\u0633\u062e \u0628\u062f\u0647 \u0648 \u0646\u062a\u06cc\u062c\u0647\u0654 \u0647\u0631 \u067e\u0631\u0633\u0634 \u0631\u0627 \u0628\u0627 \u0647\u0645\u0627\u0646 \u0628\u062e\u0634 \u0627\u0632 \u0628\u0647\u062a\u0631\u06cc\u0646 \u0627\u062c\u0631\u0627\u06cc \u0642\u0628\u0644\u06cc \u062e\u0648\u062f\u062a \u0645\u0642\u0627\u06cc\u0633\u0647 \u06a9\u0646.'), findsOneWidget);
    await tester.tap(find.text('\u0634\u0631\u0648\u0639 \u0646\u0628\u0631\u062f \u0634\u0628\u062d'));
    await tester.pump();
    expect(find.text('\u0631\u06a9\u0648\u0631\u062f \u0642\u0628\u0644\u06cc \u062f\u0631 \u0627\u06cc\u0646 \u067e\u0631\u0633\u0634: \u06f1'), findsOneWidget);

    await tester.tap(find.text('\u06a9\u062a\u0627\u0628'));
    await tester.pump();
    await tester.ensureVisible(find.text('\u0633\u0624\u0627\u0644 \u0628\u0639\u062f\u06cc'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u0633\u0624\u0627\u0644 \u0628\u0639\u062f\u06cc'));
    await tester.pumpAndSettle();
    expect(find.text('\u0631\u06a9\u0648\u0631\u062f \u0642\u0628\u0644\u06cc \u062f\u0631 \u0627\u06cc\u0646 \u067e\u0631\u0633\u0634: \u06f2'), findsOneWidget);

    await tester.pump(const Duration(seconds: 30));
    expect(find.text('\u067e\u0627\u06cc\u0627\u0646 \u0646\u0628\u0631\u062f \u0634\u0628\u062d'), findsOneWidget);
    expect(savedTrack, [1]);
    expect(find.text('\u0627\u06cc\u0646 \u0627\u062c\u0631\u0627 \u0628\u0627 \u0631\u06a9\u0648\u0631\u062f \u0642\u0628\u0644\u06cc \u062e\u0648\u062f\u062a \u0645\u0642\u0627\u06cc\u0633\u0647 \u0634\u062f.'), findsOneWidget);
    expect(find.text('\u067e\u0627\u062f\u0627\u0634 \u0627\u06cc\u0646 \u0646\u0628\u0631\u062f: \u06f2\u06f0 \u0627\u0645\u062a\u06cc\u0627\u0632 \u0648 \u06f1\u06f0 \u0633\u06a9\u0647'), findsOneWidget);
  });

}

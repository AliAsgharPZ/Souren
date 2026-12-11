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
          Entry('كتاب', ['کتاب']),
          Entry('قلم', ['خودکار']),
          Entry('بيت', ['خانه']),
          Entry('ماء', ['آب']),
        ],
        onBestStreak: (value) => bestStreak = value,
      ),
    ));

    expect(find.text('چالش سرعتی'), findsOneWidget);
    await tester.tap(find.text('شروع چالش'));
    await tester.pump();
    expect(find.text('معنی درست این واژه کدام است؟'), findsOneWidget);

    await tester.tap(find.text('کتاب'));
    await tester.pump();
    expect(find.text('درست بود!'), findsOneWidget);
    expect(bestStreak, 1);

    await tester.pump(const Duration(seconds: 30));
    expect(find.text('پایان چالش'), findsOneWidget);
    expect(find.text('امتیاز: ۱'), findsOneWidget);
  });

  testWidgets('Ghost Battle records its completed run', (tester) async {
    var recordedScore = -1;
    await tester.pumpWidget(MaterialApp(
      home: ArioSpeedChallengePage(
        entries: const [
          Entry('كتاب', ['کتاب']),
          Entry('قلم', ['خودکار']),
          Entry('بيت', ['خانه']),
          Entry('ماء', ['آب']),
        ],
        mode: ArioChallengeMode.ghostBattle,
        initialBattleTrack: const [1, 2, 3, 4],
        onBattleCompleted: (track) => recordedScore = track.last,
      ),
    ));

    expect(find.text('نبرد شبح'), findsOneWidget);
    expect(find.text('رکورد قبلی خودت: ۴'), findsOneWidget);
    await tester.tap(find.text('شروع نبرد شبح'));
    await tester.pump();
    await tester.tap(find.text('کتاب'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 30));

    expect(find.text('پایان نبرد شبح'), findsOneWidget);
    expect(find.text('امتیاز: ۱'), findsOneWidget);
    expect(recordedScore, 1);
  });

  testWidgets('Ghost Battle compares each answer with the saved personal run', (tester) async {
    List<int>? savedTrack;
    await tester.pumpWidget(MaterialApp(
      home: ArioSpeedChallengePage(
        entries: const [
          Entry('كتاب', ['کتاب']),
          Entry('قلم', ['خودکار']),
          Entry('بيت', ['خانه']),
          Entry('ماء', ['آب']),
        ],
        mode: ArioChallengeMode.ghostBattle,
        initialBattleTrack: const [1, 2, 3],
        onBattleCompleted: (track) => savedTrack = track,
      ),
    ));

    expect(find.text('نبرد شبح'), findsOneWidget);
    expect(find.text('رکورد قبلی خودت: ۳'), findsOneWidget);
    expect(find.textContaining('در ۳۰ ثانیه پاسخ بده و نتیجهٔ هر پرسش را با همان بخش از بهترین اجرای قبلی خودت مقایسه کن.'), findsOneWidget);
    await tester.tap(find.text('شروع نبرد شبح'));
    await tester.pump();
    expect(find.text('رکورد قبلی در این پرسش: ۱'), findsOneWidget);

    await tester.tap(find.text('کتاب'));
    await tester.pump();
    await tester.ensureVisible(find.text('سؤال بعدی'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('سؤال بعدی'));
    await tester.pumpAndSettle();
    expect(find.text('رکورد قبلی در این پرسش: ۲'), findsOneWidget);

    await tester.pump(const Duration(seconds: 30));
    expect(find.text('پایان نبرد شبح'), findsOneWidget);
    expect(savedTrack, [1]);
    expect(find.text('این اجرا با رکورد قبلی خودت مقایسه شد.'), findsOneWidget);
    expect(find.text('پاداش این نبرد: ۲۰ امتیاز و ۱۰ سکه'), findsOneWidget);
  });

}

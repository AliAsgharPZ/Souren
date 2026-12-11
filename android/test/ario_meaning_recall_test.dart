import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:souren/data/ario_curriculum.dart';
import 'package:souren/data/store.dart';
import 'package:souren/main.dart' as app;

void main() {
  testWidgets('meaning recall asks for the Arabic word matching its definition',
      (tester) async {
    var completed = false;
    final entries = [
      const Entry('\u0643\u062a\u0627\u0628', ['\u06a9\u062a\u0627\u0628'], concept: '\u0645\u062c\u0645\u0648\u0639\u0647‌\u0627\u06cc \u0627\u0632 \u0628\u0631\u06af\u0647‌\u0647\u0627\u06cc \u0646\u0648\u0634\u062a\u0647‌\u0634\u062f\u0647 \u06a9\u0647 \u0628\u0647 \u0647\u0645 \u0635\u062d\u0627\u0641\u06cc \u0634\u062f\u0647‌\u0627\u0646\u062f.'),
      const Entry('\u0645\u062f\u0631\u0633\u0629', ['\u0645\u062f\u0631\u0633\u0647'], concept: '\u0645\u062d\u0644\u06cc \u0628\u0631\u0627\u06cc \u0622\u0645\u0648\u0632\u0634 \u0648 \u06cc\u0627\u062f\u06af\u06cc\u0631\u06cc \u062f\u0627\u0646\u0634‌\u0622\u0645\u0648\u0632\u0627\u0646.'),
    ];

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () {
              Navigator.of(context).push<void>(MaterialPageRoute(
                builder: (_) => app.ArioLessonPage(
                  lesson: 1,
                  stageTitle: '\u0645\u0631\u062d\u0644\u0647\u0654 \u06cc\u06a9',
                  unitTitle: '\u0648\u0627\u062d\u062f \u06cc\u06a9',
                  words: [entries.first],
                  exercisePool: entries,
                  exercises: const [
                    ArioExercisePlan(
                      id: 'meaning-1',
                      type: 'meaning_recall',
                      entryId: '\u0643\u062a\u0627\u0628',
                    ),
                  ],
                  onComplete: () async => completed = true,
                ),
              ));
            },
            child: const Text('\u0634\u0631\u0648\u0639'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('\u0634\u0631\u0648\u0639'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u0646\u0645\u0627\u06cc\u0634 \u067e\u0627\u0633\u062e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u0631\u0641\u062a\u0646 \u0628\u0647 \u06cc\u0627\u062f\u0622\u0648\u0631\u06cc'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u0646\u0645\u0627\u06cc\u0634 \u067e\u0627\u0633\u062e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u06cc\u0627\u062f\u0645 \u0628\u0648\u062f'));
    await tester.pumpAndSettle();

    expect(find.text('\u0627\u06cc\u0646 \u062a\u0639\u0631\u06cc\u0641 \u0628\u0647 \u06a9\u062f\u0627\u0645 \u0648\u0627\u0698\u0647 \u0645\u0631\u0628\u0648\u0637 \u0627\u0633\u062a\u061f'), findsOneWidget);
    expect(find.text(entries.first.concept), findsOneWidget);
    expect(find.text('\u06a9\u062a\u0627\u0628'), findsNothing);
    expect(find.text('\u0643\u062a\u0627\u0628'), findsOneWidget);

    await tester.tap(find.text('\u0643\u062a\u0627\u0628'));
    await tester.pumpAndSettle();
    expect(find.text('\u067e\u0627\u0633\u062e \u062f\u0631\u0633\u062a \u0627\u0633\u062a.'), findsOneWidget);
    await tester.tap(find.text('\u067e\u0627\u06cc\u0627\u0646 \u062f\u0631\u0633'));
    await tester.pumpAndSettle();
    expect(completed, isTrue);
  });
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:souren/data/ario_curriculum.dart';
import 'package:souren/data/store.dart';
import 'package:souren/main.dart' as app;

void main() {
  testWidgets('Persian-to-Arabic recall accepts normalized typed Arabic and records progress',
      (tester) async {
    var completed = false;
    Set<String> reviewed = {};
    Set<String> missed = {};
    final words = [const Entry('\u0633\u0644\u0627\u0645', ['\u062f\u0631\u0648\u062f'])];
    final pool = [...words, const Entry('\u06a9\u062a\u0627\u0628', ['\u062f\u0641\u062a\u0631'])];

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              await Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => app.ArioLessonPage(
                    lesson: 1,
                    stageTitle: '\u0645\u0631\u062d\u0644\u0647\u0654 \u06cc\u06a9',
                    unitTitle: '\u0648\u0627\u062d\u062f \u06cc\u06a9',
                    words: words,
                    exercisePool: pool,
                    exercises: const [
                      ArioExercisePlan(
                        id: 'typed-recall',
                        type: 'persian_to_arabic_recall',
                        entryId: '\u0633\u0644\u0627\u0645',
                      ),
                    ],
                    onResult: (seen, wrong) async {
                      reviewed = {...seen};
                      missed = {...wrong};
                    },
                    onComplete: () async => completed = true,
                  ),
                ),
              );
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

    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), '\u0633\u064e\u0644\u0627\u0645');
    await tester.tap(find.text('\u0628\u0631\u0631\u0633\u06cc \u067e\u0627\u0633\u062e'));
    await tester.pumpAndSettle();
    expect(find.text('\u067e\u0627\u0633\u062e \u062f\u0631\u0633\u062a \u0627\u0633\u062a.'), findsOneWidget);

    await tester.tap(find.text('\u067e\u0627\u06cc\u0627\u0646 \u062f\u0631\u0633'));
    await tester.pumpAndSettle();
    expect(completed, isTrue);
    expect(reviewed, {'\u0633\u0644\u0627\u0645'});
    expect(missed, isEmpty);
  });
}

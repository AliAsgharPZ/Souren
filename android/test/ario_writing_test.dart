import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:souren/ario_writing.dart';
import 'package:souren/data/ario_curriculum.dart';

void main() {
  testWidgets('writing lesson runs learn, recall and practice in order and returns missed items',
      (tester) async {
    ArioWritingLessonResult? result;
    const lesson = ArioWritingLessonPlan(
      id: 'spelling-demo',
      title: '\u0627\u0645\u0644\u0627\u06cc \u062f\u0631\u0633\u062a',
      summary: '\u0622\u0645\u0648\u0632\u0634 \u0646\u0645\u0648\u0646\u0647 \u0628\u0631\u0627\u06cc \u0622\u0632\u0645\u0648\u0646 \u062c\u0631\u06cc\u0627\u0646 \u062f\u0631\u0633',
      sections: [
        ArioWritingSectionPlan(
          id: 'learn',
          title: '\u0622\u0645\u0648\u0632\u0634',
          type: 'learn',
          content: '\u0642\u0627\u0639\u062f\u0647\u0654 \u0627\u0645\u0644\u0627\u06cc\u06cc \u0631\u0627 \u0628\u0627 \u062f\u0642\u062a \u0628\u062e\u0648\u0627\u0646.',
          examples: ['\u0635\u062f\u0627', '\u0635\u0628\u0631'],
          exercises: [],
        ),
        ArioWritingSectionPlan(
          id: 'recall',
          title: '\u06cc\u0627\u062f\u0622\u0648\u0631\u06cc',
          type: 'recall',
          content: '\u0642\u0627\u0639\u062f\u0647 \u0631\u0627 \u0627\u0632 \u062d\u0627\u0641\u0638\u0647 \u0628\u0627\u0632\u06cc\u0627\u0628\u06cc \u06a9\u0646.',
          examples: [],
          exercises: [
            ArioWritingExercisePlan(
              id: 'recall-1',
              prompt: '\u0627\u0645\u0644\u0627\u06cc \u062f\u0631\u0633\u062a \u06a9\u062f\u0627\u0645 \u0627\u0633\u062a\u061f',
              options: ['\u0635\u062f\u0627', '\u0633\u062f\u0627', '\u062b\u062f\u0627'],
              answer: '\u0635\u062f\u0627',
              explanation: '\u0627\u06cc\u0646 \u0648\u0627\u0698\u0647 \u0628\u0627 \u0635 \u0646\u0648\u0634\u062a\u0647 \u0645\u06cc‌\u0634\u0648\u062f.',
            ),
            ArioWritingExercisePlan(
              id: 'recall-2',
              prompt: '\u06a9\u062f\u0627\u0645 \u0635\u0648\u0631\u062a \u0645\u0639\u06cc\u0627\u0631 \u0627\u0633\u062a\u061f',
              options: ['\u0635\u0628\u0631', '\u0633\u0628\u0631', '\u062b\u0628\u0631'],
              answer: '\u0635\u0628\u0631',
              explanation: '\u0627\u06cc\u0646 \u0648\u0627\u0698\u0647 \u0628\u0627 \u0635 \u0646\u0648\u0634\u062a\u0647 \u0645\u06cc‌\u0634\u0648\u062f.',
            ),
          ],
        ),
        ArioWritingSectionPlan(
          id: 'practice',
          title: '\u062a\u0645\u0631\u06cc\u0646',
          type: 'practice',
          content: '\u0642\u0627\u0639\u062f\u0647 \u0631\u0627 \u062f\u0631 \u062c\u0645\u0644\u0647 \u0628\u0647 \u06a9\u0627\u0631 \u0628\u0628\u0631.',
          examples: [],
          exercises: [
            ArioWritingExercisePlan(
              id: 'practice-1',
              prompt: '\u0648\u0627\u0698\u0647\u0654 \u062f\u0631\u0633\u062a \u0631\u0627 \u0627\u0646\u062a\u062e\u0627\u0628 \u06a9\u0646.',
              options: ['\u0636\u0631\u0648\u0631\u06cc', '\u0632\u0631\u0648\u0631\u06cc', '\u0630\u0631\u0648\u0631\u06cc'],
              answer: '\u0636\u0631\u0648\u0631\u06cc',
              explanation: '\u0627\u06cc\u0646 \u0648\u0627\u0698\u0647 \u0628\u0627 \u0636 \u0646\u0648\u0634\u062a\u0647 \u0645\u06cc‌\u0634\u0648\u062f.',
            ),
            ArioWritingExercisePlan(
              id: 'practice-2',
              prompt: '\u0635\u0648\u0631\u062a \u062f\u0631\u0633\u062a \u0631\u0627 \u0645\u0634\u062e\u0635 \u06a9\u0646.',
              options: ['\u0638\u0627\u0647\u0631', '\u0636\u0627\u0647\u0631', '\u0632\u0627\u0647\u0631'],
              answer: '\u0638\u0627\u0647\u0631',
              explanation: '\u0627\u06cc\u0646 \u0648\u0627\u0698\u0647 \u0628\u0627 \u0638 \u0646\u0648\u0634\u062a\u0647 \u0645\u06cc‌\u0634\u0648\u062f.',
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              result = await Navigator.of(context).push<ArioWritingLessonResult>(
                MaterialPageRoute(
                  builder: (_) => const ArioWritingLessonPage(
                    courseTitle: '\u0627\u0645\u0644\u0627\u06cc \u062f\u0631\u0633\u062a',
                    unitTitle: '\u0646\u0648\u06cc\u0633\u0647‌\u0647\u0627\u06cc \u0647\u0645‌\u0622\u0648\u0627',
                    lesson: lesson,
                    backgroundColor: Colors.white,
                    cardColor: Color(0xffeeeeee),
                    pillColor: Color(0xffdddddd),
                    textColor: Colors.black,
                    mutedColor: Colors.grey,
                    selectedColor: Colors.blue,
                    accentColor: Colors.red,
                    dividerColor: Colors.black12,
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
    expect(find.text('\u0642\u0627\u0639\u062f\u0647\u0654 \u0627\u0645\u0644\u0627\u06cc\u06cc \u0631\u0627 \u0628\u0627 \u062f\u0642\u062a \u0628\u062e\u0648\u0627\u0646.'), findsOneWidget);
    expect(find.text('\u0635\u062f\u0627'), findsOneWidget);

    await tester.tap(find.text('\u0631\u0641\u062a\u0646 \u0628\u0647 \u06cc\u0627\u062f\u0622\u0648\u0631\u06cc'));
    await tester.pumpAndSettle();
    expect(find.text('\u06cc\u0627\u062f\u0622\u0648\u0631\u06cc \u0627\u0632 \u062d\u0627\u0641\u0638\u0647'), findsOneWidget);

    await tester.tap(find.text('\u0635\u062f\u0627').last);
    await tester.pump();
    await tester.tap(find.text('\u0633\u0624\u0627\u0644 \u0628\u0639\u062f\u06cc'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('\u0633\u0628\u0631'));
    await tester.pump();
    await tester.tap(find.text('\u0631\u0641\u062a\u0646 \u0628\u0647 \u062a\u0645\u0631\u06cc\u0646'));
    await tester.pumpAndSettle();
    expect(find.text('\u0628\u0647‌\u06a9\u0627\u0631\u06af\u06cc\u0631\u06cc \u0622\u0645\u0648\u062e\u062a\u0647'), findsOneWidget);

    await tester.tap(find.text('\u0636\u0631\u0648\u0631\u06cc'));
    await tester.pump();
    await tester.tap(find.text('\u0633\u0624\u0627\u0644 \u0628\u0639\u062f\u06cc'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u0636\u0627\u0647\u0631'));
    await tester.pump();
    await tester.tap(find.text('\u067e\u0627\u06cc\u0627\u0646 \u062f\u0631\u0633'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.totalQuestions, 4);
    expect(result!.correctAnswers, 2);
    expect(result!.reviewedExerciseIds, {'recall-1', 'recall-2', 'practice-1', 'practice-2'});
    expect(result!.missedExerciseIds, {'recall-2', 'practice-2'});
  });
}

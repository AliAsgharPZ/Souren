import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:souren/ario_writing.dart';
import 'package:souren/data/ario_curriculum.dart';

void main() {
  testWidgets('a missed lesson answer enters review and a correct review clears it',
      (tester) async {
    const lesson = ArioWritingLessonPlan(
      id: 'review-demo',
      title: '\u062f\u0631\u0633 \u0622\u0632\u0645\u0627\u06cc\u0634\u06cc',
      summary: '\u0622\u0632\u0645\u0648\u0646 \u0686\u0631\u062e\u0647\u0654 \u0645\u0631\u0648\u0631',
      sections: [
        ArioWritingSectionPlan(
          id: 'learn',
          title: '\u0622\u0645\u0648\u0632\u0634',
          type: 'learn',
          content: '\u0642\u0627\u0639\u062f\u0647 \u0631\u0627 \u0628\u062e\u0648\u0627\u0646.',
          examples: ['\u0646\u0645\u0648\u0646\u0647'],
          exercises: [],
        ),
        ArioWritingSectionPlan(
          id: 'recall',
          title: '\u06cc\u0627\u062f\u0622\u0648\u0631\u06cc',
          type: 'recall',
          content: '\u0642\u0627\u0639\u062f\u0647 \u0631\u0627 \u0628\u0647 \u06cc\u0627\u062f \u0628\u06cc\u0627\u0648\u0631.',
          examples: [],
          exercises: [
            ArioWritingExercisePlan(
              id: 'missed-question',
              prompt: '\u067e\u0627\u0633\u062e \u0627\u06cc\u0646 \u0633\u0624\u0627\u0644 \u0686\u06cc\u0633\u062a\u061f',
              options: ['\u062c\u0648\u0627\u0628 \u062f\u0631\u0633\u062a', '\u06af\u0632\u06cc\u0646\u0647\u0654 \u063a\u0644\u0637', '\u06af\u0632\u06cc\u0646\u0647\u0654 \u0633\u0648\u0645'],
              answer: '\u062c\u0648\u0627\u0628 \u062f\u0631\u0633\u062a',
              explanation: '\u062a\u0648\u0636\u06cc\u062d \u067e\u0627\u0633\u062e \u062f\u0631\u0633\u062a.',
            ),
          ],
        ),
        ArioWritingSectionPlan(
          id: 'practice',
          title: '\u062a\u0645\u0631\u06cc\u0646',
          type: 'practice',
          content: '\u0642\u0627\u0639\u062f\u0647 \u0631\u0627 \u0628\u0647 \u06a9\u0627\u0631 \u0628\u0628\u0631.',
          examples: [],
          exercises: [
            ArioWritingExercisePlan(
              id: 'passed-question',
              prompt: '\u067e\u0627\u0633\u062e \u062a\u0645\u0631\u06cc\u0646 \u0686\u06cc\u0633\u062a\u061f',
              options: ['\u067e\u0627\u0633\u062e \u0635\u062d\u06cc\u062d \u062a\u0645\u0631\u06cc\u0646', '\u067e\u0627\u0633\u062e \u0646\u0627\u062f\u0631\u0633\u062a', '\u06af\u0632\u06cc\u0646\u0647\u0654 \u062f\u06cc\u06af\u0631'],
              answer: '\u067e\u0627\u0633\u062e \u0635\u062d\u06cc\u062d \u062a\u0645\u0631\u06cc\u0646',
              explanation: '\u062a\u0648\u0636\u06cc\u062d \u062a\u0645\u0631\u06cc\u0646.',
            ),
          ],
        ),
      ],
    );
    const courses = [
      ArioWritingCoursePlan(
        id: 'review-course',
        title: '\u0627\u0645\u0644\u0627\u06cc \u062f\u0631\u0633\u062a',
        description: '\u0622\u0632\u0645\u0648\u0646 \u0686\u0631\u062e\u0647\u0654 \u06cc\u0627\u062f\u06af\u06cc\u0631\u06cc',
        units: [
          ArioWritingUnitPlan(
            id: 'review-unit',
            title: '\u0646\u0648\u06cc\u0633\u0647‌\u0647\u0627\u06cc \u0647\u0645‌\u0622\u0648\u0627',
            lessons: [lesson],
          ),
        ],
      ),
    ];

    final lessonReviewed = <String>{};
    final lessonMissed = <String>{};
    final reviewReviewed = <String>{};
    final reviewMissed = <String>{};

    await tester.pumpWidget(MaterialApp(
      home: ArioWritingPage(
        courses: courses,
        completedLessonIds: const {},
        reviewDue: const {},
        onLessonCompleted: (id, reviewed, missed) async {
          lessonReviewed.addAll(reviewed);
          lessonMissed.addAll(missed);
        },
        onReviewCompleted: (reviewed, missed) async {
          reviewReviewed.addAll(reviewed);
          reviewMissed.addAll(missed);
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

    await tester.tap(find.text('\u0627\u0645\u0644\u0627\u06cc \u062f\u0631\u0633\u062a'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u0646\u0648\u06cc\u0633\u0647‌\u0647\u0627\u06cc \u0647\u0645‌\u0622\u0648\u0627'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u062f\u0631\u0633 \u0622\u0632\u0645\u0627\u06cc\u0634\u06cc'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('\u0631\u0641\u062a\u0646 \u0628\u0647 \u06cc\u0627\u062f\u0622\u0648\u0631\u06cc'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u06af\u0632\u06cc\u0646\u0647\u0654 \u063a\u0644\u0637'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u0631\u0641\u062a\u0646 \u0628\u0647 \u062a\u0645\u0631\u06cc\u0646'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u067e\u0627\u0633\u062e \u0635\u062d\u06cc\u062d \u062a\u0645\u0631\u06cc\u0646'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u067e\u0627\u06cc\u0627\u0646 \u062f\u0631\u0633'));
    await tester.pumpAndSettle();

    expect(lessonReviewed, {'missed-question', 'passed-question'});
    expect(lessonMissed, {'missed-question'});
    expect(find.text('\u0645\u0631\u0648\u0631 \u067e\u0627\u0633\u062e‌\u0647\u0627\u06cc \u062f\u0634\u0648\u0627\u0631'), findsOneWidget);

    await tester.tap(find.text('\u0645\u0631\u0648\u0631 \u067e\u0627\u0633\u062e‌\u0647\u0627\u06cc \u062f\u0634\u0648\u0627\u0631'));
    await tester.pumpAndSettle();
    expect(find.text('\u067e\u0627\u0633\u062e \u0627\u06cc\u0646 \u0633\u0624\u0627\u0644 \u0686\u06cc\u0633\u062a\u061f'), findsOneWidget);
    await tester.tap(find.text('\u062c\u0648\u0627\u0628 \u062f\u0631\u0633\u062a'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u067e\u0627\u06cc\u0627\u0646 \u0645\u0631\u0648\u0631'));
    await tester.pumpAndSettle();

    expect(reviewReviewed, {'missed-question'});
    expect(reviewMissed, isEmpty);
    final reviewTile = tester.widget<ListTile>(find.ancestor(of: find.text('\\u0645\\u0631\\u0648\\u0631 \\u067e\\u0627\\u0633\\u062e‌\\u0647\\u0627\\u06cc \\u062f\\u0634\\u0648\\u0627\\u0631'), matching: find.byType(ListTile)));
    expect(reviewTile.onTap, isNull);
  });
}

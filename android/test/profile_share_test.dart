import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:souren/share.dart';

void main() {
  group('offline profile share card', () {
    test('keeps the shared Ario avatar in the profile card model', () {
      const card = ShareCardData(
        title: '\u0646\u0645\u0627\u06cc\u0647\u0654 \u0634\u062e\u0635\u06cc \u0645\u0646',
        lines: ['\u0627\u0645\u062a\u06cc\u0627\u0632 \u06a9\u0644: \u06f4\u06f2'],
        caption: '\u0646\u0645\u0627\u06cc\u0647\u0654 \u0622\u0641\u0644\u0627\u06cc\u0646 \u0633\u0648\u0631\u0646 \u0648 \u0622\u0631\u06cc\u0648',
        isProfile: true,
        profileScore: 42,
        profileLevel: '\u0648\u0627\u0698\u0647‌\u062c\u0648',
        profileAvatarIcon: Icons.school,
        profileAvatarColor: Colors.teal,
      );

      expect(card.isProfile, isTrue);
      expect(card.profileScore, 42);
      expect(card.profileLevel, '\u0648\u0627\u0698\u0647‌\u062c\u0648');
      expect(card.profileAvatarIcon, Icons.school);
      expect(card.profileAvatarColor, Colors.teal);
    });

    test('exports local profile details without account identity', () {
      const card = ShareCardData(
        title: '\u0646\u0645\u0627\u06cc\u0647\u0654 \u0634\u062e\u0635\u06cc \u0645\u0646',
        lines: ['\u0627\u0645\u062a\u06cc\u0627\u0632 \u06a9\u0644: \u06f4\u06f2', '\u0631\u06a9\u0648\u0631\u062f \u0634\u062e\u0635\u06cc: \u06f1\u06f2'],
        caption: '\u062f\u0627\u062f\u0647‌\u0647\u0627\u06cc \u0630\u062e\u06cc\u0631\u0647‌\u0634\u062f\u0647 \u0631\u0648\u06cc \u0647\u0645\u06cc\u0646 \u062f\u0633\u062a\u06af\u0627\u0647',
        isProfile: true,
      );

      final text = buildShareText(card);

      expect(text, contains('\u0627\u0645\u062a\u06cc\u0627\u0632 \u06a9\u0644: \u06f4\u06f2'));
      expect(text, contains('\u0631\u06a9\u0648\u0631\u062f \u0634\u062e\u0635\u06cc: \u06f1\u06f2'));
      expect(text, contains('\u062f\u0627\u062f\u0647‌\u0647\u0627\u06cc \u0630\u062e\u06cc\u0631\u0647‌\u0634\u062f\u0647 \u0631\u0648\u06cc \u0647\u0645\u06cc\u0646 \u062f\u0633\u062a\u06af\u0627\u0647'));
      expect(text, endsWith('— \u0633\u0648\u0631\u0646'));
      expect(text, isNot(contains('@')));
      expect(text, isNot(contains('\u0627\u06cc\u0645\u06cc\u0644')));
    });
  });
}

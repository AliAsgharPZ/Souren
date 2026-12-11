import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:souren/data/store.dart';
import 'package:souren/main.dart';
import 'package:souren/share.dart';

void main() {
  test('buildShareText joins title, lines, caption and sign-off', () {
    const card = ShareCardData(
      title: '\u0633\u0648\u0627\u0644',
      lines: ['\u0628\u0631\u0627\u0628\u0631 \u0641\u0627\u0631\u0633\u06cc: \u067e\u0631\u0633\u0634'],
      caption: '\u062f\u0633\u062a\u0647: \u0633\u062e\u0646 \u0648 \u0646\u0648\u0634\u062a\u0627\u0631',
    );
    expect(
      buildShareText(card),
      '\u0633\u0648\u0627\u0644\n\u0628\u0631\u0627\u0628\u0631 \u0641\u0627\u0631\u0633\u06cc: \u067e\u0631\u0633\u0634\n\u062f\u0633\u062a\u0647: \u0633\u062e\u0646 \u0648 \u0646\u0648\u0634\u062a\u0627\u0631\n— \u0633\u0648\u0631\u0646',
    );
    const noCaption = ShareCardData(
      title: '\u0633\u0648\u0627\u0644',
      lines: ['\u0628\u0631\u0627\u0628\u0631 \u0641\u0627\u0631\u0633\u06cc: \u067e\u0631\u0633\u0634'],
    );
    expect(buildShareText(noCaption), '\u0633\u0648\u0627\u0644\n\u0628\u0631\u0627\u0628\u0631 \u0641\u0627\u0631\u0633\u06cc: \u067e\u0631\u0633\u0634\n— \u0633\u0648\u0631\u0646');
  });

  test('capR is 45 percent of the height (90% of max roundness)', () {
    expect(capR(58), closeTo(26.1, 0.001));
    expect(capR(100), 45);
    expect(capR(42), closeTo(18.9, 0.001));
  });

  test('meaningText shows only the first meaning when single', () {
    const e = Entry('\u0633\u0648\u0627\u0644', ['\u067e\u0631\u0633\u0634', '\u0633\u0626\u0648\u0627\u0644']);
    expect(meaningText(e, single: true), '\u067e\u0631\u0633\u0634');
    expect(meaningText(e), '\u067e\u0631\u0633\u0634\u060c \u0633\u0626\u0648\u0627\u0644');
    expect(meaningText(const Entry('\u0628\u06cc‌\u0628\u0631\u0627\u0628\u0631', [])), '\u0628\u0631\u0627\u0628\u0631 \u0641\u0627\u0631\u0633\u06cc \u062b\u0628\u062a \u0646\u0634\u062f\u0647');
    expect(
      meaningText(const Entry('\u0628\u06cc‌\u0628\u0631\u0627\u0628\u0631', []), single: true),
      '\u0628\u0631\u0627\u0628\u0631 \u0641\u0627\u0631\u0633\u06cc \u062b\u0628\u062a \u0646\u0634\u062f\u0647',
    );
  });

  testWidgets('Pressable calls onTap', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Pressable(
            onTap: () => tapped = true,
            child: const Text('tap me'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('tap me'));
    expect(tapped, isTrue);
  });

  testWidgets('LikeBookmarkButtons: inactive faded, active like red, '
      'active bookmark black', (tester) async {
    Future<void> noop() async {}
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LikeBookmarkButtons(
            liked: false,
            bookmarked: false,
            onToggleLike: noop,
            onToggleBookmark: noop,
          ),
        ),
      ),
    );
    final faded = pal.muted.withValues(alpha: 0.55);
    expect(tester.widget<Icon>(find.byIcon(Symbols.favorite_rounded)).color, faded);
    expect(tester.widget<Icon>(find.byIcon(Symbols.bookmark_rounded)).color, faded);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LikeBookmarkButtons(
            liked: true,
            bookmarked: true,
            onToggleLike: noop,
            onToggleBookmark: noop,
          ),
        ),
      ),
    );
    expect(
      tester.widget<Icon>(find.byIcon(Symbols.favorite_rounded)).color,
      pal.accent,
    );
    expect(
      tester.widget<Icon>(find.byIcon(Symbols.bookmark_rounded)).color,
      pal.ink,
    );
  });

  testWidgets('DetailSheet shows the same options for a word and '
      'toggles like in place', (tester) async {
    var toggled = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DetailSheet(
            card: const ShareCardData(
              title: '\u0633\u0648\u0627\u0644',
              lines: ['\u0628\u0631\u0627\u0628\u0631 \u0641\u0627\u0631\u0633\u06cc: \u067e\u0631\u0633\u0634'],
              caption: '\u062f\u0633\u062a\u0647: \u0633\u062e\u0646 \u0648 \u0646\u0648\u0634\u062a\u0627\u0631',
            ),
            initialLiked: false,
            initialBookmarked: false,
            onToggleLike: () async {
              toggled++;
            },
            onToggleBookmark: () async {},
          ),
        ),
      ),
    );
    expect(find.text('\u0633\u0648\u0627\u0644'), findsOneWidget);
    expect(find.text('\u0628\u0631\u0627\u0628\u0631 \u0641\u0627\u0631\u0633\u06cc: \u067e\u0631\u0633\u0634'), findsOneWidget);
    expect(find.text('\u062f\u0633\u062a\u0647: \u0633\u062e\u0646 \u0648 \u0646\u0648\u0634\u062a\u0627\u0631'), findsOneWidget);
    expect(find.text('\u0627\u0634\u062a\u0631\u0627\u06a9‌\u06af\u0630\u0627\u0631\u06cc'), findsOneWidget);
    expect(find.text('\u06a9\u067e\u06cc'), findsOneWidget);
    expect(find.byIcon(Symbols.favorite_rounded), findsOneWidget);
    expect(find.byIcon(Symbols.bookmark_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Symbols.favorite_rounded));
    await tester.pump();
    expect(toggled, 1);
    // The sheet stays open and the heart turns red in place —
    // no pop + reopen, no second card.
    expect(find.text('\u0633\u0648\u0627\u0644'), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(Symbols.favorite_rounded)).color,
      pal.accent,
    );
  });
}

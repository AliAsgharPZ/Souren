import 'package:flutter_test/flutter_test.dart';
import 'package:souren/data/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled dictionary matches the canonical 586-word source', () async {
    final dictionary = await Dictionary.load();

    expect(dictionary.entries, hasLength(586));
    expect(dictionary.pairCount, 586);
    expect(dictionary.entries.every((entry) => entry.level >= 1 && entry.level <= 100), isTrue);
    expect(dictionary.entries.map((entry) => entry.ar).toSet(), hasLength(586));

    final byWord = {for (final entry in dictionary.entries) entry.ar: entry};
    expect(byWord['كتاب']?.fa, ['کتاب', 'دفتر']);
    expect(byWord['مدرسة']?.fa, ['مدرسه', 'آموزشگاه']);
    expect(byWord['طالب']?.fa, ['دانش‌آموز', 'محصل', 'طلب‌کننده']);
    expect(byWord['معلم']?.fa, ['معلم', 'آموزگار']);
    expect(byWord['سلام']?.fa, ['سلام', 'درود', 'صلح']);
    expect(byWord['طیاره']?.fa, ['هواپیما']);
    expect(byWord['شيء']?.fa, ['چیز']);
    expect(byWord['أب']?.fa, ['پدر']);
    expect(byWord['أم']?.fa, ['مادر']);
    expect(byWord['بيت']?.fa, ['خانه']);
    expect(byWord['وقت']?.fa, ['هنگام', 'گاه']);
    expect(byWord['حرکت']?.fa, ['جنبش']);
    expect(byWord['كتاب']?.concept, isNotEmpty);
  });

  test('every Arabic entry has a real, non-placeholder Persian equivalent', () async {
    final dictionary = await Dictionary.load();
    final placeholder = RegExp(
      r'برابر فارسی ثبت نشده|ثبت نشده|نامشخص|ناموجود|placeholder',
      caseSensitive: false,
    );

    expect(dictionary.entries, isNotEmpty);
    expect(
      dictionary.entries.every(
        (entry) => entry.fa.isNotEmpty &&
            entry.fa.every(
              (meaning) =>
                  meaning.trim().isNotEmpty && !placeholder.hasMatch(meaning),
            ),
      ),
      isTrue,
    );
  });
}

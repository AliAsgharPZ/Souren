# ادغام مغز دِی در سورن

## منبع مدل و انتشار عمومی

- منبع خصوصی: `AliAsgharPZ/Dey`
- Branch: `kiwi/dey-persian-brain`
- Commit: `4fe4270d699f35296ff585fc37f255e22e6f8043`
- آرشیو: `dey-brain-souren-1.0.0.zip`
- اندازهٔ بایت‌ها: `6,590,319`
- SHA256: `823cf33b00a186e0d299a2cec31733df6dd9155cb85d7a4114921a6042d22938`
- دانلود عمومی: https://github.com/AliAsgharPZ/Souren/releases/download/dey-brain-v1.0.0/dey-brain-souren-1.0.0.zip

اپ هیچ توکن GitHub دریافت نمی‌کند. دانلود از Release عمومی سورن انجام می‌شود.

## قرارداد runtime

پک فقط مدل و کد است؛ دیتابیس ندارد. Runtime آن Python 3 + NumPy است و ورودی `dey_brain.load_brain(ganjoor_index, ganjoor_pack, word_db, cache)` می‌گیرد.

- Chaquopy، Python 3.13 و NumPy در APK جاسازی می‌شوند.
- دیتابیس لغت دِی کل دیتابیس دانلودشدهٔ سورن است: ۱٬۱۱۷٬۲۸۲ واژه و
  ۶۲۷٬۲۳۴ معنی. Snapshot روی برنچ `data/word-database` (کامیت
  `87905642e5f4de61748d2dd15e2b19934d22a82e`) در سه تیکهٔ
  SHA-256-verified منتشر شده؛ مجموع فشرده ۱۳۷٬۶۲۶٬۲۲۸ بایت
  (SHA256 `f77fb800…c6a5`) و SQLite بازشده ۷۶۸٬۷۶۵٬۹۵۲ بایت
  (SHA256 `65f718eb…aeac`). اپ (`lib/data/word_pack.dart`) تیکه‌ها را
  دانلود و هش هر تیکه و کل آرشیو را کنترل می‌کند، با zstd-jni به‌صورت
  جریانی باز می‌کند (فایل کامل هیچ‌وقت در حافظه نمی‌نشیند)، اندازه و
  هش SQLite را کنترل و بعد اتمیک جابه‌جا می‌کند. نصب دِی از صفحهٔ دِی
  مدل و دیتابیس کامل لغت را با هم دانلود می‌کند؛ نصب ارتقایافته‌ای که
  لغت کامل را ندارد، در اولین استفاده آن را خودکار دانلود می‌کند.
- `dataset.json` باندل‌شده (۵۵۲ مدخل) دیگر برای دِی استفاده نمی‌شود و
  هیچ پاسخ فالبک/ناقصی از آن داده نمی‌شود؛ اگر دیتابیس کامل لغت یا
  پک گنجور در دسترس نباشد، پرسش صریح خطا می‌دهد.
- Ganjoor index فشردهٔ اپ با Zstandard باز می‌شود؛ chunkها با zstd-jni و hashهای خود index کنترل می‌شوند. شاخص قدیمی (پیش از format 1/schema v4) از همان پک دانلودشده مهاجرت داده می‌شود.
- جست‌وجوی Dey از SQLite cache سبک مشتق‌شده (شاعرها + کلید واژه‌های هر
  ۱٬۱۱۷٬۲۸۲ واژه، حدود ۷۹ مگابایت) استفاده می‌کند؛ کش کهنه‌ای که روی
  دیتاست ۵۵۲تایی ساخته شده باشد بازسازی می‌شود. متن بیت هنگام پاسخ
  دوباره از pack اصلی گنجور خوانده می‌شود.

## Schema و شناسهٔ پایدار واژه‌ها

Schema مورد انتظار Dey از `souren_tools.py` و مستندات دیتابیس سورن:

```sql
words(id INTEGER PRIMARY KEY, origin TEXT, normalized TEXT, display TEXT,
      pronunciation TEXT, tags TEXT, category TEXT,
      UNIQUE(origin, normalized));

meanings(id INTEGER PRIMARY KEY AUTOINCREMENT, word_id INTEGER,
         source TEXT, meaning TEXT, example TEXT, license TEXT, cc_by_sa INTEGER);
```

شناسهٔ واژه همان شناسهٔ واقعی دیتابیس کامل سورن است (مثلاً «صنعت»
116436) و در پاسخ نمایش داده می‌شود. شناسه‌های اصلی گنجور (شاعر، شعر،
دسته و CoupletIndex) از خود JSONهای pack خوانده می‌شوند؛ شناسهٔ ترتیبی
couplet در cache فقط داخلی است و به‌عنوان ID منبع نمایش داده نمی‌شود.

## هزینهٔ ساخت cache

Manifest دیتابیس مرجع Dey گزارش می‌کند که cache کامل Ganjoor شامل حدود ۱٫۶ میلیون couplet و ۲۳٫۱ میلیون posting است و در snapshot مرجع حدود ۱٫۴۶ گیگابایت فضا می‌گیرد. ساخت کش سبک روی گوشی ممکن است زمان‌بر باشد؛ در صورت نبود فضای کافی، runtime باید خطا بدهد و پاسخ فالبک داده نمی‌شود.

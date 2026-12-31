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

- Chaquopy، Python 3.11 و NumPy در APK جاسازی می‌شوند.
- SQLite واژه‌ها از `dataset.json` فعلی اپ ساخته می‌شود.
- Ganjoor index فشردهٔ اپ با Zstandard باز می‌شود؛ chunkها با zstd-jni و hashهای خود index کنترل می‌شوند.
- جست‌وجوی Dey از SQLite cache مشتق‌شده استفاده می‌کند؛ متن بیت هنگام پاسخ دوباره از pack اصلی گنجور خوانده می‌شود.
- اگر پک گنجور یا مدل در دسترس نباشد، UI به جست‌وجوی سادهٔ دیتابیس واژهٔ سورن برمی‌گردد و پاسخ تولیدی/ساختگی نشان نمی‌دهد.

## Schema و شناسهٔ پایدار واژه‌ها

Schema مورد انتظار Dey از `souren_tools.py` و مستندات دیتابیس سورن:

```sql
words(id INTEGER PRIMARY KEY, origin TEXT, normalized TEXT, display TEXT,
      pronunciation TEXT, tags TEXT, category TEXT,
      UNIQUE(origin, normalized));

meanings(id INTEGER PRIMARY KEY AUTOINCREMENT, word_id INTEGER,
         source TEXT, meaning TEXT, example TEXT, license TEXT, cc_by_sa INTEGER);
```

برای رکوردهای `dataset.json` که شناسهٔ عددی ندارند:

1. کلید نرمال‌شده با همان `loose_key` در runtime دِی ساخته می‌شود.
2. ورودی hash برابر `souren_dataset_v4\0<normalized>` است.
3. ۶۳ بیت نخست SHA-256 به یک شناسهٔ منفی SQLite تبدیل می‌شود.
4. شناسه‌های منفی فضای مجزایی از شناسه‌های مثبت دیتابیس کامل سورن دارند.
5. رکوردها با ترتیب نرمال‌شده مرتب می‌شوند؛ در برخورد hash، شناسه به‌صورت قطعی decrement می‌شود.

بنابراین یک headword ثابت در نصب‌های مختلف همان ID را می‌گیرد؛ جابه‌جایی ترتیب JSON شناسه را عوض نمی‌کند. شناسه‌های اصلی گنجور (شاعر، شعر، دسته و CoupletIndex) از خود JSONهای pack خوانده می‌شوند؛ شناسهٔ ترتیبی couplet در cache فقط داخلی است و به‌عنوان ID منبع نمایش داده نمی‌شود.

## هزینهٔ ساخت cache

Manifest دیتابیس مرجع Dey گزارش می‌کند که cache کامل Ganjoor شامل حدود ۱٫۶ میلیون couplet و ۲۳٫۱ میلیون posting است و در snapshot مرجع حدود ۱٫۴۶ گیگابایت فضا می‌گیرد. ساخت اولیه روی گوشی ممکن است زمان‌بر و پرمصرف باشد؛ در صورت نبود فضای کافی، runtime باید خطا بدهد و UI به fallback محلی برگردد.

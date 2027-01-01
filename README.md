# Data Word

اپ فارسی فلاتر برای تایپ صوتی آفلاین و ویرایش سند Word.

## هدف نسخه اول (MVP)

- تایپ صوتی فارسی آفلاین با [TinyASR](https://github.com/dkaraush/tinyasr)
- بازکردن و ویرایش فایل `.docx` با موتور متن‌باز [WordCraft](https://github.com/storytold/wordcraft)
- فرمت‌بندی صفحه A4 / A5 / Letter، حاشیه، سربرگ، پاصفحه و شماره صفحه
- خروجی Word (`.docx`) و PDF، پیش‌نمایش، چاپ و اشتراک‌گذاری
- ذخیره خودکار و فایل‌های اخیر
- رابط فارسی راست‌چین، تم روشن و تیره با پالت زمردی و کرم
- معماری Flutter + BLoC

## اجرا

فایل‌های باینری (فونت و آیکن) به‌صورت base64 در `tool/assets_b64/` نگه داشته می‌شوند؛ قبل از اولین اجرا آن‌ها را برگردانید:

```bash
bash tool/decode_assets.sh
flutter pub get
flutter run
```

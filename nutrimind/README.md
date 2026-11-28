# NutriMind AI

همراه تغذیه و تندرستی **آفلاین‌اول** برای فارسی‌زبانان: دفتر غذا، محاسبهٔ
توضیح‌پذیر کالری و درشت‌مغذی‌ها، پیگیری وزن و آب، گزارش پیشرفت و یک مربی
محلی که بدون اینترنت و بدون حساب کاربری کار می‌کند.

| | |
|---|---|
| پلتفرم | Android (Flutter) |
| ذخیره‌سازی | SQLite + Drift، کاملاً روی دستگاه |
| هوش مصنوعی | مربی محلی (Dart)؛ اتصال بیرونی فقط با رضایت صریح |
| زبان | فارسی، RTL کامل؛ اعداد فارسی در نمایش |
| نسخه | 0.2.0 |

## اجرا

```bash
flutter pub get
flutter run
```

برای استفادهٔ روزمره بدون شبکه، بدون ثبت‌نام و بدون سرور اجرا می‌شود؛ فقط
بررسی به‌روزرسانی (اختیاری) و مشاور آنلاین به اینترنت نیاز دارند. برای جزئیات محیط توسعه
[`docs/SETUP.md`](docs/SETUP.md) را ببین.

## تست

```bash
flutter analyze
flutter test
```

۲۳۷ تست شامل ۱۵۰ سناریوی مستقل موتور تغذیه، تست‌های مرجع، پایگاه‌داده
(Drift روی حافظه)، اعتبارسنجی دادهٔ بذر، نسخه/به‌روزرسانی و تست دود ویجت.

## مستندات

- [`docs/MASTER_PLAN.md`](docs/MASTER_PLAN.md) — نقشهٔ راه و وضعیت فازها
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — معماری و لایه‌ها
- [`docs/NUTRITION_ENGINE.md`](docs/NUTRITION_ENGINE.md) — فرمول‌ها و قواعد ایمنی
- [`docs/DECISIONS.md`](docs/DECISIONS.md) — تصمیم‌های معماری (ADR)
- [`docs/DATA_CURATION.md`](docs/DATA_CURATION.md) — سیاست دادهٔ غذایی و شکاف ۱۰۰۰ رکورد
- [`docs/TEST_REPORT.md`](docs/TEST_REPORT.md) — گزارش تست
- [`docs/PROGRESS.md`](docs/PROGRESS.md) — کارهای انجام‌شده
- [`docs/KNOWN_ISSUES.md`](docs/KNOWN_ISSUES.md) — محدودیت‌ها و بدهی فنی
- [`docs/database/MIGRATIONS.md`](docs/database/MIGRATIONS.md) — نسخه‌بندی پایگاه‌داده

import '../../../core/nutrition/nutrients.dart';
import '../../../core/nutrition/nutrition_models.dart';
import '../../../core/utils/persian_text.dart';

/// Everything the local coach needs. It never sees the network.
class CoachContext {
  const CoachContext({
    required this.consumed,
    required this.targets,
    required this.waterMl,
    required this.entriesCount,
    required this.weeklyTrendKg,
    required this.streakDays,
    this.hasMedicalCondition = false,
    this.profileName = '',
  });

  final Nutrients consumed;
  final NutritionTargets targets;
  final int waterMl;
  final int entriesCount;
  final double? weeklyTrendKg;
  final int streakDays;
  final bool hasMedicalCondition;
  final String profileName;

  double get calorieRemaining => targets.calories - consumed.calories;

  double get proteinRemaining => targets.proteinG - consumed.proteinG;

  double get calorieProgress =>
      targets.calories <= 0 ? 0 : consumed.calories / targets.calories;

  double get waterProgress => targets.waterMl <= 0
      ? 0
      : waterMl / targets.waterMl;
}

class CoachReply {
  const CoachReply({required this.message, this.suggestions = const <String>[]});

  final String message;
  final List<String> suggestions;
}

/// Deterministic, offline, rule-based coaching.
///
/// It explains numbers that already exist locally instead of inventing new
/// ones, and it refuses to replace medical advice.
class LocalCoach {
  const LocalCoach();

  static const String disclaimer =
      'من یک دستیار آموزشی هستم، نه پزشک. برای شرایط پزشکی با متخصص تغذیه مشورت کن.';

  CoachReply briefing(CoachContext context) {
    final lines = <String>[];
    final name = context.profileName.isEmpty ? '' : context.profileName + '، ';
    lines.add(name + 'خلاصه امروز: ');
    lines.add('- کالری: ' +
        _n(context.consumed.calories) +
        ' از ' +
        _n(context.targets.calories) +
        ' کیلوکالری');
    lines.add('- پروتئین: ' +
        _n(context.consumed.proteinG) +
        ' از ' +
        _n(context.targets.proteinG) +
        ' گرم');
    lines.add('- آب: ' +
        _n(context.waterMl) +
        ' از ' +
        _n(context.targets.waterMl) +
        ' میلی‌لیتر');
    if (context.entriesCount == 0) {
      lines.add('هنوز چیزی ثبت نکرده‌ای؛ با ثبت صبحانه شروع کن تا تحلیل دقیق شود.');
    } else if (context.calorieProgress < 0.5) {
      lines.add('بخش زیادی از کالری روزت باقی مانده است؛ وعده بعدی را کامل‌تر کن.');
    } else if (context.calorieProgress > 1.1) {
      lines.add('از هدف کالری امروز عبور کرده‌ای. فردا با یک وعده سبک‌تر تعادل را برگردان.');
    } else {
      lines.add('در محدوده هدف امروز هستی؛ همین روند را ادامه بده.');
    }
    if (context.hasMedicalCondition) {
      lines.add(disclaimer);
    }
    return CoachReply(message: lines.join('\n'));
  }

  CoachReply answer(String question, CoachContext context) {
    final key = buildSearchKey(question);
    if (key.isEmpty) return briefing(context);

    bool has(List<String> words) => words.any(key.contains);

    if (has(<String>['سلام', 'درود', 'هی', 'صبح بخیر'])) {
      return briefing(context);
    }

    if (has(<String>['اب', 'نوشیدنی', 'هیدرات', 'کم‌اوری', 'کم اوری'])) {
      final remaining =
          (context.targets.waterMl - context.waterMl).clamp(0, 4000).toInt();
      return CoachReply(
        message: 'امروز ' +
            _n(context.waterMl) +
            ' میلی‌لیتر آب ثبت شده است.' +
            (remaining == 0
                ? ' به هدف آبت رسیده‌ای.'
                : ' حدود ' +
                    _n(remaining) +
                    ' میلی‌لیتر تا هدف مانده. هر بار یک لیوان (۲۴۰ میلی‌لیتر) بنوش تا ساده‌تر شود.'),
        suggestions: const <String>[
          'یک لیوان آب الان بنوش',
          'آب را روی میز کار بگذار',
        ],
      );
    }

    if (has(<String>['پروتئین', 'گوشت', 'تخم‌مرغ', 'تخم مرغ', 'لبنیات'])) {
      final remaining = context.proteinRemaining;
      if (remaining <= 0) {
        return CoachReply(
          message: 'پروتئین امروزت کامل شده است (' +
              _n(context.consumed.proteinG) +
              ' گرم). برای فردا منابع کم‌چرب مثل سینه مرغ، ماست یونانی و حبوبات را پخش کن.',
        );
      }
      return CoachReply(
        message: 'تا هدف پروتئین ' +
            _n(remaining) +
            ' گرم مانده است. یک منبع خوب در هر وعده انتخاب کن؛ مثلاً ۱۰۰ گرم سینه مرغ حدود ۳۱ گرم پروتئین دارد.',
        suggestions: const <String>[
          'سینه مرغ پخته',
          'ماست یونانی',
          'تخم‌مرغ',
        ],
      );
    }

    if (has(<String>['کالری', 'باقی', 'باقیمانده', 'چقدر'])) {
      final remaining = context.calorieRemaining;
      return CoachReply(
        message: remaining >= 0
            ? 'حدود ' +
                _n(remaining) +
                ' کیلوکالری از هدف امروزت باقی مانده است.'
            : 'حدود ' +
                _n(remaining.abs()) +
                ' کیلوکالری از هدف امروز بیشتر خورده‌ای.',
      );
    }

    if (has(<String>['وزن', 'ترازو', 'چاق', 'لاغر', 'تناسب'])) {
      final trend = context.weeklyTrendKg;
      if (trend == null) {
        return CoachReply(
          message: 'برای دیدن روند وزن، حداقل دو ثبت در چند روز مختلف لازم است. هفته‌ای یک‌بار، صبح و ناشتا وزن کن.',
        );
      }
      final direction = trend < -0.05
          ? 'کاهش'
          : trend > 0.05
              ? 'افزایش'
              : 'ثبات';
      return CoachReply(
        message: 'روند هفتگی: ' +
            direction +
            ' حدود ' +
            _n(trend.abs()) +
            ' کیلوگرم در هفته. تغییر ۰.۲ تا ۰.۷ کیلوگرم در هفته معمولاً پایدار است.',
        suggestions: const <String>[
          'ثبت وزن امروز',
          'مشاهده نمودار پیشرفت',
        ],
      );
    }

    if (has(<String>['گرسنه', 'اشتهای', 'اشتهاء', 'ویار', 'هوس'])) {
      return CoachReply(
        message: 'گرسنگی معمولاً از کمبود پروتئین، فیبر یا آب می‌آید. قبل از میان‌وعده یک لیوان آب بنوش و وعده اصلی را با سبزیجات و پروتئین کامل کن.',
        suggestions: const <String>[
          'میان‌وعده پروتئینی',
          'سبزیجات بیشتر',
        ],
      );
    }

    if (has(<String>['میان‌وعده', 'اسنک', 'خوراکی'])) {
      final remaining = context.calorieRemaining;
      return CoachReply(
        message: remaining <= 0
            ? 'سهم میان‌وعده امروز مصرف شده است؛ میوه یا ماست کم‌چرب انتخاب کم‌هزینه‌تری است.'
            : 'برای میان‌وعده حدود ' +
                _n(remaining) +
                ' کیلوکالری جا داری. ترکیب پروتئین + فیبر سیرکننده‌تر است؛ مثلاً ماست و میوه یا یک مشت بادام.',
        suggestions: const <String>[
          'ماست کم‌چرب',
          'سیب',
          'بادام',
        ],
      );
    }

    if (has(<String>['ورزش', 'تمرین', 'پیاده', 'دویدن', 'بدنسازی'])) {
      return CoachReply(
        message: 'فعالیت بدنی را تدریجی اضافه کن. ورزش شدید بدون جبران کالری، کسری زیادی می‌سازد و می‌تواند عضله را تحت تأثیر بگذارد. اگر امروز تمرین سنگین داری، پروتئین را در محدوده هدف نگه دار.',
      );
    }

    if (has(<String>['خواب', 'استرس', 'پرکاری', 'خسته'])) {
      return CoachReply(
        message: 'کم‌خوابی و استرس اشتها و انتخاب غذا را تحت تأثیر می‌گذارند. ۷ تا ۹ ساعت خواب و وعده‌های منظم، بیشتر از هر رژیم سخت کمکت می‌کند.',
      );
    }

    if (has(<String>['پلاتو', 'توقف', 'گیر', 'پیشرفت نمی'])) {
      return CoachReply(
        message: 'اگر دو تا سه هفته وزن ثابت مانده، اول ثبات ثبت غذا و وزن را بررسی کن؛ بعد کسری را کمی تنظیم کن. کاهش شدید کالری معمولاً نتیجه پایدار نمی‌دهد.',
      );
    }

    if (has(<String>['بیماری', 'دیابت', 'فشار خون', 'کلیه', 'باردار'])) {
      return CoachReply(message: disclaimer);
    }

    return CoachReply(
      message: 'می‌توانم درباره کالری باقیمانده، پروتئین، آب، روند وزن، گرسنگی و انتخاب میان‌وعده کمکت کنم. یکی از این‌ها را بپرس.',
      suggestions: const <String>[
        'چقدر کالری باقی مانده؟',
        'آب کافی خورده‌ام؟',
        'روند وزنم چطور است؟',
      ],
    );
  }

  String _n(num value) {
    final rounded = value.round();
    final text = formatNumber(rounded);
    return toPersianDigits(text);
  }
}

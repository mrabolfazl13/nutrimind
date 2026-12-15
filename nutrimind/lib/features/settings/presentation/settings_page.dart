import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';

import '../../../app/formatting.dart';
import '../../../app/preferences.dart';
import '../../../app/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/ui/app_card.dart';
import '../../../core/ai/ai_settings.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/repositories/profile_repository.dart';
import '../../../core/nutrition/nutrition_models.dart';
import '../../../core/utils/persian_text.dart';
import '../../update/update_dialog.dart';

const Map<NutritionGoal, String> _goalLabels = <NutritionGoal, String>{
  NutritionGoal.loseWeight: 'کاهش وزن',
  NutritionGoal.gainWeight: 'افزایش وزن',
  NutritionGoal.maintain: 'حفظ وزن',
  NutritionGoal.buildMuscle: 'عضله‌سازی',
  NutritionGoal.improveQuality: 'کیفیت تغذیه',
  NutritionGoal.habitControl: 'اصلاح عادت',
};

const Map<ActivityLevel, String> _activityLabels = <ActivityLevel, String>{
  ActivityLevel.sedentary: 'کم‌تحرک',
  ActivityLevel.light: 'تحرک کم',
  ActivityLevel.moderate: 'تحرک متوسط',
  ActivityLevel.active: 'پرتحرک',
  ActivityLevel.veryActive: 'خیلی پرتحرک',
};

const Map<DietPattern, String> _dietLabels = <DietPattern, String>{
  DietPattern.balanced: 'متعادل',
  DietPattern.vegetarian: 'گیاه‌خواری',
  DietPattern.vegan: 'وگان',
  DietPattern.lowCarb: 'کم‌کربوهیدرات',
  DietPattern.highProtein: 'پروتئین بالا',
  DietPattern.mediterranean: 'مدیترانه‌ای',
};

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final preferences = ref.watch(preferencesProvider);
    final profile = ref.watch(profileProvider).value;
    final evaluation = ref.watch(nutritionEvaluationProvider);
    final ai = ref.watch(aiConfigProvider).value;
    final appVersion = ref.watch(appVersionProvider).value ?? '—';

    return Scaffold(
      appBar: AppBar(title: const Text('تنظیمات')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.huge,
          ),
          children: <Widget>[
            _ProfileCard(
              profile: profile,
              evaluation: evaluation,
              preferences: preferences,
              onTap: () => _editProfile(context, ref, profile),
            ),
            _SectionTitle('ظاهر'),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      _TileIcon(icon: Icons.contrast_rounded),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          'حالت نمایش',
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _Segmented<AppThemeMode>(
                    value: preferences.themeMode,
                    options: const <({AppThemeMode value, String label})>[
                      (value: AppThemeMode.system, label: 'سیستم'),
                      (value: AppThemeMode.light, label: 'روشن'),
                      (value: AppThemeMode.dark, label: 'تیره'),
                    ],
                    onChanged: (AppThemeMode value) => ref
                        .read(preferencesProvider.notifier)
                        .setThemeMode(value),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _ToggleRow(
                    icon: Icons.numbers_rounded,
                    title: 'اعداد فارسی',
                    subtitle:
                        'نمایش اعداد با ارقام فارسی؛ ورودی‌ها همیشه پذیرفته می‌شوند.',
                    value: preferences.persianDigits,
                    onChanged: (bool value) => ref
                        .read(preferencesProvider.notifier)
                        .setPersianDigits(value),
                  ),
                ],
              ),
            ),
            _SectionTitle('پشتیبانی هوشمند'),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      _TileIcon(
                        icon: (ai?.isConfigured ?? false)
                            ? Icons.cloud_done_rounded
                            : Icons.cloud_off_rounded,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              (ai?.isConfigured ?? false)
                                  ? 'مدل بیرونی متصل است'
                                  : 'همه تحلیل‌ها آفلاین انجام می‌شوند',
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              (ai?.isConfigured ?? false)
                                  ? 'فقط وقتی خودت بخواهی، سؤال به سرویس انتخابی ارسال می‌شود.'
                                  : 'مربی، محاسبات و پیشنهادها روی همین دستگاه اجرا می‌شوند.',
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    onPressed: () => _configureAi(context, ref),
                    icon: const Icon(Icons.tune_rounded, size: 18),
                    label: const Text('تنظیم مدل بیرونی (اختیاری)'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                    ),
                  ),
                ],
              ),
            ),
            _SectionTitle('داده‌ها و حریم خصوصی'),
            AppCard(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.xs,
              ),
              child: Column(
                children: <Widget>[
                  _TileRow(
                    icon: Icons.save_alt_rounded,
                    title: 'پشتیبان‌گیری از داده‌ها',
                    subtitle: 'یک فایل JSON شامل وعده‌ها، وزن و پروفایل',
                    onTap: () => _export(context, ref),
                  ),
                  _TileRow(
                    icon: Icons.table_view_rounded,
                    title: 'خروجی CSV وعده‌ها',
                    subtitle: 'فایل قابل باز شدن در اکسل، فقط روی دستگاه',
                    onTap: () => _exportCsv(context, ref),
                  ),
                  _TileRow(
                    icon: Icons.restore_rounded,
                    title: 'بازیابی آخرین پشتیبان',
                    subtitle: 'از پوشه اسناد همین برنامه',
                    onTap: () => _restore(context, ref),
                  ),
                  _TileRow(
                    icon: Icons.delete_forever_outlined,
                    title: 'پاک کردن همه داده‌ها',
                    subtitle: 'وعده‌ها، وزن، آب و پروفایل',
                    destructive: true,
                    onTap: () => _wipe(context, ref),
                  ),
                ],
              ),
            ),
            _SectionTitle('درباره'),
            AppCard(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: <Color>[
                              context.nutritionColors.heroStart,
                              context.nutritionColors.heroEnd,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: const Icon(
                          Icons.spa_rounded,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'NutriMind AI',
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              'نسخه ' + appVersion,
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'موتور تغذیه: Mifflin-St Jeor با اصلاحات ایمنی. '
                    'داده‌های غذایی اولیه از USDA، جدول ترکیبات غذایی ایران و '
                    'برچسب محصولات گردآوری شده و هر رکورد منبع و سطح اطمینان دارد.',
                    style: theme.textTheme.labelSmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'بخشی از داده‌های تکمیلی غذا (۱۰٬۸۷۳ رکورد) از پایگاه Fig Fit '
                    'با مجوز CC BY-NC-SA 4.0 گرفته شده است.',
                    style: theme.textTheme.labelSmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'هیچ داده‌ای بدون اجازه تو از دستگاه خارج نمی‌شود و '
                    'هیچ حسابی برای استفاده از برنامه لازم نیست.',
                    style: theme.textTheme.labelSmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _TileRow(
                    icon: Icons.system_update_rounded,
                    title: 'به‌روزرسانی برنامه',
                    subtitle: 'نسخه فعلی ' + appVersion + ' · بررسی خودکار روزانه',
                    onTap: () => showUpdateDialog(context),
                  ),
                  const Divider(height: 1),
                  Wrap(
                    spacing: AppSpacing.xs,
                    children: <Widget>[
                      TextButton(
                        onPressed: () => showLicensePage(
                          context: context,
                          applicationName: 'NutriMind AI',
                          applicationVersion: appVersion,
                        ),
                        child: const Text('مجوزهای نرم‌افزار'),
                      ),
                      TextButton(
                        onPressed: () => _showSafety(context, ref),
                        child: const Text('محدودیت‌های ایمنی'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editProfile(
    BuildContext context,
    WidgetRef ref,
    Profile? profile,
  ) async {
    final prefs = ref.read(preferencesProvider);
    final weightController = TextEditingController(
      text: profile?.currentWeightKg == null
          ? ''
          : profile!.currentWeightKg!.toStringAsFixed(1),
    );
    final heightController = TextEditingController(
      text: profile?.heightCm == null
          ? ''
          : profile!.heightCm!.toStringAsFixed(0),
    );
    final targetController = TextEditingController(
      text: profile?.targetWeightKg == null
          ? ''
          : profile!.targetWeightKg!.toStringAsFixed(1),
    );
    var goal = NutritionGoal.fromCode(profile?.goalCode);
    var activity = ActivityLevel.fromCode(profile?.activityLevelCode);
    var diet = DietPattern.fromCode(profile?.dietPatternCode);
    var meals = profile?.mealsPerDay ?? 3;

    final saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              title: const Text('ویرایش پروفایل'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: weightController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'وزن',
                              suffixText: 'کیلوگرم',
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: TextField(
                            controller: heightController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'قد',
                              suffixText: 'سانتی‌متر',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: targetController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'وزن هدف',
                        suffixText: 'کیلوگرم',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<NutritionGoal>(
                      initialValue: goal,
                      decoration: const InputDecoration(labelText: 'هدف'),
                      items: _goalLabels.entries
                          .map((MapEntry<NutritionGoal, String> entry) {
                        return DropdownMenuItem<NutritionGoal>(
                          value: entry.key,
                          child: Text(entry.value),
                        );
                      }).toList(),
                      onChanged: (NutritionGoal? value) {
                        if (value != null) setDialogState(() => goal = value);
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    DropdownButtonFormField<ActivityLevel>(
                      initialValue: activity,
                      decoration: const InputDecoration(labelText: 'سطح فعالیت'),
                      items: _activityLabels.entries
                          .map((MapEntry<ActivityLevel, String> entry) {
                        return DropdownMenuItem<ActivityLevel>(
                          value: entry.key,
                          child: Text(entry.value),
                        );
                      }).toList(),
                      onChanged: (ActivityLevel? value) {
                        if (value != null) {
                          setDialogState(() => activity = value);
                        }
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    DropdownButtonFormField<DietPattern>(
                      initialValue: diet,
                      decoration: const InputDecoration(labelText: 'الگوی غذایی'),
                      items: _dietLabels.entries
                          .map((MapEntry<DietPattern, String> entry) {
                        return DropdownMenuItem<DietPattern>(
                          value: entry.key,
                          child: Text(entry.value),
                        );
                      }).toList(),
                      onChanged: (DietPattern? value) {
                        if (value != null) setDialogState(() => diet = value);
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: <Widget>[
                        Expanded(child: Text('تعداد وعده', style: Theme.of(context).textTheme.bodyMedium)),
                        IconButton(
                          onPressed: meals <= 2
                              ? null
                              : () => setDialogState(() => meals -= 1),
                          icon: const Icon(Icons.remove_circle_outline_rounded),
                        ),
                        Text(prefs.number(meals)),
                        IconButton(
                          onPressed: meals >= 6
                              ? null
                              : () => setDialogState(() => meals += 1),
                          icon: const Icon(Icons.add_circle_outline_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('انصراف'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('ذخیره'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved != true) return;
    final weight = double.tryParse(toLatinDigits(weightController.text.trim()));
    final height = double.tryParse(toLatinDigits(heightController.text.trim()));
    final target = double.tryParse(toLatinDigits(targetController.text.trim()));
    await ref.read(profileRepositoryProvider).save(
          ProfileDraft(
            displayName: profile?.displayName ?? '',
            gender: Gender.fromCode(profile?.genderCode),
            ageYears: profile?.ageYears,
            heightCm: height,
            currentWeightKg: weight,
            targetWeightKg: target,
            activity: activity,
            goal: goal,
            diet: diet,
            mealsPerDay: meals,
            allergies: _decodeList(profile?.allergiesJson),
            restrictions: _decodeList(profile?.restrictionsJson),
            disliked: _decodeList(profile?.dislikedJson),
            hasMedicalCondition: profile?.hasMedicalCondition ?? false,
            isPregnantOrLactating: profile?.isPregnantOrLactating ?? false,
            onboardingCompleted: true,
          ),
        );
  }

  List<String> _decodeList(String? raw) {
    if (raw == null || raw.isEmpty || raw == '[]') return const <String>[];
    try {
      return (jsonDecode(raw) as List<dynamic>).cast<String>();
    } catch (_) {
      return const <String>[];
    }
  }

  Future<void> _configureAi(BuildContext context, WidgetRef ref) async {
    final config = await ref.read(aiSettingsRepositoryProvider).load();
    final hasKey = await ref.read(secureKeyStoreProvider).hasKey();
    if (!context.mounted) return;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) => _AiSheet(
        initial: config,
        hasKey: hasKey,
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تنظیمات هوش مصنوعی ذخیره شد.')),
      );
    }
  }

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    try {
      final file = await ref.read(backupServiceProvider).exportToFile();
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          title: const Text('پشتیبان ساخته شد'),
          content: SelectableText(file.path),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: file.path));
              },
              child: const Text('کپی مسیر'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('بستن'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('پشتیبان‌گیری ناموفق بود: ' + error.toString())),
      );
    }
  }

  Future<void> _exportCsv(BuildContext context, WidgetRef ref) async {
    try {
      final file = await ref.read(csvExportServiceProvider).exportDiary();
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          title: const Text('خروجی CSV ساخته شد'),
          content: SelectableText(file.path),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: file.path));
              },
              child: const Text('کپی مسیر'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('بستن'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خروجی CSV ناموفق بود: ' + error.toString())),
      );
    }
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('بازیابی پشتیبان'),
        content: const Text(
          'آخرین پشتیبان موجود در پوشه اسناد برنامه خوانده و روی داده‌های فعلی اعمال می‌شود.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('بازیابی'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final directory = await getApplicationDocumentsDirectory();
      final files = directory
          .listSync()
          .whereType<File>()
          .where((File file) =>
              file.path.contains('nutrimind-backup-') && file.path.endsWith('.json'))
          .toList()
        ..sort((File a, File b) =>
            b.statSync().modified.compareTo(a.statSync().modified));
      if (files.isEmpty) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('فایل پشتیبانی پیدا نشد.')),
        );
        return;
      }
      final content = files.first.readAsStringSync();
      await ref.read(backupServiceProvider).importMap(
            jsonDecode(content) as Map<String, dynamic>,
          );
      ref.invalidate(diaryEntriesProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('بازیابی انجام شد.')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('بازیابی ناموفق بود: ' + error.toString())),
      );
    }
  }

  Future<void> _wipe(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('پاک کردن همه داده‌ها'),
        content: const Text(
          'همه وعده‌ها، ثبت‌های وزن، آب، غذای سفارشی و پروفایل حذف می‌شوند. '
          'این کار قابل بازگشت نیست.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('پاک کن'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(backupServiceProvider).deleteAllUserData();
    if (!context.mounted) return;
    context.go('/onboarding');
  }

  void _showSafety(BuildContext context, WidgetRef ref) {
    final evaluation = ref.read(nutritionEvaluationProvider);
    final targets = evaluation?.targets;
    showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('چطور هدف محاسبه شد؟'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (targets == null)
                const Text('داده کافی برای محاسبه وجود ندارد.')
              else ...<Widget>[
                ...targets.explanation.map(
                  (ExplainStep step) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          step.title,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        Text(
                          step.detail,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ),
                ...targets.safetyFlags.map(
                  (SafetyFlag flag) => Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Text(
                      '• ' + flag.message,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('بستن'),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.xl,
        bottom: AppSpacing.sm,
        right: AppSpacing.sm,
      ),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

/// Identity card at the top of settings: avatar, name, and the live targets.
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.profile,
    required this.evaluation,
    required this.preferences,
    required this.onTap,
  });

  final Profile? profile;
  final NutritionEvaluation? evaluation;
  final Preferences preferences;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.nutritionColors;
    final name = profile?.displayName ?? '';
    final targets = evaluation?.targets;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[colors.heroStart, colors.heroEnd],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  name.isEmpty ? 'ن' : name.substring(0, 1),
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      name.isEmpty ? 'پروفایل من' : name,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      targets == null
                          ? 'برای محاسبه هدف، پروفایل را کامل کن.'
                          : preferences.kcal(targets.calories) +
                              ' · پروتئین ' +
                              preferences.gram(targets.proteinG),
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_left_rounded,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
          if (targets != null) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: _MiniStat(
                    label: 'کالری',
                    value: preferences.number(targets.calories),
                    color: colors.calories,
                  ),
                ),
                Expanded(
                  child: _MiniStat(
                    label: 'پروتئین',
                    value: preferences.number(targets.proteinG),
                    color: colors.protein,
                  ),
                ),
                Expanded(
                  child: _MiniStat(
                    label: 'کربوهیدرات',
                    value: preferences.number(targets.carbsG),
                    color: colors.carbs,
                  ),
                ),
                Expanded(
                  child: _MiniStat(
                    label: 'چربی',
                    value: preferences.number(targets.fatG),
                    color: colors.fat,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Container(
              width: 6,
              height: 6,
              margin: const EdgeInsets.only(left: 4),
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.labelSmall,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Text(value, style: theme.textTheme.titleSmall),
        ),
      ],
    );
  }
}

/// Pill segment control matching the progress page range picker.
class _Segmented<T> extends StatelessWidget {
  const _Segmented({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;
  final List<({T value, String label})> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        children: <Widget>[
          for (final option in options)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(option.value),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: option.value == value ? scheme.surface : null,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    boxShadow: option.value == value
                        ? AppShadows.card(theme.brightness)
                        : null,
                  ),
                  child: Text(
                    option.label,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: option.value == value
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                      fontWeight: option.value == value
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TileIcon extends StatelessWidget {
  const _TileIcon({required this.icon, this.destructive = false});

  final IconData icon;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = destructive ? scheme.error : scheme.primary;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Icon(icon, size: 18, color: color),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: <Widget>[
        _TileIcon(icon: icon),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: theme.textTheme.bodyLarge),
              Text(subtitle, style: theme.textTheme.labelSmall),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Switch.adaptive(value: value, onChanged: onChanged),
      ],
    );
  }
}

class _TileRow extends StatelessWidget {
  const _TileRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
        child: Row(
          children: <Widget>[
            _TileIcon(icon: icon, destructive: destructive),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: destructive ? scheme.error : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: theme.textTheme.labelSmall),
                ],
              ),
            ),
            Icon(
              Icons.chevron_left_rounded,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _AiSheet extends ConsumerStatefulWidget {
  const _AiSheet({required this.initial, required this.hasKey});

  final AiConfig initial;
  final bool hasKey;

  @override
  ConsumerState<_AiSheet> createState() => _AiSheetState();
}

class _AiSheetState extends ConsumerState<_AiSheet> {
  late String _provider = widget.initial.providerId;
  late final TextEditingController _model = TextEditingController(
    text: widget.initial.modelId,
  );
  late final TextEditingController _baseUrl = TextEditingController(
    text: widget.initial.baseUrl,
  );
  late final TextEditingController _key = TextEditingController();
  late bool _consent = widget.initial.consentGranted;
  late bool _hasKey = widget.hasKey;

  static const Map<String, String> _providers = <String, String>{
    'none': 'غیرفعال (کاملاً آفلاین)',
    'openai': 'OpenAI',
    'gemini': 'Google Gemini (سازگار با OpenAI)',
    'custom': 'سرویس سازگار با OpenAI',
  };

  @override
  void dispose() {
    _model.dispose();
    _baseUrl.dispose();
    _key.dispose();
    super.dispose();
  }

  void _applyPreset(String provider) {
    switch (provider) {
      case 'openai':
        _baseUrl.text = 'https://api.openai.com/v1';
        if (_model.text.isEmpty) _model.text = 'gpt-4o-mini';
      case 'gemini':
        _baseUrl.text = 'https://generativelanguage.googleapis.com/v1beta/openai';
        if (_model.text.isEmpty) _model.text = 'gemini-2.0-flash';
    }
  }

  Future<void> _save() async {
    final provider = _consent ? _provider : 'none';
    final config = AiConfig(
      providerId: provider,
      modelId: _model.text.trim(),
      baseUrl: _baseUrl.text.trim().isEmpty
          ? 'https://api.openai.com/v1'
          : _baseUrl.text.trim(),
      onlineEnabled: provider != 'none' && _consent,
      consentGranted: _consent,
    );
    await ref.read(aiSettingsRepositoryProvider).save(config);
    final key = _key.text.trim();
    if (key.isNotEmpty) {
      await ref.read(secureKeyStoreProvider).write(key);
      _hasKey = true;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.md,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text('مدل بیرونی (اختیاری)', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'NutriMind بدون این بخش هم کامل کار می‌کند. اگر فعال کنی، '
              'فقط متن سؤالت و خلاصه عددی همان روز به سرویس انتخابی می‌رود و '
              'کلید در Keychain دستگاه ذخیره می‌شود.',
              style: theme.textTheme.labelSmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            DropdownButtonFormField<String>(
              initialValue: _provider,
              decoration: const InputDecoration(labelText: 'سرویس'),
              items: _providers.entries.map((MapEntry<String, String> entry) {
                return DropdownMenuItem<String>(
                  value: entry.key,
                  child: Text(entry.value),
                );
              }).toList(),
              onChanged: (String? value) {
                if (value == null) return;
                setState(() {
                  _provider = value;
                  _applyPreset(value);
                });
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _baseUrl,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'آدرس پایه API'),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _model,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'نام مدل'),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _key,
              textDirection: TextDirection.ltr,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'کلید API',
                hintText: _hasKey ? 'ذخیره شده — برای تغییر بنویس' : 'اختیاری',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _consent,
              title: const Text('رضایت برای ارسال داده به سرویس بیرونی'),
              subtitle: const Text(
                'بدون این اجازه هیچ درخواستی ارسال نمی‌شود. هر زمان می‌توانی خاموش کنی.',
              ),
              onChanged: (bool value) => setState(() => _consent = value),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                if (_hasKey)
                  TextButton(
                    onPressed: () async {
                      await ref.read(secureKeyStoreProvider).delete();
                      if (!mounted) return;
                      setState(() => _hasKey = false);
                    },
                    child: const Text('حذف کلید'),
                  ),
                const Spacer(),
                FilledButton(
                  onPressed: _save,
                  child: const Text('ذخیره'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

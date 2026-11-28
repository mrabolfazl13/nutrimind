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
            AppCard(
              onTap: () => _editProfile(context, ref, profile),
              child: Row(
                children: <Widget>[
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Text(
                      (profile?.displayName.isEmpty ?? true)
                          ? 'ن'
                          : profile!.displayName.substring(0, 1),
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          (profile?.displayName.isEmpty ?? true)
                              ? 'پروفایل من'
                              : profile!.displayName,
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          evaluation?.targets == null
                              ? 'برای محاسبه هدف، پروفایل را کامل کن.'
                              : preferences.kcal(evaluation!.targets!.calories) +
                                  ' · پروتئین ' +
                                  preferences.gram(
                                    evaluation.targets!.proteinG,
                                  ) +
                                  ' در روز',
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_left_rounded),
                ],
              ),
            ),
            _SectionTitle('ظاهر'),
            AppCard(
              child: Column(
                children: <Widget>[
                  _LabeledRow(
                    label: 'حالت نمایش',
                    child: SegmentedButton<AppThemeMode>(
                      segments: const <ButtonSegment<AppThemeMode>>[
                        ButtonSegment<AppThemeMode>(
                          value: AppThemeMode.system,
                          label: Text('سیستم'),
                        ),
                        ButtonSegment<AppThemeMode>(
                          value: AppThemeMode.light,
                          label: Text('روشن'),
                        ),
                        ButtonSegment<AppThemeMode>(
                          value: AppThemeMode.dark,
                          label: Text('تیره'),
                        ),
                      ],
                      selected: <AppThemeMode>{preferences.themeMode},
                      showSelectedIcon: false,
                      style: const ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onSelectionChanged: (Set<AppThemeMode> value) => ref
                          .read(preferencesProvider.notifier)
                          .setThemeMode(value.first),
                    ),
                  ),
                  const Divider(height: AppSpacing.xl),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('اعداد فارسی'),
                    subtitle: const Text(
                      'نمایش اعداد با ارقام فارسی؛ ورودی‌ها همیشه پذیرفته می‌شوند.',
                    ),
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        (ai?.isConfigured ?? false)
                            ? Icons.cloud_done_outlined
                            : Icons.cloud_off_rounded,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              (ai?.isConfigured ?? false)
                                  ? 'مدل بیرونی متصل است'
                                  : 'همه تحلیل‌ها آفلاین انجام می‌شوند',
                              style: theme.textTheme.bodyLarge,
                            ),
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
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton(
                    onPressed: () => _configureAi(context, ref),
                    child: const Text('تنظیم مدل بیرونی (اختیاری)'),
                  ),
                ],
              ),
            ),
            _SectionTitle('داده‌ها و حریم خصوصی'),
            AppCard(
              child: Column(
                children: <Widget>[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.save_alt_rounded),
                    title: const Text('پشتیبان‌گیری از داده‌ها'),
                    subtitle: const Text('یک فایل JSON شامل وعده‌ها، وزن و پروفایل'),
                    trailing: const Icon(Icons.chevron_left_rounded),
                    onTap: () => _export(context, ref),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.table_view_rounded),
                    title: const Text('خروجی CSV وعده‌ها'),
                    subtitle: const Text('فایل قابل باز شدن در اکسل، فقط روی دستگاه'),
                    trailing: const Icon(Icons.chevron_left_rounded),
                    onTap: () => _exportCsv(context, ref),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.restore_rounded),
                    title: const Text('بازیابی آخرین پشتیبان'),
                    subtitle: const Text('از پوشه اسناد همین برنامه'),
                    trailing: const Icon(Icons.chevron_left_rounded),
                    onTap: () => _restore(context, ref),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.delete_forever_outlined,
                      color: theme.colorScheme.error,
                    ),
                    title: Text(
                      'پاک کردن همه داده‌ها',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                    subtitle: const Text('وعده‌ها، وزن، آب و پروفایل'),
                    onTap: () => _wipe(context, ref),
                  ),
                ],
              ),
            ),
            _SectionTitle('درباره'),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'NutriMind AI · نسخه ' + appVersion,
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: AppSpacing.xs),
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
                  const Divider(height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.system_update_rounded),
                    title: const Text('به‌روزرسانی برنامه'),
                    subtitle: Text(
                      'نسخه فعلی ' + appVersion + ' · بررسی خودکار روزانه',
                    ),
                    trailing: const Icon(Icons.chevron_left_rounded),
                    onTap: () => showUpdateDialog(context),
                  ),
                  const Divider(height: 1),
                  Wrap(
                    spacing: AppSpacing.sm,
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
        top: AppSpacing.lg,
        bottom: AppSpacing.sm,
        right: AppSpacing.xs,
      ),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
      ),
    );
  }
}

class _LabeledRow extends StatelessWidget {
  const _LabeledRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyLarge),
        ),
        child,
      ],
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/formatting.dart';
import '../../../app/preferences.dart';
import '../../../app/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/ui/app_card.dart';
import '../../../app/ui/empty_state.dart';
import '../../../app/ui/macro_bar.dart';
import '../../../app/ui/nutrition_ring.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/repositories/diary_repository.dart';
import '../../../core/nutrition/nutrients.dart';
import '../../../core/nutrition/nutrition_models.dart';
import '../../../core/nutrition/weight_trend.dart';
import '../../../core/utils/dates.dart';
import '../../coach/domain/coach_engine.dart';
import '../../meals/meal_types.dart';
import '../../shell/home_shell.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final evaluation = ref.watch(nutritionEvaluationProvider);
    return Scaffold(
      body: SafeArea(
        child: profile.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace stack) => ErrorView(
            message: 'خواندن پروفایل ناموفق بود.',
            onRetry: () => ref.invalidate(profileProvider),
          ),
          data: (Profile? profile) {
            if (profile == null || evaluation == null || evaluation.targets == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return _DashboardBody(profile: profile, targets: evaluation.targets!);
          },
        ),
      ),
    );
  }
}

class _DashboardBody extends ConsumerWidget {
  const _DashboardBody({required this.profile, required this.targets});

  final Profile profile;
  final NutritionTargets targets;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(selectedDayProvider);
    final preferences = ref.watch(preferencesProvider);
    final consumed =
        ref.watch(diaryTotalsProvider(today)).value ?? Nutrients.zero;
    final water = ref.watch(waterProvider(today)).value ?? 0;
    final weights = ref.watch(weightLogsProvider).value ?? const <WeightLog>[];
    final entries =
        ref.watch(diaryEntriesProvider(today)).value ?? const <DiaryEntry>[];

    final trend = WeightTrendAnalyzer().analyze(
      weights
          .map((WeightLog log) => WeightPoint(
                day: parseDateKey(log.logDate),
                weightKg: log.weightKg,
              ))
          .toList(),
    );

    final byMeal = <MealType, List<DiaryEntry>>{
      for (final meal in MealType.values) meal: <DiaryEntry>[],
    };
    for (final entry in entries) {
      byMeal[MealType.fromCode(entry.entry.mealTypeCode)]!.add(entry);
    }

    final coach = const LocalCoach().briefing(
      CoachContext(
        consumed: consumed,
        targets: targets,
        waterMl: water,
        entriesCount: entries.length,
        weeklyTrendKg: trend.sufficientData ? trend.weeklyRateKg : null,
        streakDays: 0,
        hasMedicalCondition: profile.hasMedicalCondition,
        profileName: profile.displayName.isEmpty ? 'دوست من' : profile.displayName,
      ),
    );

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(profileProvider);
        ref.invalidate(weightLogsProvider);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.huge,
        ),
        children: <Widget>[
          _Header(profile: profile, preferences: preferences),
          const SizedBox(height: AppSpacing.xl),
          _CalorieHero(
            targets: targets,
            consumed: consumed,
            preferences: preferences,
            onAdd: () => openFoodSearch(
              context,
              mealCode: MealType.current().code,
              date: today,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _MacroRow(targets: targets, consumed: consumed, preferences: preferences),
          const SizedBox(height: AppSpacing.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _WaterCard(
                  waterMl: water,
                  targetMl: targets.waterMl,
                  preferences: preferences,
                  onAdd: () async {
                    await ref.read(waterRepositoryProvider).add(today, 250);
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _WeightCard(
                  weightKg: weights.isEmpty ? null : weights.first.weightKg,
                  targetKg: profile.targetWeightKg,
                  preview: preferences.number(
                    weights.isEmpty ? 0 : weights.first.weightKg,
                    decimals: 0,
                  ),
                  weeklyChangeKg:
                      trend.sufficientData ? trend.weeklyRateKg : null,
                  onOpen: () => context.go('/progress'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          SectionHeader(
            title: 'وعده‌های امروز',
            actionLabel: 'دفتر غذا',
            onAction: () => context.go('/diary'),
          ),
          ...MealType.values.map((MealType meal) {
            final items = byMeal[meal]!;
            return _MealRow(
              meal: meal,
              entries: items,
              preferences: preferences,
              onAdd: () => openFoodSearch(
                context,
                mealCode: meal.code,
                date: today,
              ),
            );
          }),
          const SizedBox(height: AppSpacing.lg),
          _InsightCard(
            message: coach.message,
            hasMedical: profile.hasMedicalCondition,
          ),
        ],
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.profile, required this.preferences});

  final Profile profile;
  final Preferences preferences;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'صبح بخیر'
        : hour < 17
            ? 'وقت بخیر'
            : hour < 21
                ? 'عصر بخیر'
                : 'شب بخیر';
    final name = profile.displayName.trim();
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                name.isEmpty ? greeting : greeting + '، ' + name,
                style: theme.textTheme.headlineMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                preferences.jalaliLong(DateTime.now()),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Material(
          color: scheme.surface,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => context.go('/settings'),
            child: Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Text(
                name.isEmpty ? 'ن' : name.substring(0, 1),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CalorieHero extends StatelessWidget {
  const _CalorieHero({
    required this.targets,
    required this.consumed,
    required this.preferences,
    required this.onAdd,
  });

  final NutritionTargets targets;
  final Nutrients consumed;
  final Preferences preferences;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final remaining = targets.calories - consumed.calories;
    final progress = targets.calories <= 0
        ? 0.0
        : (consumed.calories / targets.calories).clamp(0.0, 1.0);
    final percent = targets.calories <= 0
        ? 0
        : (consumed.calories / targets.calories * 100).round();

    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'امروز',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: Colors.white.withValues(alpha: 0.82),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  targets.dayType,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Center(
            child: NutritionRing(
              value: progress,
              size: 176,
              strokeWidth: 13,
              colors: const <Color>[Color(0xFFFFFFFF), Color(0xFF9BE7D6)],
              trackColor: Colors.white.withValues(alpha: 0.16),
              semanticLabel:
                  '${consumed.calories.round()} از ${targets.calories.round()} کیلوکالری',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    remaining.abs().round().toString(),
                    style: theme.textTheme.displayMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    remaining >= 0 ? 'باقی‌مانده' : 'بیش از هدف',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              _HeroStat(
                value: consumed.calories.round().toString(),
                label: 'خورده‌شده',
              ),
              _HeroDivider(),
              _HeroStat(
                value: targets.calories.round().toString(),
                label: 'هدف',
              ),
              _HeroDivider(),
              _HeroStat(value: percent.toString() + '٪', label: 'پیشرفت'),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onAdd,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: theme.colorScheme.primary,
                minimumSize: const Size.fromHeight(50),
              ),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('ثبت غذا'),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: <Widget>[
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: Colors.white.withValues(alpha: 0.68),
          ),
        ),
      ],
    );
  }
}

class _HeroDivider extends StatelessWidget {
  const _HeroDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 26,
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      color: Colors.white.withValues(alpha: 0.18),
    );
  }
}

/// Three macro tiles instead of a list of bars: one glance, one number each.
class _MacroRow extends StatelessWidget {
  const _MacroRow({
    required this.targets,
    required this.consumed,
    required this.preferences,
  });

  final NutritionTargets targets;
  final Nutrients consumed;
  final Preferences preferences;

  @override
  Widget build(BuildContext context) {
    final colors = context.nutritionColors;
    return Row(
      children: <Widget>[
        Expanded(
          child: _MacroTile(
            label: 'پروتئین',
            consumed: consumed.proteinG,
            target: targets.proteinG,
            color: colors.protein,
            preferences: preferences,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _MacroTile(
            label: 'کربوهیدرات',
            consumed: consumed.carbsG,
            target: targets.carbsG,
            color: colors.carbs,
            preferences: preferences,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _MacroTile(
            label: 'چربی',
            consumed: consumed.fatG,
            target: targets.fatG,
            color: colors.fat,
            preferences: preferences,
          ),
        ),
      ],
    );
  }
}

class _MacroTile extends StatelessWidget {
  const _MacroTile({
    required this.label,
    required this.consumed,
    required this.target,
    required this.color,
    required this.preferences,
  });

  final String label;
  final double consumed;
  final double target;
  final Color color;
  final Preferences preferences;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = target <= 0 ? 0.0 : (consumed / target).clamp(0.0, 1.0);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.labelSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                preferences.number(consumed.round()),
                style: theme.textTheme.titleLarge?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                ' / ' + preferences.number(target.round()),
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: progress),
              duration: const Duration(milliseconds: 750),
              curve: Curves.easeOutCubic,
              builder: (BuildContext context, double value, Widget? _) {
                return LinearProgressIndicator(
                  value: value,
                  minHeight: 5,
                  backgroundColor: color.withValues(alpha: 0.14),
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WaterCard extends StatelessWidget {
  const _WaterCard({
    required this.waterMl,
    required this.targetMl,
    required this.preferences,
    required this.onAdd,
  });

  final int waterMl;
  final int targetMl;
  final Preferences preferences;
  final Future<void> Function() onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.nutritionColors;
    final progress = targetMl <= 0 ? 0.0 : (waterMl / targetMl).clamp(0.0, 1.0);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.water_drop_rounded, size: 18, color: colors.water),
          const SizedBox(height: AppSpacing.sm),
          Text('آب', style: theme.textTheme.labelSmall),
          const SizedBox(height: 2),
          Text(
            (waterMl / 1000).toStringAsFixed(1) +
                ' از ' +
                (targetMl / 1000).toStringAsFixed(1) +
                ' لیتر',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: colors.water.withValues(alpha: 0.14),
              valueColor: AlwaysStoppedAnimation<Color>(colors.water),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => onAdd(),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: colors.water,
              ),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('۲۵۰ میلی‌لیتر'),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeightCard extends StatelessWidget {
  const _WeightCard({
    required this.weightKg,
    required this.targetKg,
    required this.preview,
    required this.weeklyChangeKg,
    required this.onOpen,
  });

  final double? weightKg;
  final double? targetKg;
  final String preview;
  final double? weeklyChangeKg;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.nutritionColors;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.monitor_weight_outlined, size: 18, color: colors.calories),
          const SizedBox(height: AppSpacing.sm),
          Text('وزن', style: theme.textTheme.labelSmall),
          const SizedBox(height: 2),
          Text(
            weightKg == null ? 'ثبت نشده' : preview + ' کیلوگرم',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            weeklyChangeKg == null
                ? (targetKg == null
                    ? 'هدف تعیین نشده'
                    : 'هدف: ' + targetKg!.toStringAsFixed(1) + ' کیلوگرم')
                : (weeklyChangeKg! >= 0 ? '+' : '') +
                    weeklyChangeKg!.toStringAsFixed(2) +
                    ' کیلوگرم در هفته',
            style: theme.textTheme.labelSmall,
            maxLines: 2,
          ),
        ],
      ),
    );
  }
}

class _MealRow extends StatelessWidget {
  const _MealRow({
    required this.meal,
    required this.entries,
    required this.preferences,
    required this.onAdd,
  });

  final MealType meal;
  final List<DiaryEntry> entries;
  final Preferences preferences;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.nutritionColors;
    final kcal = entries.fold<double>(
      0,
      (double sum, DiaryEntry entry) => sum + entry.nutrients.calories,
    );
    final hasFood = entries.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: colors.calories.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(meal.icon, size: 20, color: colors.calories),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(meal.label, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 1),
                  Text(
                    hasFood
                        ? entries.length.toString() +
                            ' مورد · ' +
                            preferences.number(kcal.round()) +
                            ' کیلوکالری'
                        : 'چیزی ثبت نشده',
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ),
            ),
            if (hasFood)
              Text(
                preferences.number(kcal.round()),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colors.calories,
                ),
              ),
            IconButton(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              visualDensity: VisualDensity.compact,
              tooltip: 'افزودن به ' + meal.label,
            ),
          ],
        ),
      ),
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.message, required this.hasMedical});

  final String message;
  final bool hasMedical;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      gradient: LinearGradient(
        begin: AlignmentDirectional.topStart,
        end: AlignmentDirectional.bottomEnd,
        colors: <Color>[
          scheme.secondaryContainer.withValues(alpha: 0.7),
          scheme.surface,
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: scheme.secondary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: 17,
                  color: scheme.secondary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text('تحلیل امروز', style: theme.textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(message, style: theme.textTheme.bodyMedium),
          if (!hasMedical) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                Icon(
                  Icons.lock_outline_rounded,
                  size: 13,
                  color: scheme.onSurface.withValues(alpha: 0.4),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'محاسبه محلی، بدون ارسال داده به سرور.',
                    style: theme.textTheme.labelSmall,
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

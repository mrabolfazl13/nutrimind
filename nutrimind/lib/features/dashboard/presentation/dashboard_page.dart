import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/formatting.dart';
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
          _Header(profile: profile),
          const SizedBox(height: AppSpacing.xl),
          _CalorieHero(
            targets: targets,
            consumed: consumed,
            onAdd: () => openFoodSearch(
              context,
              mealCode: MealType.current().code,
              date: today,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _MacroCard(targets: targets, consumed: consumed),
          const SizedBox(height: AppSpacing.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: _WaterCard(
                  waterMl: water,
                  targetMl: targets.waterMl,
                  onAdd: () async {
                    await ref.read(waterRepositoryProvider).add(today, 250);
                  },
                  onReset: () async {
                    await ref.read(waterRepositoryProvider).resetDay(today);
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _WeightCard(
                  weightKg: weights.isEmpty ? null : weights.first.weightKg,
                  targetKg: profile.targetWeightKg,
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
              onAdd: () => openFoodSearch(
                context,
                mealCode: meal.code,
                date: today,
              ),
            );
          }),
          const SizedBox(height: AppSpacing.lg),
          _InsightCard(message: coach.message, hasMedical: profile.hasMedicalCondition),
        ],
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.profile});

  final Profile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(preferencesProvider);
    final theme = Theme.of(context);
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
              ),
              const SizedBox(height: 2),
              Text(
                preferences.jalaliLong(DateTime.now()),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            name.isEmpty ? 'ن' : name.substring(0, 1),
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onPrimaryContainer,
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
    required this.onAdd,
  });

  final NutritionTargets targets;
  final Nutrients consumed;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final remaining = targets.calories - consumed.calories;
    final progress = targets.calories <= 0
        ? 0.0
        : (consumed.calories / targets.calories).clamp(0.0, 1.0);
    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'امروز',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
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
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: <Widget>[
              NutritionRing(
                value: progress,
                size: 132,
                strokeWidth: 12,
                colors: const <Color>[
                  Color(0xFFFFFFFF),
                  Color(0xFF9BE7D6),
                ],
                trackColor: Colors.white.withValues(alpha: 0.18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      remaining.abs().round().toString(),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      remaining >= 0 ? 'باقیمانده' : 'بیش از هدف',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      consumed.calories.round().toString() +
                          ' / ' +
                          targets.calories.round().toString(),
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'کیلوکالری مصرف‌شده',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _HeroLine(
                      label: 'پروتئین',
                      value: consumed.proteinG.round().toString() +
                          ' / ' +
                          targets.proteinG.round().toString() +
                          ' گ',
                    ),
                    _HeroLine(
                      label: 'کربوهیدرات',
                      value: consumed.carbsG.round().toString() +
                          ' / ' +
                          targets.carbsG.round().toString() +
                          ' گ',
                    ),
                    _HeroLine(
                      label: 'چربی',
                      value: consumed.fatG.round().toString() +
                          ' / ' +
                          targets.fatG.round().toString() +
                          ' گ',
                    ),
                  ],
                ),
              ),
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
                minimumSize: const Size.fromHeight(46),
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

class _HeroLine extends StatelessWidget {
  const _HeroLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: Colors.white.withValues(alpha: 0.72),
              ),
            ),
          ),
          Text(
            value,
            style: theme.textTheme.labelMedium?.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _MacroCard extends StatelessWidget {
  const _MacroCard({required this.targets, required this.consumed});

  final NutritionTargets targets;
  final Nutrients consumed;

  @override
  Widget build(BuildContext context) {
    final colors = context.nutritionColors;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          MacroBar(
            label: 'پروتئین',
            valueText: consumed.proteinG.round().toString() +
                ' از ' +
                targets.proteinG.round().toString() +
                ' گرم',
            progress: targets.proteinG == 0
                ? 0
                : consumed.proteinG / targets.proteinG,
            color: colors.protein,
          ),
          const SizedBox(height: AppSpacing.md),
          MacroBar(
            label: 'کربوهیدرات',
            valueText: consumed.carbsG.round().toString() +
                ' از ' +
                targets.carbsG.round().toString() +
                ' گرم',
            progress: targets.carbsG == 0
                ? 0
                : consumed.carbsG / targets.carbsG,
            color: colors.carbs,
          ),
          const SizedBox(height: AppSpacing.md),
          MacroBar(
            label: 'چربی',
            valueText: consumed.fatG.round().toString() +
                ' از ' +
                targets.fatG.round().toString() +
                ' گرم',
            progress:
                targets.fatG == 0 ? 0 : consumed.fatG / targets.fatG,
            color: colors.fat,
          ),
          const SizedBox(height: AppSpacing.md),
          MacroBar(
            label: 'فیبر',
            valueText: consumed.fiberG.round().toString() +
                ' از ' +
                targets.fiberG.round().toString() +
                ' گرم',
            progress: targets.fiberG == 0
                ? 0
                : consumed.fiberG / targets.fiberG,
            color: colors.fiber,
            compact: true,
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
    required this.onAdd,
    required this.onReset,
  });

  final int waterMl;
  final int targetMl;
  final Future<void> Function() onAdd;
  final Future<void> Function() onReset;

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
          Row(
            children: <Widget>[
              Icon(Icons.water_drop_rounded, size: 18, color: colors.water),
              const SizedBox(width: 6),
              Text('آب', style: theme.textTheme.labelLarge),
              const Spacer(),
              Text(
                (progress * 100).round().toString() + '٪',
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            (waterMl / 1000).toStringAsFixed(1) + ' از ' +
                (targetMl / 1000).toStringAsFixed(1) + ' لیتر',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: colors.water.withValues(alpha: 0.14),
              valueColor: AlwaysStoppedAnimation<Color>(colors.water),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              IconButton.filledTonal(
                onPressed: onAdd,
                iconSize: 18,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.add_rounded),
                tooltip: 'افزودن ۲۵۰ میلی‌لیتر',
              ),
              IconButton(
                onPressed: onReset,
                iconSize: 18,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.restart_alt_rounded),
                tooltip: 'بازنشانی آب امروز',
              ),
            ],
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
    required this.weeklyChangeKg,
    required this.onOpen,
  });

  final double? weightKg;
  final double? targetKg;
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
          Row(
            children: <Widget>[
              Icon(Icons.monitor_weight_outlined,
                  size: 18, color: colors.calories),
              const SizedBox(width: 6),
              Text('وزن', style: theme.textTheme.labelLarge),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            weightKg == null ? 'ثبت نشده' : weightKg!.toStringAsFixed(1) + ' کیلوگرم',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 2),
          Text(
            weeklyChangeKg == null
                ? (targetKg == null ? 'هدف تعیین نشده' : 'هدف: ' + targetKg!.toStringAsFixed(1))
                : (weeklyChangeKg! >= 0 ? '+' : '') +
                    weeklyChangeKg!.toStringAsFixed(2) +
                    ' کیلوگرم در هفته',
            style: theme.textTheme.labelSmall,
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
    required this.onAdd,
  });

  final MealType meal;
  final List<DiaryEntry> entries;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.nutritionColors;
    final kcal = entries.fold<double>(
      0,
      (double sum, DiaryEntry entry) => sum + entry.nutrients.calories,
    );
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
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.calories.withValues(alpha: 0.1),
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
                  Text(
                    entries.isEmpty
                        ? 'چیزی ثبت نشده'
                        : entries.length.toString() +
                            ' مورد · ' +
                            kcal.round().toString() +
                            ' کیلوکالری',
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onAdd,
              icon: const Icon(Icons.add_circle_outline_rounded),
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
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.auto_awesome_rounded,
                size: 20,
                color: theme.colorScheme.secondary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text('تحلیل امروز', style: theme.textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(message, style: theme.textTheme.bodyMedium),
          if (!hasMedical) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'محاسبه محلی، بدون ارسال داده به سرور.',
              style: theme.textTheme.labelSmall,
            ),
          ],
        ],
      ),
    );
  }
}

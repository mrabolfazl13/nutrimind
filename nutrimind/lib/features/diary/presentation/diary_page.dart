import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/formatting.dart';
import '../../../app/preferences.dart';
import '../../../app/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/ui/app_card.dart';
import '../../../app/ui/empty_state.dart';
import '../../../app/ui/macro_bar.dart';
import '../../../app/ui/nutrition_ring.dart';
import '../../../app/ui/week_strip.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/repositories/diary_repository.dart';
import '../../../core/nutrition/nutrients.dart';
import '../../../core/nutrition/nutrition_models.dart';
import '../../../core/nutrition/portions.dart';
import '../../foods/presentation/portion_sheet.dart';
import '../../meals/meal_types.dart';
import '../../shell/home_shell.dart';

class DiaryPage extends ConsumerWidget {
  const DiaryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = ref.watch(selectedDayProvider);
    final preferences = ref.watch(preferencesProvider);
    final evaluation = ref.watch(nutritionEvaluationProvider);
    final entriesAsync = ref.watch(diaryEntriesProvider(day));
    final theme = Theme.of(context);
    // Read the day's food ids first, then fetch every measure in one query, so
    // each row can say "۲ کف دست" without a per-row lookup.
    final dayFoodIds = entriesAsync.value
            ?.map((DiaryEntry e) => e.food.id)
            .toSet() ??
        const <int>{};
    final measuresByFood = ref
            .watch(portionsForFoodsProvider(foodIdsKey(dayFoodIds)))
            .value ??
        const <int, List<PortionMeasure>>{};

    return Scaffold(
      appBar: AppBar(
        title: const Text('دفتر غذا'),
        actions: <Widget>[
          IconButton(
            tooltip: 'برو به امروز',
            onPressed: () => ref.read(selectedDayProvider.notifier).selectToday(),
            icon: const Icon(Icons.today_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openFoodSearch(
          context,
          mealCode: MealType.current().code,
          date: day,
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('ثبت غذا'),
      ),
      body: SafeArea(
        top: false,
        child: entriesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace stack) => ErrorView(
            message: 'خواندن وعده‌ها ناموفق بود.',
            onRetry: () => ref.invalidate(diaryEntriesProvider(day)),
          ),
          data: (List<DiaryEntry> entries) {
            final totals = entries.fold<Nutrients>(
              Nutrients.zero,
              (Nutrients sum, DiaryEntry entry) => sum + entry.nutrients,
            );
            final byMeal = <MealType, List<DiaryEntry>>{
              for (final meal in MealType.values) meal: <DiaryEntry>[],
            };
            for (final entry in entries) {
              byMeal[MealType.fromCode(entry.entry.mealTypeCode)]!.add(entry);
            }
            return Column(
              children: <Widget>[
                const SizedBox(height: AppSpacing.sm),
                WeekStrip(
                  selected: day,
                  formatting: preferences,
                  onSelect: (DateTime value) =>
                      ref.read(selectedDayProvider.notifier).select(value),
                ),
                const SizedBox(height: AppSpacing.md),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: Row(
                    children: <Widget>[
                      Text(
                        preferences.relativeDay(day),
                        style: theme.textTheme.titleMedium,
                      ),
                      const Spacer(),
                      if (entries.isNotEmpty)
                        Text(
                          entries.length.toString() + ' مورد',
                          style: theme.textTheme.labelSmall,
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      120,
                    ),
                    children: <Widget>[
                      if (entries.isEmpty)
                        EmptyState(
                          icon: Icons.no_meals_rounded,
                          title: 'هنوز چیزی ثبت نشده',
                          message: 'با ثبت اولین وعده، محاسبه کالری و درشت‌مغذی‌ها شروع می‌شود.',
                          actionLabel: 'جست‌وجوی غذا',
                          onAction: () => openFoodSearch(
                            context,
                            mealCode: MealType.current().code,
                            date: day,
                          ),
                        ),
                      ...MealType.values.map((MealType meal) {
                        final items = byMeal[meal]!;
                        return _MealSection(
                          meal: meal,
                          entries: items,
                          measures: measuresByFood,
                          preferences: preferences,
                          onAdd: () => openFoodSearch(
                            context,
                            mealCode: meal.code,
                            date: day,
                          ),
                          onEdit: (DiaryEntry entry) => _editEntry(
                            context,
                            ref,
                            entry,
                          ),
                          onDelete: (DiaryEntry entry) => ref
                              .read(diaryRepositoryProvider)
                              .deleteEntry(entry.entry.id),
                        );
                      }),
                    ],
                  ),
                ),
                if (evaluation?.targets != null)
                  _DiarySummary(
                    totals: totals,
                    targets: evaluation!.targets!,
                    preferences: preferences,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _editEntry(
    BuildContext context,
    WidgetRef ref,
    DiaryEntry entry,
  ) async {
    final measures =
        await ref.read(foodRepositoryProvider).portionsOf(entry.food.id);
    if (!context.mounted) return;
    final grams = await showPortionSheet(
      context,
      food: entry.food,
      measures: resolvePortions(<({String label, double grams, bool isDefault})>[
        for (final FoodPortion row in measures)
          (label: row.label, grams: row.grams, isDefault: row.isDefault),
      ]),
      initialGrams: entry.entry.grams,
      confirmLabel: 'ذخیره',
    );
    if (grams == null || grams <= 0) return;
    await ref.read(diaryRepositoryProvider).updateGrams(entry.entry.id, grams);
  }
}
class _MealSection extends StatelessWidget {
  const _MealSection({
    required this.meal,
    required this.entries,
    required this.measures,
    required this.preferences,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  final MealType meal;
  final List<DiaryEntry> entries;
  final Map<int, List<PortionMeasure>> measures;
  final Preferences preferences;
  final VoidCallback onAdd;
  final ValueChanged<DiaryEntry> onEdit;
  final ValueChanged<DiaryEntry> onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.nutritionColors;
    final kcal = entries.fold<double>(
      0,
      (double sum, DiaryEntry entry) => sum + entry.nutrients.calories,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.xs,
        ),
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: colors.calories.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Icon(meal.icon, size: 17, color: colors.calories),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(meal.label, style: theme.textTheme.titleMedium),
                  ),
                  if (kcal > 0)
                    Text(
                      preferences.number(kcal.round()) + ' کیلوکالری',
                      style: theme.textTheme.labelSmall,
                    ),
                  IconButton(
                    onPressed: onAdd,
                    iconSize: 20,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.add_rounded),
                    tooltip: 'افزودن به ' + meal.label,
                  ),
                ],
              ),
            ),
            if (entries.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    'وعده‌ای ثبت نشده است.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              )
            else
              ...entries.map((DiaryEntry entry) {
                return Dismissible(
                  key: ValueKey<int>(entry.entry.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    margin: const EdgeInsets.symmetric(vertical: 2),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    alignment: AlignmentDirectional.centerEnd,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.error.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Icon(
                      Icons.delete_outline_rounded,
                      color: theme.colorScheme.error,
                    ),
                  ),
                  onDismissed: (_) => onDelete(entry),
                  child: InkWell(
                    onTap: () => onEdit(entry),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  entry.food.nameFa,
                                  style: theme.textTheme.bodyLarge,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  _portionLine(entry),
                                  style: theme.textTheme.labelSmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            preferences.number(
                              entry.nutrients.calories.round(),
                            ),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: colors.calories,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Text(
                            'کالری',
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  /// "۲ کف دست · ۶۰ گرم · ۷ گ پروتئین".
  ///
  /// The database only stores grams, so the logged unit is reconstructed by
  /// finding the measure the weight divides into most cleanly — the same one
  /// the picker would have offered for that amount.
  String _portionLine(DiaryEntry entry) {
    final grams = entry.entry.grams;
    final parts = <String>[];
    final measure = bestMeasureFor(measures[entry.food.id], grams);
    if (measure != null) {
      final amount = grams / measure.grams;
      parts.add(
        (amount == amount.roundToDouble()
                ? preferences.number(amount)
                : preferences.number(amount, decimals: 1)) +
            ' ' +
            measure.label,
      );
    }
    parts.add(preferences.number(grams.round()) + ' گرم');
    parts.add(
      'پروتئین ' + preferences.number(entry.nutrients.proteinG.round()) + ' گ',
    );
    return parts.join(' · ');
  }
}

class _DiarySummary extends StatelessWidget {
  const _DiarySummary({
    required this.totals,
    required this.targets,
    required this.preferences,
  });

  final Nutrients totals;
  final NutritionTargets targets;
  final Preferences preferences;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.nutritionColors;
    final remaining = targets.calories - totals.calories;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              NutritionRing(
                value: targets.calories <= 0
                    ? 0
                    : totals.calories / targets.calories,
                size: 52,
                strokeWidth: 6,
                colors: <Color>[colors.calories, colors.calories],
                trackColor: colors.ringTrack,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      preferences.number(totals.calories.round()) +
                          ' / ' +
                          preferences.number(targets.calories.round()) +
                          ' کیلوکالری',
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      remaining >= 0
                          ? preferences.number(remaining.round()) +
                              ' کیلوکالری باقی مانده'
                          : preferences.number(remaining.abs().round()) +
                              ' کیلوکالری بیش از هدف',
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: MacroBar(
                  label: 'پروتئین',
                  valueText: preferences.number(totals.proteinG.round()),
                  progress: targets.proteinG == 0
                      ? 0
                      : totals.proteinG / targets.proteinG,
                  color: colors.protein,
                  compact: true,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: MacroBar(
                  label: 'کربوهیدرات',
                  valueText: preferences.number(totals.carbsG.round()),
                  progress: targets.carbsG == 0
                      ? 0
                      : totals.carbsG / targets.carbsG,
                  color: colors.carbs,
                  compact: true,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: MacroBar(
                  label: 'چربی',
                  valueText: preferences.number(totals.fatG.round()),
                  progress:
                      targets.fatG == 0 ? 0 : totals.fatG / targets.fatG,
                  color: colors.fat,
                  compact: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

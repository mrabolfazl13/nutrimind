import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/formatting.dart';
import '../../../app/preferences.dart';
import '../../../app/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/ui/app_card.dart';
import '../../../app/ui/empty_state.dart';
import '../../../core/database/app_database.dart';
import '../../../core/nutrition/portions.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/persian_text.dart';
import '../../meals/meal_types.dart';
import '../application/food_portions_provider.dart';
import 'custom_food_sheet.dart';
import 'portion_sheet.dart';

const Map<String, String> foodCategoryLabels = <String, String>{
  'rice': 'برنج و غلات',
  'bread': 'نان',
  'iranian_dish': 'غذای ایرانی',
  'dairy': 'لبنیات',
  'fruit': 'میوه',
  'vegetable': 'سبزیجات',
  'legume': 'حبوبات',
  'nut': 'خشکبار',
  'meat': 'گوشت و مرغ',
  'fish': 'ماهی و آبزیان',
  'drink': 'نوشیدنی',
  'fast_food': 'فست‌فود',
  'international': 'غذای جهانی',
  'packaged': 'بسته‌بندی‌شده',
  'sweet': 'شیرینی و دسر',
  'other': 'سایر غذاها',
  'custom': 'غذای من',
};

class FoodSearchPage extends ConsumerStatefulWidget {
  const FoodSearchPage({super.key, this.mealCode, this.dateKeyParam});

  final String? mealCode;
  final String? dateKeyParam;

  @override
  ConsumerState<FoodSearchPage> createState() => _FoodSearchPageState();
}

class _FoodSearchPageState extends ConsumerState<FoodSearchPage> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String? _category;
  bool _favoritesOnly = false;
  late final DateTime _day = widget.dateKeyParam == null
      ? startOfDay(DateTime.now())
      : parseDateKey(widget.dateKeyParam!);
  late final MealType _meal = widget.mealCode == null
      ? MealType.current()
      : MealType.fromCode(widget.mealCode!);

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      setState(() => _query = value.trim());
    });
  }

  Future<void> _openFood(Food food) async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return FoodDetailSheet(food: food, day: _day, initialMeal: _meal);
      },
    );
    if (added == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(food.nameFa + ' به ' + _meal.label + ' اضافه شد'),
        ),
      );
    }
  }

  Future<void> _createCustomFood() async {
    final id = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) => const CustomFoodSheet(),
    );
    if (id != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('غذای من ساخته شد و در فهرست است.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preferences = ref.watch(preferencesProvider);
    final query = FoodQuery(
      query: _query,
      category: _category,
      favoritesOnly: _favoritesOnly,
    );
    final results = ref.watch(foodSearchProvider(query));

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.close_rounded),
          tooltip: 'بستن',
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('انتخاب غذا'),
            Text(
              _meal.label + ' · ' + preferences.relativeDay(_day),
              style: theme.textTheme.labelSmall,
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            onPressed: _createCustomFood,
            icon: const Icon(Icons.add_rounded),
            tooltip: 'ساخت غذای من',
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: TextField(
                controller: _controller,
                autofocus: false,
                onChanged: _onQueryChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'جست‌وجو بین غذاها…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear_rounded),
                          onPressed: () {
                            _controller.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                ),
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: AppSpacing.sm,
                    ),
                    child: FilterChip(
                      label: const Text('منتخب‌ها'),
                      avatar: Icon(
                        _favoritesOnly
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        size: 16,
                        color: _favoritesOnly
                            ? theme.colorScheme.secondary
                            : null,
                      ),
                      selected: _favoritesOnly,
                      showCheckmark: false,
                      onSelected: (bool value) =>
                          setState(() => _favoritesOnly = value),
                    ),
                  ),
                  ...foodCategoryLabels.entries.map(
                    (MapEntry<String, String> entry) {
                      final selected = _category == entry.key;
                      return Padding(
                        padding: const EdgeInsetsDirectional.only(
                          end: AppSpacing.sm,
                        ),
                        child: FilterChip(
                          label: Text(entry.value),
                          selected: selected,
                          showCheckmark: false,
                          onSelected: (bool value) => setState(() {
                            _category = value ? entry.key : null;
                          }),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: results.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(),
                ),
                error: (Object error, StackTrace stack) => ErrorView(
                  message: 'جست‌وجوی غذا ناموفق بود.',
                  onRetry: () => ref.invalidate(foodSearchProvider(query)),
                ),
                data: (List<Food> foods) {
                  if (foods.isEmpty) {
                    return EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'چیزی پیدا نشد',
                      message: _query.isEmpty
                          ? 'در این دسته غذایی ثبت نشده است.'
                          : 'نتیجه‌ای برای «' + _query + '» نبود. املای دیگر را امتحان کن.',
                      actionLabel: 'پاک کردن فیلترها',
                      onAction: () {
                        _controller.clear();
                        setState(() {
                          _query = '';
                          _category = null;
                          _favoritesOnly = false;
                        });
                      },
                    );
                  }
                  return _FoodResults(
                    foods: foods,
                    preferences: preferences,
                    onOpen: _openFood,
                    onFavorite: (Food food) async {
                      await ref
                          .read(foodRepositoryProvider)
                          .toggleFavorite(food.id);
                      ref.invalidate(foodSearchProvider(query));
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}


/// One search result.
///
/// Shows the food's own most natural measure ("یک کف دست") instead of a bare
/// per-100 g figure, so the number on screen is the number they will log.
/// Results list. Fetches the measures for the visible page in one query and
/// hands each tile its own list, so scrolling never fires a query per row.
class _FoodResults extends ConsumerWidget {
  const _FoodResults({
    required this.foods,
    required this.preferences,
    required this.onOpen,
    required this.onFavorite,
  });

  final List<Food> foods;
  final Preferences preferences;
  final ValueChanged<Food> onOpen;
  final ValueChanged<Food> onFavorite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = <int>{for (final Food food in foods) food.id};
    final measures =
        ref.watch(portionsForFoodsProvider(foodIdsKey(ids))).value ??
            const <int, List<PortionMeasure>>{};
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.huge,
      ),
      itemCount: foods.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (BuildContext context, int index) {
        final food = foods[index];
        return _FoodTile(
          food: food,
          preferences: preferences,
          measures: measures[food.id] ?? const <PortionMeasure>[],
          onTap: () => onOpen(food),
          onFavorite: () => onFavorite(food),
        );
      },
    );
  }
}

class _FoodTile extends StatelessWidget {
  const _FoodTile({
    required this.food,
    required this.preferences,
    required this.measures,
    required this.onTap,
    required this.onFavorite,
  });

  final Food food;
  final Preferences preferences;
  final List<PortionMeasure> measures;
  final VoidCallback onTap;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.nutritionColors;
    final unit = measures.isEmpty
        ? null
        : measures.firstWhere(
            (PortionMeasure m) => m.isDefault,
            orElse: () => measures.first,
          );
    final kcalPer100 = food.caloriesPer100g;
    final kcalPerUnit = unit == null ? null : kcalPer100 * unit.grams / 100;

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  food.nameFa,
                  style: theme.textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  unit == null
                      ? preferences.number(kcalPer100.round()) + ' کیلوکالری در ۱۰۰ گرم'
                      : unit.label +
                          ' · ' +
                          preferences.number(unit.grams.round()) +
                          ' گرم',
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                preferences.number(
                  (kcalPerUnit ?? kcalPer100).round(),
                ),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colors.calories,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'کیلوکالری',
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
          IconButton(
            onPressed: onFavorite,
            iconSize: 20,
            visualDensity: VisualDensity.compact,
            icon: Icon(
              food.isFavorite
                  ? Icons.star_rounded
                  : Icons.star_border_rounded,
              color: food.isFavorite ? theme.colorScheme.secondary : null,
            ),
            tooltip: 'افزودن به منتخب‌ها',
          ),
        ],
      ),
    );
  }
}

class FoodDetailSheet extends ConsumerStatefulWidget {
  const FoodDetailSheet({
    super.key,
    required this.food,
    required this.day,
    required this.initialMeal,
  });

  final Food food;
  final DateTime day;
  final MealType initialMeal;

  @override
  ConsumerState<FoodDetailSheet> createState() => _FoodDetailSheetState();
}

class _FoodDetailSheetState extends ConsumerState<FoodDetailSheet> {
  late MealType _meal = widget.initialMeal;
  late double _grams = widget.food.defaultPortionGrams;
  bool _saving = false;

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('حذف غذای من'),
        content: const Text(
          'این غذا و همهٔ وعده‌هایی که با آن ثبت کرده‌ای حذف می‌شوند. این کار برگشت‌پذیر نیست.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(foodRepositoryProvider).deleteFood(widget.food.id);
    ref.invalidate(foodSearchProvider);
    ref.invalidate(foodCountProvider);
    ref.invalidate(recentFoodsProvider);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _add() async {
    if (_grams <= 0) return;
    setState(() => _saving = true);
    await ref.read(diaryRepositoryProvider).addEntry(
          day: widget.day,
          mealTypeCode: _meal.code,
          foodId: widget.food.id,
          grams: _grams,
        );
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.nutritionColors;
    final measures = ref.watch(foodPortionsProvider(widget.food.id));

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.sm,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        widget.food.nameFa,
                        style: theme.textTheme.titleLarge,
                      ),
                      if (widget.food.nameEn != null)
                        Text(
                          widget.food.nameEn!,
                          style: theme.textTheme.labelSmall,
                          textDirection: TextDirection.ltr,
                        ),
                    ],
                  ),
                ),
                if (widget.food.isCustom)
                  IconButton(
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline_rounded),
                    tooltip: 'حذف غذای من',
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                _InfoPill(
                  label: preferencesNumber(widget.food.caloriesPer100g) +
                      ' کیلوکالری / ۱۰۰ گرم',
                  color: colors.calories,
                ),
                _InfoPill(
                  label: 'پ ' + widget.food.proteinPer100g.toStringAsFixed(1),
                  color: colors.protein,
                ),
                _InfoPill(
                  label: 'ک ' + widget.food.carbsPer100g.toStringAsFixed(1),
                  color: colors.carbs,
                ),
                _InfoPill(
                  label: 'چ ' + widget.food.fatPer100g.toStringAsFixed(1),
                  color: colors.fat,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: <Widget>[
                Icon(_meal.icon, size: 18, color: colors.calories),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text('این را به کدام وعده اضافه کنم؟',
                      style: theme.textTheme.labelLarge),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: MealType.values.map((MealType meal) {
                return ChoiceChip(
                  label: Text(meal.label),
                  selected: _meal == meal,
                  onSelected: (_) => setState(() => _meal = meal),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.xl),
            measures.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (Object error, StackTrace stack) => _GramOnlyFallback(
                grams: _grams,
                onGrams: (double value) => setState(() => _grams = value),
              ),
              data: (List<PortionMeasure> resolved) => PortionPicker(
                food: widget.food,
                measures: resolved,
                initialGrams: widget.food.defaultPortionGrams,
                onGramsChanged: (double grams) {
                  if (grams > 0 && grams != _grams) {
                    setState(() => _grams = grams);
                  }
                },
              ),
            ),
            if (widget.food.sourceNote.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Text(
                'منبع: ' +
                    widget.food.sourceNote +
                    ' · اطمینان ' +
                    widget.food.confidence.toString() +
                    '٪',
                style: theme.textTheme.labelSmall,
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              onPressed: _saving ? null : _add,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('افزودن به دفتر'),
            ),
          ],
        ),
      ),
    );
  }
}

String preferencesNumber(num value) {
  return value % 1 == 0
      ? value.round().toString()
      : value.toStringAsFixed(1);
}

class _GramOnlyFallback extends StatefulWidget {
  const _GramOnlyFallback({required this.grams, required this.onGrams});

  final double grams;
  final ValueChanged<double> onGrams;

  @override
  State<_GramOnlyFallback> createState() => _GramOnlyFallbackState();
}

class _GramOnlyFallbackState extends State<_GramOnlyFallback> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.grams.round().toString());

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (String value) {
        final parsed = double.tryParse(toLatinDigits(value));
        if (parsed != null && parsed > 0) widget.onGrams(parsed);
      },
      decoration: const InputDecoration(
        labelText: 'وزن',
        suffixText: 'گرم',
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

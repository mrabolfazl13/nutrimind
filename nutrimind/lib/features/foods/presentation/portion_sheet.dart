import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/formatting.dart';
import '../../../app/preferences.dart';
import '../../../app/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/database/app_database.dart';
import '../../../core/nutrition/nutrients.dart';
import '../../../core/nutrition/portions.dart';
import '../../../core/utils/persian_text.dart';

/// Picks an amount of food the way a person describes it: two slices of bread,
/// half a glass of milk, one palm of rice — not "137 grams".
///
/// Every food carries its own measures from the seed data. The gram field is
/// always available as an escape hatch, but it is never the only option.
class PortionPicker extends ConsumerStatefulWidget {
  const PortionPicker({
    super.key,
    required this.food,
    required this.measures,
    required this.initialGrams,
    this.initialMeasureLabel,
    this.onGramsChanged,
  });

  final Food food;
  final List<PortionMeasure> measures;
  final double initialGrams;

  /// Restores the unit that was used the last time this entry was edited.
  final String? initialMeasureLabel;

  /// Lets the parent keep the grams it will persist in sync with the picker.
  final ValueChanged<double>? onGramsChanged;

  @override
  ConsumerState<PortionPicker> createState() => PortionPickerState();
}

class PortionPickerState extends ConsumerState<PortionPicker> {
  late int _measureIndex;
  late double _amount;
  late final TextEditingController _gramsController;
  bool _gramMode = false;

  List<PortionMeasure> get _measures => widget.measures;

  @override
  void initState() {
    super.initState();
    _gramsController = TextEditingController(
      text: widget.initialGrams.round().toString(),
    );
    if (_measures.isEmpty) {
      _gramMode = true;
      _measureIndex = -1;
      _amount = 1;
      return;
    }
    // Reopen on the same unit the user picked before, so editing an entry does
    // not silently switch "۱ عدد" into "۱۲۰ گرم".
    final wanted = widget.initialMeasureLabel;
    var index = 0;
    if (wanted != null) {
      final found = _measures.indexWhere((PortionMeasure m) => m.label == wanted);
      if (found >= 0) index = found;
    } else {
      final fallback = _measures.indexWhere((PortionMeasure m) => m.isDefault);
      if (fallback >= 0) index = fallback;
    }
    _measureIndex = index;
    final base = _measures[index];
    _amount = base.grams <= 0 ? 1 : widget.initialGrams / base.grams;
    _amount = _snap(_amount, base.kind);
    if (_amount <= 0) _amount = defaultStep(base.kind);
    _gramsController.text = (base.grams * _amount).round().toString();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) => _notify());
  }

  /// Publishes the current weight so the parent's "add" button saves exactly
  /// what the user sees, not the food's default portion.
  void _notify() {
    if (!mounted) return;
    widget.onGramsChanged?.call(_grams);
  }

  @override
  void dispose() {
    _gramsController.dispose();
    super.dispose();
  }

  /// Whole numbers for countable things, quarters for everything poured.
  double _snap(double value, PortionKind kind) {
    final step = defaultStep(kind);
    final snapped = (value / step).roundToDouble() * step;
    return snapped < step ? step : snapped;
  }

  double get _grams {
    if (_gramMode || _measureIndex < 0) {
      final parsed = double.tryParse(
        toLatinDigits(_gramsController.text).replaceAll('٫', '.').trim(),
      );
      return parsed ?? 0;
    }
    return _measures[_measureIndex].gramsFor(_amount);
  }

  Nutrients get _nutrients => Nutrients(
        calories: widget.food.caloriesPer100g,
        proteinG: widget.food.proteinPer100g,
        carbsG: widget.food.carbsPer100g,
        fatG: widget.food.fatPer100g,
        fiberG: widget.food.fiberPer100g,
      ).forGrams(_grams);

  void _selectMeasure(int index) {
    setState(() {
      _gramMode = false;
      _measureIndex = index;
      // Keep the current weight when switching units: it is what the user is
      // looking at, and it makes "۱ لیوان" -> "۲ استکان" feel continuous.
      final grams = _grams;
      final base = _measures[index];
      _amount = base.grams <= 0 ? 1 : _snap(grams / base.grams, base.kind);
      if (_amount <= 0) _amount = defaultStep(base.kind);
      _gramsController.text = (base.grams * _amount).round().toString();
    });
    _notify();
  }

  void _step(double delta) {
    if (_gramMode) return;
    final base = _measures[_measureIndex];
    final max = maxAmountFor(base.kind);
    setState(() {
      _amount = (_amount + delta).clamp(defaultStep(base.kind), max);
      _gramsController.text = (base.grams * _amount).round().toString();
    });
    _notify();
  }

  void _setAmount(double value) {
    setState(() => _amount = value);
    _notify();
  }

  @override
  Widget build(BuildContext context) {
    final preferences = ref.watch(preferencesProvider);
    final colors = context.nutritionColors;
    final nutrients = _nutrients;
    final hasMeasures = _measures.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _SelectedAmount(
          headline: _gramMode || !hasMeasures
              ? preferences.gram(_grams)
              : _amountLabel(_measures[_measureIndex], _amount, preferences),
          grams: _grams,
          nutrients: nutrients,
          preferences: preferences,
          showGrams: _gramMode || !hasMeasures,
        ),        const SizedBox(height: AppSpacing.lg),
        if (hasMeasures) ...<Widget>[
          _FieldLabel(
            label: 'با چه پیمانه‌ای؟',
            trailing: _gramMode ? null : _MeasuresCount(count: _measures.length),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              for (var i = 0; i < _measures.length; i++)
                _UnitChip(
                  measure: _measures[i],
                  selected: !_gramMode && i == _measureIndex,
                  onTap: () => _selectMeasure(i),
                ),
              _UnitChip(
                measure: null,
                label: 'گرم',
                hint: 'دقیق',
                selected: _gramMode,
                onTap: () => setState(() {
                  _gramMode = true;
                  _gramsController.text = _grams.round().toString();
                }),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (_gramMode || !hasMeasures)
          _GramField(
            controller: _gramsController,
            onChanged: (_) {
              setState(() {});
              _notify();
            },
          )
        else
          _AmountStepper(
            amount: _amount,
            kind: _measures[_measureIndex].kind,
            onStep: _step,
            onSlide: _setAmount,
          ),
        const SizedBox(height: AppSpacing.md),
        _MacroStrip(
          nutrients: nutrients,
          colors: colors,
          preferences: preferences,
        ),
      ],
    );
  }

  String _amountLabel(
    PortionMeasure measure,
    double amount,
    Preferences preferences,
  ) =>
      _quantityText(amount, preferences) + ' ' + measure.label;
}

/// Localised "۲٫۵" for a quantity, trimming trailing zeros.
String _quantityText(double amount, Preferences preferences) {
  final text = amount == amount.roundToDouble()
      ? preferences.number(amount)
      : preferences.number(amount, decimals: 2).replaceAll(RegExp(r'0+$'), '');
  // Swap the decimal separator, then drop it if nothing follows: "۲٠" → "۲".
  return text
      .replaceAll('.', '\u066B')
      .replaceAll(RegExp('\u066B' r'$'), '');
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.label, this.trailing});

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.72),
          ),
        ),
        const Spacer(),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _MeasuresCount extends StatelessWidget {
  const _MeasuresCount({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      count.toString() + ' پیمانه',
      style: theme.textTheme.labelSmall,
    );
  }
}

/// The big "you are about to add this much" card.
class _SelectedAmount extends StatelessWidget {
  const _SelectedAmount({
    required this.headline,
    required this.grams,
    required this.nutrients,
    required this.preferences,
    this.showGrams = true,
  });

  final String headline;
  final double grams;
  final Nutrients nutrients;
  final Preferences preferences;

  /// Hidden when the headline already is the gram value, to avoid "۱۲۰ گرم ۱۲۰ گرم".
  final bool showGrams;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: <Color>[
            scheme.primaryContainer,
            scheme.primaryContainer.withValues(alpha: 0.55),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'مقدار انتخابی',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onPrimaryContainer.withValues(alpha: 0.65),
            ),
          ),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Flexible(
                child: Text(
                  headline,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (showGrams) ...<Widget>[
                const SizedBox(width: AppSpacing.md),
                Text(
                  preferences.number(grams.round()) + ' گرم',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onPrimaryContainer.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                preferences.number(nutrients.calories.round()),
                style: theme.textTheme.displayMedium?.copyWith(
                  color: scheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'کیلوکالری',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onPrimaryContainer.withValues(alpha: 0.75),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UnitChip extends StatelessWidget {
  const _UnitChip({
    required this.measure,
    required this.selected,
    required this.onTap,
    this.label,
    this.hint,
  });

  final PortionMeasure? measure;
  final String? label;
  final String? hint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final title = label ?? measure!.label;
    final subtitle = hint ?? measure!.weightLabel;
    return Semantics(
      button: true,
      selected: selected,
      label: title + '، ' + subtitle,
      child: Material(
        color: selected ? scheme.primary : scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            constraints: const BoxConstraints(minWidth: 92),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: selected ? scheme.primary : scheme.outlineVariant,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: selected ? scheme.onPrimary : scheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: selected
                        ? scheme.onPrimary.withValues(alpha: 0.78)
                        : scheme.onSurface.withValues(alpha: 0.5),
                  ),
                  maxLines: 1,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AmountStepper extends StatelessWidget {
  const _AmountStepper({
    required this.amount,
    required this.kind,
    required this.onStep,
    required this.onSlide,
  });

  final double amount;
  final PortionKind kind;
  final ValueChanged<double> onStep;
  final ValueChanged<double> onSlide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final step = defaultStep(kind);
    final max = maxAmountFor(kind);
    final isHalf = amount != amount.roundToDouble();
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            _RoundButton(
              icon: Icons.remove_rounded,
              onTap: amount > step ? () => onStep(-step) : null,
            ),
            Expanded(
              child: Column(
                children: <Widget>[
                  Text(
                    isHalf
                        ? amount.toStringAsFixed(2).replaceAll(RegExp(r'0$'), '')
                        : amount.round().toString(),
                    style: theme.textTheme.headlineMedium,
                  ),
                  Text(
                    step == 1 ? 'واحد' : 'با دقت نیم واحد',
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ),
            ),
            _RoundButton(
              icon: Icons.add_rounded,
              onTap: amount < max ? () => onStep(step) : null,
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
            activeTrackColor: scheme.primary,
            thumbColor: scheme.primary,
            inactiveTrackColor: scheme.primary.withValues(alpha: 0.14),
          ),
          child: Slider(
            value: amount.clamp(step, max),
            min: step,
            max: max,
            divisions: ((max - step) / step).round(),
            label: amount.toStringAsFixed(step == 1 ? 0 : 1),
            onChanged: onSlide,
          ),
        ),
      ],
    );
  }
}
class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: onTap == null
          ? scheme.surfaceContainerHighest.withValues(alpha: 0.5)
          : scheme.primary.withValues(alpha: 0.12),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(
            icon,
            color: onTap == null
                ? scheme.onSurface.withValues(alpha: 0.3)
                : scheme.primary,
          ),
        ),
      ),
    );
  }
}

class _GramField extends StatelessWidget {
  const _GramField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.allow(RegExp(r'[0-9٫.]')),
      ],
      onChanged: onChanged,
      style: Theme.of(context).textTheme.titleLarge,
      decoration: const InputDecoration(
        labelText: 'وزن دقیق',
        suffixText: 'گرم',
        helperText: 'وقتی پیمانه در دسترس نیست، وزن را مستقیم وارد کن.',
      ),
    );
  }
}

class _MacroStrip extends StatelessWidget {
  const _MacroStrip({
    required this.nutrients,
    required this.colors,
    required this.preferences,
  });

  final Nutrients nutrients;
  final NutritionColors colors;
  final Preferences preferences;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget cell(String label, double grams, Color color) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Column(
            children: <Widget>[
              Text(
                preferences.number(grams, decimals: 1) + ' گ',
                style: theme.textTheme.titleMedium?.copyWith(color: color),
              ),
              Text(label, style: theme.textTheme.labelSmall),
            ],
          ),
        ),
      );
    }

    return Row(
      children: <Widget>[
        cell('پروتئین', nutrients.proteinG, colors.protein),
        const SizedBox(width: AppSpacing.sm),
        cell('کربوهیدرات', nutrients.carbsG, colors.carbs),
        const SizedBox(width: AppSpacing.sm),
        cell('چربی', nutrients.fatG, colors.fat),
      ],
    );
  }
}

/// Gram-only editor shown if a food's measures fail to load. Keeps the sheet
/// usable instead of blocking the whole "add to diary" flow.
class _GramOnlyFallback extends ConsumerStatefulWidget {
  const _GramOnlyFallback({
    required this.food,
    required this.grams,
    required this.onGrams,
  });

  final Food food;
  final double grams;
  final ValueChanged<double> onGrams;

  @override
  ConsumerState<_GramOnlyFallback> createState() => _GramOnlyFallbackState();
}

class _GramOnlyFallbackState extends ConsumerState<_GramOnlyFallback> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.grams.round().toString(),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _GramField(
      controller: _controller,
      onChanged: (String value) {
        final parsed = double.tryParse(toLatinDigits(value));
        if (parsed != null && parsed > 0) widget.onGrams(parsed);
      },
    );
  }
}

/// Opens the picker as a bottom sheet and returns the chosen grams.
///
/// Used when a screen only needs a weight (editing an existing diary entry),
/// while the food search flow embeds [PortionPicker] directly so it can also
/// pick the meal.
Future<double?> showPortionSheet(
  BuildContext context, {
  required Food food,
  required List<PortionMeasure> measures,
  required double initialGrams,
  String? initialMeasureLabel,
  String confirmLabel = 'ذخیره',
}) {
  return showModalBottomSheet<double>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext sheetContext) {
      return _PortionSheetScaffold(
        food: food,
        measures: measures,
        initialGrams: initialGrams,
        initialMeasureLabel: initialMeasureLabel,
        confirmLabel: confirmLabel,
      );
    },
  );
}

class _PortionSheetScaffold extends ConsumerStatefulWidget {
  const _PortionSheetScaffold({
    required this.food,
    required this.measures,
    required this.initialGrams,
    required this.confirmLabel,
    this.initialMeasureLabel,
  });

  final Food food;
  final List<PortionMeasure> measures;
  final double initialGrams;
  final String? initialMeasureLabel;
  final String confirmLabel;

  @override
  ConsumerState<_PortionSheetScaffold> createState() =>
      _PortionSheetScaffoldState();
}

class _PortionSheetScaffoldState extends ConsumerState<_PortionSheetScaffold> {
  late double _grams = widget.initialGrams;
  final GlobalKey<PortionPickerState> _pickerKey =
      GlobalKey<PortionPickerState>();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preferences = ref.watch(preferencesProvider);
    final nutrients = Nutrients(
      calories: widget.food.caloriesPer100g,
      proteinG: widget.food.proteinPer100g,
      carbsG: widget.food.carbsPer100g,
      fatG: widget.food.fatPer100g,
    ).forGrams(_grams);
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.sm,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(widget.food.nameFa, style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.lg),
            if (widget.measures.isEmpty)
              _GramEditor(
                initialGrams: widget.initialGrams,
                onGrams: (double value) => setState(() => _grams = value),
              )
            else
              PortionPicker(
                key: _pickerKey,
                food: widget.food,
                measures: widget.measures,
                initialGrams: widget.initialGrams,
                initialMeasureLabel: widget.initialMeasureLabel,
                onGramsChanged: (double value) => setState(() => _grams = value),
              ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(_grams),
              child: Text(
                widget.confirmLabel +
                    ' · ' +
                    preferences.number(nutrients.calories.round()) +
                    ' کیلوکالری',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Plain gram input, used when a food genuinely has no household measure.
class _GramEditor extends StatelessWidget {
  const _GramEditor({required this.initialGrams, required this.onGrams});

  final double initialGrams;
  final ValueChanged<double> onGrams;

  @override
  Widget build(BuildContext context) {
    return _GramField(
      controller: TextEditingController(text: initialGrams.round().toString()),
      onChanged: (String value) {
        final parsed = double.tryParse(toLatinDigits(value));
        if (parsed != null && parsed > 0) onGrams(parsed);
      },
    );
  }
}

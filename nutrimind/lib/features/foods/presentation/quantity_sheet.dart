import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/utils/persian_text.dart';

/// Bottom sheet that asks for a portion in grams and previews the energy.
/// Returns the chosen grams, or null when dismissed.
Future<double?> showQuantitySheet(
  BuildContext context, {
  required String title,
  required double initialGrams,
  required double caloriesPer100g,
  required double proteinPer100g,
  required double carbsPer100g,
  required double fatPer100g,
  String confirmLabel = 'افزودن',
}) {
  return showModalBottomSheet<double>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext context) {
      return _QuantitySheet(
        title: title,
        initialGrams: initialGrams,
        caloriesPer100g: caloriesPer100g,
        proteinPer100g: proteinPer100g,
        carbsPer100g: carbsPer100g,
        fatPer100g: fatPer100g,
        confirmLabel: confirmLabel,
      );
    },
  );
}

class _QuantitySheet extends StatefulWidget {
  const _QuantitySheet({
    required this.title,
    required this.initialGrams,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatPer100g,
    required this.confirmLabel,
  });

  final String title;
  final double initialGrams;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;
  final String confirmLabel;

  @override
  State<_QuantitySheet> createState() => _QuantitySheetState();
}

class _QuantitySheetState extends State<_QuantitySheet> {
  late double _grams = widget.initialGrams;
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialGrams.round().toString(),
  );

  static const List<double> _presets = <double>[50, 100, 150, 200, 250, 300];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final factor = _grams / 100;
    final kcal = widget.caloriesPer100g * factor;
    final protein = widget.proteinPer100g * factor;
    final carbs = widget.carbsPer100g * factor;
    final fat = widget.fatPer100g * factor;
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.sm,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(widget.title, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _controller,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (String value) {
                    final parsed = double.tryParse(toLatinDigits(value));
                    if (parsed != null && parsed > 0) {
                      setState(() => _grams = parsed);
                    }
                  },
                  decoration: const InputDecoration(
                    labelText: 'مقدار',
                    suffixText: 'گرم',
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    kcal.round().toString() + ' کیلوکالری',
                    style: theme.textTheme.titleMedium,
                  ),
                  Text(
                    'پروتئین ' +
                        protein.round().toString() +
                        ' · کربوهیدرات ' +
                        carbs.round().toString() +
                        ' · چربی ' +
                        fat.round().toString(),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            children: _presets.map((double preset) {
              return ChoiceChip(
                label: Text(preset.round().toString() + ' گرم'),
                selected: _grams == preset,
                showCheckmark: false,
                onSelected: (_) {
                  setState(() => _grams = preset);
                  _controller.text = preset.round().toString();
                },
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.lg),
          Slider(
            value: _grams.clamp(5, 800),
            min: 5,
            max: 800,
            divisions: 159,
            label: _grams.round().toString() + ' گرم',
            onChanged: (double value) {
              setState(() => _grams = value);
              _controller.text = value.round().toString();
            },
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_grams),
            child: Text(widget.confirmLabel),
          ),
        ],
      ),
    );
  }
}

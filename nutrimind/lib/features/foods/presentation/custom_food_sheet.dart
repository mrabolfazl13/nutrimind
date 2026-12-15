import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/ui/app_card.dart';
import '../../../core/database/repositories/food_repository.dart';
import '../../../core/utils/persian_text.dart';
import 'food_search_page.dart';

/// Bottom sheet for creating a user-defined food. Values are entered by the
/// user, stored with source `user` and confidence 100, and never seeded or
/// overwritten by curated data.
class CustomFoodSheet extends ConsumerStatefulWidget {
  const CustomFoodSheet({super.key});

  @override
  ConsumerState<CustomFoodSheet> createState() => _CustomFoodSheetState();
}

class _CustomFoodSheetState extends ConsumerState<CustomFoodSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameFa = TextEditingController();
  final TextEditingController _nameEn = TextEditingController();
  final TextEditingController _calories = TextEditingController();
  final TextEditingController _protein = TextEditingController();
  final TextEditingController _carbs = TextEditingController();
  final TextEditingController _fat = TextEditingController();
  final TextEditingController _fiber = TextEditingController();
  final TextEditingController _portion = TextEditingController(text: '100');
  String _category = 'custom';
  bool _saving = false;

  static const List<String> _categories = <String>[
    'custom',
    'rice',
    'bread',
    'iranian_dish',
    'dairy',
    'fruit',
    'vegetable',
    'legume',
    'nut',
    'meat',
    'fish',
    'drink',
    'fast_food',
    'international',
    'packaged',
    'sweet',
    'other',
  ];

  @override
  void dispose() {
    _nameFa.dispose();
    _nameEn.dispose();
    _calories.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    _fiber.dispose();
    _portion.dispose();
    super.dispose();
  }

  double? _number(TextEditingController controller) {
    final raw = toLatinDigits(controller.text).trim().replaceAll('٫', '.');
    if (raw.isEmpty) return null;
    return double.tryParse(raw);
  }

  double get _caloriesValue => _number(_calories) ?? 0;
  double get _macroCalories {
    final protein = _number(_protein) ?? 0;
    final carbs = _number(_carbs) ?? 0;
    final fat = _number(_fat) ?? 0;
    return protein * 4 + carbs * 4 + fat * 9;
  }

  bool get _energyMismatch {
    final calories = _caloriesValue;
    if (calories <= 0) return false;
    final diff = (_macroCalories - calories).abs();
    return diff / calories > 0.35;
  }

  String? _optionalNumber(String? value, {double max = 1000}) {
    if ((value ?? '').trim().isEmpty) return null;
    return _requiredNumber(value, max: max);
  }

  String? _requiredNumber(String? value, {double max = 1000}) {
    final parsed = double.tryParse(
      toLatinDigits(value ?? '').trim().replaceAll('٫', '.'),
    );
    if (parsed == null) return 'عدد معتبر وارد کن';
    if (parsed < 0) return 'عدد نمی‌تواند منفی باشد';
    if (parsed > max) return 'مقدار بیشتر از حد مجاز است';
    return null;
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final calories = _number(_calories);
    if (calories == null || calories <= 0) return;
    setState(() => _saving = true);
    try {
      final id = await ref.read(foodRepositoryProvider).createCustomFood(
        CustomFoodDraft(
          nameFa: _nameFa.text.trim(),
          nameEn: _nameEn.text.trim().isEmpty ? null : _nameEn.text.trim(),
          category: _category,
          caloriesPer100g: calories,
          proteinPer100g: _number(_protein) ?? 0,
          carbsPer100g: _number(_carbs) ?? 0,
          fatPer100g: _number(_fat) ?? 0,
          fiberPer100g: _number(_fiber) ?? 0,
          defaultPortionGrams: _number(_portion) ?? 100,
          portionLabel: 'یک وعده',
        ),
      );
      ref.invalidate(foodSearchProvider);
      ref.invalidate(foodCountProvider);
      ref.invalidate(recentFoodsProvider);
      if (!mounted) return;
      Navigator.of(context).pop(id);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.nutritionColors;
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.sm,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),
              Text('ساخت غذای من', style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'مقادیر را بر اساس ۱۰۰ گرم وارد کن؛ این غذا فقط روی همین دستگاه ذخیره می‌شود.',
                style: theme.textTheme.labelSmall,
              ),
              const SizedBox(height: AppSpacing.lg),
              TextFormField(
                controller: _nameFa,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'نام غذا'),
                validator: (String? value) {
                  final name = (value ?? '').trim();
                  if (name.length < 2) return 'نام غذا را کامل‌تر بنویس';
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _nameEn,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(
                  labelText: 'نام انگلیسی (اختیاری)',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'دسته',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: _categories.map((String code) {
                  final selected = _category == code;
                  return GestureDetector(
                    onTap: () => setState(() => _category = code),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOut,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md + 2,
                        vertical: AppSpacing.sm + 1,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? theme.colorScheme.primary
                            : theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        foodCategoryLabels[code] ?? code,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: selected
                              ? theme.colorScheme.onPrimary
                              : theme.colorScheme.onSurfaceVariant,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextFormField(
                      controller: _calories,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9٫.]')),
                      ],
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'انرژی',
                        suffixText: 'کیلوکالری',
                      ),
                      validator: (String? value) {
                        final error = _requiredNumber(value, max: 900);
                        if (error != null) return error;
                        final parsed = _number(_calories);
                        if (parsed == null || parsed <= 0) {
                          return 'انرژی باید بیشتر از صفر باشد';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: TextFormField(
                      controller: _portion,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9٫.]')),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'واحد پیش‌فرض',
                        suffixText: 'گرم',
                      ),
                      validator: (String? value) =>
                          _requiredNumber(value, max: 2000),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextFormField(
                      controller: _protein,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'پروتئین',
                        suffixText: 'گ',
                      ),
                      validator: (String? value) => _optionalNumber(value),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: TextFormField(
                      controller: _carbs,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'کربوهیدرات',
                        suffixText: 'گ',
                      ),
                      validator: (String? value) => _optionalNumber(value),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: TextFormField(
                      controller: _fat,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'چربی',
                        suffixText: 'گ',
                      ),
                      validator: (String? value) => _optionalNumber(value),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _fiber,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'فیبر (اختیاری)',
                  suffixText: 'گ',
                ),
                validator: (String? value) => _optionalNumber(value, max: 60),
              ),
              if (_energyMismatch) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                SoftPanel(
                  color: colors.warning,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: colors.warning,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'انرژی واردشده با درشت‌مغذی‌ها هم‌خوان نیست (حدود ' +
                              _macroCalories.round().toString() +
                              ' کیلوکالری از ماکروها). اگر برچسب بسته‌بندی را می‌خوانی، همان را وارد کن.',
                          style: theme.textTheme.labelSmall?.copyWith(
                            height: 1.7,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('ذخیرهٔ غذا'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

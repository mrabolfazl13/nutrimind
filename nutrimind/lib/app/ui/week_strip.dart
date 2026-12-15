import 'package:flutter/material.dart';

import '../formatting.dart';
import '../preferences.dart';
import '../theme/app_theme.dart';
import '../../core/utils/dates.dart';

/// Horizontal day selector used on the diary screen.
///
/// A week is five to seven tiles, so this is deliberately a strip and not a
/// calendar: the user almost always logs today or yesterday.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.formatting,
    this.days = 7,
  });

  final DateTime selected;
  final ValueChanged<DateTime> onSelect;
  final Preferences formatting;
  final int days;

  static const List<String> _letters = <String>[
    'ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final today = startOfDay(DateTime.now());
    final start = today.subtract(Duration(days: days - 1));
    return SizedBox(
      height: 74,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        reverse: true,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        itemCount: days,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (BuildContext context, int index) {
          final date = start.add(Duration(days: index));
          final isSelected = startOfDay(date) == startOfDay(selected);
          final isToday = date == today;
          final jalali = JalaliDate.fromDateTime(date);
          final weekday = JalaliDate.weekdayName(date);
          final letter = _letters[_saturdayFirstIndex(date)];

          return Semantics(
            button: true,
            selected: isSelected,
            label: weekday + ' ' + formatting.number(jalali.day),
            child: Material(
              color: isSelected ? scheme.primary : scheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: InkWell(
                onTap: () => onSelect(date),
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  width: 52,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: isSelected
                          ? scheme.primary
                          : isToday
                              ? scheme.primary.withValues(alpha: 0.45)
                              : scheme.outlineVariant,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        letter,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: isSelected
                              ? scheme.onPrimary.withValues(alpha: 0.8)
                              : scheme.onSurface.withValues(alpha: 0.5),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        formatting.number(jalali.day),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: isSelected ? scheme.onPrimary : scheme.onSurface,
                          fontWeight:
                              isToday || isSelected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isToday
                              ? (isSelected ? scheme.onPrimary : scheme.secondary)
                              : Colors.transparent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Saturday-first indexing, matching how the Persian week is read.
  int _saturdayFirstIndex(DateTime date) {
    // DateTime.weekday: Mon = 1 … Sun = 7. Saturday is 6.
    return (date.weekday + 1) % 7;
  }
}

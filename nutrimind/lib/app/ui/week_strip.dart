import 'package:flutter/material.dart';

import '../formatting.dart';
import '../preferences.dart';
import '../theme/app_theme.dart';
import '../../core/utils/dates.dart';

/// Horizontal day selector used on the diary screen.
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

  @override
  Widget build(BuildContext context) {
    final today = startOfDay(DateTime.now());
    final start = today.subtract(Duration(days: days - 1));
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 78,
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
          return InkWell(
            onTap: () => onSelect(date),
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 58,
              decoration: BoxDecoration(
                color: isSelected ? scheme.primary : scheme.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(
                  color: isSelected ? scheme.primary : scheme.outlineVariant,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
                    JalaliDate.weekdayName(date).replaceAll('شنبه', 'ش').replaceAll(
                          'یکشنبه', 'ی').replaceAll('دوشنبه', 'د').replaceAll(
                          'سه‌شنبه', 'س').replaceAll('چهارشنبه', 'چ').replaceAll(
                          'پنجشنبه', 'پ').replaceAll('جمعه', 'ج'),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: isSelected ? scheme.onPrimary : scheme.onSurface,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatting.number(jalali.day),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: isSelected ? scheme.onPrimary : scheme.onSurface,
                          fontWeight: isToday || isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                  ),
                  const SizedBox(height: 2),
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
          );
        },
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/formatting.dart';
import '../../../app/preferences.dart';
import '../../../app/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/ui/app_card.dart';
import '../../../app/ui/empty_state.dart';
import '../../../app/ui/macro_bar.dart';
import '../../../core/database/app_database.dart';
import '../../../core/nutrition/adherence.dart';
import '../../../core/nutrition/weight_trend.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/persian_text.dart';
import 'weight_chart.dart';

final adherenceProvider =
    FutureProvider.family<AdherenceReport, int>((Ref ref, int days) async {
  final targets = ref.watch(nutritionEvaluationProvider)?.targets;
  final today = startOfDay(DateTime.now());
  final from = today.subtract(Duration(days: days - 1));
  final rows = await ref
      .watch(diaryRepositoryProvider)
      .dailyTotalsBetween(from, today);
  final byDate = <String, ({String date, double calories, double protein, double fiber})>{
    for (final row in rows) row.date: row,
  };
  final totals = <DailyTotals>[];
  for (var i = 0; i < days; i++) {
    final day = from.add(Duration(days: i));
    final row = byDate[dateKey(day)];
    totals.add(
      DailyTotals(
        day: day,
        calories: row?.calories ?? 0,
        proteinG: row?.protein ?? 0,
        logged: row != null,
      ),
    );
  }
  return const AdherenceCalculator().calculate(
    days: totals,
    calorieTarget: targets?.calories.round() ?? 2000,
    proteinTargetG: targets?.proteinG ?? 100,
  );
});

class ProgressPage extends ConsumerStatefulWidget {
  const ProgressPage({super.key});

  @override
  ConsumerState<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends ConsumerState<ProgressPage> {
  int _rangeDays = 30;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preferences = ref.watch(preferencesProvider);
    final weightsAsync = ref.watch(weightLogsProvider);
    final profile = ref.watch(profileProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('پیشرفت'),
        actions: <Widget>[
          IconButton(
            onPressed: () => _showWeightDialog(context),
            icon: const Icon(Icons.add_rounded),
            tooltip: 'ثبت وزن',
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: SafeArea(
        top: false,
        child: weightsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace stack) => ErrorView(
            message: 'خواندن داده‌های وزن ناموفق بود.',
            onRetry: () => ref.invalidate(weightLogsProvider),
          ),
          data: (List<WeightLog> logs) {
            final filtered = _filter(logs);
            final trend = WeightTrendAnalyzer().analyze(
              filtered
                  .map((WeightLog log) => WeightPoint(
                        day: parseDateKey(log.logDate),
                        weightKg: log.weightKg,
                      ))
                  .toList(),
            );
            final adherence = ref.watch(adherenceProvider(_rangeDays));
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.huge,
              ),
              children: <Widget>[
                _SummaryCard(
                  trend: trend,
                  targetKg: profile?.targetWeightKg,
                  preferences: preferences,
                  onAdd: () => _showWeightDialog(context),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'روند وزن',
                                  style: theme.textTheme.titleMedium,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _rangeCaption(_rangeDays),
                                  style: theme.textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _RangePicker(
                        value: _rangeDays,
                        onChanged: (int value) =>
                            setState(() => _rangeDays = value),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      WeightChart(trend: trend, preferences: preferences),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _Legend(
                              color: theme.colorScheme.primary,
                              label: 'وزن ثبت‌شده',
                            ),
                          ),
                          Expanded(
                            child: _Legend(
                              color: theme.colorScheme.tertiary,
                              label: 'میانگین هفت‌روزه',
                              dashed: true,
                            ),
                          ),
                        ],
                      ),
                      if (trend.note.isNotEmpty) ...<Widget>[
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          trend.note,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                _AdherenceCard(
                  report: adherence.value,
                  days: _rangeDays,
                  preferences: preferences,
                ),
                const SizedBox(height: AppSpacing.xl),
                SectionHeader(
                  title: 'ثبت‌های وزن',
                  subtitle: 'برای تحلیل درست، هفته‌ای یک‌بار کافی است.',
                  actionLabel: 'افزودن',
                  onAction: () => _showWeightDialog(context),
                ),
                if (logs.isEmpty)
                  const EmptyState(
                    icon: Icons.monitor_weight_outlined,
                    title: 'وزنی ثبت نشده',
                    message:
                        'اولین وزن را ثبت کن تا نمودار و روند هفتگی ساخته شود.',
                  )
                else
                  ...logs.take(12).map((WeightLog log) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: _WeightRow(
                        log: log,
                        preferences: preferences,
                        onDelete: () => ref
                            .read(weightRepositoryProvider)
                            .delete(log.id),
                      ),
                    );
                  }),
              ],
            );
          },
        ),
      ),
    );
  }

  String _rangeCaption(int days) {
    if (days >= 3650) return 'همه سابقه، با میانگین متحرک هفت‌روزه';
    return 'میانگین متحرک هفت‌روزه در $days روز اخیر';
  }

  List<WeightLog> _filter(List<WeightLog> logs) {
    if (_rangeDays >= 3650) return logs;
    final cutoff = startOfDay(DateTime.now())
        .subtract(Duration(days: _rangeDays - 1));
    return logs
        .where((WeightLog log) => !parseDateKey(log.logDate).isBefore(cutoff))
        .toList();
  }

  Future<void> _showWeightDialog(BuildContext context) async {
    final preferences = ref.read(preferencesProvider);
    final controller = TextEditingController();
    final waistController = TextEditingController();
    DateTime selected = startOfDay(DateTime.now());
    final latest = ref.read(weightLogsProvider).value?.firstOrNull;
    controller.text = latest == null ? '' : latest.weightKg.toStringAsFixed(1);

    final saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              title: const Text('ثبت وزن'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextField(
                    controller: controller,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'وزن',
                      suffixText: 'کیلوگرم',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: waistController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'دور کمر (اختیاری)',
                      suffixText: 'سانتی‌متر',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          preferences.jalaliLong(selected),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: selected,
                            firstDate: DateTime(2000),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null) {
                            setDialogState(
                              () => selected = startOfDay(picked),
                            );
                          }
                        },
                        child: const Text('تاریخ'),
                      ),
                    ],
                  ),
                ],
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
    final weight = double.tryParse(toLatinDigits(controller.text.trim()));
    final waist = double.tryParse(toLatinDigits(waistController.text.trim()));
    if (weight == null || weight < 20 || weight > 400) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('وزن وارد‌شده معتبر نیست.')),
      );
      return;
    }
    await ref.read(weightRepositoryProvider).upsert(
          day: selected,
          weightKg: weight,
          waistCm: waist,
        );
    await ref.read(profileRepositoryProvider).updateWeight(weight);
  }
}

/// Segmented pill control. Cheaper visually than [SegmentedButton] and it
/// matches the chip language used across the app.
class _RangePicker extends StatelessWidget {
  const _RangePicker({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  static const List<({int days, String label})> _options =
      <({int days, String label})>[
    (days: 30, label: '۳۰ روز'),
    (days: 90, label: '۹۰ روز'),
    (days: 3650, label: 'همه'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        children: <Widget>[
          for (final option in _options)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(option.days),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: option.days == value ? scheme.surface : null,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    boxShadow: option.days == value
                        ? AppShadows.card(theme.brightness)
                        : null,
                  ),
                  child: Text(
                    option.label,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: option.days == value
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                      fontWeight: option.days == value
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({
    required this.color,
    required this.label,
    this.dashed = false,
  });

  final Color color;
  final String label;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // A solid swatch marks the raw series; a broken one marks the smoothed
    // average, matching the heavier line drawn in the chart.
    final widths = dashed ? <double>[5, 3, 5] : <double>[5, 5, 5];
    return Row(
      children: <Widget>[
        Row(
          children: <Widget>[
            for (final width in widths)
              Container(
                width: width,
                height: dashed ? 3 : 2.5,
                margin: const EdgeInsets.only(left: 2),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
          ],
        ),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            label,
            style: theme.textTheme.labelSmall,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.trend,
    required this.targetKg,
    required this.preferences,
    required this.onAdd,
  });

  final WeightTrend trend;
  final double? targetKg;
  final Preferences preferences;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final current = trend.lastWeightKg;
    final start = trend.series.isEmpty ? null : trend.series.first.weightKg;
    final goal = _goalProgress(start, current, targetKg);

    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'وزن فعلی',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: <Widget>[
                        Text(
                          current == null
                              ? '—'
                              : preferences.number(current, decimals: 1),
                          style: theme.textTheme.displayMedium?.copyWith(
                            color: Colors.white,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          'کیلوگرم',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.72),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              _TrendBadge(changeKg: trend.totalChangeKg),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: <Widget>[
              Expanded(
                child: _Stat(
                  label: 'تغییر کل',
                  value: trend.totalChangeKg == null
                      ? '—'
                      : _signed(trend.totalChangeKg!, decimals: 1),
                ),
              ),
              const _HeroDivider(),
              Expanded(
                child: _Stat(
                  label: 'روند هفتگی',
                  value: trend.weeklyRateKg == null
                      ? '—'
                      : _signed(trend.weeklyRateKg!, decimals: 2),
                ),
              ),
              const _HeroDivider(),
              Expanded(
                child: _Stat(
                  label: 'تا هدف',
                  value: targetKg == null || current == null
                      ? '—'
                      : preferences.number((current - targetKg!).abs(),
                          decimals: 1),
                ),
              ),
            ],
          ),
          if (goal != null) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: <Widget>[
                Text(
                  'مسیر تا هدف',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
                const Spacer(),
                Text(
                  preferences.percent(goal * 100, decimals: 0),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: goal),
                duration: const Duration(milliseconds: 800),
                curve: Curves.easeOutCubic,
                builder: (BuildContext context, double value, Widget? _) {
                  return LinearProgressIndicator(
                    value: value,
                    minHeight: 6,
                    backgroundColor: Colors.white.withValues(alpha: 0.18),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Colors.white,
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onAdd,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: scheme.primary,
                minimumSize: const Size.fromHeight(46),
                elevation: 0,
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('ثبت وزن جدید'),
            ),
          ),
        ],
      ),
    );
  }

  /// How far the user has travelled from the first weigh-in toward the target.
  /// Null when the numbers cannot describe a journey (no target, no movement).
  double? _goalProgress(double? start, double? current, double? target) {
    if (start == null || current == null || target == null) return null;
    final total = (target - start).abs();
    if (total < 0.1) return null;
    final done = (current - start).abs();
    return (done / total).clamp(0.0, 1.0);
  }

  String _signed(double value, {required int decimals}) {
    final sign = value > 0 ? '+' : '';
    return sign + preferences.number(value, decimals: decimals);
  }
}

class _TrendBadge extends StatelessWidget {
  const _TrendBadge({required this.changeKg});

  final double? changeKg;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = changeKg;
    if (value == null || value.abs() < 0.05) {
      return const SizedBox.shrink();
    }
    final losing = value < 0;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 2,
        vertical: AppSpacing.xs + 1,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            losing ? Icons.south_rounded : Icons.north_rounded,
            size: 13,
            color: Colors.white,
          ),
          const SizedBox(width: 3),
          Text(
            '${value.abs().toStringAsFixed(1)} کیلو',
            style: theme.textTheme.labelSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroDivider extends StatelessWidget {
  const _HeroDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      color: Colors.white.withValues(alpha: 0.16),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: Colors.white.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.labelMedium?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _AdherenceCard extends StatelessWidget {
  const _AdherenceCard({
    required this.report,
    required this.days,
    required this.preferences,
  });

  final AdherenceReport? report;
  final int days;
  final Preferences preferences;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.nutritionColors;
    final value = report;
    final heading = days >= 3650
        ? 'پایبندی در کل بازه'
        : 'پایبندی ' + days.toString() + ' روز اخیر';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(heading, style: theme.textTheme.titleMedium),
              ),
              if (value != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.calories.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    preferences.percent(value.loggingRate * 100, decimals: 0) +
                        ' ثبت',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.calories,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (value == null)
            const LinearProgressIndicator()
          else ...<Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: value.loggingRate),
                duration: const Duration(milliseconds: 800),
                curve: Curves.easeOutCubic,
                builder: (BuildContext context, double animated, Widget? _) {
                  return LinearProgressIndicator(
                    value: animated,
                    minHeight: 8,
                    backgroundColor: colors.ringTrack,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      colors.calories,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: _AdherenceStat(
                    label: 'روزهای ثبت‌شده',
                    value: preferences.number(value.daysLogged) +
                        ' از ' +
                        preferences.number(value.daysObserved),
                    color: colors.calories,
                  ),
                ),
                Expanded(
                  child: _AdherenceStat(
                    label: 'میانگین کالری',
                    value: value.averageCalories == null
                        ? '—'
                        : preferences.number(value.averageCalories!),
                    color: colors.protein,
                  ),
                ),
                Expanded(
                  child: _AdherenceStat(
                    label: 'در محدوده هدف',
                    value: value.calorieComplianceRate == null
                        ? '—'
                        : preferences.percent(
                            value.calorieComplianceRate! * 100,
                            decimals: 0,
                          ),
                    color: colors.success,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            SoftPanel(
              color: colors.warning,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: colors.warning,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      value.notes.isEmpty
                          ? 'ثبات ثبت‌کردن مهم‌تر از کامل بودن هر روز است.'
                          : value.notes.join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AdherenceStat extends StatelessWidget {
  const _AdherenceStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: theme.textTheme.labelSmall),
        const SizedBox(height: 2),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Container(
              width: 6,
              height: 6,
              margin: const EdgeInsets.only(left: 5),
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            Flexible(
              child: Text(
                value,
                style: theme.textTheme.titleMedium,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _WeightRow extends StatelessWidget {
  const _WeightRow({
    required this.log,
    required this.preferences,
    required this.onDelete,
  });

  final WeightLog log;
  final Preferences preferences;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final waist = log.waistCm;
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 2,
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.monitor_weight_outlined,
              size: 19,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  preferences.weightKg(log.weightKg),
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  preferences.jalaliLong(parseDateKey(log.logDate)) +
                      (waist == null
                          ? ''
                          : ' · دور کمر ' +
                              preferences.number(waist, decimals: 1) +
                              ' سانتی‌متر'),
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline_rounded),
            iconSize: 20,
            color: scheme.onSurfaceVariant,
            tooltip: 'حذف این ثبت',
          ),
        ],
      ),
    );
  }
}

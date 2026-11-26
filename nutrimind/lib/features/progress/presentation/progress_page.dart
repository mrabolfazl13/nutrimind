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
                AppSpacing.md,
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
                            child: Text(
                              'روند وزن',
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          SegmentedButton<int>(
                            segments: const <ButtonSegment<int>>[
                              ButtonSegment<int>(value: 30, label: Text('۳۰ روز')),
                              ButtonSegment<int>(value: 90, label: Text('۹۰ روز')),
                              ButtonSegment<int>(value: 3650, label: Text('همه')),
                            ],
                            selected: <int>{_rangeDays},
                            showSelectedIcon: false,
                            style: const ButtonStyle(
                              visualDensity: VisualDensity.compact,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onSelectionChanged: (Set<int> value) {
                              setState(() => _rangeDays = value.first);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      WeightChart(trend: trend, preferences: preferences),
                      const SizedBox(height: AppSpacing.sm),
                      if (trend.note.isNotEmpty)
                        Text(trend.note, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                _AdherenceCard(
                  report: adherence.value,
                  days: _rangeDays,
                  preferences: preferences,
                ),
                const SizedBox(height: AppSpacing.lg),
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
                    message: 'اولین وزن را ثبت کن تا نمودار و روند هفتگی ساخته شود.',
                  )
                else
                  ...logs.take(12).map((WeightLog log) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: AppCard(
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
                                    preferences.weightKg(log.weightKg),
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  Text(
                                    preferences.jalaliLong(parseDateKey(log.logDate)) +
                                        (log.waistCm == null
                                            ? ''
                                            : ' · دور کمر ' +
                                                log.waistCm!.toStringAsFixed(1) +
                                                ' سانتی‌متر'),
                                    style: theme.textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => ref
                                  .read(weightRepositoryProvider)
                                  .delete(log.id),
                              icon: const Icon(Icons.delete_outline_rounded),
                              iconSize: 20,
                              tooltip: 'حذف این ثبت',
                            ),
                          ],
                        ),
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
    final start = trend.series.isEmpty ? null : trend.series.first.weightKg;
    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('وزن فعلی', style: theme.textTheme.labelMedium),
          const SizedBox(height: AppSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                trend.lastWeightKg == null
                    ? '—'
                    : preferences.number(trend.lastWeightKg!, decimals: 1),
                style: theme.textTheme.displayMedium?.copyWith(
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text('کیلوگرم', style: theme.textTheme.labelSmall),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              _Stat(
                label: 'تغییر کل',
                value: trend.totalChangeKg == null
                    ? '—'
                    : (trend.totalChangeKg! >= 0 ? '+' : '') +
                        preferences.number(trend.totalChangeKg!, decimals: 1) +
                        ' کیلوگرم',
              ),
              _Stat(
                label: 'روند هفتگی',
                value: trend.weeklyRateKg == null
                    ? '—'
                    : (trend.weeklyRateKg! >= 0 ? '+' : '') +
                        preferences.number(trend.weeklyRateKg!, decimals: 2) +
                        ' کیلوگرم',
              ),
              _Stat(
                label: 'تا هدف',
                value: targetKg == null || trend.lastWeightKg == null
                    ? '—'
                    : preferences.number(
                        (trend.lastWeightKg! - targetKg!).abs(),
                        decimals: 1,
                      ) +
                        ' کیلوگرم',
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
                minimumSize: const Size.fromHeight(44),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('ثبت وزن جدید'),
            ),
          ),
          if (start != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                'میانگین متحرک هفت‌روزه، نوسان روزانه را هموار می‌کند.',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.7),
                ),
              ),
            ),
        ],
      ),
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
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.7),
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
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            days >= 3650 ? 'پایبندی (کل بازه)' : 'پایبندی ' + days.toString() + ' روز اخیر',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          if (value == null)
            const LinearProgressIndicator()
          else ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: _AdherenceStat(
                    label: 'روزهای ثبت‌شده',
                    value: preferences.number(value.daysLogged) +
                        ' از ' +
                        preferences.number(value.daysObserved),
                  ),
                ),
                Expanded(
                  child: _AdherenceStat(
                    label: 'میانگین کالری',
                    value: value.averageCalories == null
                        ? '—'
                        : preferences.number(value.averageCalories!),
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
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: LinearProgressIndicator(
                value: value.loggingRate,
                minHeight: 6,
                backgroundColor: colors.ringTrack,
                valueColor: AlwaysStoppedAnimation<Color>(colors.calories),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'ثبات ثبت‌کردن مهم‌تر از کامل بودن هر روز است.',
              style: theme.textTheme.labelSmall,
            ),
            ...value.notes.map(
              (String note) => Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text('• ' + note, style: theme.textTheme.bodySmall),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AdherenceStat extends StatelessWidget {
  const _AdherenceStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: theme.textTheme.labelSmall),
        Text(value, style: theme.textTheme.titleMedium),
      ],
    );
  }
}

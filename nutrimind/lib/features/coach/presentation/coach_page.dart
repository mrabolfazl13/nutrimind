import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/database/app_database.dart';
import '../../../core/nutrition/nutrients.dart';
import '../../../core/nutrition/nutrition_models.dart';
import '../../../core/nutrition/weight_trend.dart';
import '../../../core/utils/dates.dart';
import '../domain/coach_engine.dart';

class CoachPage extends ConsumerStatefulWidget {
  const CoachPage({super.key});

  @override
  ConsumerState<CoachPage> createState() => _CoachPageState();
}

class _ChatMessage {
  const _ChatMessage({required this.text, required this.fromUser});

  final String text;
  final bool fromUser;
}

class _CoachPageState extends ConsumerState<CoachPage> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final List<_ChatMessage> _messages = <_ChatMessage>[];
  bool _thinking = false;
  bool _initialised = false;

  static const LocalCoach _coach = LocalCoach();

  static const List<String> _suggestions = <String>[
    'چقدر کالری باقی مانده؟',
    'آب کافی خورده‌ام؟',
    'روند وزنم چطور است؟',
    'برای میان‌وعده چه بخورم؟',
    'پروتئین امروزم چطور است؟',
  ];

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  CoachContext _context() {
    final today = startOfDay(DateTime.now());
    final targets = ref.read(nutritionEvaluationProvider)?.targets;
    final consumed =
        ref.read(diaryTotalsProvider(today)).value ?? Nutrients.zero;
    final water = ref.read(waterProvider(today)).value ?? 0;
    final entries =
        ref.read(diaryEntriesProvider(today)).value ?? const <dynamic>[];
    final weights =
        ref.read(weightLogsProvider).value ?? const <WeightLog>[];
    final trend = WeightTrendAnalyzer().analyze(
      weights
          .map((WeightLog log) => WeightPoint(
                day: parseDateKey(log.logDate),
                weightKg: log.weightKg,
              ))
          .toList(),
    );
    final profile = ref.read(profileProvider).value;
    if (targets == null) {
      return CoachContext(
        consumed: consumed,
        targets: const NutritionTargets(
          bmrKcal: 0,
          tdeeKcal: 0,
          calories: 2000,
          proteinG: 100,
          carbsG: 250,
          fatG: 60,
          fiberG: 25,
          waterMl: 2000,
          proteinPercent: 20,
          carbsPercent: 50,
          fatPercent: 30,
          bmi: 0,
          targetBmi: null,
          expectedWeeklyChangeKg: 0,
          autoTargetApplied: false,
          confidence: 0,
          formulaId: 'unknown',
          dayType: 'روز عادی',
          explanation: <ExplainStep>[],
          safetyFlags: <SafetyFlag>[],
        ),
        waterMl: water,
        entriesCount: entries.length,
        weeklyTrendKg: trend.sufficientData ? trend.weeklyRateKg : null,
        streakDays: 0,
      );
    }
    return CoachContext(
      consumed: consumed,
      targets: targets,
      waterMl: water,
      entriesCount: entries.length,
      weeklyTrendKg: trend.sufficientData ? trend.weeklyRateKg : null,
      streakDays: 0,
      hasMedicalCondition: profile?.hasMedicalCondition ?? false,
      profileName: profile?.displayName ?? '',
    );
  }

  void _ensureWelcome() {
    if (_initialised) return;
    _initialised = true;
    _messages.add(
      _ChatMessage(text: _coach.briefing(_context()).message, fromUser: false),
    );
  }

  Future<void> _send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _thinking) return;
    setState(() {
      _messages.add(_ChatMessage(text: trimmed, fromUser: true));
      _thinking = true;
    });
    _controller.clear();
    _scrollToEnd();
    final reply = _coach.answer(trimmed, _context());
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (!mounted) return;
    setState(() {
      _thinking = false;
      _messages.add(_ChatMessage(text: reply.message, fromUser: false));
    });
    _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    _ensureWelcome();
    final theme = Theme.of(context);
    final preferences = ref.watch(preferencesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('مربی'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.md),
            child: Row(
              children: <Widget>[
                Icon(Icons.offline_bolt_rounded,
                    size: 16, color: theme.colorScheme.primary),
                const SizedBox(width: 4),
                Text('آفلاین', style: theme.textTheme.labelSmall),
              ],
            ),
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
                AppSpacing.xs,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.privacy_tip_outlined,
                    size: 16,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'تحلیل‌ها از داده‌های همین دستگاه ساخته می‌شوند؛ چیزی ارسال نمی‌شود.',
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                itemCount: _messages.length + (_thinking ? 1 : 0),
                itemBuilder: (BuildContext context, int index) {
                  if (index >= _messages.length) {
                    return const _TypingBubble();
                  }
                  final message = _messages[index];
                  return _Bubble(
                    message: message,
                    preferences: preferences,
                  );
                },
              ),
            ),
            if (_messages.length <= 2)
              SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  itemCount: _suggestions.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.sm),
                  itemBuilder: (BuildContext context, int index) {
                    return ActionChip(
                      label: Text(_suggestions[index]),
                      onPressed: () => _send(_suggestions[index]),
                    );
                  },
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      decoration: const InputDecoration(
                        hintText: 'سؤالت را بنویس…',
                        prefixIcon: Icon(Icons.chat_bubble_outline_rounded),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  IconButton.filled(
                    onPressed: _thinking ? null : () => _send(_controller.text),
                    icon: const Icon(Icons.send_rounded),
                    tooltip: 'ارسال',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.preferences});

  final _ChatMessage message;
  final dynamic preferences;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isUser = message.fromUser;
    return Align(
      alignment:
          isUser ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.82,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: isUser ? scheme.primary : scheme.surface,
          borderRadius: BorderRadiusDirectional.only(
            topStart: const Radius.circular(AppRadius.md),
            topEnd: const Radius.circular(AppRadius.md),
            bottomStart: Radius.circular(isUser ? AppRadius.sm : AppRadius.md),
            bottomEnd: Radius.circular(isUser ? AppRadius.md : AppRadius.sm),
          ),
          border: isUser ? null : Border.all(color: scheme.outlineVariant),
        ),
        child: SelectableText(
          message.text,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: isUser ? scheme.onPrimary : scheme.onSurface,
            height: 1.7,
          ),
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: SizedBox(
          width: 34,
          height: 12,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List<Widget>.generate(3, (int index) {
              return _Dot(delayMs: index * 160);
            }),
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatefulWidget {
  const _Dot({required this.delayMs});

  final int delayMs;

  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(Duration(milliseconds: widget.delayMs), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.25, end: 1).animate(_controller),
      child: Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

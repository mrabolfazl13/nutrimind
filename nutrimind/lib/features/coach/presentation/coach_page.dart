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
    final scheme = theme.colorScheme;
    final showSuggestions = _messages.length <= 2;

    return Scaffold(
      appBar: AppBar(
        title: const Text('مربی'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.md),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.offline_bolt_rounded,
                    size: 14,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'آفلاین',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                itemCount: _messages.length + (_thinking ? 1 : 0),
                itemBuilder: (BuildContext context, int index) {
                  if (index >= _messages.length) {
                    return const _TypingBubble();
                  }
                  return _Bubble(message: _messages[index]);
                },
              ),
            ),
            if (showSuggestions)
              SizedBox(
                height: 40,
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
                      side: BorderSide(
                        color: scheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                      onPressed: () => _send(_suggestions[index]),
                    );
                  },
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            _Composer(
              controller: _controller,
              enabled: !_thinking,
              onSend: () => _send(_controller.text),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xs,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 12,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'تحلیل‌ها از داده‌های همین دستگاه ساخته می‌شوند؛ چیزی ارسال نمی‌شود.',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                      ),
                      textAlign: TextAlign.center,
                    ),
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

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.enabled,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.lg,
          2,
          AppSpacing.xs + 2,
          2,
        ),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          boxShadow: AppShadows.card(theme.brightness),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: controller,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                maxLines: 4,
                minLines: 1,
                decoration: InputDecoration(
                  hintText: 'سؤالت را بنویس…',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  hintStyle: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            IconButton.filled(
              onPressed: enabled ? onSend : null,
              icon: const Icon(Icons.arrow_upward_rounded, size: 20),
              style: IconButton.styleFrom(
                minimumSize: const Size(40, 40),
                padding: EdgeInsets.zero,
              ),
              tooltip: 'ارسال',
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final _ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.nutritionColors;
    final isUser = message.fromUser;

    final bubble = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.78,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 1,
      ),
      decoration: BoxDecoration(
        color: isUser ? scheme.primary : scheme.surface,
        borderRadius: BorderRadiusDirectional.only(
          topStart: const Radius.circular(AppRadius.lg),
          topEnd: const Radius.circular(AppRadius.lg),
          bottomStart: Radius.circular(isUser ? AppRadius.sm : 6),
          bottomEnd: Radius.circular(isUser ? 6 : AppRadius.sm),
        ),
        boxShadow: isUser ? null : AppShadows.card(theme.brightness),
      ),
      child: SelectableText(
        message.text,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: isUser ? scheme.onPrimary : scheme.onSurface,
          height: 1.75,
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.start : MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          if (!isUser) ...<Widget>[
            bubble,
            const SizedBox(width: AppSpacing.sm),
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[colors.heroStart, colors.heroEnd],
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                size: 15,
                color: Colors.white,
              ),
            ),
          ] else
            bubble,
        ],
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.nutritionColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              boxShadow: AppShadows.card(theme.brightness),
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
          const SizedBox(width: AppSpacing.sm),
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[colors.heroStart, colors.heroEnd],
              ),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              size: 15,
              color: Colors.white,
            ),
          ),
        ],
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

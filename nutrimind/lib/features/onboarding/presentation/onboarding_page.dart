import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/ui/app_card.dart';
import '../../../core/database/repositories/profile_repository.dart';
import '../../../core/nutrition/nutrition_engine.dart';
import '../../../core/nutrition/nutrition_models.dart';
import '../../../core/utils/persian_text.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final PageController _controller = PageController();
  int _step = 0;
  bool _saving = false;

  final TextEditingController _name = TextEditingController();
  final TextEditingController _age = TextEditingController();
  final TextEditingController _height = TextEditingController();
  final TextEditingController _weight = TextEditingController();
  final TextEditingController _target = TextEditingController();

  Gender _gender = Gender.unspecified;
  ActivityLevel _activity = ActivityLevel.light;
  NutritionGoal _goal = NutritionGoal.maintain;
  DietPattern _diet = DietPattern.balanced;
  int _mealsPerDay = 3;
  bool _medical = false;
  bool _pregnancy = false;

  static const int _pageCount = 5;

  @override
  void dispose() {
    _controller.dispose();
    _name.dispose();
    _age.dispose();
    _height.dispose();
    _weight.dispose();
    _target.dispose();
    super.dispose();
  }

  ProfileDraft get _draft => ProfileDraft(
        displayName: _name.text.trim(),
        gender: _gender,
        ageYears: int.tryParse(toLatinDigits(_age.text.trim())),
        heightCm: double.tryParse(toLatinDigits(_height.text.trim())),
        currentWeightKg: double.tryParse(toLatinDigits(_weight.text.trim())),
        targetWeightKg: double.tryParse(toLatinDigits(_target.text.trim())),
        activity: _activity,
        goal: _goal,
        diet: _diet,
        mealsPerDay: _mealsPerDay,
        hasMedicalCondition: _medical,
        isPregnantOrLactating: _pregnancy,
      );

  String? _validationMessage() {
    if (_step == 1) {
      final age = int.tryParse(toLatinDigits(_age.text.trim()));
      final height = double.tryParse(toLatinDigits(_height.text.trim()));
      if (age == null || age < 10 || age > 100) {
        return 'سن باید بین ۱۰ تا ۱۰۰ سال باشد.';
      }
      if (height == null || height < 100 || height > 230) {
        return 'قد باید بین ۱۰۰ تا ۲۳۰ سانتی‌متر باشد.';
      }
    }
    if (_step == 2) {
      final weight = double.tryParse(toLatinDigits(_weight.text.trim()));
      final target = double.tryParse(toLatinDigits(_target.text.trim()));
      if (weight == null || weight < 30 || weight > 250) {
        return 'وزن باید بین ۳۰ تا ۲۵۰ کیلوگرم باشد.';
      }
      if (target != null && (target < 30 || target > 250)) {
        return 'وزن هدف باید بین ۳۰ تا ۲۵۰ کیلوگرم باشد.';
      }
    }
    return null;
  }

  void _next() {
    final error = _validationMessage();
    if (error != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    if (_step == _pageCount - 1) {
      _finish();
      return;
    }
    setState(() => _step++);
    _controller.animateToPage(
      _step,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _back() {
    if (_step == 0) return;
    setState(() => _step--);
    _controller.animateToPage(
      _step,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _finish() async {
    final draft = _draft;
    if (draft.currentWeightKg == null || draft.heightCm == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(profileRepositoryProvider).save(draft);
      await ref.read(weightRepositoryProvider).upsert(
            day: DateTime.now(),
            weightKg: draft.currentWeightKg!,
            note: 'وزن شروع',
          );
      if (!mounted) return;
      context.go('/');
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ذخیره پروفایل ناموفق بود: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLast = _step == _pageCount - 1;
    return Scaffold(
      appBar: AppBar(
        leading: _step == 0
            ? null
            : IconButton(
                onPressed: _back,
                icon: const Icon(Icons.arrow_forward_rounded),
                tooltip: 'بازگشت',
              ),
        title: Text('نوتری‌مایند', style: theme.textTheme.titleMedium),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.lg),
            child: Center(
              child: Text(
                (_step + 1).toString() + ' از ' + _pageCount.toString(),
                style: theme.textTheme.labelSmall,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xs,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Row(
                children: <Widget>[
                  for (var i = 0; i < _pageCount; i++)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsetsDirectional.only(
                          start: i == 0 ? 0 : AppSpacing.xs,
                        ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOut,
                          height: 4,
                          decoration: BoxDecoration(
                            color: i <= _step
                                ? theme.colorScheme.primary
                                : theme.colorScheme.primary
                                    .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                physics: const NeverScrollableScrollPhysics(),
                children: <Widget>[
                  _WelcomeStep(onStart: _next),
                  _IdentityStep(
                    name: _name,
                    age: _age,
                    height: _height,
                    gender: _gender,
                    onGender: (Gender value) => setState(() => _gender = value),
                  ),
                  _BodyStep(
                    weight: _weight,
                    target: _target,
                    onSuggestTarget: () {
                      final weightValue =
                          double.tryParse(toLatinDigits(_weight.text.trim()));
                      final heightValue =
                          double.tryParse(toLatinDigits(_height.text.trim()));
                      if (weightValue == null || heightValue == null) return;
                      final meters = heightValue / 100;
                      final bmi = weightValue / (meters * meters);
                      final suggestion = bmi > 24.9
                          ? 24.9 * meters * meters
                          : weightValue;
                      setState(() {
                        _target.text = suggestion.toStringAsFixed(1);
                      });
                    },
                  ),
                  _GoalStep(
                    goal: _goal,
                    activity: _activity,
                    diet: _diet,
                    onGoal: (NutritionGoal value) => setState(() => _goal = value),
                    onActivity: (ActivityLevel value) =>
                        setState(() => _activity = value),
                    onDiet: (DietPattern value) => setState(() => _diet = value),
                  ),
                  _ReviewStep(
                    draft: _draft,
                    mealsPerDay: _mealsPerDay,
                    medical: _medical,
                    pregnancy: _pregnancy,
                    onMeals: (int value) => setState(() => _mealsPerDay = value),
                    onMedical: (bool value) => setState(() => _medical = value),
                    onPregnancy: (bool value) => setState(() => _pregnancy = value),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _next,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.4),
                        )
                      : Text(isLast ? 'ساخت برنامه من' : 'ادامه'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepShell extends StatelessWidget {
  const _StepShell({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      children: <Widget>[
        Text(title, style: theme.textTheme.headlineMedium),
        const SizedBox(height: AppSpacing.sm),
        Text(
          subtitle,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.7,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        child,
      ],
    );
  }
}

class _WelcomeStep extends StatelessWidget {
  const _WelcomeStep({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      children: <Widget>[
        HeroCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: const Icon(Icons.eco_rounded, size: 24),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'تغذیه‌ات را بشناس،\nنه فقط کالری‌ها را.',
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: Colors.white,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'نوتری‌مایند یک همراه آفلاین و حریم‌خصوصی‌محور است: برنامه‌ات روی همین گوشی ساخته می‌شود، داده‌هایت جایی آپلود نمی‌شود و بدون اینترنت کار می‌کند.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.86),
                  height: 1.8,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const _FeatureRow(
          icon: Icons.lock_outline_rounded,
          title: 'حریم خصوصی واقعی',
          body: 'همه محاسبات و داده‌ها محلی می‌مانند. هیچ حسابی لازم نیست.',
        ),
        const _FeatureRow(
          icon: Icons.restaurant_rounded,
          title: 'غذای ایرانی، دقیق',
          body: 'از قورمه‌سبزی و سنگک تا ماست و میوه، با ارزش‌های مرجع.',
        ),
        const _FeatureRow(
          icon: Icons.insights_rounded,
          title: 'توضیح‌پذیر',
          body: 'هر عدد برنامه با فرمول و دلیل مشخص محاسبه می‌شود؛ جعبه سیاه نیست.',
        ),
        const _FeatureRow(
          icon: Icons.health_and_safety_outlined,
          title: 'ایمن',
          body: 'کف و سقف کالری، هشدار برای سن کم و بارداری، و بدون وعده معجزه.',
        ),
        const SizedBox(height: AppSpacing.sm),
        SoftPanel(
          color: theme.colorScheme.onSurfaceVariant,
          child: Text(
            'این برنامه ابزار آموزشی است و جای مشاوره پزشک یا متخصص تغذیه را نمی‌گیرد.',
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(icon, size: 19, color: scheme.primary),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.65),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IdentityStep extends StatelessWidget {
  const _IdentityStep({
    required this.name,
    required this.age,
    required this.height,
    required this.gender,
    required this.onGender,
  });

  final TextEditingController name;
  final TextEditingController age;
  final TextEditingController height;
  final Gender gender;
  final ValueChanged<Gender> onGender;

  @override
  Widget build(BuildContext context) {
    return _StepShell(
      title: 'کمی از خودت بگو',
      subtitle: 'این اطلاعات فقط روی دستگاه تو ذخیره می‌شود.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: name,
            decoration: const InputDecoration(
              labelText: 'نام (اختیاری)',
              hintText: 'مثلاً سارا',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _FieldLabel('جنسیت'),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              _ChoiceChip(
                label: 'زن',
                selected: gender == Gender.female,
                onTap: () => onGender(Gender.female),
              ),
              _ChoiceChip(
                label: 'مرد',
                selected: gender == Gender.male,
                onTap: () => onGender(Gender.male),
              ),
              _ChoiceChip(
                label: 'ترجیح می‌دهم نگویم',
                selected: gender == Gender.unspecified,
                onTap: () => onGender(Gender.unspecified),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: age,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'سن',
                    suffixText: 'سال',
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: TextField(
                  controller: height,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'قد',
                    suffixText: 'سانتی‌متر',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'برای محاسبه دقیق‌تر از فرمول علمی میفکلین-سن‌ژور استفاده می‌کنیم.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _BodyStep extends StatelessWidget {
  const _BodyStep({
    required this.weight,
    required this.target,
    required this.onSuggestTarget,
  });

  final TextEditingController weight;
  final TextEditingController target;
  final VoidCallback onSuggestTarget;

  @override
  Widget build(BuildContext context) {
    return _StepShell(
      title: 'وزن فعلی و وزن هدف',
      subtitle: 'هدف واقع‌بینانه انتخاب کن؛ تغییر پایدار آهسته‌تر اتفاق می‌افتد.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: weight,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'وزن فعلی',
              suffixText: 'کیلوگرم',
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: target,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'وزن هدف (اختیاری)',
              suffixText: 'کیلوگرم',
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: onSuggestTarget,
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: const Text('پیشنهاد هدف سالم بر اساس قد'),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'چرا هدف مهم است؟',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'برنامه بر اساس اختلاف وزن فعلی و هدف، کسری یا مازاد کالری را تنظیم می‌کند. اگر هدف غیرواقعی باشد، برنامه آن را تعدیل و به تو اطلاع می‌دهد.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        height: 1.7,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalStep extends StatelessWidget {
  const _GoalStep({
    required this.goal,
    required this.activity,
    required this.diet,
    required this.onGoal,
    required this.onActivity,
    required this.onDiet,
  });

  final NutritionGoal goal;
  final ActivityLevel activity;
  final DietPattern diet;
  final ValueChanged<NutritionGoal> onGoal;
  final ValueChanged<ActivityLevel> onActivity;
  final ValueChanged<DietPattern> onDiet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _StepShell(
      title: 'هدفت چیست؟',
      subtitle: 'هدف و سبک زندگی، مقدار کالری و درشت‌مغذی‌ها را تعیین می‌کند.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _FieldLabel('هدف اصلی'),
          const SizedBox(height: AppSpacing.sm),
          ...NutritionGoal.values.map((NutritionGoal value) {
            return _OptionTile(
              title: value.label,
              subtitle: value.description,
              selected: goal == value,
              onTap: () => onGoal(value),
            );
          }),
          const SizedBox(height: AppSpacing.xl),
          const _FieldLabel('سطح فعالیت روزانه'),
          const SizedBox(height: AppSpacing.sm),
          ...ActivityLevel.values.map((ActivityLevel value) {
            return _OptionTile(
              title: value.label,
              subtitle: value.description,
              selected: activity == value,
              onTap: () => onActivity(value),
            );
          }),
          const SizedBox(height: AppSpacing.xl),
          const _FieldLabel('الگوی غذایی'),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: DietPattern.values.map((DietPattern value) {
              return _ChoiceChip(
                label: value.label,
                selected: diet == value,
                onTap: () => onDiet(value),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'الگوی غذایی فعلاً روی سهم چربی و کربوهیدرات اثر می‌گذارد و محدودیت‌های حذفی را خودکار اعمال نمی‌کند.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _ReviewStep extends StatelessWidget {
  const _ReviewStep({
    required this.draft,
    required this.mealsPerDay,
    required this.medical,
    required this.pregnancy,
    required this.onMeals,
    required this.onMedical,
    required this.onPregnancy,
  });

  final ProfileDraft draft;
  final int mealsPerDay;
  final bool medical;
  final bool pregnancy;
  final ValueChanged<int> onMeals;
  final ValueChanged<bool> onMedical;
  final ValueChanged<bool> onPregnancy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final evaluation =
        const NutritionEngine().evaluate(draft.toNutritionProfile());
    final targets = evaluation.targets;
    if (targets == null) {
      return const _StepShell(
        title: 'برنامه پیشنهادی تو',
        subtitle: 'برای محاسبه هدف، اطلاعات وزن، قد و سن لازم است.',
        child: SizedBox.shrink(),
      );
    }
    return _StepShell(
      title: 'برنامه پیشنهادی تو',
      subtitle: 'این اعداد را می‌توانی بعداً در تنظیمات تغییر دهی.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          HeroCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('کالری روزانه', style: theme.textTheme.labelMedium),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: <Widget>[
                    Text(
                      targets.calories.round().toString(),
                      style: theme.textTheme.displayMedium?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text('کیلوکالری', style: theme.textTheme.labelMedium),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: <Widget>[
                    _HeroStat(
                      label: 'پروتئین',
                      value: targets.proteinG.round().toString() + ' گ',
                    ),
                    _HeroStat(
                      label: 'کربوهیدرات',
                      value: targets.carbsG.round().toString() + ' گ',
                    ),
                    _HeroStat(
                      label: 'چربی',
                      value: targets.fatG.round().toString() + ' گ',
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (evaluation.safetyFlags.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.health_and_safety_outlined,
                        size: 18,
                        color: theme.colorScheme.secondary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        'نکات ایمنی',
                        style: theme.textTheme.titleSmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ...evaluation.safetyFlags.map((SafetyFlag flag) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Text(
                        '• ' + flag.message,
                        style: theme.textTheme.bodySmall?.copyWith(
                          height: 1.7,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          const _FieldLabel('تعداد وعده در روز'),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            children: <int>[3, 4, 5, 6].map((int value) {
              return _ChoiceChip(
                label: value.toString() + ' وعده',
                selected: mealsPerDay == value,
                onTap: () => onMeals(value),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.lg),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: medical,
            onChanged: onMedical,
            title: const Text('بیماری زمینه‌ای دارم'),
            subtitle: const Text(
              'مثل دیابت، بیماری کلیوی یا قلبی. برنامه خودکار کسری کالری اعمال نمی‌کند.',
            ),
          ),
          if (draft.gender == Gender.female)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: pregnancy,
              onChanged: onPregnancy,
              title: const Text('باردار یا شیرده هستم'),
              subtitle: const Text('برنامه کاهش وزن خودکار غیرفعال می‌شود.'),
            ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'مبنای محاسبه: ' + targets.formulaId,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.label, required this.value});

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
            style: theme.textTheme.titleMedium?.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.labelMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md + 2,
          vertical: AppSpacing.sm + 2,
        ),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primary
              : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        color: selected ? scheme.primary.withValues(alpha: 0.08) : scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: selected
                    ? scheme.primary
                    : scheme.outlineVariant.withValues(alpha: 0.6),
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined,
                  size: 20,
                  color: selected ? scheme.primary : scheme.outline,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: selected ? scheme.primary : null,
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              height: 1.6,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

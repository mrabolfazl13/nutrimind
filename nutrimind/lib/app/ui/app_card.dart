import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The standard content surface.
///
/// Borderless by design: the app background is a hair darker than the card, so
/// a soft shadow separates them without drawing a box around everything. This
/// is what makes the screens read as one sheet rather than a stack of frames.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.gradient,
    this.borderColor,
    this.radius = AppRadius.lg,
    this.elevated = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final Color? borderColor;
  final double radius;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final borderRadius = BorderRadius.circular(radius);
    final painted = gradient != null;

    final Widget surface = DecoratedBox(
      decoration: BoxDecoration(
        color: painted ? null : scheme.surface,
        gradient: gradient,
        borderRadius: borderRadius,
        border: borderColor == null
            ? null
            : Border.all(color: borderColor!, width: 1),
        boxShadow: painted || !elevated
            ? null
            : AppShadows.card(theme.brightness),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: borderRadius,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );

    return ClipRRect(borderRadius: borderRadius, child: surface);
  }
}

/// Hero card used for the daily calorie summary and onboarding highlights.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.child,
    this.padding,
    this.gradientColors,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final List<Color>? gradientColors;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.nutritionColors;
    final radius = BorderRadius.circular(AppRadius.xl);
    final stops = gradientColors ??
        <Color>[colors.heroStart, colors.heroEnd];
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: stops,
        ),
        boxShadow: AppShadows.hero(stops.first),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: <Widget>[
            // A single large translucent circle, echoing the progress ring on
            // the icon: enough depth to feel designed, no texture noise.
            PositionedDirectional(
              top: -70,
              end: -50,
              child: Container(
                width: 210,
                height: 210,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            PositionedDirectional(
              bottom: -90,
              start: -40,
              child: Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.04),
                ),
              ),
            ),
            Padding(
              padding: padding ?? const EdgeInsets.all(AppSpacing.xl),
              child: DefaultTextStyle.merge(
                style: theme.textTheme.bodyMedium!.copyWith(
                  color: Colors.white,
                ),
                child: IconTheme.merge(
                  data: const IconThemeData(color: Colors.white),
                  child: child,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact tinted section used inside a card, e.g. an inline hint or insight.
class SoftPanel extends StatelessWidget {
  const SoftPanel({
    super.key,
    required this.child,
    required this.color,
    this.padding = const EdgeInsets.all(AppSpacing.md),
  });

  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: child,
    );
  }
}

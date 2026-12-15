import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router/app_router.dart';
import '../../app/theme/app_theme.dart';
import '../../core/update/update_models.dart';
import '../update/update_dialog.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  static const Duration _checkInterval = Duration(hours: 24);
  bool _updateDialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAutoCheck());
  }

  /// A silent, best-effort daily check. Failures are ignored on purpose so the
  /// offline-first experience never depends on the network.
  Future<void> _maybeAutoCheck() async {
    if (!Platform.isAndroid) return;
    final preferences = ref.read(preferencesProvider);
    if (!preferences.autoUpdateCheck) return;
    final last = preferences.lastUpdateCheckMs;
    if (last != null) {
      final elapsed = DateTime.now()
          .difference(DateTime.fromMillisecondsSinceEpoch(last));
      if (elapsed < _checkInterval) return;
    }

    try {
      final service = ref.read(updateServiceProvider);
      final current = await service.currentVersion();
      final release = await service.fetchLatestRelease();
      await ref
          .read(preferencesProvider.notifier)
          .markUpdateChecked(DateTime.now());
      if (release == null || compareVersions(release.version, current) <= 0) {
        return;
      }
      if (!mounted || _updateDialogOpen) return;
      _updateDialogOpen = true;
      await showUpdateDialog(context, release: release);
      _updateDialogOpen = false;
    } catch (_) {
      if (!mounted) return;
      await ref
          .read(preferencesProvider.notifier)
          .markUpdateChecked(DateTime.now());
    }
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      // The body scrolls under a transparent bar rather than above an opaque
      // strip, which removes the "two stacked windows" look.
      extendBody: true,
      body: shell,
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surface.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(color: scheme.outlineVariant),
            boxShadow: AppShadows.card(theme.brightness),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.xl),
            child: NavigationBar(
              selectedIndex: shell.currentIndex,
              height: 62,
              backgroundColor: Colors.transparent,
              onDestinationSelected: (int index) {
                if (index == shell.currentIndex) return;
                shell.goBranch(index, initialLocation: index == shell.currentIndex);
              },
              destinations: const <Widget>[
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: 'خانه',
                ),
                NavigationDestination(
                  icon: Icon(Icons.receipt_long_outlined),
                  selectedIcon: Icon(Icons.receipt_long_rounded),
                  label: 'دفتر',
                ),
                NavigationDestination(
                  icon: Icon(Icons.insights_outlined),
                  selectedIcon: Icon(Icons.insights_rounded),
                  label: 'پیشرفت',
                ),
                NavigationDestination(
                  icon: Icon(Icons.psychology_outlined),
                  selectedIcon: Icon(Icons.psychology_rounded),
                  label: 'مربی',
                ),
                NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings_rounded),
                  label: 'تنظیمات',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the food picker for a specific meal slot.
void openFoodSearch(
  BuildContext context, {
  String? mealCode,
  DateTime? date,
}) {
  final params = <String, String>{
    'meal': ?mealCode,
    if (date != null)
      'date': date.year.toString() +
          '-' +
          date.month.toString().padLeft(2, '0') +
          '-' +
          date.day.toString().padLeft(2, '0'),
  };
  final uri = Uri(path: AppRoutes.search, queryParameters: params);
  context.push(uri.toString());
}

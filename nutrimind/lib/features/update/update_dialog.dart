import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/formatting.dart';
import '../../app/preferences.dart';
import '../../app/providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/update/update_models.dart';
import '../../core/update/update_service.dart';

enum _UpdateStage { checking, upToDate, available, downloading, ready, installing, permission, error }

/// Opens the update sheet. Pass [release] when the automatic check already
/// found a newer build; otherwise the dialog checks GitHub itself.
Future<void> showUpdateDialog(BuildContext context, {AppRelease? release}) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext context) => UpdateDialog(initialRelease: release),
  );
}

class UpdateDialog extends ConsumerStatefulWidget {
  const UpdateDialog({super.key, this.initialRelease});

  final AppRelease? initialRelease;

  @override
  ConsumerState<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends ConsumerState<UpdateDialog> {
  _UpdateStage _stage = _UpdateStage.checking;
  AppRelease? _release;
  File? _file;
  String _currentVersion = '—';
  String? _error;
  double _progress = 0;
  int _lastPercent = -1;

  @override
  void initState() {
    super.initState();
    _release = widget.initialRelease;
    if (_release != null) {
      _stage = _UpdateStage.available;
      _loadCurrentVersion();
    } else {
      _check();
    }
  }

  Future<void> _loadCurrentVersion() async {
    final version = await ref.read(updateServiceProvider).currentVersion();
    if (!mounted) return;
    setState(() => _currentVersion = version);
    if (_release != null && compareVersions(_release!.version, version) <= 0) {
      setState(() => _stage = _UpdateStage.upToDate);
    }
  }

  Future<void> _check() async {
    setState(() {
      _stage = _UpdateStage.checking;
      _error = null;
    });
    final service = ref.read(updateServiceProvider);
    try {
      final current = await service.currentVersion();
      final release = await service.fetchLatestRelease();
      await ref.read(preferencesProvider.notifier).markUpdateChecked(DateTime.now());
      if (!mounted) return;
      setState(() {
        _currentVersion = current;
        _release = release;
        if (release == null || compareVersions(release.version, current) <= 0) {
          _stage = _UpdateStage.upToDate;
        } else {
          _stage = _UpdateStage.available;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _stage = _UpdateStage.error;
        _error = error is UpdateException ? error.message : 'بررسی به‌روزرسانی ناموفق بود.';
      });
    }
  }

  Future<void> _download() async {
    final release = _release;
    if (release == null) return;
    _lastPercent = -1;
    setState(() {
      _stage = _UpdateStage.downloading;
      _progress = 0;
      _error = null;
    });
    try {
      final file = await ref.read(updateServiceProvider).download(
        release,
        onProgress: (double value) {
          final percent = (value * 100).round();
          if (percent == _lastPercent || !mounted) return;
          _lastPercent = percent;
          setState(() => _progress = value);
        },
      );
      if (!mounted) return;
      setState(() {
        _file = file;
        _stage = _UpdateStage.ready;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _stage = _UpdateStage.error;
        _error = error is UpdateException ? error.message : 'دانلود به‌روزرسانی ناموفق بود.';
      });
    }
  }

  Future<void> _install() async {
    final file = _file;
    if (file == null) return;
    try {
      final status = await ref.read(updateServiceProvider).install(file);
      if (!mounted) return;
      setState(() {
        if (status == InstallStatus.permissionRequired) {
          _stage = _UpdateStage.permission;
        } else {
          _stage = _UpdateStage.installing;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _stage = _UpdateStage.error;
        _error = error is UpdateException ? error.message : 'نصب به‌روزرسانی ناموفق بود.';
      });
    }
  }

  Future<void> _openInstallSettings() async {
    await ref.read(updateServiceProvider).openInstallPermissionSettings();
  }

  void _close() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prefs = ref.watch(preferencesProvider);
    final release = _release;
    final busy = _stage == _UpdateStage.checking || _stage == _UpdateStage.downloading;

    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        title: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(
                Icons.system_update_rounded,
                size: 18,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            const Expanded(child: Text('به‌روزرسانی برنامه')),
          ],
        ),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      'نسخهٔ فعلی ' + _currentVersion,
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                ..._body(context, theme, prefs, release),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'بررسی خودکار به‌روزرسانی',
                            style: theme.textTheme.bodyLarge,
                          ),
                          Text(
                            'روزی یک‌بار هنگام باز شدن برنامه، بی‌سروصدا بررسی می‌شود.',
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: prefs.autoUpdateCheck,
                      onChanged: (bool value) => ref
                          .read(preferencesProvider.notifier)
                          .setAutoUpdateCheck(value),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: _actions(context, theme, release),
      ),
    );
  }

  List<Widget> _body(
    BuildContext context,
    ThemeData theme,
    Preferences prefs,
    AppRelease? release,
  ) {
    switch (_stage) {
      case _UpdateStage.checking:
        return const <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Center(child: CircularProgressIndicator()),
          ),
          Text('در حال بررسی نسخهٔ جدید…', textAlign: TextAlign.center),
        ];
      case _UpdateStage.upToDate:
        return <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.verified_rounded, color: theme.colorScheme.primary),
              const SizedBox(width: AppSpacing.sm),
              const Expanded(
                child: Text('برنامه به‌روز است؛ نسخهٔ جدیدتری منتشر نشده.'),
              ),
            ],
          ),
        ];
      case _UpdateStage.available:
        return <Widget>[
          Text(
            'نسخهٔ ' + (release?.version ?? '') + ' آماده است.',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _sizeLabel(release) + ' · دانلود از انتشار رسمی برنامه',
            style: theme.textTheme.labelSmall,
          ),
          if (release != null && release.notes.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              constraints: const BoxConstraints(maxHeight: 180),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: SingleChildScrollView(
                child: Text(
                  cleanReleaseNotes(release.notes),
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.7),
                ),
              ),
            ),
          ],
        ];
      case _UpdateStage.downloading:
        final percent = (_progress * 100).round();
        return <Widget>[
          Text(
            'در حال دانلود نسخهٔ ' + (release?.version ?? '') + '…',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: _progress,
              minHeight: 8,
              backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.14),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            prefs.percent(percent),
            textAlign: TextAlign.center,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ];
      case _UpdateStage.ready:
        return <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.download_done_rounded, color: theme.colorScheme.primary),
              const SizedBox(width: AppSpacing.sm),
              const Expanded(
                child: Text('دانلود کامل شد. برای نصب، ادامه را بزن.'),
              ),
            ],
          ),
        ];
      case _UpdateStage.permission:
        return <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.info_outline_rounded, color: theme.colorScheme.secondary),
              const SizedBox(width: AppSpacing.sm),
              const Expanded(
                child: Text(
                  'اندروید برای نصب مستقیم، اجازهٔ «نصب برنامه‌های ناشناس» می‌خواهد. '
                  'این اجازه را برای نوتری‌مایند روشن کن و برگرد؛ فایل دانلودشده پاک نمی‌شود.',
                ),
              ),
            ],
          ),
        ];
      case _UpdateStage.installing:
        return <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.android_rounded, color: theme.colorScheme.primary),
              const SizedBox(width: AppSpacing.sm),
              const Expanded(
                child: Text(
                  'نصب‌کنندهٔ اندروید باز شد؛ برای تکمیل به‌روزرسانی، مراحل نصب را تأیید کن.',
                ),
              ),
            ],
          ),
        ];
      case _UpdateStage.error:
        return <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.error_outline_rounded, color: theme.colorScheme.error),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(_error ?? 'بررسی به‌روزرسانی ناموفق بود.'),
              ),
            ],
          ),
        ];
    }
  }

  String _sizeLabel(AppRelease? release) {
    if (release == null || release.sizeBytes <= 0) return 'حجم نامشخص';
    return release.sizeMb.toStringAsFixed(1) + ' مگابایت';
  }

  List<Widget> _actions(BuildContext context, ThemeData theme, AppRelease? release) {
    final actions = <Widget>[];
    if (_stage != _UpdateStage.downloading && _stage != _UpdateStage.checking) {
      actions.add(TextButton(onPressed: _close, child: const Text('بستن')));
    }
    switch (_stage) {
      case _UpdateStage.available:
        actions.add(
          FilledButton.icon(
            onPressed: _download,
            icon: const Icon(Icons.download_rounded),
            label: const Text('دانلود و نصب'),
          ),
        );
        break;
      case _UpdateStage.ready:
        actions.add(
          FilledButton.icon(
            onPressed: _install,
            icon: const Icon(Icons.install_mobile_rounded),
            label: const Text('نصب به‌روزرسانی'),
          ),
        );
        break;
      case _UpdateStage.permission:
        actions.add(
          TextButton.icon(
            onPressed: _openInstallSettings,
            icon: const Icon(Icons.settings_rounded),
            label: const Text('باز کردن تنظیمات'),
          ),
        );
        actions.add(
          FilledButton.icon(
            onPressed: _install,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('تلاش دوباره'),
          ),
        );
        break;
      case _UpdateStage.error:
        actions.add(
          FilledButton.icon(
            onPressed: _release == null ? _check : (_file == null ? _download : _install),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('تلاش دوباره'),
          ),
        );
        break;
      case _UpdateStage.upToDate:
      case _UpdateStage.installing:
        actions.add(FilledButton(onPressed: _close, child: const Text('باشه')));
        break;
      case _UpdateStage.checking:
      case _UpdateStage.downloading:
        break;
    }
    return actions;
  }
}

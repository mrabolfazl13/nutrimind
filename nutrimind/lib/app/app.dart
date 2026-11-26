import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'preferences.dart';
import 'providers.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class NutriMindApp extends ConsumerStatefulWidget {
  const NutriMindApp({super.key, required this.onboardingCompleted});

  final bool onboardingCompleted;

  @override
  ConsumerState<NutriMindApp> createState() => _NutriMindAppState();
}

class _NutriMindAppState extends ConsumerState<NutriMindApp> {
  late final GoRouter _router = buildRouter(
    onboardingCompleted: widget.onboardingCompleted,
  );

  @override
  Widget build(BuildContext context) {
    final preferences = ref.watch(preferencesProvider);
    final themeMode = switch (preferences.themeMode) {
      AppThemeMode.system => ThemeMode.system,
      AppThemeMode.light => ThemeMode.light,
      AppThemeMode.dark => ThemeMode.dark,
    };
    return MaterialApp.router(
      title: 'نوتری‌مایند',
      debugShowCheckedModeBanner: false,
      routerConfig: _router,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      locale: const Locale('fa', 'IR'),
      supportedLocales: const <Locale>[
        Locale('fa', 'IR'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (BuildContext context, Widget? child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}

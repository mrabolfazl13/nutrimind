import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/coach/presentation/coach_page.dart';
import '../../features/dashboard/presentation/dashboard_page.dart';
import '../../features/diary/presentation/diary_page.dart';
import '../../features/foods/presentation/food_search_page.dart';
import '../../features/onboarding/presentation/onboarding_page.dart';
import '../../features/progress/presentation/progress_page.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../../features/shell/home_shell.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

class AppRoutes {
  const AppRoutes._();

  static const String onboarding = '/onboarding';
  static const String dashboard = '/';
  static const String diary = '/diary';
  static const String progress = '/progress';
  static const String coach = '/coach';
  static const String settings = '/settings';
  static const String search = '/search';
}

GoRouter buildRouter({required bool onboardingCompleted}) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation:
        onboardingCompleted ? AppRoutes.dashboard : AppRoutes.onboarding,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (BuildContext context, GoRouterState state) =>
            const OnboardingPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (
          BuildContext context,
          GoRouterState state,
          StatefulNavigationShell shell,
        ) {
          return HomeShell(shell: shell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(routes: <RouteBase>[
            GoRoute(
              path: AppRoutes.dashboard,
              builder: (BuildContext context, GoRouterState state) =>
                  const DashboardPage(),
            ),
          ]),
          StatefulShellBranch(routes: <RouteBase>[
            GoRoute(
              path: AppRoutes.diary,
              builder: (BuildContext context, GoRouterState state) =>
                  const DiaryPage(),
            ),
          ]),
          StatefulShellBranch(routes: <RouteBase>[
            GoRoute(
              path: AppRoutes.progress,
              builder: (BuildContext context, GoRouterState state) =>
                  const ProgressPage(),
            ),
          ]),
          StatefulShellBranch(routes: <RouteBase>[
            GoRoute(
              path: AppRoutes.coach,
              builder: (BuildContext context, GoRouterState state) =>
                  const CoachPage(),
            ),
          ]),
          StatefulShellBranch(routes: <RouteBase>[
            GoRoute(
              path: AppRoutes.settings,
              builder: (BuildContext context, GoRouterState state) =>
                  const SettingsPage(),
            ),
          ]),
        ],
      ),
      GoRoute(
        path: AppRoutes.search,
        parentNavigatorKey: rootNavigatorKey,
        builder: (BuildContext context, GoRouterState state) {
          final meal = state.uri.queryParameters['meal'];
          final date = state.uri.queryParameters['date'];
          return FoodSearchPage(mealCode: meal, dateKeyParam: date);
        },
      ),
    ],
  );
}

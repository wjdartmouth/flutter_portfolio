import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/habits/presentation/edit_habit_screen.dart';
import '../features/habits/presentation/habit_detail_screen.dart';
import '../features/habits/presentation/habit_list_screen.dart';
import '../features/progress/presentation/weekly_progress_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../shared/utils/motion.dart';
import 'shell.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter createRouter() {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/',
    routes: <RouteBase>[
      StatefulShellRoute.indexedStack(
        builder:
            (
              BuildContext context,
              GoRouterState state,
              StatefulNavigationShell navigationShell,
            ) {
              return AppShell(navigationShell: navigationShell);
            },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/',
                builder: (BuildContext context, GoRouterState state) {
                  return const HabitListScreen();
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/week',
                builder: (BuildContext context, GoRouterState state) {
                  return const WeeklyProgressScreen();
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/settings',
                builder: (BuildContext context, GoRouterState state) {
                  return const SettingsScreen();
                },
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/habits/new',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (BuildContext context, GoRouterState state) {
          return fadeSlidePage(
            context: context,
            key: state.pageKey,
            child: const EditHabitScreen(),
          );
        },
      ),
      GoRoute(
        path: '/habits/:id',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (BuildContext context, GoRouterState state) {
          return fadeSlidePage(
            context: context,
            key: state.pageKey,
            child: HabitDetailScreen(habitId: state.pathParameters['id']!),
          );
        },
        routes: <RouteBase>[
          GoRoute(
            path: 'edit',
            parentNavigatorKey: rootNavigatorKey,
            pageBuilder: (BuildContext context, GoRouterState state) {
              return fadeSlidePage(
                context: context,
                key: state.pageKey,
                child: EditHabitScreen(habitId: state.pathParameters['id']),
              );
            },
          ),
        ],
      ),
    ],
  );
}

CustomTransitionPage<void> fadeSlidePage({
  required BuildContext context,
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: key,
    child: child,
    transitionDuration: AppMotion.duration(
      context,
      const Duration(milliseconds: 280),
    ),
    reverseTransitionDuration: AppMotion.duration(
      context,
      const Duration(milliseconds: 220),
    ),
    transitionsBuilder:
        (
          BuildContext context,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
          Widget child,
        ) {
          final Animation<double> curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.04, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
  );
}

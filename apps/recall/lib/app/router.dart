import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/library/presentation/card_form_screen.dart';
import '../features/library/presentation/deck_detail_screen.dart';
import '../features/library/presentation/deck_form_screen.dart';
import '../features/library/presentation/deck_list_screen.dart';
import '../features/review/presentation/review_screen.dart';
import '../features/review/presentation/session_summary_screen.dart';
import '../features/stats/presentation/stats_screen.dart';
import '../shared/utils/motion.dart';
import 'shell.dart';

GoRouter createRouter({String initialLocation = '/'}) {
  final GlobalKey<NavigatorState> rootKey = GlobalKey<NavigatorState>();
  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: initialLocation,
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
                  return const DeckListScreen();
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/stats',
                builder: (BuildContext context, GoRouterState state) {
                  return const StatsScreen();
                },
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/decks/new',
        parentNavigatorKey: rootKey,
        pageBuilder: (BuildContext context, GoRouterState state) {
          return _page(context, state, const DeckFormScreen());
        },
      ),
      GoRoute(
        path: '/decks/:deckId',
        parentNavigatorKey: rootKey,
        pageBuilder: (BuildContext context, GoRouterState state) {
          return _page(
            context,
            state,
            DeckDetailScreen(deckId: state.pathParameters['deckId']!),
          );
        },
        routes: <RouteBase>[
          GoRoute(
            path: 'edit',
            parentNavigatorKey: rootKey,
            pageBuilder: (BuildContext context, GoRouterState state) {
              return _page(
                context,
                state,
                DeckFormScreen(deckId: state.pathParameters['deckId']),
              );
            },
          ),
          GoRoute(
            path: 'cards/new',
            parentNavigatorKey: rootKey,
            pageBuilder: (BuildContext context, GoRouterState state) {
              return _page(
                context,
                state,
                CardFormScreen(deckId: state.pathParameters['deckId']!),
              );
            },
          ),
          GoRoute(
            path: 'cards/:cardId',
            parentNavigatorKey: rootKey,
            pageBuilder: (BuildContext context, GoRouterState state) {
              return _page(
                context,
                state,
                CardFormScreen(
                  deckId: state.pathParameters['deckId']!,
                  cardId: state.pathParameters['cardId'],
                ),
              );
            },
          ),
          GoRoute(
            path: 'review',
            parentNavigatorKey: rootKey,
            pageBuilder: (BuildContext context, GoRouterState state) {
              return _page(
                context,
                state,
                ReviewScreen(deckId: state.pathParameters['deckId']!),
              );
            },
            routes: <RouteBase>[
              GoRoute(
                path: 'summary',
                parentNavigatorKey: rootKey,
                pageBuilder: (BuildContext context, GoRouterState state) {
                  return _page(
                    context,
                    state,
                    SessionSummaryScreen(
                      deckId: state.pathParameters['deckId']!,
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

CustomTransitionPage<void> _page(
  BuildContext context,
  GoRouterState state,
  Widget child,
) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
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

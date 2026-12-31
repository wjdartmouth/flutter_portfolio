import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/journal/presentation/note_editor_screen.dart';
import '../features/journal/presentation/note_history_screen.dart';
import '../features/journal/presentation/note_version_screen.dart';
import '../features/journal/presentation/note_list_screen.dart';
import '../features/journal/presentation/search_screen.dart';
import '../features/journal/presentation/tag_notes_screen.dart';
import '../features/journal/presentation/tags_screen.dart';
import '../features/settings/presentation/backup_screen.dart';
import '../features/settings/presentation/recently_deleted_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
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
                  return const NoteListScreen();
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/search',
                builder: (BuildContext context, GoRouterState state) {
                  return const SearchScreen();
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/tags',
                builder: (BuildContext context, GoRouterState state) {
                  return const TagsScreen();
                },
                routes: <RouteBase>[
                  GoRoute(
                    path: ':tagId',
                    builder: (BuildContext context, GoRouterState state) {
                      return TagNotesScreen(
                        tagId: state.pathParameters['tagId']!,
                      );
                    },
                  ),
                ],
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
                routes: <RouteBase>[
                  GoRoute(
                    path: 'trash',
                    builder: (BuildContext context, GoRouterState state) {
                      return const RecentlyDeletedScreen();
                    },
                  ),
                  GoRoute(
                    path: 'backups',
                    builder: (BuildContext context, GoRouterState state) {
                      return const BackupScreen();
                    },
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/notes/new',
        parentNavigatorKey: rootKey,
        pageBuilder: (BuildContext context, GoRouterState state) {
          return _page(
            context,
            state,
            NoteEditorScreen(initialTagId: state.uri.queryParameters['tag']),
          );
        },
      ),
      GoRoute(
        path: '/notes/:noteId',
        parentNavigatorKey: rootKey,
        pageBuilder: (BuildContext context, GoRouterState state) {
          return _page(
            context,
            state,
            NoteEditorScreen(
              noteId: state.pathParameters['noteId'],
              restoredFromHistory: state.uri.queryParameters['restored'] == '1',
            ),
          );
        },
        routes: <RouteBase>[
          GoRoute(
            path: 'history',
            parentNavigatorKey: rootKey,
            pageBuilder: (BuildContext context, GoRouterState state) {
              return _page(
                context,
                state,
                NoteHistoryScreen(noteId: state.pathParameters['noteId']!),
              );
            },
            routes: <RouteBase>[
              GoRoute(
                path: ':versionId',
                parentNavigatorKey: rootKey,
                pageBuilder: (BuildContext context, GoRouterState state) {
                  return _page(
                    context,
                    state,
                    NoteVersionScreen(
                      noteId: state.pathParameters['noteId']!,
                      versionId: state.pathParameters['versionId']!,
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
                begin: const Offset(0, 0.03),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
  );
}

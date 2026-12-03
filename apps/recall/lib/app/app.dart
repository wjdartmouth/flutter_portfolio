import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'router.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';

class RecallApp extends ConsumerStatefulWidget {
  const RecallApp({super.key, this.router});

  /// Optional router so widget tests can supply their own.
  final GoRouter? router;

  @override
  ConsumerState<RecallApp> createState() => _RecallAppState();
}

class _RecallAppState extends ConsumerState<RecallApp> {
  late final GoRouter _router = widget.router ?? createRouter();

  @override
  void dispose() {
    if (widget.router == null) {
      _router.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeMode mode = ref
        .watch(themeControllerProvider)
        .maybeWhen(
          data: (ThemeMode value) => value,
          orElse: () => ThemeMode.system,
        );
    final bool reduceMotion = WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;

    return MaterialApp.router(
      title: 'Recall',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: mode,
      themeAnimationDuration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 450),
      themeAnimationCurve: Curves.easeInOutCubic,
      routerConfig: _router,
    );
  }
}

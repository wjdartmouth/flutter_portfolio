import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'router.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';

class FieldNotesApp extends ConsumerStatefulWidget {
  const FieldNotesApp({super.key, this.router});

  /// Optional router so widget tests can supply their own.
  final GoRouter? router;

  @override
  ConsumerState<FieldNotesApp> createState() => _FieldNotesAppState();
}

class _FieldNotesAppState extends ConsumerState<FieldNotesApp> {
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
      title: 'FieldNotes',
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

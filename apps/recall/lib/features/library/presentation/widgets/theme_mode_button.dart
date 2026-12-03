import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/theme_controller.dart';

/// Compact system / light / dark control. It lives in the deck and stats
/// headers so theme is not a sixth screen.
class ThemeModeButton extends ConsumerWidget {
  const ThemeModeButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeMode mode = ref
        .watch(themeControllerProvider)
        .maybeWhen(
          data: (ThemeMode value) => value,
          orElse: () => ThemeMode.system,
        );
    return PopupMenuButton<ThemeMode>(
      tooltip: 'Theme',
      initialValue: mode,
      onSelected: (ThemeMode value) {
        ref.read(themeControllerProvider.notifier).setMode(value);
      },
      itemBuilder: (BuildContext context) {
        return <PopupMenuEntry<ThemeMode>>[
          _item(ThemeMode.system, 'System', mode),
          _item(ThemeMode.light, 'Light', mode),
          _item(ThemeMode.dark, 'Dark', mode),
        ];
      },
      icon: const Icon(Icons.contrast_rounded),
    );
  }

  PopupMenuItem<ThemeMode> _item(ThemeMode value, String label, ThemeMode current) {
    return PopupMenuItem<ThemeMode>(
      value: value,
      child: Text(current == value ? '$label  ✓' : label),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme_controller.dart';
import '../../habits/presentation/habits_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final ThemeMode mode = ref
        .watch(themeControllerProvider)
        .maybeWhen(
          data: (ThemeMode value) => value,
          orElse: () => ThemeMode.system,
        );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: <Widget>[
            Text(
              'Settings',
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.primary,
                fontFamily: 'Fraunces',
                fontStyle: FontStyle.italic,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            Text('Appearance', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'A warm paper light theme and an ink dark theme, or follow the system.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Material(
              color: scheme.surfaceContainerLowest,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: scheme.outlineVariant),
              ),
              child: RadioGroup<ThemeMode>(
                groupValue: mode,
                onChanged: (ThemeMode? value) {
                  if (value != null) {
                    ref.read(themeControllerProvider.notifier).setMode(value);
                  }
                },
                child: const Column(
                  children: <Widget>[
                    RadioListTile<ThemeMode>(
                      value: ThemeMode.system,
                      title: Text('System'),
                      subtitle: Text('Match the device setting'),
                    ),
                    RadioListTile<ThemeMode>(
                      value: ThemeMode.light,
                      title: Text('Light'),
                      subtitle: Text('Warm paper'),
                    ),
                    RadioListTile<ThemeMode>(
                      value: ThemeMode.dark,
                      title: Text('Dark'),
                      subtitle: Text('Ink'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 36),
            Text('Motion', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'Check-off, list, chart, and route motion follows your system Reduce Motion setting. When it is on, the UI still updates, just without animation.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 36),
            Text('Demo data', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'Sample study habits are seeded on first launch. Clearing them is the way to see the empty state.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => _clearAll(context, ref),
              child: const Text('Remove all habits'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => _restoreSamples(context, ref),
              child: const Text('Restore sample habits'),
            ),
            const SizedBox(height: 36),
            Text('About', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'FocusTrack is a habit and study tracker built to show a distinctive Flutter UI: typography, a custom Material 3 palette, motion, and accessibility. Habits are stored only on this device.',
              style: theme.textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _clearAll(BuildContext context, WidgetRef ref) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Remove all habits?'),
          content: const Text(
            'Streaks and check-offs on this device will be deleted. You can restore the sample set afterward.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Remove all'),
            ),
          ],
        );
      },
    );
    if (confirmed != true) {
      return;
    }
    await ref.read(habitsControllerProvider.notifier).clearAll();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('All habits removed.')));
    }
  }

  Future<void> _restoreSamples(BuildContext context, WidgetRef ref) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Restore the sample set?'),
          content: const Text(
            'This replaces your current habits with the built-in study examples.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Restore'),
            ),
          ],
        );
      },
    );
    if (confirmed != true) {
      return;
    }
    await ref.read(habitsControllerProvider.notifier).restoreSamples();
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Sample habits restored.')));
    }
  }
}

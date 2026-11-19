import 'package:flutter/material.dart';

import '../../../../app/theme/app_theme.dart';

/// Visual System / Light / Dark picker with miniature paper-and-ink previews.
class ThemeModePicker extends StatelessWidget {
  const ThemeModePicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final ThemeMode value;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: _ThemeModeCard(
            mode: ThemeMode.system,
            selected: value == ThemeMode.system,
            title: 'System',
            subtitle: 'Match the device',
            onSelected: onChanged,
            child: _SplitPreview(
              light: AppTheme.light().colorScheme,
              dark: AppTheme.dark().colorScheme,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _ThemeModeCard(
            mode: ThemeMode.light,
            selected: value == ThemeMode.light,
            title: 'Light',
            subtitle: 'Warm paper',
            onSelected: onChanged,
            child: _SchemePreview(scheme: AppTheme.light().colorScheme),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _ThemeModeCard(
            mode: ThemeMode.dark,
            selected: value == ThemeMode.dark,
            title: 'Dark',
            subtitle: 'Ink',
            onSelected: onChanged,
            child: _SchemePreview(scheme: AppTheme.dark().colorScheme),
          ),
        ),
      ],
    );
  }
}

class _ThemeModeCard extends StatelessWidget {
  const _ThemeModeCard({
    required this.mode,
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onSelected,
    required this.child,
  });

  final ThemeMode mode;
  final bool selected;
  final String title;
  final String subtitle;
  final ValueChanged<ThemeMode> onSelected;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Color border = selected ? scheme.primary : scheme.outlineVariant;
    final String semanticLabel = '$title, $subtitle';
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: semanticLabel,
      onTap: () => onSelected(mode),
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: border, width: selected ? 2 : 1),
        ),
        child: InkWell(
          key: ValueKey<String>('theme-mode-${mode.name}'),
          onTap: () => onSelected(mode),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                AspectRatio(aspectRatio: 0.9, child: child),
                const SizedBox(height: 10),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: selected ? scheme.primary : scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SplitPreview extends StatelessWidget {
  const _SplitPreview({required this.light, required this.dark});

  final ColorScheme light;
  final ColorScheme dark;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Row(
        children: <Widget>[
          Expanded(child: _SchemePreview(scheme: light, framed: false)),
          Expanded(child: _SchemePreview(scheme: dark, framed: false)),
        ],
      ),
    );
  }
}

class _SchemePreview extends StatelessWidget {
  const _SchemePreview({required this.scheme, this.framed = true});

  final ColorScheme scheme;
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final Widget chrome = ColoredBox(
      color: scheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(7, 8, 7, 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Align(
              alignment: Alignment.centerLeft,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(2),
                ),
                child: const SizedBox(width: 22, height: 4),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _MiniRow(
                background: scheme.surfaceContainerLowest,
                border: scheme.outlineVariant,
                mark: scheme.primaryContainer,
                accent: scheme.primary,
              ),
            ),
            const SizedBox(height: 5),
            Expanded(
              child: _MiniRow(
                background: scheme.surfaceContainerLowest,
                border: scheme.outlineVariant,
                mark: scheme.secondaryContainer,
                accent: scheme.secondary,
              ),
            ),
          ],
        ),
      ),
    );

    if (!framed) {
      return chrome;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: scheme.outlineVariant),
          borderRadius: BorderRadius.circular(14),
        ),
        child: chrome,
      ),
    );
  }
}

class _MiniRow extends StatelessWidget {
  const _MiniRow({
    required this.background,
    required this.border,
    required this.mark,
    required this.accent,
  });

  final Color background;
  final Color border;
  final Color mark;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
        child: Row(
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: mark,
                borderRadius: BorderRadius.circular(5),
              ),
              child: SizedBox(
                width: 12,
                height: 12,
                child: Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: const SizedBox(width: 5, height: 5),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: const SizedBox(height: 4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

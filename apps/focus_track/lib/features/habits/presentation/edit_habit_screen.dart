import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_colors.dart';
import '../../../shared/utils/motion.dart';
import '../../../shared/widgets/habit_visuals.dart';
import '../domain/habit.dart';
import '../domain/habit_accent.dart';
import '../domain/habit_icon_kind.dart';
import 'habits_controller.dart';
import 'widgets/habit_preview.dart';

class EditHabitScreen extends ConsumerStatefulWidget {
  const EditHabitScreen({super.key, this.habitId});

  final String? habitId;

  @override
  ConsumerState<EditHabitScreen> createState() => _EditHabitScreenState();
}

class _EditHabitScreenState extends ConsumerState<EditHabitScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _note = TextEditingController();
  HabitIconKind _icon = HabitIconKind.focus;
  HabitAccent _accent = HabitAccent.teal;
  Habit? _existing;
  bool _loaded = false;

  bool get _isEditing => widget.habitId != null;

  @override
  void initState() {
    super.initState();
    _name.addListener(_onFormChanged);
    _note.addListener(_onFormChanged);
  }

  @override
  void dispose() {
    _name.removeListener(_onFormChanged);
    _note.removeListener(_onFormChanged);
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  void _onFormChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _hydrateIfNeeded() {
    if (_loaded || widget.habitId == null) {
      _loaded = true;
      return;
    }
    final Habit? habit = ref
        .read(habitByIdProvider(widget.habitId!))
        .asData
        ?.value;
    if (habit == null) {
      return;
    }
    _existing = habit;
    _name.text = habit.name;
    _note.text = habit.note;
    _icon = habit.icon;
    _accent = habit.accent;
    _loaded = true;
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final HabitsController controller = ref.read(
      habitsControllerProvider.notifier,
    );
    if (_existing != null) {
      await controller.updateHabit(
        _existing!.copyWith(
          name: _name.text.trim(),
          note: _note.text.trim(),
          icon: _icon,
          accent: _accent,
        ),
      );
    } else {
      await controller.addHabit(
        name: _name.text.trim(),
        note: _note.text.trim(),
        icon: _icon,
        accent: _accent,
      );
    }
    if (mounted) {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.habitId != null) {
      ref.watch(habitByIdProvider(widget.habitId!));
    }
    _hydrateIfNeeded();

    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final DateTime now = ref.watch(clockProvider)();

    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit habit' : 'New habit')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: <Widget>[
            HabitPreview(
              name: _name.text,
              icon: _icon,
              accent: _accent,
              existing: _existing,
              now: now,
            ),
            const SizedBox(height: 28),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'Morning reading',
              ),
              validator: (String? value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Give this habit a name.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                hintText: 'A short reminder of what “done” looks like.',
              ),
            ),
            const SizedBox(height: 28),
            Text('Icon', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final HabitIconKind kind in HabitIconKind.values)
                  _IconChoice(
                    kind: kind,
                    selected: _icon == kind,
                    accent: _accent,
                    onTap: () => setState(() => _icon = kind),
                  ),
              ],
            ),
            const SizedBox(height: 28),
            Text('Color', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                for (final HabitAccent accent
                    in HabitAccent.values) ...<Widget>[
                  _AccentChoice(
                    accent: accent,
                    selected: _accent == accent,
                    onTap: () => setState(() => _accent = accent),
                  ),
                  if (accent != HabitAccent.values.last)
                    const SizedBox(width: 10),
                ],
              ],
            ),
            const SizedBox(height: 32),
            FilledButton(
              onPressed: _save,
              child: Text(_isEditing ? 'Save changes' : 'Add habit'),
            ),
            const SizedBox(height: 8),
            Text(
              'Habits stay on this device. There is no account or cloud sync.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _IconChoice extends StatelessWidget {
  const _IconChoice({
    required this.kind,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final HabitIconKind kind;
  final bool selected;
  final HabitAccent accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Color accentColor = AppColors.accent(accent, theme.brightness);
    final Color accentContainer = AppColors.accentContainer(
      accent,
      theme.brightness,
    );
    return Semantics(
      button: true,
      selected: selected,
      label: HabitVisuals.label(kind),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: AppMotion.duration(
            context,
            const Duration(milliseconds: 200),
          ),
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: selected ? accentContainer : scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? accentColor : scheme.outlineVariant,
            ),
          ),
          child: Icon(
            HabitVisuals.icon(kind),
            color: selected ? accentColor : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _AccentChoice extends StatelessWidget {
  const _AccentChoice({
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final HabitAccent accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color color = AppColors.accent(accent, Theme.of(context).brightness);
    return Semantics(
      button: true,
      selected: selected,
      label: '${accent.name} color',
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: AppMotion.duration(
                context,
                const Duration(milliseconds: 200),
              ),
              width: selected ? 36 : 28,
              height: selected ? 36 : 28,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: selected
                    ? Border.all(
                        color: Theme.of(context).colorScheme.onSurface,
                        width: 2,
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

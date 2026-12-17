import 'package:flutter/semantics.dart';

import 'package:material_ui/material_ui.dart';

import '../../../../shared/utils/motion.dart';

/// Swipe a note left to delete it, with the same delete backdrop Recall and
/// FocusTrack use. Screen readers get a Delete action instead of the swipe.
class SwipeToDelete extends StatelessWidget {
  const SwipeToDelete({
    super.key,
    required this.itemKey,
    required this.onDismissed,
    required this.child,
    this.semanticLabel = 'Delete note',
  });

  final Key itemKey;
  final VoidCallback onDismissed;
  final Widget child;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
        CustomSemanticsAction(label: semanticLabel): onDismissed,
      },
      child: Dismissible(
        key: itemKey,
        direction: DismissDirection.endToStart,
        movementDuration: AppMotion.duration(
          context,
          const Duration(milliseconds: 200),
        ),
        resizeDuration: AppMotion.duration(
          context,
          const Duration(milliseconds: 250),
        ),
        background: const _DeleteBackdrop(),
        onDismissed: (DismissDirection _) => onDismissed(),
        child: child,
      ),
    );
  }
}

class _DeleteBackdrop extends StatelessWidget {
  const _DeleteBackdrop();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.delete_outline_rounded,
                color: scheme.onErrorContainer,
              ),
              const SizedBox(width: 8),
              Text(
                'Delete',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.onErrorContainer,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Asks before leaving a form that has edits which were not saved.
///
/// Covers the system back gesture, the app bar back button, and browser back.
/// Call [allowLeave] before a programmatic pop after a save or a delete, so
/// that pop is not questioned. A clean form leaves without a prompt.
class UnsavedChangesGuard extends StatefulWidget {
  const UnsavedChangesGuard({
    super.key,
    required this.hasUnsavedChanges,
    required this.child,
    this.canLeave,
    this.onDiscard,
  });

  final bool hasUnsavedChanges;
  final Widget child;

  /// Optional extra check read at pop time, for example while a save runs.
  final bool Function()? canLeave;

  /// Called when the user confirms Discard, before the editor closes.
  final Future<void> Function()? onDiscard;

  @override
  State<UnsavedChangesGuard> createState() => UnsavedChangesGuardState();
}

class UnsavedChangesGuardState extends State<UnsavedChangesGuard> {
  bool _leaving = false;
  bool _asking = false;

  /// Lets the next pop through without asking.
  void allowLeave() {
    if (!_leaving) {
      setState(() => _leaving = true);
    }
  }

  Future<void> _onPop(bool didPop) async {
    if (didPop || _asking) {
      return;
    }
    _asking = true;
    final bool? discard = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Discard changes?'),
          content: const Text('Your edits have not been saved.'),
          actions: <Widget>[
            TextButton(
              key: const Key('keep-editing'),
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Keep editing'),
            ),
            TextButton(
              key: const Key('discard-changes'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Discard'),
            ),
          ],
        );
      },
    );
    _asking = false;
    if (discard != true || !mounted) {
      return;
    }
    await widget.onDiscard?.call();
    if (!mounted) {
      return;
    }
    setState(() => _leaving = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.pop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool blocked =
        widget.hasUnsavedChanges &&
        !_leaving &&
        !(widget.canLeave?.call() ?? false);
    return PopScope<Object?>(
      canPop: !blocked,
      onPopInvokedWithResult: (bool didPop, Object? result) => _onPop(didPop),
      child: widget.child,
    );
  }
}

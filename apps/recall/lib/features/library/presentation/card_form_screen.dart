import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/status_views.dart';
import '../domain/flashcard.dart';
import '../domain/library_snapshot.dart';
import '../domain/validation.dart';
import 'library_controller.dart';
import 'widgets/character_count.dart';
import 'widgets/deleted_snackbar.dart';
import 'widgets/unsaved_changes_guard.dart';

class CardFormScreen extends ConsumerStatefulWidget {
  const CardFormScreen({super.key, required this.deckId, this.cardId});

  final String deckId;
  final String? cardId;

  @override
  ConsumerState<CardFormScreen> createState() => _CardFormScreenState();
}

class _CardFormScreenState extends ConsumerState<CardFormScreen> {
  final TextEditingController _front = TextEditingController();
  final TextEditingController _back = TextEditingController();
  bool _hydrated = false;
  bool _applying = false;
  bool _submitted = false;
  bool _saving = false;
  String? _frontError;
  String? _backError;
  final FocusNode _frontFocus = FocusNode();
  final FocusNode _backFocus = FocusNode();
  final GlobalKey<UnsavedChangesGuardState> _guard =
      GlobalKey<UnsavedChangesGuardState>();
  String _initialFront = '';
  String _initialBack = '';
  bool _leavingAfterDelete = false;

  bool get _isEditing => widget.cardId != null;

  @override
  void initState() {
    super.initState();
    _front.addListener(_onDraftChanged);
    _back.addListener(_onDraftChanged);
  }

  @override
  void dispose() {
    _front.removeListener(_onDraftChanged);
    _back.removeListener(_onDraftChanged);
    _front.dispose();
    _back.dispose();
    _frontFocus.dispose();
    _backFocus.dispose();
    super.dispose();
  }

  void _onDraftChanged() {
    if (_applying || !mounted) {
      return;
    }
    setState(() {
      if (_submitted) {
        _frontError = CardText.validateFront(_front.text);
        _backError = CardText.validateBack(_back.text);
      }
    });
  }

  void _hydrate(LibrarySnapshot library) {
    if (_hydrated || widget.cardId == null) {
      _hydrated = true;
      return;
    }
    final Flashcard? card = library.card(widget.cardId!);
    if (card == null) {
      return;
    }
    _applying = true;
    _front.text = card.front;
    _back.text = card.back;
    _initialFront = card.front;
    _initialBack = card.back;
    _applying = false;
    _hydrated = true;
  }

  /// True when the text differs from what the form opened with.
  bool get _hasUnsavedChanges {
    if (_leavingAfterDelete) {
      return false;
    }
    return _front.text != _initialFront || _back.text != _initialBack;
  }

  void _leave() {
    _guard.currentState?.allowLeave();
  }

  Future<void> _save() async {
    final String? frontError = CardText.validateFront(_front.text);
    final String? backError = CardText.validateBack(_back.text);
    setState(() {
      _submitted = true;
      _frontError = frontError;
      _backError = backError;
    });
    if (frontError != null || backError != null || _saving) {
      (frontError != null ? _frontFocus : _backFocus).requestFocus();
      return;
    }
    setState(() => _saving = true);
    final LibraryController controller = ref.read(
      libraryControllerProvider.notifier,
    );
    try {
      if (_isEditing) {
        final Flashcard? existing = ref
            .read(libraryControllerProvider)
            .asData
            ?.value
            .card(widget.cardId!);
        if (existing == null) {
          return;
        }
        await controller.updateCard(
          existing.copyWith(front: _front.text.trim(), back: _back.text.trim()),
        );
      } else {
        await controller.createCard(
          deckId: widget.deckId,
          front: _front.text,
          back: _back.text,
        );
      }
      if (mounted) {
        _leave();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            context.pop();
          }
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the card.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _delete() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete this card?'),
          content: const Text('This removes the card from the deck.'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || widget.cardId == null || !mounted) {
      return;
    }
    final LibraryController controller = ref.read(
      libraryControllerProvider.notifier,
    );
    final CardDeletion? deletion = await controller.deleteCard(widget.cardId!);
    if (!mounted || deletion == null) {
      return;
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    setState(() => _leavingAfterDelete = true);
    context.pop();
    showCardDeletedSnackBar(
      messenger,
      controller: controller,
      deletion: deletion,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<LibrarySnapshot> library = ref.watch(
      libraryControllerProvider,
    );
    return library.when(
      loading: () => const Scaffold(body: LoadingView(label: 'Loading card')),
      error: (Object error, StackTrace stackTrace) {
        return Scaffold(
          appBar: AppBar(title: const Text('Card')),
          body: ErrorView(
            message: 'Could not load your decks.',
            onRetry: () => ref.invalidate(libraryControllerProvider),
          ),
        );
      },
      data: (LibrarySnapshot snapshot) {
        if (snapshot.deck(widget.deckId) == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Card')),
            body: MessageView(
              title: 'Deck not found',
              body: 'That link does not match a deck on this device.',
              actionLabel: 'Back to decks',
              onAction: () => context.go('/'),
            ),
          );
        }
        if (_isEditing && snapshot.card(widget.cardId!) == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Card')),
            body: MessageView(
              title: 'Card not found',
              body: 'That card is no longer in this deck.',
              actionLabel: 'Back',
              onAction: () => context.pop(),
            ),
          );
        }
        _hydrate(snapshot);
        return _form(context);
      },
    );
  }

  Widget _form(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return UnsavedChangesGuard(
      key: _guard,
      hasUnsavedChanges: _hasUnsavedChanges,
      child: Scaffold(
        appBar: AppBar(title: Text(_isEditing ? 'Edit card' : 'New card')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: <Widget>[
            TextField(
              key: const Key('card-front'),
              controller: _front,
              focusNode: _frontFocus,
              autofocus: !_isEditing,
              textCapitalization: TextCapitalization.sentences,
              minLines: 2,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: 'Front',
                hintText: 'Prompt',
                errorText: _frontError,
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 8),
            CharacterCount(
              key: const Key('card-front-count'),
              used: _front.text.length,
              maxLength: CardText.maxLength,
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('card-back'),
              controller: _back,
              focusNode: _backFocus,
              textCapitalization: TextCapitalization.sentences,
              minLines: 2,
              maxLines: 8,
              decoration: InputDecoration(
                labelText: 'Back',
                hintText: 'Answer',
                errorText: _backError,
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 8),
            CharacterCount(
              key: const Key('card-back-count'),
              used: _back.text.length,
              maxLength: CardText.maxLength,
            ),
            const SizedBox(height: 20),
            _CardPreview(front: _front.text, back: _back.text),
            const SizedBox(height: 28),
            FilledButton(
              key: const Key('save-card'),
              onPressed: _saving ? null : _save,
              child: Text(_isEditing ? 'Save changes' : 'Save card'),
            ),
            if (_isEditing) ...<Widget>[
              const SizedBox(height: 12),
              TextButton(
                onPressed: _saving ? null : _delete,
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                child: const Text('Delete card'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CardPreview extends StatelessWidget {
  const _CardPreview({required this.front, required this.back});

  final String front;
  final String back;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return DecoratedBox(
      key: const Key('card-preview'),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Preview',
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            _PreviewSide(
              label: 'Front',
              text: front,
              placeholder: 'Front will appear here',
              textKey: const Key('card-preview-front'),
              emphasize: true,
            ),
            const SizedBox(height: 12),
            Divider(color: scheme.outlineVariant, height: 1),
            const SizedBox(height: 12),
            _PreviewSide(
              label: 'Back',
              text: back,
              placeholder: 'Back will appear here',
              textKey: const Key('card-preview-back'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewSide extends StatelessWidget {
  const _PreviewSide({
    required this.label,
    required this.text,
    required this.placeholder,
    required this.textKey,
    this.emphasize = false,
  });

  final String label;
  final String text;
  final String placeholder;
  final Key textKey;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool blank = text.trim().isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          blank ? placeholder : text,
          key: textKey,
          style:
              (emphasize
                      ? theme.textTheme.titleMedium
                      : theme.textTheme.bodyLarge)
                  ?.copyWith(
                    color: blank ? scheme.onSurfaceVariant : scheme.onSurface,
                    fontStyle: blank ? FontStyle.italic : FontStyle.normal,
                  ),
        ),
      ],
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/status_views.dart';
import '../domain/deck.dart';
import '../domain/library_snapshot.dart';
import '../domain/validation.dart';
import 'library_controller.dart';
import 'widgets/character_count.dart';
import 'widgets/deleted_snackbar.dart';
import 'widgets/unsaved_changes_guard.dart';

class DeckFormScreen extends ConsumerStatefulWidget {
  const DeckFormScreen({super.key, this.deckId});

  final String? deckId;

  @override
  ConsumerState<DeckFormScreen> createState() => _DeckFormScreenState();
}

class _DeckFormScreenState extends ConsumerState<DeckFormScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _description = TextEditingController();
  bool _hydrated = false;
  bool _applying = false;
  bool _submitted = false;
  bool _saving = false;
  String? _nameError;
  String? _descriptionError;
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _descriptionFocus = FocusNode();
  final GlobalKey<UnsavedChangesGuardState> _guard =
      GlobalKey<UnsavedChangesGuardState>();
  String _initialName = '';
  String _initialDescription = '';
  bool _leavingAfterDelete = false;

  @override
  void initState() {
    super.initState();
    _name.addListener(_onDraftChanged);
    _description.addListener(_onDraftChanged);
  }

  bool get _isEditing => widget.deckId != null;

  @override
  void dispose() {
    _name.removeListener(_onDraftChanged);
    _description.removeListener(_onDraftChanged);
    _name.dispose();
    _description.dispose();
    _nameFocus.dispose();
    _descriptionFocus.dispose();
    super.dispose();
  }

  void _onDraftChanged() {
    if (_applying || !mounted) {
      return;
    }
    setState(() {
      if (_submitted) {
        _nameError = DeckName.validate(_name.text);
        _descriptionError = DeckDescription.validate(_description.text);
      }
    });
  }

  void _hydrate(LibrarySnapshot library) {
    if (_hydrated || widget.deckId == null) {
      _hydrated = true;
      return;
    }
    final Deck? deck = library.deck(widget.deckId!);
    if (deck == null) {
      return;
    }
    _applying = true;
    _name.text = deck.name;
    _description.text = deck.description;
    _initialName = deck.name;
    _initialDescription = deck.description;
    _applying = false;
    _hydrated = true;
  }

  /// True when the text differs from what the form opened with.
  bool get _hasUnsavedChanges {
    if (_leavingAfterDelete) {
      return false;
    }
    return _name.text != _initialName ||
        _description.text != _initialDescription;
  }

  void _leave() {
    _guard.currentState?.allowLeave();
  }

  Future<void> _save() async {
    final String? nameError = DeckName.validate(_name.text);
    final String? descriptionError = DeckDescription.validate(
      _description.text,
    );
    setState(() {
      _submitted = true;
      _nameError = nameError;
      _descriptionError = descriptionError;
    });
    if (nameError != null || descriptionError != null || _saving) {
      (nameError != null ? _nameFocus : _descriptionFocus).requestFocus();
      return;
    }
    setState(() => _saving = true);
    final LibraryController controller = ref.read(
      libraryControllerProvider.notifier,
    );
    try {
      if (_isEditing) {
        final Deck? existing = ref
            .read(libraryControllerProvider)
            .asData
            ?.value
            .deck(widget.deckId!);
        if (existing == null) {
          return;
        }
        await controller.updateDeck(
          existing.copyWith(
            name: _name.text.trim(),
            description: _description.text.trim(),
          ),
        );
        if (mounted) {
          _leave();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              context.pop();
            }
          });
        }
      } else {
        final Deck deck = await controller.createDeck(
          name: _name.text,
          description: _description.text,
        );
        if (mounted) {
          context.pushReplacement('/decks/${deck.id}');
        }
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the deck.')),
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
          title: const Text('Delete this deck?'),
          content: const Text('This removes the deck and every card in it.'),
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
    if (confirmed != true || widget.deckId == null || !mounted) {
      return;
    }
    final LibraryController controller = ref.read(
      libraryControllerProvider.notifier,
    );
    final DeckDeletion? deletion = await controller.deleteDeck(widget.deckId!);
    if (!mounted || deletion == null) {
      return;
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    setState(() => _leavingAfterDelete = true);
    context.go('/');
    showDeckDeletedSnackBar(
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
    if (_isEditing) {
      return library.when(
        loading: () => const Scaffold(body: LoadingView(label: 'Loading deck')),
        error: (Object error, StackTrace stackTrace) {
          return Scaffold(
            appBar: AppBar(title: const Text('Edit deck')),
            body: ErrorView(
              message: 'Could not load your decks.',
              onRetry: () => ref.invalidate(libraryControllerProvider),
            ),
          );
        },
        data: (LibrarySnapshot snapshot) {
          if (snapshot.deck(widget.deckId!) == null) {
            return Scaffold(
              appBar: AppBar(title: const Text('Edit deck')),
              body: MessageView(
                title: 'Deck not found',
                body: 'That link does not match a deck on this device.',
                actionLabel: 'Back to decks',
                onAction: () => context.go('/'),
              ),
            );
          }
          _hydrate(snapshot);
          return _form(context);
        },
      );
    }
    return _form(context);
  }

  Widget _form(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return UnsavedChangesGuard(
      key: _guard,
      hasUnsavedChanges: _hasUnsavedChanges,
      child: Scaffold(
        appBar: AppBar(title: Text(_isEditing ? 'Edit deck' : 'New deck')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: <Widget>[
            TextField(
              key: const Key('deck-name'),
              controller: _name,
              focusNode: _nameFocus,
              autofocus: !_isEditing,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              onSubmitted: (String _) => _descriptionFocus.requestFocus(),
              decoration: InputDecoration(
                labelText: 'Name',
                hintText: 'Japanese verbs',
                errorText: _nameError,
              ),
            ),
            const SizedBox(height: 8),
            CharacterCount(
              key: const Key('deck-name-count'),
              used: _name.text.length,
              maxLength: DeckName.maxLength,
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('deck-description'),
              controller: _description,
              focusNode: _descriptionFocus,
              textCapitalization: TextCapitalization.sentences,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'Description (optional)',
                hintText: 'What this deck is for',
                errorText: _descriptionError,
              ),
            ),
            const SizedBox(height: 8),
            CharacterCount(
              key: const Key('deck-description-count'),
              used: _description.text.length,
              maxLength: DeckDescription.maxLength,
            ),
            const SizedBox(height: 28),
            FilledButton(
              key: const Key('save-deck'),
              onPressed: _saving ? null : _save,
              child: Text(_isEditing ? 'Save changes' : 'Save deck'),
            ),
            if (_isEditing) ...<Widget>[
              const SizedBox(height: 12),
              TextButton(
                onPressed: _saving ? null : _delete,
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                child: const Text('Delete deck'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

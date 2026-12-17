import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/utils/note_dates.dart';
import '../../../../shared/widgets/status_views.dart';
import '../domain/note.dart';
import '../domain/note_draft.dart';
import '../domain/validation.dart';
import 'journal_providers.dart';
import 'widgets/character_count.dart';
import 'widgets/note_deleted_snackbar.dart';
import 'widgets/unsaved_changes_guard.dart';

/// Creates a note at `/notes/new`, or edits one at `/notes/:id`.
class NoteEditorScreen extends ConsumerStatefulWidget {
  const NoteEditorScreen({super.key, this.noteId, this.initialTagId});

  final String? noteId;

  /// Tag to preselect on a new note, for example from a tag's note list.
  final String? initialTagId;

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _body = TextEditingController();
  final TextEditingController _tagInput = TextEditingController();
  final FocusNode _titleFocus = FocusNode();
  final FocusNode _tagFocus = FocusNode();
  final GlobalKey<UnsavedChangesGuardState> _guard =
      GlobalKey<UnsavedChangesGuardState>();

  bool _hydrated = false;
  bool _applying = false;
  bool _submitted = false;
  bool _saving = false;
  bool _pinned = false;
  bool _leavingAfterDelete = false;
  String? _titleError;
  String? _tagError;
  List<String> _tags = <String>[];

  String _initialTitle = '';
  String _initialBody = '';
  bool _initialPinned = false;
  List<String> _initialTags = <String>[];
  Note? _loaded;

  bool get _isEditing => widget.noteId != null;

  @override
  void initState() {
    super.initState();
    _title.addListener(_onDraftChanged);
    _body.addListener(_onDraftChanged);
    _tagInput.addListener(_onDraftChanged);
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _tagInput.dispose();
    _titleFocus.dispose();
    _tagFocus.dispose();
    super.dispose();
  }

  void _onDraftChanged() {
    if (_applying || !mounted) {
      return;
    }
    setState(() {
      if (_submitted) {
        _titleError = NoteTitle.validate(_title.text);
      }
    });
  }

  void _hydrate(Note note) {
    if (_hydrated) {
      return;
    }
    _applying = true;
    _title.text = note.title;
    _body.text = note.body;
    _pinned = note.pinned;
    _tags = <String>[for (final Tag tag in note.tags) tag.name];
    _initialTitle = note.title;
    _initialBody = note.body;
    _initialPinned = note.pinned;
    _initialTags = List<String>.of(_tags);
    _loaded = note;
    _applying = false;
    _hydrated = true;
  }

  void _preselectTag(List<TagWithCount> tags) {
    if (_hydrated || _isEditing) {
      return;
    }
    _hydrated = true;
    final String? tagId = widget.initialTagId;
    if (tagId == null) {
      return;
    }
    for (final TagWithCount item in tags) {
      if (item.tag.id == tagId) {
        _tags = <String>[item.tag.name];
        _initialTags = List<String>.of(_tags);
      }
    }
  }

  /// Tags as they would be saved: chosen tags plus anything still typed.
  List<String> get _effectiveTags {
    final String pending = TagName.normalize(_tagInput.text);
    return TagName.dedupe(<String>[..._tags, if (pending.isNotEmpty) pending]);
  }

  bool get _hasUnsavedChanges {
    if (_leavingAfterDelete) {
      return false;
    }
    final List<String> tags = _effectiveTags;
    if (tags.length != _initialTags.length) {
      return true;
    }
    for (var i = 0; i < tags.length; i++) {
      if (TagName.key(tags[i]) != TagName.key(_initialTags[i])) {
        return true;
      }
    }
    return _title.text != _initialTitle ||
        _body.text != _initialBody ||
        _pinned != _initialPinned;
  }

  void _addTag(String raw) {
    final String name = TagName.normalize(raw);
    if (name.isEmpty) {
      _tagInput.clear();
      return;
    }
    final String? error = TagName.validate(name);
    if (error != null) {
      setState(() => _tagError = error);
      return;
    }
    setState(() {
      _tagError = null;
      _tags = TagName.dedupe(<String>[..._tags, name]);
      _tagInput.clear();
    });
  }

  void _removeTag(String name) {
    setState(() {
      _tags = <String>[
        for (final String tag in _tags)
          if (TagName.key(tag) != TagName.key(name)) tag,
      ];
    });
  }

  Future<void> _save() async {
    final String? titleError = NoteTitle.validate(_title.text);
    final String? bodyError = NoteBody.validate(_body.text);
    final String pending = TagName.normalize(_tagInput.text);
    final String? tagError = pending.isEmpty ? null : TagName.validate(pending);
    setState(() {
      _submitted = true;
      _titleError = titleError;
      _tagError = tagError;
    });
    if (titleError != null) {
      _titleFocus.requestFocus();
      return;
    }
    if (bodyError != null || tagError != null || _saving) {
      if (tagError != null) {
        _tagFocus.requestFocus();
      }
      return;
    }
    setState(() => _saving = true);
    final JournalActions actions = ref.read(journalActionsProvider);
    final NoteDraft draft = NoteDraft(
      title: _title.text,
      body: _body.text,
      tagNames: _effectiveTags,
      pinned: _pinned,
    );
    try {
      if (_isEditing) {
        await actions.updateNote(widget.noteId!, draft);
      } else {
        await actions.createNote(draft);
      }
      if (mounted) {
        _guard.currentState?.allowLeave();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _close();
          }
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the note.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  Future<void> _delete() async {
    final Note? note = _loaded;
    if (note == null) {
      return;
    }
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete this note?'),
          content: Text(
            '"${note.title}" will be removed from your journal. You can undo right after.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              key: const Key('confirm-delete-note'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final JournalActions actions = ref.read(journalActionsProvider);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await actions.deleteNote(note.id);
    } catch (error) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not delete the note.')),
      );
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() => _leavingAfterDelete = true);
    _guard.currentState?.allowLeave();
    _close();
    showNoteDeletedSnackBar(messenger, actions: actions, noteId: note.id);
  }

  @override
  Widget build(BuildContext context) {
    if (_isEditing) {
      final AsyncValue<Note?> note = ref.watch(noteProvider(widget.noteId!));
      if (_leavingAfterDelete) {
        return const Scaffold(body: SizedBox.shrink());
      }
      return note.when(
        loading: () => const Scaffold(body: LoadingView(label: 'Loading note')),
        error: (Object error, StackTrace stackTrace) {
          return Scaffold(
            appBar: AppBar(title: const Text('Edit note')),
            body: ErrorView(
              message: 'Could not load this note.',
              onRetry: () => ref.invalidate(noteProvider(widget.noteId!)),
            ),
          );
        },
        data: (Note? value) {
          if (value == null) {
            return Scaffold(
              appBar: AppBar(title: const Text('Edit note')),
              body: MessageView(
                title: 'Note not found',
                body: 'This note was deleted or does not exist on this device.',
                actionLabel: 'Back to journal',
                onAction: () => context.go('/'),
              ),
            );
          }
          _hydrate(value);
          return _form(context, value);
        },
      );
    }
    final List<TagWithCount> tags =
        ref.watch(tagsProvider).asData?.value ?? const <TagWithCount>[];
    _preselectTag(tags);
    return _form(context, null);
  }

  Widget _form(BuildContext context, Note? note) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final List<TagWithCount> knownTags =
        ref.watch(tagsProvider).asData?.value ?? const <TagWithCount>[];
    final Set<String> chosen = <String>{
      for (final String tag in _tags) TagName.key(tag),
    };
    final List<TagWithCount> suggestions = <TagWithCount>[
      for (final TagWithCount item in knownTags)
        if (!chosen.contains(TagName.key(item.tag.name))) item,
    ];

    return UnsavedChangesGuard(
      key: _guard,
      hasUnsavedChanges: _hasUnsavedChanges,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEditing ? 'Edit note' : 'New note'),
          actions: <Widget>[
            IconButton(
              key: const Key('toggle-pin'),
              tooltip: _pinned ? 'Unpin note' : 'Pin note',
              isSelected: _pinned,
              onPressed: () => setState(() => _pinned = !_pinned),
              icon: const Icon(Icons.push_pin_outlined),
              selectedIcon: Icon(
                Icons.push_pin_rounded,
                color: scheme.secondary,
              ),
            ),
            if (_isEditing)
              IconButton(
                key: const Key('delete-note'),
                tooltip: 'Delete note',
                onPressed: _saving ? null : _delete,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton(
                key: const Key('save-note'),
                onPressed: _saving ? null : _save,
                child: const Text('Save'),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: <Widget>[
            TextField(
              key: const Key('note-title'),
              controller: _title,
              focusNode: _titleFocus,
              autofocus: !_isEditing,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              style: theme.textTheme.headlineSmall,
              decoration: InputDecoration(
                labelText: 'Title',
                hintText: 'What did you learn?',
                errorText: _titleError,
              ),
            ),
            const SizedBox(height: 8),
            CharacterCount(
              key: const Key('note-title-count'),
              used: _title.text.length,
              maxLength: NoteTitle.maxLength,
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('note-body'),
              controller: _body,
              textCapitalization: TextCapitalization.sentences,
              keyboardType: TextInputType.multiline,
              minLines: 8,
              maxLines: null,
              decoration: const InputDecoration(
                labelText: 'Note',
                alignLabelWithHint: true,
                hintText: 'Write it in your own words.',
              ),
            ),
            const SizedBox(height: 20),
            Text('Tags', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (_tags.isNotEmpty) ...<Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  for (final String tag in _tags)
                    InputChip(
                      key: Key('editor-tag-$tag'),
                      label: Text(tag),
                      onDeleted: () => _removeTag(tag),
                      deleteButtonTooltipMessage: 'Remove tag $tag',
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            TextField(
              key: const Key('tag-input'),
              controller: _tagInput,
              focusNode: _tagFocus,
              textInputAction: TextInputAction.done,
              onSubmitted: _addTag,
              onChanged: (String value) {
                if (value.endsWith(',')) {
                  _addTag(value.substring(0, value.length - 1));
                }
              },
              decoration: InputDecoration(
                labelText: 'Add a tag',
                hintText: 'Type a tag and press done',
                errorText: _tagError,
                suffixIcon: IconButton(
                  key: const Key('add-tag'),
                  tooltip: 'Add tag',
                  onPressed: () => _addTag(_tagInput.text),
                  icon: const Icon(Icons.add_rounded),
                ),
              ),
            ),
            if (suggestions.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  for (final TagWithCount item in suggestions.take(8))
                    ActionChip(
                      key: Key('suggest-tag-${item.tag.name}'),
                      avatar: const Icon(Icons.add_rounded, size: 16),
                      label: Text(item.tag.name),
                      onPressed: () => _addTag(item.tag.name),
                    ),
                ],
              ),
            ],
            if (note != null) ...<Widget>[
              const SizedBox(height: 24),
              Text(
                'Created ${NoteDates.full(note.createdAt)}\nEdited ${NoteDates.full(note.updatedAt)}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

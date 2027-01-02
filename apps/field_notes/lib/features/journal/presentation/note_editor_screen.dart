import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/providers.dart';
import '../../../../shared/utils/note_dates.dart';
import '../../../../shared/widgets/status_views.dart';
import '../domain/editor_draft.dart';
import '../domain/note.dart';
import '../domain/note_draft.dart';
import '../domain/note_markdown.dart';
import '../domain/validation.dart';
import 'journal_providers.dart';
import 'widgets/character_count.dart';
import 'widgets/note_deleted_snackbar.dart';
import 'widgets/unsaved_changes_guard.dart';

/// Creates a note at `/notes/new`, or edits one at `/notes/:id`.
class NoteEditorScreen extends ConsumerStatefulWidget {
  const NoteEditorScreen({
    super.key,
    this.noteId,
    this.initialTagId,
    this.restoredFromHistory = false,
  });

  final String? noteId;

  /// Set when version history opened this editor directly after a restore
  /// (a deep link with no editor underneath). The editor then confirms the
  /// restore with a snackbar.
  final bool restoredFromHistory;

  /// Tag to preselect on a new note, for example from a tag's note list.
  final String? initialTagId;

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen>
    with WidgetsBindingObserver {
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

  /// How long typing pauses before the draft is written.
  static const Duration _draftDebounce = Duration(milliseconds: 600);

  late final JournalActions _actions;
  late final DateTime Function() _clock;
  Timer? _draftTimer;
  Future<void> _draftWrites = Future<void>.value();
  bool _recoveryChecked = false;
  bool _awaitingRecoveryChoice = false;
  bool _draftClosed = false;

  /// Whether this editor session changed the writing at least once. Only
  /// then does returning to the saved content remove the stored draft.
  bool _editedInSession = false;
  int? _baseRevision;

  String get _draftKey => EditorDraft.keyFor(
    noteId: widget.noteId,
    initialTagId: widget.initialTagId,
  );

  @override
  void initState() {
    super.initState();
    if (widget.restoredFromHistory) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showVersionRestored();
        }
      });
    }
    _actions = ref.read(journalActionsProvider);
    _clock = ref.read(clockProvider);
    WidgetsBinding.instance.addObserver(this);
    _title.addListener(_onDraftChanged);
    _body.addListener(_onDraftChanged);
    _tagInput.addListener(_onDraftChanged);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _draftTimer?.cancel();
    // Leaving without saving or discarding keeps changed writing as a draft.
    // Unchanged content is not written here, so closing an editor never
    // removes a draft that was stored earlier.
    if (_canPersistDraft && _hasUnsavedChanges) {
      unawaited(_persistDraft());
    }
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
    _scheduleDraftSave();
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
    _tagInput.clear();
    _pinned = note.pinned;
    _tags = <String>[for (final Tag tag in note.tags) tag.name];
    _initialTitle = note.title;
    _initialBody = note.body;
    _initialPinned = note.pinned;
    _initialTags = List<String>.of(_tags);
    _loaded = note;
    _baseRevision = note.revision;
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
    _scheduleDraftSave();
  }

  void _removeTag(String name) {
    setState(() {
      _tags = <String>[
        for (final String tag in _tags)
          if (TagName.key(tag) != TagName.key(name)) tag,
      ];
    });
    _scheduleDraftSave();
  }

  Future<bool> _save({bool stayInEditor = false}) async {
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
      return false;
    }
    if (bodyError != null || tagError != null || _saving) {
      if (tagError != null) {
        _tagFocus.requestFocus();
      }
      return false;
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
      if (stayInEditor) {
        if (!mounted) {
          return false;
        }
        final Note? saved = await ref
            .read(journalRepositoryProvider)
            .findNote(widget.noteId!);
        if (!mounted || saved == null) {
          return false;
        }
        _resetEditor(saved);
        await _clearDraft();
        return true;
      }
      await _closeDraft();
      if (mounted) {
        _guard.currentState?.allowLeave();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _close();
          }
        });
      }
      return true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the note.')),
        );
      }
      return false;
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

  bool get _hasCopyableContent =>
      _title.text.trim().isNotEmpty || _body.text.trim().isNotEmpty;

  Future<void> _copyAsMarkdown() async {
    if (!_hasCopyableContent) {
      return;
    }
    final Note snapshot = Note(
      id: widget.noteId ?? '',
      title: _title.text,
      body: _body.text,
      createdAt: _loaded?.createdAt ?? _clock(),
      updatedAt: _loaded?.updatedAt ?? _clock(),
      pinned: _pinned,
      tags: <Tag>[
        for (final String name in _effectiveTags) Tag(id: name, name: name),
      ],
    );
    await Clipboard.setData(ClipboardData(text: NoteMarkdown.format(snapshot)));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Copied as Markdown')));
  }

  void _resetEditor(Note note) {
    setState(() {
      _hydrated = false;
      _hydrate(note);
      _editedInSession = false;
      _submitted = false;
      _titleError = null;
      _tagError = null;
    });
  }

  /// A restore snapshots only persisted content. Resolve edits first so that
  /// the user can recover their writing from history after a restore.
  Future<bool> _prepareForHistory() async {
    if (!_hasUnsavedChanges) {
      return true;
    }
    final bool? save = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Save changes before opening history?'),
        content: const Text('Only saved changes are kept in version history.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Discard'),
          ),
          FilledButton(
            key: const Key('save-before-history'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (save == null || !mounted) {
      return false;
    }
    if (save) {
      return _save(stayInEditor: true);
    }
    _resetEditor(_loaded!);
    await _clearDraft();
    return true;
  }

  /// Opens version history. When a version was restored there, reloads the
  /// note so the editor shows the restored content, and confirms it.
  Future<void> _openVersionHistory() async {
    if (!await _prepareForHistory() || !mounted || _hasUnsavedChanges) {
      return;
    }
    final String noteId = widget.noteId!;
    final bool? restored = await context.push<bool>('/notes/$noteId/history');
    if (restored != true || !mounted) {
      return;
    }
    try {
      final Note? note = await ref
          .read(journalRepositoryProvider)
          .findNote(noteId);
      if (note != null && mounted) {
        _resetEditor(note);
      }
    } catch (error) {
      // The note stream still refreshes the editor if this read fails.
    }
    if (mounted) {
      _showVersionRestored();
    }
  }

  void _showVersionRestored() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Version restored.')));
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
    await _closeDraft();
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
          _scheduleRecoveryCheck();
          return _form(context, value);
        },
      );
    }
    final List<TagWithCount> tags =
        ref.watch(tagsProvider).asData?.value ?? const <TagWithCount>[];
    _preselectTag(tags);
    _scheduleRecoveryCheck();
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
      onDiscard: _closeDraft,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEditing ? 'Edit note' : 'New note'),
          actions: <Widget>[
            if (_hasCopyableContent)
              IconButton(
                key: const Key('copy-as-markdown'),
                tooltip: 'Copy as Markdown',
                onPressed: _copyAsMarkdown,
                icon: const Icon(Icons.content_copy_rounded),
              ),
            if (_isEditing)
              IconButton(
                key: const Key('version-history'),
                tooltip: 'Version history',
                onPressed: _saving ? null : _openVersionHistory,
                icon: const Icon(Icons.history_rounded),
              ),
            IconButton(
              key: const Key('toggle-pin'),
              tooltip: _pinned ? 'Unpin note' : 'Pin note',
              isSelected: _pinned,
              onPressed: _saving
                  ? null
                  : () {
                      setState(() => _pinned = !_pinned);
                      _scheduleDraftSave();
                    },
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
                onPressed: _saving ? null : () => _save(),
                child: const Text('Save'),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: <Widget>[
            TextField(
              readOnly: _saving,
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
              readOnly: _saving,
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
                      onDeleted: _saving ? null : () => _removeTag(tag),
                      deleteButtonTooltipMessage: 'Remove tag $tag',
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            TextField(
              readOnly: _saving,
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
                  onPressed: _saving ? null : () => _addTag(_tagInput.text),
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
                      onPressed: _saving ? null : () => _addTag(item.tag.name),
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

  // ------------------------------------------------------ draft recovery

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      // The app may be killed while in the background, so write now.
      unawaited(_flushDraft());
    }
  }

  bool get _canPersistDraft =>
      _hydrated &&
      _recoveryChecked &&
      !_awaitingRecoveryChoice &&
      !_draftClosed &&
      !_saving &&
      !_leavingAfterDelete;

  void _scheduleDraftSave() {
    if (!_canPersistDraft) {
      return;
    }
    _draftTimer?.cancel();
    _draftTimer = Timer(_draftDebounce, () => unawaited(_persistDraft()));
  }

  /// Writes the draft now, skipping the debounce.
  Future<void> _flushDraft() {
    _draftTimer?.cancel();
    if (!_canPersistDraft) {
      return _draftWrites;
    }
    return _persistDraft();
  }

  /// Stores the current writing, or removes the draft when the writing
  /// matches what is saved. Writes run one after another so an older write
  /// cannot land after a newer one or after the draft is cleared.
  Future<void> _persistDraft() {
    final EditorDraft draft = EditorDraft(
      key: _draftKey,
      title: _title.text,
      body: _body.text,
      tagNames: _effectiveTags,
      pinned: _pinned,
      updatedAt: _clock(),
      baseRevision: _baseRevision,
    );
    final bool unchanged = draft.matches(
      title: _initialTitle,
      body: _initialBody,
      tagNames: _initialTags,
      pinned: _initialPinned,
    );
    return _enqueue(() async {
      if (_draftClosed) {
        return;
      }
      if (unchanged) {
        if (_editedInSession) {
          await _actions.clearDraft(draft.key);
        }
      } else {
        _editedInSession = true;
        await _actions.saveDraft(draft);
      }
    });
  }

  /// Stops keeping a draft for this editor and deletes the stored one.
  Future<void> _closeDraft() {
    _draftClosed = true;
    return _clearDraft();
  }

  Future<void> _clearDraft() {
    _draftTimer?.cancel();
    final String key = _draftKey;
    return _enqueue(() => _actions.clearDraft(key));
  }

  Future<void> _enqueue(Future<void> Function() write) {
    _draftWrites = _draftWrites.then((_) => write()).catchError((Object _) {});
    return _draftWrites;
  }

  /// Looks for a stored draft once the editor shows the saved note, and
  /// offers it when it differs from that note.
  void _scheduleRecoveryCheck() {
    if (_recoveryChecked || !_hydrated) {
      return;
    }
    _recoveryChecked = true;
    // Hold draft writes until the stored draft has been offered or ruled out.
    _awaitingRecoveryChoice = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_offerDraftRecovery());
      }
    });
  }

  Future<void> _offerDraftRecovery() async {
    final String key = _draftKey;
    EditorDraft? draft;
    try {
      draft = await _actions.loadDraft(key);
    } catch (error) {
      draft = null;
    }
    if (!mounted || _draftClosed) {
      _awaitingRecoveryChoice = false;
      return;
    }
    if (draft == null) {
      _awaitingRecoveryChoice = false;
      _scheduleDraftSave();
      return;
    }
    final bool sameAsSaved = draft.matches(
      title: _initialTitle,
      body: _initialBody,
      tagNames: _initialTags,
      pinned: _initialPinned,
    );
    final bool noteChangedSince =
        _baseRevision != null &&
        draft.baseRevision != null &&
        draft.baseRevision != _baseRevision;
    if (sameAsSaved || noteChangedSince) {
      await _enqueue(() => _actions.clearDraft(key));
      _awaitingRecoveryChoice = false;
      if (mounted) {
        _scheduleDraftSave();
      }
      return;
    }
    // Typing before the question is answered must not overwrite the draft.
    _awaitingRecoveryChoice = true;
    final DateTime savedAt = draft.updatedAt;
    final bool? restore = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Restore unsaved draft?'),
          content: Text(
            'You have unsaved writing from ${NoteDates.full(savedAt)}. '
            'Restore it to keep writing, or discard it.',
          ),
          actions: <Widget>[
            TextButton(
              key: const Key('discard-draft'),
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Discard'),
            ),
            FilledButton(
              key: const Key('restore-draft'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Restore'),
            ),
          ],
        );
      },
    );
    _awaitingRecoveryChoice = false;
    if (!mounted) {
      return;
    }
    if (restore == true) {
      _applyDraft(draft);
    } else if (restore == false) {
      await _enqueue(() => _actions.clearDraft(key));
    }
    // Keep whatever was typed while the question was open.
    _scheduleDraftSave();
  }

  void _applyDraft(EditorDraft draft) {
    _applying = true;
    _title.text = draft.title;
    _body.text = draft.body;
    _tagInput.clear();
    _applying = false;
    setState(() {
      _pinned = draft.pinned;
      _tags = TagName.dedupe(draft.tagNames);
      if (_submitted) {
        _titleError = NoteTitle.validate(_title.text);
      }
    });
  }
}

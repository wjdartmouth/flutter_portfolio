# FieldNotes

Offline-first learning journal.

| | |
|--|--|
| **Pillar** | Local database and persistence |
| **Window** | 15 December 2026 – 4 January 2027 |
| **Package** | `field_notes` |
| **Status** | Started 17 December 2026. The core landed that day: a Drift (SQLite) database behind a repository, notes with tags, pin, and soft delete with undo, SQLite FTS5 full-text search with highlighted results, tag browsing, renaming (with merge), and deletion, and Settings with a persisted theme mode and storage counts. A 21 December 2026 polish added a v1 → v2 schema migration with a `revision` counter and list indexes, Recently Deleted with restore and permanent purge, and a persisted note sort order. A 24 December 2026 polish added journal backups with restore under Settings → Backup, unsaved editor draft recovery, and a v2 → v3 schema migration that adds the `note_drafts` table. A 28 December 2026 polish added persisted recent searches with a v3 → v4 schema migration, an FTS5 index rebuild under Settings → Storage, and Copy as Markdown in the note editor. A 31 December 2026 polish added local note version history: a v4 → v5 schema migration that adds the `note_versions` table, automatic snapshots before a note's title, body, tags, or pin changes, and Version history in the editor of an existing note, where an earlier version can be read and restored. The phase stays in progress through 4 January 2027. Screenshots wait for the February polish pass. |
| **Adds** | Drift for the local database, an FTS5 search index kept current by triggers, and Drift streams through Riverpod for reactive lists |
| **Screens** | Five: note list, note editor, search, tags (with a tag's notes), settings. The note editor opens over the tabs. |

## Run

```bash
cd apps/field_notes
flutter pub get
flutter run
```

Requires the current stable Flutter SDK. The first launch seeds six sample notes about learning. Delete them by swiping, or from a note's editor; an emptied journal stays empty.

The Drift code in `lib/features/journal/data/app_database.g.dart` is checked in. After changing the schema, regenerate it with:

```bash
dart run build_runner build --delete-conflicting-outputs
```

```bash
flutter analyze --no-fatal-infos
flutter test
```

## Architecture

```
lib/
  app/            # FieldNotesApp, go_router, Material 3 theme
  features/
    journal/      # notes, tags, search
      presentation/  # screens, Riverpod stream providers, widgets
      domain/        # Note, Tag, NoteDraft, NoteVersion, RecentSearch, NoteMarkdown, validation, search query and highlights
      data/          # AppDatabase (Drift schema), JournalRepository, Drift implementation
    settings/     # theme mode and note sort (SharedPreferences), storage info, Recently Deleted, Backup
  shared/
```

Widgets watch Riverpod providers and send intents to `JournalActions`. Validation, search-query building, and highlight parsing live in domain code. `JournalRepository` is the boundary; `DriftJournalRepository` is the only class that writes SQL, and widgets never see Drift types.

Each list is a `StreamProvider` over a Drift `watch()` query. When a note or tag changes, Drift re-runs the queries that read those tables and the lists, search results, tag counts, and storage counts update on their own.

Typography and spacing match FocusTrack and Recall (Fraunces and Figtree, 20px cards, 48px controls). The accent is forest green and ochre on cooler notebook paper, with a ruled left edge on each note card, instead of FocusTrack's teal and gold or Recall's indigo and persimmon. Theme mode follows the system, with an explicit light or dark choice kept in SharedPreferences.

Routes:

| Path | Screen |
|------|--------|
| `/` | Note list |
| `/search` | Search |
| `/tags` | Tags |
| `/tags/:tagId` | Notes with one tag |
| `/settings` | Settings |
| `/settings/trash` | Recently Deleted |
| `/settings/backups` | Backup |
| `/notes/new`, `/notes/new?tag=<id>` | New note, optionally with a tag preselected |
| `/notes/:noteId` | Note editor |
| `/notes/:noteId/history` | Version history of one note |
| `/notes/:noteId/history/:versionId` | One earlier version, with Restore this version |

## Drift schema

| Table | Columns |
|-------|---------|
| `notes` | `id` (text), `title`, `body`, `pinned`, `created_at`, `updated_at`, `deleted_at`, `revision` |
| `tags` | `id` (text), `name`, `normalized_name`, `created_at`, `updated_at`, `deleted_at`, `revision` |
| `note_tags` | `note_id`, `tag_id`, `created_at`, `updated_at`, `deleted_at` |
| `app_meta` | `key`, `value` (for example, whether the samples were seeded) |
| `note_drafts` | `draft_key`, `title`, `body`, `tag_names` (JSON array), `pinned`, `base_revision`, `updated_at` (schema version 3) |
| `recent_searches` | `normalized_query` (text primary key), `query_text`, `searched_at` (schema version 4) |
| `note_versions` | `id` (text), `note_id`, `title`, `body`, `pinned`, `tag_names` (JSON array), `note_revision`, `saved_at` (schema version 5) |
| `notes_fts` | FTS5 virtual table over `title`, `body`, and the note's tag names |

Ids are random text ids, so two devices would not mint the same id. `created_at` and `updated_at` are set on every write. `revision` starts at 1 and increases on every mutation of that note or tag.

Schema version 2, shipped 21 December 2026, adds `revision` on `notes` and `tags` and two indexes: `notes(deleted_at, pinned, updated_at)` and `note_tags(tag_id, deleted_at)`. Opening a version 1 database runs `onUpgrade`, copies existing rows forward with `revision = 1`, and leaves the FTS5 index in place. A migration test builds a real v1 SQLite file and opens it at v2.

Schema version 3, shipped 24 December 2026, adds `note_drafts` for unsaved editor drafts. `onUpgrade` creates the table when opening a version 1 or version 2 database, and `onCreate` creates it for a new database. A migration test builds a real v2 SQLite file and opens it at the current schema, checking that notes, tombstones, tags, links, revisions, and search survive.

Schema version 4, shipped 28 December 2026, adds `recent_searches` for persisted search history and an index on `searched_at`. `onUpgrade` creates the table when opening a version 1, 2, or 3 database, and `onCreate` creates it for a new database. A migration test builds a real v3 SQLite file (notes, tags, `note_tags`, `app_meta`, `note_drafts`, `notes_fts`) and opens it at v4, checking that notes, drafts, and FTS5 survive and that recent searches work on the upgraded database.

Schema version 5, shipped 31 December 2026, adds `note_versions` for note version history and an index on `note_versions(note_id, saved_at)`. `onUpgrade` creates the table when opening a version 1, 2, 3, or 4 database, and `onCreate` creates it for a new database. A migration test builds a real v4 SQLite file (notes, tags, `note_tags`, `app_meta`, `note_drafts`, `recent_searches`, `notes_fts`) and opens it at v5, checking that notes, tags, drafts, recent searches, and FTS5 survive and that versions can be saved and restored on the upgraded database.

### Version history

FieldNotes keeps earlier states of each note on the device.

- **When a version is saved.** Before an edit is written that actually changes a note's title, body, tags, or pin state, the repository saves the note's previous content as a version. This covers saving from the editor and pin or unpin through `setPinned`. Saving a note without changing it does not add a version. Text is compared as it is stored (trimmed), and tags by case-insensitive name, ignoring order. The snapshot records the title, body, pin state, the note's tag names at that moment as a JSON array, the revision the note had, and the time. Tag names are stored rather than tag ids, so a version still shows its tags after a tag is renamed, merged, or deleted. All of this happens in `DriftJournalRepository`, inside the same transaction as the edit; widgets never decide when to snapshot.
- **Limit.** At most the newest 20 versions are kept per note. Older ones are dropped.
- **Unsaved edits.** Opening history with unsaved changes offers Save, Discard, or Cancel. Save keeps the edits recoverable if you restore an older version. Discard clears the draft and reverts to the saved note. Cancel leaves the editor and draft intact.
- **Restore.** Restoring a version first saves the note's current content as a new version, so the restore can be undone by restoring that newer version. It then writes the version's title, body, pin state, and tags back onto the note and bumps the note's revision. The FTS5 triggers keep search in step. A tag name that no longer exists as a live tag is handled the way the editor creates tags: an existing tag with that name is reused, a deleted tag with that name is revived, and otherwise a new tag is created.
- **Deletion.** Soft delete and Undo (or Restore in Recently Deleted) keep a note's versions. Delete forever and Empty trash remove the versions of the notes they remove.
- **Backups.** Backups include version history as an optional `note_versions` list, and restoring such a backup brings the versions back. A backup written before schema version 5 has no `note_versions` list; restoring it clears version history, because the notes it replaces are gone. A backup whose `note_versions` list is damaged, or names a note that is not in the backup, is refused and changes nothing.
- **Screens.** The editor of an existing note has a Version history action. `/notes/:noteId/history` lists versions newest first with the saved time, title, a short body preview, and tags, with the empty state "No earlier versions yet. A version is saved when you change a note." and loading and error states with Try again. Opening a version (`/notes/:noteId/history/:versionId`) shows its full title, body, tags, and pin state. Restore this version asks "Restore this version? The current note is kept in version history." After a restore, the editor shows the restored content and a "Version restored." snackbar. Version history is a sub-screen of the editor, as Recently Deleted and Backup are sub-screens of Settings, so the app still has five main screens.

### Backup and restore

Settings → Storage → Backup (`/settings/backups`) saves a copy of the whole journal and restores one.

- **Create backup** writes a JSON file to a `backups` folder in the app documents directory, named `fieldnotes-backup-<date>-<time>.json`. The file records `format` (`fieldnotes-backup`), `format_version` (1), `schema_version`, and `created_at`, then every note, tag, and note–tag link, including soft-deleted tombstones, with ids, timestamps, `deleted_at`, `revision`, and `pinned`. Ids are kept, so a restore preserves identity. The file is written to a temporary name and renamed, so a crash cannot leave a half-written backup.
- **Saved backups** are listed newest first with the date and time, the number of live notes (and deleted notes, if any), and the file size. A file that cannot be read is still listed, marked "Cannot be read", so it can be deleted. The screen has an empty state, and loading and error states with Try again.
- **Restore** asks first and says that restoring replaces the current journal. The file is read and fully validated before anything changes: malformed JSON, another format, an unsupported format version, missing fields, wrong field types, duplicate ids, and links to a missing note or tag are refused with a clear message, and the journal is untouched. A valid backup replaces notes, tags, and links in one Drift transaction, then the FTS5 index is rebuilt from the tables (cleared and refilled with live notes and their live tag names), the samples-seeded flag is set so sample notes do not come back, and unsaved drafts and recent searches are cleared. Lists and search update through the existing Drift streams. Backups written at schema version 3 still restore.
- **Delete** removes a backup file after a confirmation. The journal is not changed.

File access sits behind a `BackupStore` interface (`DocumentsBackupStore` on the device, `InMemoryBackupStore` in tests). `BackupService` combines the store with `JournalRepository`, which owns the snapshot and restore methods; only `DriftJournalRepository` writes SQL. JSON encoding and validation live in domain code (`JournalBackup`).

### Unsaved draft recovery

While a note is written or edited, the editor stores the in-progress title, body, tags (including text still in the tag field), and pin state in `note_drafts` after a 600 ms pause in typing, and right away when the app becomes inactive or paused, so a killed app does not lose writing. The database was chosen over SharedPreferences so the drafts take part in the same migrations and transactions, and so this pass adds a second schema migration.

Drafts are keyed by note id when editing, by `new` for a blank new note, and by `new:<tagId>` for a new note started from a tag. Each draft also records the note's revision when the editor opened; if the note changed after that, the old draft is dropped instead of offered.

When the editor opens and a stored draft differs from the saved note (or from a blank new note), it asks "Restore unsaved draft?" with Restore and Discard. Restore puts the draft back into the editor, and the unsaved-changes guard still asks before leaving. Discard removes the draft. Saving the note, choosing Discard in the existing "Discard changes?" prompt, or deleting the note clears its draft. Content that matches what is saved never creates a draft, and typing edits back to the saved content removes it.

### Ready for sync later

No sync exists, but the schema avoids choices that would force a rewrite to add it:

- **Stable ids.** Notes and tags use random ids instead of autoincrement integers, so rows created on different devices can be merged without renumbering.
- **Timestamps.** Every row and every note–tag link records `created_at` and `updated_at`, which a sync can use to decide which change is newer.
- **Soft deletes.** Deleting a note, a tag, or a tag from a note sets `deleted_at` instead of removing the row. The row stays as a tombstone, so a later sync can tell other devices that it was deleted, which a missing row could not. Undo, or Restore in Recently Deleted, clears the tombstone. Every query that feeds the live UI filters on `deleted_at IS NULL`.
- **Revision.** Each note and tag carries a monotonic `revision`. Edits, pin and unpin, soft delete, restore, and tag rename, merge, and delete all bump it, so a later sync can detect a conflict even when two devices disagree about the clock.
- **Links as rows.** A note–tag link is its own row with its own timestamps and tombstone, so adding or removing a tag is a change that can be synced.
- **One repository.** Sync would sit behind `JournalRepository` or beside it, reading and writing the same tables, without changing screens.

Recently Deleted, under Settings → Storage, lists tombstoned notes. Restore puts a note back on the journal and in the FTS5 index. Delete forever and Empty trash remove the note row and its `note_tags` links after a confirmation, and leave live notes untouched. Settings still shows how many deleted notes are kept.

### Full-text search

`notes_fts` is an FTS5 table keyed by each note's SQLite rowid, with the `unicode61` tokenizer and diacritics removed. Triggers on `notes`, `note_tags`, and `tags` keep it current: inserting, editing, soft-deleting, or restoring a note, and adding, removing, renaming, or deleting a tag, all update the index, so no write path can forget it.

The search text is turned into a safe FTS5 query in domain code: each word is quoted, so operators such as `AND`, `OR`, `*`, or `"` are searched as text, and the last word gets a prefix `*` so results narrow while typing. Words are combined with AND. Results are ordered with `bm25`, weighting title matches highest, then tags, then body. SQLite's `highlight()` and `snippet()` mark the matched words with private-use characters, and the UI draws those runs in ochre. Search can be narrowed to one tag.

Recent searches are stored in `recent_searches`. A query is recorded when the keyboard search action is submitted or when a search hit is opened, not on every keystroke. Empty queries are ignored. Repeating a search (ignoring case and extra spaces) moves it to the top. At most eight searches are kept. When the search box has no terms, the Search screen lists recent searches with a tap to run one again, a per-item delete, and Clear.

Settings → Storage shows the SQLite schema version and can rebuild `notes_fts` from the live notes and tags in one transaction, which repairs an index that has drifted from the tables.

## Screens and behavior

- **Note list.** Pinned notes first, then recently edited, recently created, or title order. The chosen sort is kept in SharedPreferences and restored on the next launch, falling back to recently edited. Swiping a note left deletes it and shows "Note deleted." with Undo. An empty journal shows a drawn notebook page and Write a note.
- **Note editor.** Title (required, up to 120 characters) and body, a title character count, tags added by typing or picked from existing tags, and a pin toggle. Copy as Markdown puts the title, tags, and body on the clipboard. An existing note also has a Version history action (see Version history). Saving an empty title shows "Enter a title." and focuses the title. Leaving with unsaved changes asks "Discard changes?", as Recall's forms do. Deleting from the editor asks for confirmation, then offers Undo. Unsaved writing is kept as a draft and offered back with "Restore unsaved draft?" when the editor opens again (see Unsaved draft recovery).
- **Search.** A search field, tag chips to narrow results, a result count, highlighted titles and excerpts, and its own message when nothing matches. With an empty query, recent searches are listed when any have been recorded. The query is kept while a result is open.
- **Tags.** Every tag with its note count. Opening a tag lists its notes, and New note there starts with that tag. A tag can be renamed; renaming it to the name of another tag merges the two. Deleting a tag asks first and keeps the notes.
- **Settings.** System, Light, or Dark theme, storage counts (notes, tags, deleted notes kept for undo, database size, schema version), Rebuild search index, Recently Deleted and Backup tiles, and a short About.
- **Recently Deleted.** Soft-deleted notes with the time they were deleted. Restore returns a note to the journal with a snackbar. Delete forever and Empty trash each ask first. Loading, empty, and error states with Try again are on this screen too.
- **Backup.** Create backup, saved backups newest first, Restore after a confirmation that says the current journal is replaced, and Delete after a confirmation. An invalid backup is refused with a message and changes nothing (see Backup and restore).
- Loading, empty, and error states with Try again are on the list, search, tags, editor, and Recently Deleted.

## Out of scope

Cloud sync, collaboration, and a full rich-text suite. Screenshots wait for the February polish pass.

## Tests

Data tests use an in-memory `NativeDatabase`, except the migration tests, which write real v1, v2, v3, and v4 SQLite files. They cover creating, updating, sorting, and pinning notes, validation in the repository, soft delete and restore with the tombstone kept, revision bumps on each mutation, `watchDeletedNotes`, permanent delete and purge, reactive `watchNotes` updates, one-time seeding, tag reuse regardless of case, tag filtering, link tombstones, renaming, merging, and deleting tags, persisted sort preferences, the v1 → v2 migration (no data loss, `revision == 1` on existing rows, the new indexes, FTS5 still finding migrated notes, and a later edit bumping `revision`), the v2 → v3 migration (no data loss, `note_drafts` created and usable), the v3 → v4 migration (no data loss, FTS5 still finding migrated notes, `recent_searches` created and usable), the v4 → v5 migration (no data loss, notes, tags, drafts, recent searches, and FTS5 survive, `note_versions` created and usable), version history (a snapshot before a real change to title, body, tags, or pin, no snapshot on an unchanged save, pin and unpin, the cap of 20 versions per note, restore writing content back and snapshotting the pre-restore content, restoring tags that were deleted, soft delete and undo keeping versions, permanent delete and Empty trash removing them, backups round-tripping versions, and a backup without versions clearing them), recent search recording, upsert, cap, delete, and clear, rebuilding a desynced FTS5 index, backup export and restore (round trip of tombstones, tags, links, pins, and revisions, search finding restored notes, reactive lists, rebuilding a damaged FTS5 index, the samples-seeded flag, drafts and recent searches cleared), backup listing newest first and file deletion, invalid backups rejected with the journal untouched, the documents-directory backup store, draft save, load, replace, and clear, drafts cleared when a note is deleted or purged, and FTS5 search: title, body, and tag matches, ranking, prefix matching, case and accents, typed operators, highlights, the index following edits, deletes, restores, and tag changes, tag-limited search, and reactive results.

Domain tests cover title, body, and tag validation, building the FTS query, parsing highlighted text, date labels, recent-search normalization, Markdown formatting, and backup JSON encoding, decoding, and validation (malformed JSON, wrong format, unsupported format version, missing fields, wrong field types, duplicate ids, dangling links).

Widget tests cover the empty journal, the seeded list with pinned notes first, swiping a note away with undo, sorting, a sort order that survives a restart, creating a note with validation and tags, editing a note and removing a tag, the unsaved-changes prompt, deleting from the editor with undo, pinning, copying a note as Markdown, a missing note link, search with highlights, operators, and a tag chip, recent searches after submit or opening a hit, opening a tag to filter notes, a new note from a tag, renaming and merging tags, deleting a tag, settings theme, storage counts, schema version, and search-index rebuild, Recently Deleted restore, single permanent delete, Empty trash confirmation, the empty trash state, and loading and error states. They also cover opening Backup from Settings, creating a backup and listing it with time, note count, and size, newest-first order, restoring with confirmation, deleting a backup with confirmation, an invalid backup error, the empty, loading, and error states, version history: no Version history action on a new note, opening history from the editor, the empty state, versions listed newest first, opening one to see its full content, restoring with confirmation and returning to the editor with the restored content, cancelling the confirmation leaving the note unchanged, and loading and error states, and draft recovery: a draft saved after typing and after pausing the app, Restore and Discard on "Restore unsaved draft?", restoring title, tags, and pin, a new-note draft, separate drafts per new-note tag, Discard in the unsaved-changes guard clearing the draft, deleting a note clearing it, unchanged content not leaving a draft, and a draft identical to the saved note not being offered. There are no golden tests.

The workflow is `.github/workflows/field_notes.yml`.

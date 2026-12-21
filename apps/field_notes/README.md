# FieldNotes

Offline-first learning journal.

| | |
|--|--|
| **Pillar** | Local database and persistence |
| **Window** | 15 December 2026 – 4 January 2027 |
| **Package** | `field_notes` |
| **Status** | Started 17 December 2026. The core landed that day: a Drift (SQLite) database behind a repository, notes with tags, pin, and soft delete with undo, SQLite FTS5 full-text search with highlighted results, tag browsing, renaming (with merge), and deletion, and Settings with a persisted theme mode and storage counts. A 21 December 2026 polish added a v1 → v2 schema migration with a `revision` counter and list indexes, Recently Deleted with restore and permanent purge, and a persisted note sort order. The phase stays in progress through 4 January 2027. Screenshots wait for the February polish pass. |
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
      domain/        # Note, Tag, NoteDraft, validation, search query and highlights
      data/          # AppDatabase (Drift schema), JournalRepository, Drift implementation
    settings/     # theme mode and note sort (SharedPreferences), storage info, Recently Deleted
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
| `/notes/new`, `/notes/new?tag=<id>` | New note, optionally with a tag preselected |
| `/notes/:noteId` | Note editor |

## Drift schema

| Table | Columns |
|-------|---------|
| `notes` | `id` (text), `title`, `body`, `pinned`, `created_at`, `updated_at`, `deleted_at`, `revision` |
| `tags` | `id` (text), `name`, `normalized_name`, `created_at`, `updated_at`, `deleted_at`, `revision` |
| `note_tags` | `note_id`, `tag_id`, `created_at`, `updated_at`, `deleted_at` |
| `app_meta` | `key`, `value` (for example, whether the samples were seeded) |
| `notes_fts` | FTS5 virtual table over `title`, `body`, and the note's tag names |

Ids are random text ids, so two devices would not mint the same id. `created_at` and `updated_at` are set on every write. `revision` starts at 1 and increases on every mutation of that note or tag.

Schema version 2, shipped 21 December 2026, adds `revision` on `notes` and `tags` and two indexes: `notes(deleted_at, pinned, updated_at)` and `note_tags(tag_id, deleted_at)`. Opening a version 1 database runs `onUpgrade`, copies existing rows forward with `revision = 1`, and leaves the FTS5 index in place. A migration test builds a real v1 SQLite file and opens it at v2.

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

## Screens and behavior

- **Note list.** Pinned notes first, then recently edited, recently created, or title order. The chosen sort is kept in SharedPreferences and restored on the next launch, falling back to recently edited. Swiping a note left deletes it and shows "Note deleted." with Undo. An empty journal shows a drawn notebook page and Write a note.
- **Note editor.** Title (required, up to 120 characters) and body, a title character count, tags added by typing or picked from existing tags, and a pin toggle. Saving an empty title shows "Enter a title." and focuses the title. Leaving with unsaved changes asks "Discard changes?", as Recall's forms do. Deleting from the editor asks for confirmation, then offers Undo.
- **Search.** A search field, tag chips to narrow results, a result count, highlighted titles and excerpts, and its own message when nothing matches. The query is kept while a result is open.
- **Tags.** Every tag with its note count. Opening a tag lists its notes, and New note there starts with that tag. A tag can be renamed; renaming it to the name of another tag merges the two. Deleting a tag asks first and keeps the notes.
- **Settings.** System, Light, or Dark theme, storage counts (notes, tags, deleted notes kept for undo, database size), a Recently Deleted tile, and a short About.
- **Recently Deleted.** Soft-deleted notes with the time they were deleted. Restore returns a note to the journal with a snackbar. Delete forever and Empty trash each ask first. Loading, empty, and error states with Try again are on this screen too.
- Loading, empty, and error states with Try again are on the list, search, tags, editor, and Recently Deleted.

## Out of scope

Cloud sync, collaboration, and a full rich-text suite. Screenshots wait for the February polish pass.

## Tests

Data tests use an in-memory `NativeDatabase`, except the migration test, which writes a real v1 SQLite file. They cover creating, updating, sorting, and pinning notes, validation in the repository, soft delete and restore with the tombstone kept, revision bumps on each mutation, `watchDeletedNotes`, permanent delete and purge, reactive `watchNotes` updates, one-time seeding, tag reuse regardless of case, tag filtering, link tombstones, renaming, merging, and deleting tags, persisted sort preferences, the v1 → v2 migration (no data loss, `revision == 1` on existing rows, the new indexes, FTS5 still finding migrated notes, and a later edit bumping `revision`), and FTS5 search: title, body, and tag matches, ranking, prefix matching, case and accents, typed operators, highlights, the index following edits, deletes, restores, and tag changes, tag-limited search, and reactive results.

Domain tests cover title, body, and tag validation, building the FTS query, parsing highlighted text, and date labels.

Widget tests cover the empty journal, the seeded list with pinned notes first, swiping a note away with undo, sorting, a sort order that survives a restart, creating a note with validation and tags, editing a note and removing a tag, the unsaved-changes prompt, deleting from the editor with undo, pinning, a missing note link, search with highlights, operators, and a tag chip, opening a tag to filter notes, a new note from a tag, renaming and merging tags, deleting a tag, settings theme and storage counts, Recently Deleted restore, single permanent delete, Empty trash confirmation, the empty trash state, and loading and error states. There are no golden tests.

The workflow is `.github/workflows/field_notes.yml`.

# FieldNotes

Offline-first learning journal.

| | |
|--|--|
| **Pillar** | Local database and persistence |
| **Window** | 15 December 2026 – 4 January 2027 |
| **Package** | `field_notes` |
| **Status** | Started 17 December 2026. The core landed that day: a Drift (SQLite) database behind a repository, notes with tags, pin, and soft delete with undo, SQLite FTS5 full-text search with highlighted results, tag browsing, renaming (with merge), and deletion, and Settings with a persisted theme mode and storage counts. Screenshots wait for the February polish pass. |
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
dart run build_runner build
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
    settings/     # theme mode (SharedPreferences), storage info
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
| `/notes/new`, `/notes/new?tag=<id>` | New note, optionally with a tag preselected |
| `/notes/:noteId` | Note editor |

## Drift schema

| Table | Columns |
|-------|---------|
| `notes` | `id` (text), `title`, `body`, `pinned`, `created_at`, `updated_at`, `deleted_at` |
| `tags` | `id` (text), `name`, `normalized_name`, `created_at`, `updated_at`, `deleted_at` |
| `note_tags` | `note_id`, `tag_id`, `created_at`, `updated_at`, `deleted_at` |
| `app_meta` | `key`, `value` (for example, whether the samples were seeded) |
| `notes_fts` | FTS5 virtual table over `title`, `body`, and the note's tag names |

Ids are random text ids, so two devices would not mint the same id. `created_at` and `updated_at` are set on every write.

### Ready for sync later

No sync exists, but the schema avoids choices that would force a rewrite to add it:

- **Stable ids.** Notes and tags use random ids instead of autoincrement integers, so rows created on different devices can be merged without renumbering.
- **Timestamps.** Every row and every note–tag link records `created_at` and `updated_at`, which a sync can use to decide which change is newer.
- **Soft deletes.** Deleting a note, a tag, or a tag from a note sets `deleted_at` instead of removing the row. The row stays as a tombstone, so a later sync can tell other devices that it was deleted, which a missing row could not. Undo clears the tombstone. Every query that feeds the UI filters on `deleted_at IS NULL`.
- **Links as rows.** A note–tag link is its own row with its own timestamps and tombstone, so adding or removing a tag is a change that can be synced.
- **One repository.** Sync would sit behind `JournalRepository` or beside it, reading and writing the same tables, without changing screens.

Tombstones are not purged yet. Settings shows how many deleted notes are still kept.

### Full-text search

`notes_fts` is an FTS5 table keyed by each note's SQLite rowid, with the `unicode61` tokenizer and diacritics removed. Triggers on `notes`, `note_tags`, and `tags` keep it current: inserting, editing, soft-deleting, or restoring a note, and adding, removing, renaming, or deleting a tag, all update the index, so no write path can forget it.

The search text is turned into a safe FTS5 query in domain code: each word is quoted, so operators such as `AND`, `OR`, `*`, or `"` are searched as text, and the last word gets a prefix `*` so results narrow while typing. Words are combined with AND. Results are ordered with `bm25`, weighting title matches highest, then tags, then body. SQLite's `highlight()` and `snippet()` mark the matched words with private-use characters, and the UI draws those runs in ochre. Search can be narrowed to one tag.

## Screens and behavior

- **Note list.** Pinned notes first, then recently edited, recently created, or title order. Swiping a note left deletes it and shows "Note deleted." with Undo. An empty journal shows a drawn notebook page and Write a note.
- **Note editor.** Title (required, up to 120 characters) and body, a title character count, tags added by typing or picked from existing tags, and a pin toggle. Saving an empty title shows "Enter a title." and focuses the title. Leaving with unsaved changes asks "Discard changes?", as Recall's forms do. Deleting from the editor asks for confirmation, then offers Undo.
- **Search.** A search field, tag chips to narrow results, a result count, highlighted titles and excerpts, and its own message when nothing matches. The query is kept while a result is open.
- **Tags.** Every tag with its note count. Opening a tag lists its notes, and New note there starts with that tag. A tag can be renamed; renaming it to the name of another tag merges the two. Deleting a tag asks first and keeps the notes.
- **Settings.** System, Light, or Dark theme, storage counts (notes, tags, deleted notes kept for undo, database size), and a short About.
- Loading, empty, and error states with Try again are on the list, search, tags, and editor.

## Out of scope

Cloud sync, collaboration, and a full rich-text suite. Screenshots wait for the February polish pass.

## Tests

Data tests use an in-memory `NativeDatabase`. They cover creating, updating, sorting, and pinning notes, validation in the repository, soft delete and restore with the tombstone kept, reactive `watchNotes` updates, one-time seeding, tag reuse regardless of case, tag filtering, link tombstones, renaming, merging, and deleting tags, and FTS5 search: title, body, and tag matches, ranking, prefix matching, case and accents, typed operators, highlights, the index following edits, deletes, restores, and tag changes, tag-limited search, and reactive results.

Domain tests cover title, body, and tag validation, building the FTS query, parsing highlighted text, and date labels.

Widget tests cover the empty journal, the seeded list with pinned notes first, swiping a note away with undo, sorting, creating a note with validation and tags, editing a note and removing a tag, the unsaved-changes prompt, deleting from the editor with undo, pinning, a missing note link, search with highlights, operators, and a tag chip, opening a tag to filter notes, a new note from a tag, renaming and merging tags, deleting a tag, settings theme and storage counts, and loading and error states. There are no golden tests.

The workflow is `.github/workflows/field_notes.yml`.

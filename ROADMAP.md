# Flutter Portfolio Roadmap

November 2026 → mid-February 2027 readiness, with a buffer to 28 February 2027. Applications are aimed at mid-level mobile roles in Japan from around May 2027.

This schedule matches the locked plan from 10 November 2026. Update this file when a window slips or a scope item is cut.

## Phase 1 — FocusTrack (10–30 Nov 2026)

Habit and study tracker. Pillar: polished UI, theming, and animation.

**Status:** Core complete, 10 November 2026. Motion and accessibility polish landed 12 November 2026. A live edit preview, themed loading skeletons, and animated week paging landed 16 November 2026. A visual theme picker, typography specimen, animated theme changes, and habit-to-detail heroes landed 19 November 2026. Drag-to-reorder, swipe-to-delete with undo, and a tappable history grid landed 23 November 2026. Detail delete with the same undo snackbar, and a history grid of four Monday–Sunday weeks ending this Sunday, landed 26 November 2026. The phase is complete on 30 November 2026: days before the habit existed and upcoming days use distinct history-grid fills, the legend adds a Not started swatch, and Monday–Sunday weekday labels sit above the columns. Screenshots remain for the February polish pass.

- Shared visual language (typography, spacing, light and dark Material 3 themes)
- Daily habit list with streaks and a check-off animation
- Weekly progress chart, habit detail, settings, and empty states
- Golden and widget tests on the distinctive UI, including light and dark goldens
- Animated today ring, a drawn check-off stroke, a short celebration when the day is complete, and respect for system Reduce Motion
- Live habit preview on create and edit, themed loading skeletons, and a slide transition when paging weeks
- Visual theme previews in Settings, a typography and accent specimen, animated theme changes, and heroes from the habit list into detail
- Drag-to-reorder on Today, swipe-to-delete with undo, and a tappable history grid that corrects a check-off. All three follow system Reduce Motion
- Confirmed delete on habit detail offers the same undo snackbar as swipe, restoring the habit and its completion history at the original index. The history grid shows four Monday–Sunday weeks ending this Sunday, including the rest of the current week as upcoming. Both follow system Reduce Motion
- Distinct not-started and upcoming history-grid states, a compact Not started legend swatch beside Done, Missed, and Upcoming, and Monday–Sunday weekday headers. Cell fills still follow system Reduce Motion
- About five screens. Out of scope: accounts, cloud sync, social features

## Phase 2 — Recall (1–14 Dec 2026)

Spaced-repetition flashcards. Pillar: state management, navigation, and forms.

**Status:** Started 3 December 2026. The core landed that day. A 7 December 2026 polish added review undo, sitting resume, delete restore, and a live card preview. A 10 December 2026 polish sends summary back navigation to deck detail and adds swipe-to-delete on the card list. A 14 December 2026 pass added deck search, filter, and sort kept in Riverpod, swipe-to-delete for decks on the deck list with undo, an unsaved-changes guard and keyboard focus on the forms, and a sitting that follows cards added or deleted in its deck. The phase is complete on 14 December 2026. FieldNotes starts 15 December 2026. Screenshots remain for the February polish pass.

- Deck list with a real empty state, deck detail, and create / edit / delete for decks and cards
- Validated forms: deck name required, card front and back required, field errors clear as the text becomes valid
- A review sitting on a documented day-sized SM-2 schedule, then a session summary
- Undo the latest rating in a sitting, including from the session summary, restoring that card's previous schedule. A first Again also drops its one-time requeue
- An in-progress sitting resumes when review for the same deck is opened again. Leaving asks for confirmation; ratings already saved stay saved
- Deleting a deck or a card can be undone from a snackbar, which puts it back at the original index with its cards or review records
- Leaving the session summary with the system back control or the app bar back button returns to deck detail, with the deck list still behind it when review was opened from that deck. Undo last rating still returns only to the last card, with the answer revealed
- On deck detail, swiping a card deletes it immediately and offers the same undo snackbar as the confirmed delete on the card form. Undo restores the card and its review records at the original index. The swipe follows system Reduce Motion
- The card form shows a live preview and character counts. Deck name and description show character counts. Validation stays in domain code
- Stats (due today, reviews, Monday-start week, retention) and a `go_router` deep link at `/decks/:id`
- SharedPreferences for the library and theme mode. Three sample decks ship on first launch and can be deleted
- Unit and widget tests, and a path-filtered GitHub Actions workflow. No golden tests
- Deck search by name or description, All decks and Due today filters, and sorting by date added, name, or most due first. The search, filter, and sort are kept in Riverpod while a deck or Stats is open. No match shows its own message with Show all decks
- Swiping a deck on the deck list deletes it with undo, using the same snackbar and restore as the confirmed delete
- The deck and card forms ask before leaving with unsaved changes. A new form focuses its first field, Next on the deck name moves to the description, and a failed save focuses the first invalid field
- A sitting in progress follows its deck: a deleted card leaves the queue with its ratings in that sitting, and a restored or newly added due card joins the end. A deleted deck keeps its sitting for undo
- About five screens. Out of scope: accounts, shared decks, AI-generated cards. Screenshots stay in the February pass

## Phase 3 — FieldNotes (15 Dec 2026 – 4 Jan 2027)

Offline-first learning journal. Pillar: local database and persistence. The window is longer because it overlaps the late-December holidays.

**Status:** Started 17 December 2026. The core landed that day: a Drift (SQLite) database behind a repository, notes with tags, pin, and soft delete with undo, SQLite FTS5 full-text search with highlighted results, tag browsing, renaming, and deletion, and Settings with a persisted theme mode and storage counts. The schema uses stable ids, created and updated timestamps, and soft-delete tombstones so sync could be added later without a rewrite. A 21 December 2026 polish added a real v1 → v2 migration with a monotonic revision on notes and tags and list indexes, Recently Deleted with restore and permanent purge, and a persisted note sort order. A 24 December 2026 polish added journal backups with restore under Settings → Backup, unsaved editor draft recovery, and a v2 → v3 migration that adds a `note_drafts` table. A 28 December 2026 polish added persisted recent searches with a v3 → v4 migration, an FTS5 index rebuild under Settings → Storage, and Copy as Markdown in the note editor. A 31 December 2026 polish added local note version history with a v4 → v5 migration that adds a `note_versions` table, and Version history in the editor of an existing note, where an earlier version can be read and restored. The phase stays in progress through 4 January 2027. Screenshots remain for the February polish pass.

- Notes with tags and full-text search
- Drift (SQLite) behind a repository, local database as the source of truth
- Architecture that could accept sync later without a rewrite
- Schema version 2 (21 December 2026): `revision` on notes and tags, indexes on `notes(deleted_at, pinned, updated_at)` and `note_tags(tag_id, deleted_at)`, and a migration test from a real v1 database
- Recently Deleted under Settings → Storage: restore a tombstone, delete one note forever, or empty the trash, each permanent action confirmed
- Note list sort kept in SharedPreferences across restarts, defaulting to recently edited
- Journal backups (24 December 2026) under Settings → Backup: versioned JSON snapshots in a `backups` folder, listed newest first, restore after confirmation in one transaction with the FTS5 index rebuilt and invalid files refused without changing data, delete after confirmation
- Unsaved draft recovery (24 December 2026): the editor saves in-progress writing after a short pause and when the app is paused, and offers "Restore unsaved draft?" with Restore / Discard when reopened
- Schema version 3 (24 December 2026): `note_drafts` table, v2 → v3 migration, and a migration test from a real v2 database
- Recent searches (28 December 2026): queries recorded on submit or when a hit is opened, listed on an empty Search screen, with per-item delete and Clear
- Schema version 4 (28 December 2026): `recent_searches` table, v3 → v4 migration, and a migration test from a real v3 database
- Settings → Storage shows the schema version and can rebuild the FTS5 index from live notes and tags
- Copy as Markdown in the note editor, using a domain formatter for title, tags, and body
- Version history (31 December 2026): before an edit changes a note's title, body, tags, or pin, the previous content is saved, keeping the newest 20 versions per note; restoring a version first keeps the current content, so the restore can be undone; versions are included in backups and removed when a note is deleted forever
- Schema version 5 (31 December 2026): `note_versions` table with an index on `(note_id, saved_at)`, v4 → v5 migration, and a migration test from a real v4 database
- Version history screens under the editor (`/notes/:noteId/history` and `/notes/:noteId/history/:versionId`), with restore behind a confirmation
- About five screens. Out of scope: cloud sync, collaboration, a full rich-text suite

## Phase 4 — EdPath (5–18 Jan 2027)

College and career explorer. Pillar: networking, APIs, and caching.

- Search and filter, detail pages, saved list, compare
- Dio with caching, timeouts, retries, and loading / empty / error / offline UI
- A public education API, or a curated local dataset if API access gets in the way
- About five screens. Out of scope: real applications, accounts, payments

## Phase 5 — SessionBoard (19 Jan – 1 Feb 2027)

Counseling scheduler. Pillar: notifications, calendar, and device features.

- Calendar of sessions, with create and edit flows
- Reminder notifications and time-zone-aware scheduling
- ICS export or a write to the device calendar
- About five screens. Out of scope: a booking marketplace, video calls, payments

## Phase 6 — Polish (2–15 Feb 2027)

- Screenshots and short demo clips
- README architecture notes per app
- Visual consistency pass across the five apps
- Interview talking points brought up to date

## Phase 7 — Buffer (16–28 Feb 2027)

Held for leftover bugs, a late API change, or a cut that needs a replacement screen.

## If a window slips

Cut a screen or a stretch feature before borrowing days from the next app. Record the change here and in the root README status table.

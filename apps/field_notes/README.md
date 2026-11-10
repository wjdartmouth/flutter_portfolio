# FieldNotes

An offline-first learning journal.

| | |
|--|--|
| **Pillar** | Local database and persistence |
| **Window** | 15 December 2026 – 4 January 2027 |
| **Package** | `field_notes` |
| **Status** | Not started (folder reserved 10 November 2026) |
| **Adds** | Drift (SQLite) and a repository layer |
| **Screens** | About five: note list, editor, search, tags, settings |

## In scope

- Offline-first notes with tags and full-text search
- Local database as the source of truth, behind a Drift repository
- Architecture that could accept sync later without a rewrite

## Out of scope

- Cloud sync, collaboration, and a full rich-text suite

## Run

```bash
cd apps/field_notes
flutter pub get
flutter run
```

This folder will hold a standard Flutter project once Phase work for this app begins.

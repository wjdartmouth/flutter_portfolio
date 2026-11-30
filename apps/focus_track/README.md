# FocusTrack

A habit and study tracker.

| | |
|--|--|
| **Pillar** | Polished UI, theming, and animation |
| **Window** | 10–30 November 2026 |
| **Package** | `focus_track` |
| **Org** | `com.jianwang.portfolio` |
| **Status** | Core complete (10 November 2026); motion polish (12 November 2026); edit preview, themed loading, and week transitions (16 November 2026); theme picker, look specimen, theme motion, and habit heroes (19 November 2026); habit reorder, swipe-to-delete undo, and a tappable history grid (23 November 2026); detail-delete undo and a week-aligned four-week history grid (26 November 2026); distinct not-started and upcoming history-grid states, a Not started legend swatch, and Monday–Sunday weekday headers (30 November 2026). Phase complete on 30 November 2026 — screenshots still in the February polish pass |
| **Adds** | `flutter_animate`, custom motion, and a distinctive theme |
| **Screens** | Today (habit list), habit detail, weekly progress, settings, and a real empty state |

FocusTrack is the first of five portfolio apps. It is built to look considered in an interview: typography and color, motion that means something, and a feature-first structure you can walk through without apologizing for a default Material seed.

## In scope

- Daily habit list with streaks and a satisfying check-off animation
- Weekly progress visualization and a focused typography and color system
- Light and dark Material 3 themes, list transitions, and basic accessibility
- Local persistence so check-offs survive a restart (`shared_preferences`)
- Sample study habits seeded on first launch

## Out of scope

- Accounts, cloud sync, and social or sharing features
- Drift / a local database (that is FieldNotes)

## What it shows in an interview

- **Theme.** An explicit ink-and-paper ColorScheme and bundled Fraunces + Figtree type, not `ColorScheme.fromSeed(Colors.deepPurple)`. Light is warm paper; dark is ink. Settings uses miniature paper-and-ink previews to pin system, light, or dark, and a typography specimen shows the type and accent colors. Theme changes animate, unless Reduce Motion is on.
- **Motion.** Checking off a habit fills a custom toggle, draws the check as a growing stroke, and releases a short spark burst. The today ring animates as completions change, and a soft halo plays when every habit is done. The today list staggers in on first load; detail routes fade and slide via `go_router`, and the habit icon and name hero from the list into the detail header. Reordering a habit slides the rows into place, a swipe reveals an ink error backdrop before the row leaves, and a history cell fills or empties when a day is corrected. Days before the habit existed and days still ahead use different fills, with Monday–Sunday labels above the columns. Deleting from habit detail confirms first, then shows the same undo snackbar as a swipe after returning to the previous screen. Paging weeks on This week slides the chart and habit rows. Loading uses a paper-and-ink skeleton instead of a generic spinner, and the create/edit form shows a live preview of the habit card. Theme changes cross-fade. All of this follows the system Reduce Motion setting: the same actions still commit, just without the motion.
- **Navigation and structure.** A `StatefulShellRoute` keeps Today / This week / Settings, with detail and edit pushed on the root navigator. On Today, a drag handle reorders habits and a horizontal swipe deletes one, with undo putting it back in place. Delete on habit detail asks first, then returns to the previous screen with that same undo. Domain logic (streaks, weekly rates, eligibility, week alignment, and which history days can change) lives outside widgets.
- **State.** Riverpod `AsyncNotifier`s talk to a repository. The first launch seeds five study-flavored habits so the UI is immediately demo-ready.
- **Accessibility.** Semantic labels and checked state on the toggle, 48dp targets, contrast that does not rely on color alone (a check mark plus a streak badge), a spoken announcement and haptic when the day is fully complete, and Reduce Motion support so the UI still updates without animation.

## Screens

1. **Today** — weekday and date, a completion ring, habit cards with streaks, a check-off control, a drag handle to reorder, and swipe-to-delete with an Undo snackbar.
2. **Habit detail** — note, current and best streaks, a four-week Monday–Sunday history grid ending this Sunday, with weekday labels above the columns (tap a past day or today to correct a check-off; days before the habit existed are not started, and later days this week are upcoming), edit, and delete with an Undo snackbar after you confirm.
3. **This week** — Monday-aligned week, animated bars, and a per-habit row of day dots. Adjacent weeks can be paged, but you cannot walk past the current week.
4. **Settings** — visual system / light / dark previews, a typography and accent specimen, plus demo actions to remove all habits or restore the sample set.
5. **Empty state** — a custom empty mark and a call to add the first habit, shown when the list is empty (use **Remove all habits** in Settings to see it after the first launch).

You can also add and edit a habit (name, optional note, icon, and accent color), with a live preview of the habit card as those choices change.

## Run

Requires the current stable Flutter SDK (3.x), plus Xcode (iOS) or Android Studio / an emulator (Android). Web is also generated for local preview.

```bash
cd apps/focus_track
flutter pub get
flutter run
```

```bash
flutter analyze
flutter test
```

Check-offs and the selected theme are stored on device. There is no account and no network requirement after the app is installed.

## Architecture

```
lib/
  app/           # bootstrap, router, theme, providers
  features/
    habits/      # list, detail, edit, domain, persistence
    progress/    # weekly visualization
    settings/    # appearance and demo data
  shared/        # calendar helpers and visual mappings
```

Streaks stay current if today or yesterday is complete, then count consecutive calendar days backward. A habit is only eligible on or after the day it was created, and a history cell can be toggled only on an eligible day that is not in the future. Persistence is a JSON list in `shared_preferences`; list order is the habit order. It stays deliberately light so this app can stay about UI.

## Current status

Core app, unit and widget tests, and light and dark golden tests for the empty state, habit card, habit preview, weekly bars, theme mode picker, typography specimen, and the week-aligned four-week history grid are in place. Motion now includes an animated today ring, a drawn check stroke, a day-complete celebration, week paging transitions, themed loading skeletons, a live edit preview, habit heroes into detail, animated theme changes, reorder and swipe motion, a tappable history cell, detail-delete undo, and Reduce Motion support. The 10–30 November phase is complete as of 30 November 2026, including distinct not-started and upcoming history-grid states, a Not started legend swatch, and Monday–Sunday weekday headers. Device screenshots still land under `docs/screenshots/focus_track/` during the February polish pass.

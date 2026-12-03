# Recall

Spaced-repetition flashcards.

| | |
|--|--|
| **Pillar** | State management, navigation, and forms |
| **Window** | 1–14 December 2026 |
| **Package** | `recall` |
| **Status** | Core started 3 December 2026. Decks, cards, review, summary, and stats are in. The phase is still open for later passes in this window. |
| **Adds** | Riverpod for the library and the review sitting, `go_router` including `/decks/:id`, and validated deck and card forms |
| **Screens** | Five: deck list, deck detail with the card editor, review, session summary, stats. Theme is a compact control on Decks and Stats, not a sixth screen. |

## Run

```bash
cd apps/recall
flutter pub get
flutter run
```

Requires the current stable Flutter SDK. The first launch seeds three decks (Flutter foundations, SM-2 in one sitting, Office Japanese). Delete them from a deck's app bar; an empty library stays empty.

```bash
flutter analyze --no-fatal-infos
flutter test
```

## Architecture

```
lib/
  app/            # RecallApp, go_router, Material 3 theme
  features/
    library/      # decks, cards, validation, SharedPreferences repository
    review/       # SM-2 and the in-memory sitting
    stats/        # counts derived from the library
    settings/     # theme mode only, persisted beside the library
  shared/
```

Widgets send intents to Riverpod notifiers. Scheduling, validation, and stats live in domain code. `SharedPreferencesLibraryRepository` is the only place that reads or writes the plugin. Tests use `InMemoryLibraryRepository`.

Typography and spacing match FocusTrack (Fraunces and Figtree, 20px cards, 48px controls). The accent is indigo and persimmon instead of FocusTrack's teal and gold. Theme mode follows the system, with an explicit light or dark choice, and theme changes respect Reduce Motion.

Routes:

| Path | Screen |
|------|--------|
| `/` | Deck list |
| `/stats` | Stats |
| `/decks/new`, `/decks/:id/edit` | Deck form |
| `/decks/:id` | Deck detail. This is the deep link. |
| `/decks/:id/cards/new`, `/decks/:id/cards/:cardId` | Card form |
| `/decks/:id/review` | Review sitting |
| `/decks/:id/review/summary` | Session summary |

## SM-2, in short

Day-sized SuperMemo 2. Again = 1, Hard = 3, Good = 4, Easy = 5.

Ease starts at 2.5, is stored to two decimal places, and never drops below 1.3:

```
ease' = ease + (0.1 - (5 - q) * (0.08 + (5 - q) * 0.02))
```

Good leaves ease unchanged. Easy adds 0.10. Hard subtracts 0.14. Again subtracts 0.54.

The interval uses the ease from before that update:

- a miss resets the success streak and sets the interval to 1 day
- the first success is 1 day
- the second success is 6 days
- later successes are `round(interval * ease)`, at least 1 day

The saved due day is today plus that interval. The first Again in a sitting also puts the card at the back of the queue so it is seen once more. A second Again does not. The schedule that is saved is the one from the last rating.

## Out of scope

Accounts, shared decks, AI-generated cards, and Drift. Screenshots wait for the February polish pass.

## Tests

Unit tests cover SM-2, the review sitting (including the one-time Again requeue), form validation, stats, and the seeded SharedPreferences library. Widget tests cover the empty deck list, creating a deck and a card with field errors that clear, deleting a deck, a review through the summary, a `/decks/:id` deep link, and loading and error states. There are no golden tests.

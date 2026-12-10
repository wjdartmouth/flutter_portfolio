# Recall

Spaced-repetition flashcards.

| | |
|--|--|
| **Pillar** | State management, navigation, and forms |
| **Window** | 1–14 December 2026 |
| **Package** | `recall` |
| **Status** | Core started 3 December 2026. A 7 December 2026 polish added undo for the last rating, resume for an in-progress sitting, undo for deck and card deletion, and a live card preview. A 10 December 2026 polish sends summary back navigation to deck detail and adds swipe-to-delete on the card list. The phase is still open through 14 December. |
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

Undo reverses that latest rating. The card returns to the front of the queue with the answer still showing, and its schedule goes back to the value from before the rating. Undoing a first Again also removes the requeue. Undoing a second Again leaves the requeue mark in place. The same undo is on the session summary: it restores the sitting and returns to the review screen instead of starting a new one.

The session summary's system back control and app bar back button leave both the summary and the finished review, and land on deck detail. When review was opened from that deck, the deck list stays behind it. That path does not open the summary again. Undo last rating still pops only the summary. Opening review again, including a link straight to `/decks/:id/review`, starts a fresh sitting once the current one is complete, so it does not sit on a waiting placeholder. If that finished review is still the route on screen, it offers View summary and Back to deck.

Leaving a review mid-sitting keeps that sitting in memory. Opening review for the same deck again resumes it. A fresh sitting starts only when there is no sitting, the sitting is for another deck, or the sitting is already complete. Rebuilding the review route does not replace a finished sitting that undo can still restore. A short confirm explains that ratings already given are saved.

## Out of scope

Accounts, shared decks, AI-generated cards, and Drift. Screenshots wait for the February polish pass.

## Tests

Unit tests cover SM-2, the review sitting (including the one-time Again requeue and undo of a first Again, a second Again, a pass, and an empty sitting), form validation, stats, revert of a saved rating, restore of a deleted deck or card at its old index, and the seeded SharedPreferences library. Widget tests cover the empty deck list, creating a deck and a card with field errors that clear, deleting a deck, undoing a deck or card delete from the snackbar, swiping a card away and restoring it in place, a review through the summary, undoing a rating in the sitting and from the summary, leaving the summary with the back button for deck detail, resuming a sitting after leaving, the card form preview and character counts, a `/decks/:id` deep link, and loading and error states. There are no golden tests.

Deleting a deck asks for confirmation, then shows a snackbar with Undo. Deleting a card from its form asks for confirmation too. Swiping a card on deck detail deletes it immediately, with the same "Card deleted." snackbar and Undo. Cancel on a confirmed delete leaves the library as it was. Undo puts the deck (and its cards and review records) or the card (and its records) back at the original index. The swipe follows system Reduce Motion. The card form shows a compact preview of the front and back while typing, with a placeholder when a side is blank, plus used and remaining counts against the 500-character limit. The deck form shows the same kind of count for the name and description.

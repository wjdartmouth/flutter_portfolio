# Recall

Spaced-repetition flashcards.

| | |
|--|--|
| **Pillar** | State management, navigation, and forms |
| **Window** | 1–14 December 2026 |
| **Package** | `recall` |
| **Status** | Core started 3 December 2026. A 7 December 2026 polish added undo for the last rating, resume for an in-progress sitting, undo for deck and card deletion, and a live card preview. A 10 December 2026 polish sends summary back navigation to deck detail and adds swipe-to-delete on the card list. A 14 December 2026 pass adds deck search, filter, and sort kept in Riverpod, swipe-to-delete for decks on the deck list, an unsaved-changes guard with better keyboard focus on the forms, and a sitting that follows cards added or deleted in its deck. The phase is complete on 14 December 2026. FieldNotes starts 15 December 2026. Screenshots wait for the February polish pass. |
| **Adds** | Riverpod for the library and the review sitting, `go_router` including `/decks/:id`, and validated deck and card forms |
| **Screens** | Five: deck list, deck detail with the card editor, review, session summary, stats. Theme is a compact control on Decks and Stats, not a sixth screen. |

## Run

```bash
cd apps/recall
flutter pub get
flutter run
```

Requires the current stable Flutter SDK. The first launch seeds three decks (Flutter foundations, SM-2 in one sitting, Office Japanese). Delete them from a deck's app bar, or swipe a deck left on the deck list; an empty library stays empty.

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

Unit tests cover SM-2, the review sitting (including the one-time Again requeue and undo of a first Again, a second Again, a pass, and an empty sitting), form validation, stats, revert of a saved rating, restore of a deleted deck or card at its old index, and the seeded SharedPreferences library. Widget tests cover the empty deck list, creating a deck and a card with field errors that clear, deleting a deck, undoing a deck or card delete from the snackbar, swiping a card away and restoring it in place, a review through the summary, undoing a rating in the sitting and from the summary, leaving the summary with the back button for deck detail, resuming a sitting after leaving, the card form preview and character counts, a `/decks/:id` deep link, and loading and error states. Added on 14 December 2026: unit tests for deck search, filter, and sort and for reconciling a sitting with its deck; notifier tests for a sitting that follows deleted, restored, and added cards; widget tests for search, filter, sort, and the kept browser state, swiping a deck away with undo, the unsaved-changes prompt on both forms, and a resumed sitting after a card was deleted. There are no golden tests.

## Deck list, forms, and sittings (14 December 2026)

The deck list has a search field, All decks and Due today chips, and a sort menu with Date added, Name, and Most due first. Search matches a deck name or description, ignoring case. The search, filter, and sort live in a Riverpod notifier, and a derived provider applies them, so they stay put while a deck is open or the Stats tab is shown. When nothing matches, the list explains why and offers Show all decks, which is separate from the empty library state. Swiping a deck left on the deck list deletes it right away and shows the same "{name} deleted." snackbar with Undo as the confirmed delete. Undo puts the deck, its cards, and its review records back at the original index. Screen readers get a Delete action on each deck, and the swipe follows system Reduce Motion.

The deck and card forms ask "Discard changes?" before the system back gesture or the app bar back button leaves a form with edits that were not saved. Keep editing stays on the form; Discard leaves. A form that was not changed, or was typed back to its original text, leaves without asking. Saving and deleting leave without asking. A new deck or card form focuses its first field. On the deck form, the keyboard's Next moves from the name to the description. A failed save moves focus to the first field with an error.

A sitting in progress follows its deck. A card deleted from the deck, including by swipe, leaves the queue, and its ratings in that sitting go with it, so undo of a rating cannot bring back a missing card. Undoing the card delete, or adding a new due card to the deck, puts that card at the end of the queue. If the current card is removed, the next card starts with its answer hidden. A deleted deck keeps its sitting as it was, so undoing the deck delete restores the sitting too. A finished sitting is not changed.

Deleting a deck asks for confirmation, then shows a snackbar with Undo. Deleting a card from its form asks for confirmation too. Swiping a card on deck detail deletes it immediately, with the same "Card deleted." snackbar and Undo. Cancel on a confirmed delete leaves the library as it was. Undo puts the deck (and its cards and review records) or the card (and its records) back at the original index. The swipe follows system Reduce Motion. The card form shows a compact preview of the front and back while typing, with a placeholder when a side is blank, plus used and remaining counts against the 500-character limit. The deck form shows the same kind of count for the name and description.

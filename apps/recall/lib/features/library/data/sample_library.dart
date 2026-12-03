import '../domain/deck.dart';
import '../domain/flashcard.dart';
import '../domain/library_snapshot.dart';
import '../domain/schedule.dart';

/// Stable ids so a deep link such as `/decks/deck_flutter` is predictable
/// on a fresh install, until the user deletes the deck.
const String sampleFlutterDeckId = 'deck_flutter';
const String sampleSm2DeckId = 'deck_sm2';
const String sampleJapaneseDeckId = 'deck_japanese';

/// Three small decks, every card due on [now], so the first launch can be
/// reviewed immediately. The user can delete them.
LibrarySnapshot buildSampleLibrary({DateTime? now}) {
  final DateTime created = now ?? DateTime.now();
  final DateTime due = created;

  Flashcard card({
    required String id,
    required String deckId,
    required String front,
    required String back,
  }) {
    return Flashcard(
      id: id,
      deckId: deckId,
      front: front,
      back: back,
      createdAt: created,
      schedule: Schedule.fresh(due),
    );
  }

  return LibrarySnapshot(
    decks: <Deck>[
      Deck(
        id: sampleFlutterDeckId,
        name: 'Flutter foundations',
        description: 'A few ideas worth being able to say out loud.',
        createdAt: created,
      ),
      Deck(
        id: sampleSm2DeckId,
        name: 'SM-2 in one sitting',
        description: 'The schedule this app actually uses.',
        createdAt: created.add(const Duration(seconds: 1)),
      ),
      Deck(
        id: sampleJapaneseDeckId,
        name: 'Office Japanese',
        description: 'Short phrases for a first week at work.',
        createdAt: created.add(const Duration(seconds: 2)),
      ),
    ],
    cards: <Flashcard>[
      card(
        id: 'card_flutter_build',
        deckId: sampleFlutterDeckId,
        front: 'What does a StatelessWidget build method return?',
        back: 'A widget tree for this build. It should not store mutable state.',
      ),
      card(
        id: 'card_flutter_key',
        deckId: sampleFlutterDeckId,
        front: 'When should you use a Key?',
        back:
            'When Flutter must match a widget to the same element across rebuilds, such as reordering a list.',
      ),
      card(
        id: 'card_flutter_const',
        deckId: sampleFlutterDeckId,
        front: 'What does a const widget buy you?',
        back:
            'It is canonicalized, and a parent rebuild can skip it when the configuration is the same.',
      ),
      card(
        id: 'card_flutter_state',
        deckId: sampleFlutterDeckId,
        front: 'Where does Recall keep its state?',
        back:
            'In Riverpod notifiers. Widgets watch state and send intents. They do not schedule reviews.',
      ),
      card(
        id: 'card_sm2_again',
        deckId: sampleSm2DeckId,
        front: 'What does Again do?',
        back:
            'It resets the success streak, sets the interval to 1 day, lowers ease, and shows the card once more this sitting.',
      ),
      card(
        id: 'card_sm2_intervals',
        deckId: sampleSm2DeckId,
        front: 'What are the first two successful intervals?',
        back:
            '1 day, then 6 days. After that the interval is the previous interval times the ease factor.',
      ),
      card(
        id: 'card_sm2_ease',
        deckId: sampleSm2DeckId,
        front: 'What is the starting ease factor?',
        back:
            '2.5, and it never drops below 1.3. Easy raises it, Hard lowers it, and Good leaves it unchanged.',
      ),
      card(
        id: 'card_ja_morning',
        deckId: sampleJapaneseDeckId,
        front: 'おはようございます',
        back: 'Good morning. Polite.',
      ),
      card(
        id: 'card_ja_please',
        deckId: sampleJapaneseDeckId,
        front: 'よろしくお願いします',
        back: 'Please treat me well. Used when starting work with someone.',
      ),
      card(
        id: 'card_ja_check',
        deckId: sampleJapaneseDeckId,
        front: '確認します',
        back: 'I will check.',
      ),
      card(
        id: 'card_ja_thanks',
        deckId: sampleJapaneseDeckId,
        front: 'お疲れ様でした',
        back: 'Thank you for your work. Said when leaving, or after a task.',
      ),
    ],
  );
}

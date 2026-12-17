/// A sample note written on first launch.
class SampleNote {
  const SampleNote({
    required this.title,
    required this.body,
    required this.tags,
    required this.daysAgo,
    this.pinned = false,
  });

  final String title;
  final String body;
  final List<String> tags;
  final int daysAgo;
  final bool pinned;
}

/// Six journal entries about learning, seeded once. They can be deleted, and
/// an emptied journal stays empty.
const List<SampleNote> sampleNotes = <SampleNote>[
  SampleNote(
    title: 'How I take notes for a new topic',
    body:
        'Write the idea in my own words first, then check the source.\n\n'
        'One question per note helps search later: "why does X happen?" is '
        'easier to find than a copied heading.',
    tags: <String>['Study method', 'Writing'],
    daysAgo: 0,
    pinned: true,
  ),
  SampleNote(
    title: 'SQLite full-text search',
    body:
        'FTS5 keeps an inverted index of words. A MATCH query finds notes '
        'that contain every word, and a trailing * matches a prefix.\n\n'
        'highlight() and snippet() mark the words that matched, which is how '
        'the search screen shows where a hit came from.',
    tags: <String>['SQLite', 'Flutter'],
    daysAgo: 1,
  ),
  SampleNote(
    title: 'Offline-first, in one sentence',
    body:
        'The app reads and writes the local database, and the network is an '
        'optional sync step later. Nothing on screen waits for a connection.',
    tags: <String>['Architecture'],
    daysAgo: 2,
  ),
  SampleNote(
    title: '敬語: 尊敬語と謙譲語',
    body:
        '尊敬語 raises the other person (いらっしゃる, おっしゃる). '
        '謙譲語 lowers myself (伺う, 申す).\n\n'
        'Practice: rewrite three emails from work using both.',
    tags: <String>['Japanese', 'Business'],
    daysAgo: 3,
  ),
  SampleNote(
    title: 'Spaced repetition and journaling',
    body:
        'Review pulls an answer out of memory; journaling puts an idea into '
        'words. Doing both in a week made the Flutter layout rules stick.',
    tags: <String>['Study method', 'Flutter'],
    daysAgo: 5,
  ),
  SampleNote(
    title: 'Soft deletes and sync',
    body:
        'Deleting a note here stamps deleted_at instead of removing the row. '
        'A future sync can tell other devices the note is gone, which a '
        'missing row could not.',
    tags: <String>['Architecture', 'SQLite'],
    daysAgo: 8,
  ),
];

/// Monotonic ids for decks, cards, and review records.
class IdGenerator {
  int _n = 0;

  String next(String prefix) {
    _n += 1;
    return '${prefix}_$_n';
  }
}

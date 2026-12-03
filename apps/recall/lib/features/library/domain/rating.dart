/// A review button, mapped to an SM-2 quality score.
///
/// Again is a miss (quality below 3). Hard, Good, and Easy are passes.
enum Rating {
  again(1, 'Again'),
  hard(3, 'Hard'),
  good(4, 'Good'),
  easy(5, 'Easy');

  const Rating(this.quality, this.label);

  final int quality;
  final String label;

  bool get isSuccess => quality >= 3;

  static Rating fromName(String name) {
    for (final Rating rating in Rating.values) {
      if (rating.name == name) {
        return rating;
      }
    }
    throw FormatException('Unknown rating: $name');
  }
}

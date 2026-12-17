import 'dart:math';

/// Stable, globally unique ids for notes and tags.
///
/// Unlike a counter, a random id made on one device will not collide with an
/// id made on another, so rows can be merged later if sync is added.
class IdGenerator {
  IdGenerator([Random? random]) : _random = random ?? Random.secure();

  final Random _random;

  String next(String prefix) {
    final StringBuffer buffer = StringBuffer(prefix)..write('_');
    for (var i = 0; i < 16; i++) {
      buffer.write(_random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }
}

/// Pure, stateless, deterministic PRNG driven by `(seed, counter)`.
///
/// Uses 32-bit masked arithmetic (`_mul32`) so output is bit-for-bit identical
/// on Dart VM (64-bit ints) and Dart web/JS (53-bit double ints).
class SeededRng {
  const SeededRng._();

  /// Returns `(value, nextCounter)` where `value` is an unsigned 32-bit int.
  static (int value, int nextCounter) nextUint32(int seed, int counter) {
    if (counter < 0) {
      throw ArgumentError.value(counter, 'counter', 'Must be non-negative.');
    }
    var state = (seed ^ _mul32(counter + 1, 0x9E3779B9)) & 0xFFFFFFFF;
    state = (state + 0x6D2B79F5) & 0xFFFFFFFF;
    state = _mul32(state ^ (state >>> 15), state | 1);
    state = (state ^ (state + _mul32(state ^ (state >>> 7), state | 61))) &
        0xFFFFFFFF;
    final out = (state ^ (state >>> 14)) & 0xFFFFFFFF;
    return (out, counter + 1);
  }

  /// Returns `(value, nextCounter)` with `0 <= value < max`.
  static (int value, int nextCounter) nextInt(int seed, int counter, int max) {
    if (max <= 0) {
      throw ArgumentError.value(max, 'max', 'Must be > 0.');
    }
    final (raw, nextCounter) = nextUint32(seed, counter);
    return (raw % max, nextCounter);
  }

  /// Returns a deterministically Fisher-Yates shuffled copy of [items].
  static (List<T> shuffled, int nextCounter) shuffle<T>(
    int seed,
    int counter,
    List<T> items,
  ) {
    final copy = List<T>.of(items);
    var currentCounter = counter;
    for (var i = copy.length - 1; i > 0; i--) {
      final (j, nextC) = nextInt(seed, currentCounter, i + 1);
      currentCounter = nextC;
      final tmp = copy[i];
      copy[i] = copy[j];
      copy[j] = tmp;
    }
    return (List<T>.unmodifiable(copy), currentCounter);
  }

  /// Exact 32-bit unsigned multiplication safe for both VM and JS/Web.
  static int _mul32(int a, int b) {
    final a32 = a & 0xFFFFFFFF;
    final b32 = b & 0xFFFFFFFF;
    final aLo = a32 & 0xFFFF;
    final aHi = (a32 >>> 16) & 0xFFFF;
    final bLo = b32 & 0xFFFF;
    final bHi = (b32 >>> 16) & 0xFFFF;
    final lo = aLo * bLo;
    final mid = ((aHi * bLo + aLo * bHi) & 0xFFFF) << 16;
    return (lo + mid) & 0xFFFFFFFF;
  }
}

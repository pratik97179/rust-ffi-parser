/// SplitMix64. `dart:math` does not promise the same sequence in every SDK
/// version, so the benchmark carries its own generator.
class SplitMix64 {
  SplitMix64(this._state);

  int _state;

  int _next() {
    _state += 0x9e3779b97f4a7c15;
    var z = _state;
    z = (z ^ (z >>> 30)) * 0xbf58476d1ce4e5b9;
    z = (z ^ (z >>> 27)) * 0x94d049bb133111eb;
    return z ^ (z >>> 31);
  }

  /// A value from 0 up to, but not including, [limit].
  int below(int limit) => (_next() >>> 1) % limit;

  /// A value from [low] to [high], including both.
  int between(int low, int high) => low + below(high - low + 1);

  T pick<T>(List<T> values) => values[below(values.length)];
}

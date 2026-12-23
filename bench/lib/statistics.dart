import 'dart:math';

import 'random.dart';

/// How often the measured values are drawn again to find an interval.
const _draws = 2000;

/// The value below which the share [q] of [sorted] lies.
double quantile(List<double> sorted, double q) {
  final position = (sorted.length - 1) * q;
  final low = position.floor();
  final high = position.ceil();
  return sorted[low] + (sorted[high] - sorted[low]) * (position - low);
}

double median(Iterable<double> values) =>
    quantile(values.toList()..sort(), 0.5);

/// The middle 95% of a set of draws.
class Interval {
  Interval.of(Iterable<double> draws) : this._(draws.toList()..sort());

  Interval._(List<double> sorted)
    : low = quantile(sorted, 0.025),
      high = quantile(sorted, 0.975);

  final double low;
  final double high;

  bool contains(double value) => low <= value && value <= high;

  List<double> toJson() => [low, high];
}

/// One value for each launch of a cell, and what other launches might have
/// given.
class Estimate {
  /// [launches] holds the samples of each launch.
  ///
  /// The draws repeat the experiment on paper: they pick launches at random,
  /// then samples within each launch, both with replacement.
  factory Estimate(List<List<double>> launches, SplitMix64 random) {
    final sorted = [for (final samples in launches) samples.toList()..sort()];
    return Estimate._(median(sorted.map((samples) => quantile(samples, 0.5))), [
      for (var draw = 0; draw < _draws; draw++)
        median([
          for (var i = 0; i < sorted.length; i++)
            _resampledMedian(random.pick(sorted), random),
        ]),
    ]);
  }

  Estimate._(this.value, this.draws);

  /// The median of the medians of all launches.
  final double value;

  final List<double> draws;

  late final interval = Interval.of(draws);
}

/// The median of as many values as [sorted] holds, drawn with replacement.
///
/// A median depends only on its rank. The rank of the middle of `n` draws
/// follows a beta distribution, so one random number replaces `n` of them.
double _resampledMedian(List<double> sorted, SplitMix64 random) {
  final n = sorted.length;
  final middle = (n + 1) ~/ 2;
  final a = _gamma(middle, random);
  final b = _gamma(n - middle + 1, random);
  return sorted[min(n - 1, (a / (a + b) * n).floor())];
}

/// A random number from the gamma distribution with a whole-number [shape],
/// by the method of Marsaglia and Tsang.
double _gamma(int shape, SplitMix64 random) {
  final d = shape - 1 / 3;
  final c = 1 / sqrt(9 * d);
  while (true) {
    final x = sqrt(-2 * log(_uniform(random))) * cos(2 * pi * _uniform(random));
    final v = pow(1 + c * x, 3).toDouble();
    if (v > 0 && log(_uniform(random)) < x * x / 2 + d - d * v + d * log(v)) {
      return d * v;
    }
  }
}

/// Above 0, and at most 1.
double _uniform(SplitMix64 random) => (random.below(1 << 53) + 1) / (1 << 53);

/// How much larger one cell is than another.
class Ratio {
  Ratio(Estimate value, Estimate base)
    : value = value.value / base.value,
      draws = [for (var i = 0; i < _draws; i++) value.draws[i] / base.draws[i]];

  final double value;
  final List<double> draws;

  late final interval = Interval.of(draws);

  /// Whether the difference is certain and at least [threshold] in size.
  /// `0.1` stands for 10%.
  bool differsBy(double threshold) =>
      !interval.contains(1) &&
      (value >= 1 + threshold || value <= 1 / (1 + threshold));

  /// The largest difference from 1 that the interval allows.
  double get largestDifference =>
      max(max(interval.high, 1 / interval.low) - 1, 0);
}

/// Where one strategy overtakes another.
class Crossover {
  Crossover._(this.value, this.interval, this.share, {required this.confirmed});

  /// Document size in bytes.
  final double value;
  final Interval interval;

  /// The share of draws in which the two cross at all.
  final double share;

  /// Whether there is a meaningful difference on both sides.
  final bool confirmed;
}

/// Finds every size at which [ratios] pass 1. They are keyed by document size.
List<Crossover> findCrossovers(
  Map<int, Ratio> ratios, {
  required double threshold,
}) {
  final sizes = ratios.keys.toList()..sort();
  final x = [for (final size in sizes) log(size)];
  final found = _crossings(x, [for (final s in sizes) log(ratios[s]!.value)]);
  if (found.isEmpty) return const [];

  final drawn = [
    for (var draw = 0; draw < _draws; draw++)
      _crossings(x, [for (final s in sizes) log(ratios[s]!.draws[draw])]),
  ];
  // Beyond the neighbouring crossovers, the ratio has the same sign again.
  bool differs(double from, double to, bool above) => [
    for (final size in sizes)
      if (log(size) > from && log(size) < to) ratios[size]!,
  ].any((r) => r.differsBy(threshold) && (r.value > 1) == above);

  return [
    for (final (i, crossing) in found.indexed)
      () {
        final nearest = [
          for (final crossings in drawn)
            if (crossings.isNotEmpty)
              crossings.reduce(
                (a, b) =>
                    (a.at - crossing.at).abs() <= (b.at - crossing.at).abs()
                    ? a
                    : b,
              ),
        ];
        final before = i == 0 ? double.negativeInfinity : found[i - 1].at;
        final after = i == found.length - 1 ? double.infinity : found[i + 1].at;
        return Crossover._(
          exp(crossing.at),
          Interval.of(nearest.map((c) => exp(c.at))),
          nearest.length / _draws,
          confirmed:
              differs(before, crossing.at, !crossing.rises) &&
              differs(crossing.at, after, crossing.rises),
        );
      }(),
  ];
}

typedef _Crossing = ({double at, bool rises});

/// Where the line through the points passes 0.
List<_Crossing> _crossings(List<double> x, List<double> y) => [
  for (var i = 1; i < x.length; i++)
    if ((y[i - 1] < 0) != (y[i] < 0))
      (
        at: x[i - 1] + (x[i] - x[i - 1]) * y[i - 1] / (y[i - 1] - y[i]),
        rises: y[i] >= 0,
      ),
];

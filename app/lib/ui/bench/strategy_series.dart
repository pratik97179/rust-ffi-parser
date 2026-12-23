import '../../runs/strategy.dart';
import '../system/compositions/series.dart';
import '../system/foundations/tokens/tokens.dart';

extension StrategySeries on Strategy {
  Tone get tone => switch (this) {
    Strategy.dart => Tone.seriesFirst,
    Strategy.worker => Tone.seriesSecond,
    Strategy.rust => Tone.seriesThird,
  };

  Series get series => Series(letter: letter, name: label, tone: tone);
}

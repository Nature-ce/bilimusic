import 'package:bilimusic/feature/player/logic/utils/sleep_fade_curve.dart';
import 'package:flutter_test/flutter_test.dart';

const Duration _halfHour = Duration(minutes: 30);
const Duration _ninetyMinutes = Duration(minutes: 90);

double _gain(Duration total, Duration remaining) {
  return SleepFadeCurve.gainFor(total: total, remaining: remaining);
}

void main() {
  test('渐弱窗口 = 总时长 60%，且不超过 40 分钟', () {
    expect(SleepFadeCurve.windowFor(_halfHour), const Duration(minutes: 18));
    expect(
      SleepFadeCurve.windowFor(const Duration(minutes: 15)),
      const Duration(minutes: 9),
    );
    expect(
      SleepFadeCurve.windowFor(const Duration(minutes: 2)),
      const Duration(seconds: 72),
    );
    // 90 分钟 × 0.6 = 54 分钟，被 40 分钟上限截断。
    expect(SleepFadeCurve.windowFor(_ninetyMinutes), SleepFadeCurve.maxWindow);
  });

  test('窗口之外保持原始音量', () {
    // 30 分钟定时：前 12 分钟（剩余 ≥ 18 分钟）不降音量。
    expect(_gain(_halfHour, _halfHour), 1);
    expect(_gain(_halfHour, const Duration(minutes: 18)), 1);
    expect(_gain(_halfHour, const Duration(minutes: 17)), lessThan(1));
  });

  test('三个阶段的 dB 目标与边界一致', () {
    final Duration window = SleepFadeCurve.windowFor(_halfHour);

    Duration remainingAt(double progress) {
      return window -
          Duration(microseconds: (window.inMicroseconds * progress).round());
    }

    expect(_gain(_halfHour, remainingAt(0.0)), closeTo(1.0, 0.001));
    // 40% → −2 dB
    expect(_gain(_halfHour, remainingAt(0.40)), closeTo(0.7943, 0.005));
    // 75% → −7 dB
    expect(_gain(_halfHour, remainingAt(0.75)), closeTo(0.4467, 0.005));
    // 到点 → 静音
    expect(_gain(_halfHour, Duration.zero), 0);
    expect(_gain(_halfHour, const Duration(seconds: 1)), lessThan(0.01));
  });

  test('全程单调不增，没有回升', () {
    const int samples = 60;
    double previous = 1;
    for (int index = 0; index <= samples; index += 1) {
      final Duration total = _halfHour;
      // 从满额剩余时间一路走到 0：gain 应当单调不增。
      final Duration remaining = Duration(
        microseconds: (_halfHour.inMicroseconds * (samples - index) / samples)
            .round(),
      );
      final double gain = _gain(total, remaining);
      expect(gain, lessThanOrEqualTo(previous + 1e-9));
      previous = gain;
    }
  });

  test('长定时不会一开始就掉音量（窗口封顶生效）', () {
    // 90 分钟定时按 60% 是 54 分钟；封顶 40 分钟后，剩余 45 分钟时仍是原始音量。
    expect(_gain(_ninetyMinutes, const Duration(minutes: 45)), 1);
    expect(_gain(_ninetyMinutes, const Duration(minutes: 40)), 1);
    expect(_gain(_ninetyMinutes, const Duration(minutes: 39)), lessThan(1));
  });

  test('极短定时不做渐弱', () {
    const Duration tick = Duration(seconds: 5);
    // 10 秒定时窗口只有 6 秒，容不下 3 个节拍 → 不渐弱。
    expect(
      SleepFadeCurve.shouldFade(
        total: const Duration(seconds: 10),
        tickInterval: tick,
      ),
      isFalse,
    );
    expect(
      SleepFadeCurve.shouldFade(
        total: const Duration(seconds: 20),
        tickInterval: tick,
      ),
      isFalse,
    );
    // 25 秒起窗口 15 秒，正好 3 个节拍。
    expect(
      SleepFadeCurve.shouldFade(
        total: const Duration(seconds: 25),
        tickInterval: tick,
      ),
      isTrue,
    );
    expect(
      SleepFadeCurve.shouldFade(total: Duration.zero, tickInterval: tick),
      isFalse,
    );
  });
}

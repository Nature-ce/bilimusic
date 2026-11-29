import 'dart:math' as math;

/// 睡眠定时的渐弱曲线（纯时间函数，不依赖定时器，便于单测）。
///
/// 听感和「音量百分比」不是线性的：线性幅度 0.8 只有 −1.9 dB，几乎察觉不到。
/// 所以这里用 dB 线性分段，既温和又不会出现「感觉没变」的错觉：
///
/// ```
/// 渐弱窗口 W = min(总时长 × 0.6, 40 分钟)
///   0 ~ 40%   ：0 dB   → −2 dB    (1.000 → 0.794)
///   40% ~ 75% ：−2 dB  → −7 dB    (0.794 → 0.447)
///   75% ~ 100%：−7 dB  → −60 dB   (0.447 → 0.001)
/// ```
///
/// 返回的是「相对基准音量的比例」，调用方再乘上用户当前的音量基准。
class SleepFadeCurve {
  const SleepFadeCurve._();

  /// 渐弱窗口占定时总时长的比例。
  static const double windowFraction = 0.6;

  /// 渐弱窗口上限：长定时不会连续降音量超过这么久。
  static const Duration maxWindow = Duration(minutes: 40);

  /// 窗口内三个阶段的边界（占窗口的比例）。
  static const double firstStageEnd = 0.40;
  static const double secondStageEnd = 0.75;

  static const double firstStageEndDb = -2;
  static const double secondStageEndDb = -7;
  static const double fadeOutEndDb = -60;

  /// 窗口至少要容纳这么多个节拍才值得渐弱（极短定时直接到点暂停更自然）。
  static const int minimumTickCount = 3;

  /// 定时 [total] 对应的渐弱窗口长度。
  static Duration windowFor(Duration total) {
    if (total <= Duration.zero) {
      return Duration.zero;
    }
    final Duration byFraction = Duration(
      microseconds: (total.inMicroseconds * windowFraction).round(),
    );
    return byFraction > maxWindow ? maxWindow : byFraction;
  }

  /// [total] 定时在剩余 [remaining] 时的音量比例（0~1）。
  ///
  /// 剩余时间在窗口之外返回 1.0，即保持用户设置的音量。
  static double gainFor({
    required Duration total,
    required Duration remaining,
  }) {
    final Duration window = windowFor(total);
    if (window <= Duration.zero) {
      return 1;
    }
    if (remaining >= window) {
      return 1;
    }
    if (remaining <= Duration.zero) {
      return 0;
    }

    final double progress =
        ((window - remaining).inMicroseconds / window.inMicroseconds).clamp(
          0.0,
          1.0,
        );
    return math.pow(10, _dbAt(progress) / 20).toDouble();
  }

  /// 这个定时是否值得做渐弱。
  ///
  /// [tickInterval] 是控制器的推进节拍：窗口至少要容得下 [minimumTickCount] 个
  /// 节拍（默认节拍 5 秒 → 定时短于约 25 秒就不渐弱，直接到点暂停）。
  static bool shouldFade({
    required Duration total,
    required Duration tickInterval,
  }) {
    final Duration window = windowFor(total);
    if (window <= Duration.zero || tickInterval <= Duration.zero) {
      return false;
    }
    if (window < tickInterval * minimumTickCount) {
      return false;
    }
    // 窗口本身不能超过定时总长，否则一开局就在渐弱。
    return window < total;
  }

  static double _dbAt(double progress) {
    if (progress <= firstStageEnd) {
      return _lerpDb(0, firstStageEndDb, progress / firstStageEnd);
    }
    if (progress <= secondStageEnd) {
      return _lerpDb(
        firstStageEndDb,
        secondStageEndDb,
        (progress - firstStageEnd) / (secondStageEnd - firstStageEnd),
      );
    }
    return _lerpDb(
      secondStageEndDb,
      fadeOutEndDb,
      (progress - secondStageEnd) / (1 - secondStageEnd),
    );
  }

  static double _lerpDb(double from, double to, double t) {
    final double clamped = t.clamp(0.0, 1.0);
    return from + (to - from) * clamped;
  }
}

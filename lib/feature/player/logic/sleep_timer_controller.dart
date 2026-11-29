import 'dart:async';

import 'package:bilimusic/core/hive/hive_keys.dart';
import 'package:bilimusic/core/settings/app_settings_store.dart';
import 'package:bilimusic/feature/player/logic/player_controller.dart';
import 'package:bilimusic/feature/player/logic/utils/sleep_fade_curve.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'sleep_timer_controller.g.dart';

/// 渐弱推进的节拍：每 5 秒算一次目标音量。
///
/// 抽成 provider 是为了让测试用毫秒级节拍验证整条曲线。
@Riverpod(keepAlive: true)
Duration sleepTimerFadeTickInterval(Ref ref) => const Duration(seconds: 5);

class SleepTimerState {
  const SleepTimerState({
    required this.isActive,
    required this.expiresAt,
    required this.duration,
    this.isFadingOut = false,
  });

  const SleepTimerState.inactive()
    : this(isActive: false, expiresAt: null, duration: null);

  final bool isActive;
  final DateTime? expiresAt;
  final Duration? duration;

  /// 是否已经进入渐弱阶段。
  final bool isFadingOut;

  SleepTimerState copyWith({
    bool? isActive,
    DateTime? expiresAt,
    Duration? duration,
    bool? isFadingOut,
  }) {
    return SleepTimerState(
      isActive: isActive ?? this.isActive,
      expiresAt: expiresAt ?? this.expiresAt,
      duration: duration ?? this.duration,
      isFadingOut: isFadingOut ?? this.isFadingOut,
    );
  }
}

@Riverpod(keepAlive: true)
class SleepTimerController extends _$SleepTimerController {
  Timer? _timer;
  Timer? _fadeStartTimer;
  Timer? _fadeTicker;

  /// 渐弱曲线的时间基准。
  Duration? _fadeTotal;
  DateTime? _fadeExpiresAt;

  /// 用户基准音量：曲线最终音量 = 基准 × 曲线比例。
  double _fadeCeiling = 1;

  /// 上一次实际写进播放器的音量，用来判断「用户是不是手动调过音量」。
  double _lastAppliedVolume = 1;
  double _lastGain = 1;

  bool _isDisposed = false;
  bool _isExpiring = false;
  int _generation = 0;

  AppSettingsStore? _settingsCache;
  bool _settingsResolved = false;

  AppSettingsStore? get _settings {
    if (!_settingsResolved) {
      _settingsResolved = true;
      try {
        _settingsCache = ref.read(appSettingsStoreProvider);
      } on Object {
        _settingsCache = null;
      }
    }
    return _settingsCache;
  }

  @override
  SleepTimerState build() {
    ref.onDispose(() {
      _isDisposed = true;
      _generation += 1;
      _cancelTimers();
    });

    return _restoreState();
  }

  SleepTimerState _restoreState() {
    final int? expiresAtMs = _readEpoch(HiveKeys.sleepTimerExpiresAt);
    if (expiresAtMs == null) {
      return const SleepTimerState.inactive();
    }
    final DateTime expiresAt = DateTime.fromMillisecondsSinceEpoch(expiresAtMs);
    final Duration remaining = expiresAt.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      _clearPersisted();
      return const SleepTimerState.inactive();
    }
    final int? durationMs = _readEpoch(HiveKeys.sleepTimerDuration);
    final Duration duration = durationMs == null
        ? remaining
        : Duration(milliseconds: durationMs);
    _scheduleTimers(_generation, duration, expiresAt);
    return SleepTimerState(
      isActive: true,
      expiresAt: expiresAt,
      duration: duration,
    );
  }

  int? _readEpoch(String key) {
    final AppSettingsStore? settings = _settings;
    if (settings == null) {
      return null;
    }
    return int.tryParse(settings.readString(key, defaultValue: ''));
  }

  void _persist({required DateTime expiresAt, required Duration duration}) {
    final AppSettingsStore? settings = _settings;
    if (settings == null) {
      return;
    }
    unawaited(
      settings.writeString(
        HiveKeys.sleepTimerExpiresAt,
        expiresAt.millisecondsSinceEpoch.toString(),
      ),
    );
    unawaited(
      settings.writeString(
        HiveKeys.sleepTimerDuration,
        duration.inMilliseconds.toString(),
      ),
    );
  }

  void _clearPersisted() {
    final AppSettingsStore? settings = _settings;
    if (settings == null) {
      return;
    }
    unawaited(settings.remove(HiveKeys.sleepTimerExpiresAt));
    unawaited(settings.remove(HiveKeys.sleepTimerDuration));
  }

  /// 到点暂停的定时器 + 「进入渐弱窗口」的定时器。
  void _scheduleTimers(int generation, Duration duration, DateTime expiresAt) {
    _timer?.cancel();
    _fadeStartTimer?.cancel();
    _timer = Timer(duration, () => _onExpired(generation));

    final Duration tick = ref.read(sleepTimerFadeTickIntervalProvider);
    if (!SleepFadeCurve.shouldFade(total: duration, tickInterval: tick)) {
      return;
    }
    final Duration window = SleepFadeCurve.windowFor(duration);
    final Duration fadeDelay = duration - window;
    if (fadeDelay <= Duration.zero) {
      return;
    }
    _fadeStartTimer = Timer(
      fadeDelay,
      () => _startFade(generation, duration, expiresAt),
    );
  }

  void start(Duration duration) {
    _generation += 1;
    final int generation = _generation;

    _isExpiring = false;
    _stopFade(restoreVolume: true);

    final Duration effectiveDuration = duration.isNegative
        ? Duration.zero
        : duration;
    final DateTime expiresAt = DateTime.now().add(effectiveDuration);

    state = SleepTimerState(
      isActive: true,
      expiresAt: expiresAt,
      duration: effectiveDuration,
    );
    _persist(expiresAt: expiresAt, duration: effectiveDuration);
    _scheduleTimers(generation, effectiveDuration, expiresAt);
  }

  void cancel() {
    _generation += 1;
    _isExpiring = false;
    _stopFade(restoreVolume: true);
    _cancelTimers();
    state = const SleepTimerState.inactive();
    _clearPersisted();
  }

  Future<void> expireIfDue() async {
    final DateTime? expiresAt = state.expiresAt;
    if (_isExpiring ||
        !state.isActive ||
        expiresAt == null ||
        DateTime.now().isBefore(expiresAt)) {
      return;
    }

    _generation += 1;
    final int generation = _generation;
    _isExpiring = true;
    _cancelTimers();
    await _pauseAndClear(generation);
  }

  void _onExpired(int generation) {
    if (_isExpiring || generation != _generation) {
      return;
    }

    _isExpiring = true;
    _timer = null;
    if (_isDisposed) {
      return;
    }

    unawaited(_pauseAndClear(generation));
  }

  /// 进入渐弱窗口：以当前音量为基准，按曲线每 [tick] 推进一次。
  void _startFade(int generation, Duration total, DateTime expiresAt) {
    if (_isDisposed || _isExpiring || generation != _generation) {
      return;
    }
    final double ceiling = ref.read(playerControllerProvider).volume;
    if (ceiling <= 0.01) {
      // 本来就是静音，不需要渐弱。
      return;
    }

    _fadeTotal = total;
    _fadeExpiresAt = expiresAt;
    _fadeCeiling = ceiling;
    _lastAppliedVolume = ceiling;
    _lastGain = 1;

    if (state.isActive && !state.isFadingOut) {
      state = state.copyWith(isFadingOut: true);
    }

    final PlayerController player = ref.read(playerControllerProvider.notifier);
    final Duration tick = ref.read(sleepTimerFadeTickIntervalProvider);
    _fadeTicker = Timer.periodic(tick, (Timer timer) {
      if (_isDisposed || generation != _generation || _isExpiring) {
        timer.cancel();
        _fadeTicker = null;
        return;
      }
      _applyFadeTick(player);
    });
  }

  void _applyFadeTick(PlayerController player) {
    final Duration? total = _fadeTotal;
    final DateTime? expiresAt = _fadeExpiresAt;
    if (total == null || expiresAt == null) {
      return;
    }
    final Duration remaining = expiresAt.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      return;
    }

    // 用户手动调过音量 → 以新音量作为基准，不跟用户抢。
    final double current = ref.read(playerControllerProvider).volume;
    if ((current - _lastAppliedVolume).abs() > 0.02 && _lastGain > 0.001) {
      _fadeCeiling = (current / _lastGain).clamp(0.0, 1.0);
    }

    final double gain = SleepFadeCurve.gainFor(
      total: total,
      remaining: remaining,
    );
    _lastGain = gain;

    final double target = (_fadeCeiling * gain).clamp(0.0, 1.0);
    if ((target - _lastAppliedVolume).abs() < 0.005) {
      return;
    }
    _lastAppliedVolume = target;
    unawaited(player.applyTransientVolume(target));
  }

  /// 停掉渐弱流程；[restoreVolume] 为真时把音量恢复成渐弱前的基准值。
  void _stopFade({required bool restoreVolume}) {
    _fadeStartTimer?.cancel();
    _fadeStartTimer = null;
    _fadeTicker?.cancel();
    _fadeTicker = null;
    _fadeTotal = null;
    _fadeExpiresAt = null;
    if (restoreVolume) {
      unawaited(_restoreVolumeAfterFade());
    }
    if (state.isActive && state.isFadingOut) {
      state = state.copyWith(isFadingOut: false);
    }
  }

  Future<void> _restoreVolumeAfterFade() async {
    final double volume = _fadeCeiling;
    final bool wasFading = _lastGain < 0.999;
    _lastGain = 1;
    _lastAppliedVolume = volume;
    if (!wasFading || volume <= 0 || _isDisposed) {
      return;
    }
    try {
      await ref.read(playerControllerProvider.notifier).setVolume(volume);
    } on Object {
      // 恢复音量失败不影响关闭睡眠定时。
    }
  }

  void _cancelTimers() {
    _timer?.cancel();
    _timer = null;
    _fadeStartTimer?.cancel();
    _fadeStartTimer = null;
    _fadeTicker?.cancel();
    _fadeTicker = null;
  }

  Future<void> _pauseAndClear(int generation) async {
    _fadeStartTimer?.cancel();
    _fadeStartTimer = null;
    _fadeTicker?.cancel();
    _fadeTicker = null;
    try {
      await ref.read(playerControllerProvider.notifier).pause();
    } finally {
      await _restoreVolumeAfterFade();
      if (!_isDisposed && generation == _generation) {
        _isExpiring = false;
        state = const SleepTimerState.inactive();
        _clearPersisted();
      }
    }
  }
}

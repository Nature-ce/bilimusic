import 'dart:async';

import 'package:bilimusic/core/hive/hive_keys.dart';
import 'package:bilimusic/core/settings/app_settings_store.dart';
import 'package:bilimusic/feature/player/domain/player_state.dart';
import 'package:bilimusic/feature/player/logic/player_controller.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'sleep_timer_controller.g.dart';

/// 睡眠定时到点前的渐弱时长。
///
/// 抽成 provider 是为了让测试能用一个极短的时长验证渐弱与恢复。
@Riverpod(keepAlive: true)
Duration sleepTimerFadeDuration(Ref ref) => const Duration(seconds: 30);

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

  /// 是否正在做到点前的音量渐弱。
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
  /// 渐弱分多少步：固定 30 步，步长按渐弱时长均分（30 秒 → 每秒一步）。
  static const int _fadeSteps = 30;

  Timer? _timer;
  Timer? _fadeStartTimer;
  Timer? _fadeTicker;

  /// 渐弱开始时的音量，暂停后要恢复成它，否则下次播放是静音的。
  double? _volumeBeforeFade;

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
      _volumeBeforeFade = null;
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
    _scheduleTimers(_generation, remaining);
    return SleepTimerState(
      isActive: true,
      expiresAt: expiresAt,
      duration: durationMs == null
          ? remaining
          : Duration(milliseconds: durationMs),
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

  /// 到点暂停的定时器，以及「进入渐弱」的定时器。
  void _scheduleTimers(int generation, Duration duration) {
    _timer?.cancel();
    _fadeStartTimer?.cancel();
    _timer = Timer(duration, () => _onExpired(generation));

    final Duration fadeDelay = duration - ref.read(sleepTimerFadeDurationProvider);
    if (fadeDelay > Duration.zero) {
      _fadeStartTimer = Timer(fadeDelay, () => _startFade(generation));
    }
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
    _scheduleTimers(generation, effectiveDuration);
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

  /// 最后一段时长内把音量线性降到 0。
  void _startFade(int generation) {
    if (_isDisposed || _isExpiring || generation != _generation) {
      return;
    }
    final PlayerState playerState = ref.read(playerControllerProvider);
    final double startVolume = playerState.volume;
    if (startVolume <= 0.01) {
      // 本来就是静音，不需要渐弱。
      return;
    }

    final Duration fadeDuration = ref.read(sleepTimerFadeDurationProvider);
    final int stepMicros = fadeDuration.inMicroseconds ~/ _fadeSteps;
    final Duration step = Duration(
      microseconds: stepMicros <= 0 ? 1 : stepMicros,
    );

    _volumeBeforeFade = startVolume;
    if (state.isActive && !state.isFadingOut) {
      state = state.copyWith(isFadingOut: true);
    }

    final PlayerController player = ref.read(
      playerControllerProvider.notifier,
    );
    int tick = 0;
    _fadeTicker = Timer.periodic(step, (Timer timer) {
      if (_isDisposed || generation != _generation) {
        timer.cancel();
        _fadeTicker = null;
        return;
      }
      tick += 1;
      final double ratio = (1 - tick / _fadeSteps).clamp(0.0, 1.0);
      unawaited(player.setVolume(startVolume * ratio));
      if (tick >= _fadeSteps) {
        timer.cancel();
        _fadeTicker = null;
      }
    });
  }

  /// 停掉渐弱流程；[restoreVolume] 为真时把音量恢复成渐弱前的值。
  void _stopFade({required bool restoreVolume}) {
    _fadeStartTimer?.cancel();
    _fadeStartTimer = null;
    _fadeTicker?.cancel();
    _fadeTicker = null;
    if (restoreVolume) {
      unawaited(_restoreVolumeAfterFade());
    } else {
      _volumeBeforeFade = null;
    }
    if (state.isActive && state.isFadingOut) {
      state = state.copyWith(isFadingOut: false);
    }
  }

  Future<void> _restoreVolumeAfterFade() async {
    final double? volume = _volumeBeforeFade;
    _volumeBeforeFade = null;
    if (volume == null || volume <= 0 || _isDisposed) {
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

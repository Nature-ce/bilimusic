import 'dart:async';
import 'dart:io';

import 'package:bilimusic/core/hive/hive_keys.dart';
import 'package:bilimusic/core/settings/app_settings_store.dart';
import 'package:bilimusic/feature/player/domain/player_state.dart';
import 'package:bilimusic/feature/player/logic/player_controller.dart';
import 'package:bilimusic/feature/player/logic/sleep_timer_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

late Box<String> prefsBox;

void main() {
  late Directory tempDirectory;

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('sleep-timer-test-');
    Hive.init(tempDirectory.path);
    prefsBox = await Hive.openBox<String>('prefs');
  });

  tearDown(() async {
    await prefsBox.close();
    await Hive.deleteBoxFromDisk('prefs');
    await Hive.close();
    await tempDirectory.delete(recursive: true);
  });
  test('defaults to inactive state', () {
    final ProviderContainer container = _container();
    addTearDown(container.dispose);

    expect(
      container.read(sleepTimerControllerProvider),
      isA<SleepTimerState>()
          .having((SleepTimerState state) => state.isActive, 'isActive', false)
          .having(
            (SleepTimerState state) => state.expiresAt,
            'expiresAt',
            isNull,
          ),
    );
  });

  test('start sets active state with expiration time', () {
    final ProviderContainer container = _container();
    addTearDown(container.dispose);

    final DateTime before = DateTime.now();
    container
        .read(sleepTimerControllerProvider.notifier)
        .start(const Duration(seconds: 5));
    final DateTime after = DateTime.now();

    final SleepTimerState state = container.read(sleepTimerControllerProvider);

    expect(state.isActive, isTrue);
    expect(state.expiresAt, isNotNull);
    expect(
      state.expiresAt!.millisecondsSinceEpoch,
      inInclusiveRange(
        before.add(const Duration(seconds: 5)).millisecondsSinceEpoch,
        after.add(const Duration(seconds: 5)).millisecondsSinceEpoch,
      ),
    );
  });

  test('starting again replaces the old timer', () async {
    final ProviderContainer container = _container();
    addTearDown(container.dispose);

    final _FakePlayerController fakePlayer =
        container.read(playerControllerProvider.notifier)
            as _FakePlayerController;

    container
        .read(sleepTimerControllerProvider.notifier)
        .start(const Duration(milliseconds: 50));
    final DateTime? firstExpiry = container
        .read(sleepTimerControllerProvider)
        .expiresAt;

    await Future<void>.delayed(const Duration(milliseconds: 10));

    container
        .read(sleepTimerControllerProvider.notifier)
        .start(const Duration(milliseconds: 20));
    final SleepTimerState restartedState = container.read(
      sleepTimerControllerProvider,
    );

    expect(restartedState.isActive, isTrue);
    expect(restartedState.expiresAt, isNot(firstExpiry));

    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(fakePlayer.pauseCallCount, 1);
    expect(container.read(sleepTimerControllerProvider).isActive, isFalse);
  });

  test('cancel clears state and prevents expiration pause', () async {
    final ProviderContainer container = _container();
    addTearDown(container.dispose);

    final _FakePlayerController fakePlayer =
        container.read(playerControllerProvider.notifier)
            as _FakePlayerController;

    container
        .read(sleepTimerControllerProvider.notifier)
        .start(const Duration(milliseconds: 20));
    container.read(sleepTimerControllerProvider.notifier).cancel();

    expect(container.read(sleepTimerControllerProvider).isActive, isFalse);
    expect(container.read(sleepTimerControllerProvider).expiresAt, isNull);

    await Future<void>.delayed(const Duration(milliseconds: 40));

    expect(fakePlayer.pauseCallCount, 0);
  });

  test('expiration pauses exactly once and clears state', () async {
    final ProviderContainer container = _container();
    addTearDown(container.dispose);

    final _FakePlayerController fakePlayer =
        container.read(playerControllerProvider.notifier)
            as _FakePlayerController;

    container
        .read(sleepTimerControllerProvider.notifier)
        .start(const Duration(milliseconds: 1));

    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(fakePlayer.pauseCallCount, 1);
    expect(container.read(sleepTimerControllerProvider).isActive, isFalse);
    expect(container.read(sleepTimerControllerProvider).expiresAt, isNull);
  });

  test(
    'old expiry completion does not clear replacement timer state',
    () async {
      final ProviderContainer container = _container();
      addTearDown(container.dispose);

      final _FakePlayerController fakePlayer =
          container.read(playerControllerProvider.notifier)
              as _FakePlayerController;
      fakePlayer.autoCompletePause = false;

      container
          .read(sleepTimerControllerProvider.notifier)
          .start(Duration.zero);

      await fakePlayer.waitForPauseCall(1);

      expect(container.read(sleepTimerControllerProvider).isActive, isTrue);

      container
          .read(sleepTimerControllerProvider.notifier)
          .start(const Duration(seconds: 1));
      final DateTime? replacementExpiry = container
          .read(sleepTimerControllerProvider)
          .expiresAt;

      fakePlayer.completeNextPause();
      await Future<void>.delayed(Duration.zero);

      final SleepTimerState stateAfterOldCompletion = container.read(
        sleepTimerControllerProvider,
      );

      expect(fakePlayer.pauseCallCount, 1);
      expect(stateAfterOldCompletion.isActive, isTrue);
      expect(stateAfterOldCompletion.expiresAt, replacementExpiry);
    },
  );

  test('zero or negative duration expires safely', () async {
    final ProviderContainer container = _container();
    addTearDown(container.dispose);

    final _FakePlayerController fakePlayer =
        container.read(playerControllerProvider.notifier)
            as _FakePlayerController;

    container
        .read(sleepTimerControllerProvider.notifier)
        .start(const Duration(milliseconds: -1));

    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(fakePlayer.pauseCallCount, 1);
    expect(container.read(sleepTimerControllerProvider).isActive, isFalse);
  });

  test('expireIfDue pauses once and clears an overdue timer', () async {
    final ProviderContainer container = _container();
    addTearDown(container.dispose);

    final _FakePlayerController fakePlayer =
        container.read(playerControllerProvider.notifier)
            as _FakePlayerController;

    container.read(sleepTimerControllerProvider.notifier).start(Duration.zero);

    await container.read(sleepTimerControllerProvider.notifier).expireIfDue();
    await Future<void>.delayed(Duration.zero);

    expect(fakePlayer.pauseCallCount, 1);
    expect(container.read(sleepTimerControllerProvider).isActive, isFalse);
  });

  test('expireIfDue does not duplicate an in-flight expiry pause', () async {
    final ProviderContainer container = _container();
    addTearDown(container.dispose);

    final _FakePlayerController fakePlayer =
        container.read(playerControllerProvider.notifier)
            as _FakePlayerController;
    fakePlayer.autoCompletePause = false;

    container.read(sleepTimerControllerProvider.notifier).start(Duration.zero);
    await fakePlayer.waitForPauseCall(1);

    await container.read(sleepTimerControllerProvider.notifier).expireIfDue();

    expect(fakePlayer.pauseCallCount, 1);

    fakePlayer.completeNextPause();
    await Future<void>.delayed(Duration.zero);

    expect(container.read(sleepTimerControllerProvider).isActive, isFalse);
  });

  test('dispose cancels timer and prevents callback', () async {
    final ProviderContainer container = _container();

    final _FakePlayerController fakePlayer =
        container.read(playerControllerProvider.notifier)
            as _FakePlayerController;

    container
        .read(sleepTimerControllerProvider.notifier)
        .start(const Duration(milliseconds: 30));

    container.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(fakePlayer.pauseCallCount, 0);
  });
  test('restores an active timer from persisted deadline', () async {
    final DateTime expiresAt = DateTime.now().add(const Duration(minutes: 10));
    await AppSettingsStore(prefsBox).writeString(
      HiveKeys.sleepTimerExpiresAt,
      expiresAt.millisecondsSinceEpoch.toString(),
    );
    await AppSettingsStore(prefsBox).writeString(
      HiveKeys.sleepTimerDuration,
      const Duration(minutes: 15).inMilliseconds.toString(),
    );
    final ProviderContainer container = _container();
    addTearDown(container.dispose);

    final SleepTimerState state = container.read(sleepTimerControllerProvider);

    expect(state.isActive, isTrue);
    expect(state.duration, const Duration(minutes: 15));
    expect(
      state.expiresAt?.millisecondsSinceEpoch,
      expiresAt.millisecondsSinceEpoch,
    );
  });

  test(
    'expired persisted deadline restores inactive and clears storage',
    () async {
      await AppSettingsStore(prefsBox).writeString(
        HiveKeys.sleepTimerExpiresAt,
        DateTime.now()
            .subtract(const Duration(minutes: 1))
            .millisecondsSinceEpoch
            .toString(),
      );
      final ProviderContainer container = _container();
      addTearDown(container.dispose);

      expect(container.read(sleepTimerControllerProvider).isActive, isFalse);
      expect(prefsBox.get(HiveKeys.sleepTimerExpiresAt), isNull);
    },
  );

  test('start persists deadline and cancel clears it', () async {
    final ProviderContainer container = _container();
    addTearDown(container.dispose);

    container
        .read(sleepTimerControllerProvider.notifier)
        .start(const Duration(minutes: 15));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(prefsBox.get(HiveKeys.sleepTimerExpiresAt), isNotNull);

    container.read(sleepTimerControllerProvider.notifier).cancel();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(prefsBox.get(HiveKeys.sleepTimerExpiresAt), isNull);
  });

  test('极短定时不做渐弱，到点直接暂停', () async {
    final ProviderContainer container = _container();
    addTearDown(container.dispose);
    final _FakePlayerController fakePlayer = _fakePlayerOf(container);

    // 10 秒定时：窗口 6 秒 < 10 秒下限，不做渐弱。
    container
        .read(sleepTimerControllerProvider.notifier)
        .start(const Duration(seconds: 10));
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(fakePlayer.transientVolumeCalls, isEmpty);
    expect(container.read(sleepTimerControllerProvider).isFadingOut, isFalse);
  });

  test('进入渐弱窗口后音量按曲线下降，暂停后恢复基准音量', () async {
    final ProviderContainer container = _container(
      fadeTick: const Duration(milliseconds: 20),
    );
    addTearDown(container.dispose);
    final _FakePlayerController fakePlayer = _fakePlayerOf(container);

    // 600ms 定时 → 窗口 360ms → 第 240ms 开始渐弱。
    container
        .read(sleepTimerControllerProvider.notifier)
        .start(const Duration(milliseconds: 600));

    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(container.read(sleepTimerControllerProvider).isFadingOut, isTrue);
    final double early = fakePlayer.transientVolumeCalls.last;
    expect(early, lessThan(1.0));
    expect(early, greaterThan(0.7)); // 阶段一很温和

    await Future<void>.delayed(const Duration(milliseconds: 200));
    final double middle = fakePlayer.transientVolumeCalls.last;
    expect(middle, lessThan(early));

    await Future<void>.delayed(const Duration(milliseconds: 130));
    final double late = fakePlayer.transientVolumeCalls.last;
    expect(late, lessThan(middle));
    expect(late, lessThan(0.2));

    await Future<void>.delayed(const Duration(milliseconds: 120));

    expect(fakePlayer.pauseCallCount, 1);
    expect(container.read(sleepTimerControllerProvider).isActive, isFalse);
    // 恢复基准音量，且用的是会落盘的 setVolume。
    expect(fakePlayer.volumeCalls.last, 1.0);

    // 渐弱全程单调不增。
    final List<double> calls = fakePlayer.transientVolumeCalls;
    for (int index = 1; index < calls.length; index += 1) {
      expect(calls[index], lessThanOrEqualTo(calls[index - 1]));
    }
  });

  test('渐弱过程中取消定时会立即恢复音量', () async {
    final ProviderContainer container = _container(
      fadeTick: const Duration(milliseconds: 20),
    );
    addTearDown(container.dispose);
    final _FakePlayerController fakePlayer = _fakePlayerOf(container);

    container
        .read(sleepTimerControllerProvider.notifier)
        .start(const Duration(milliseconds: 600));
    await Future<void>.delayed(const Duration(milliseconds: 350));
    expect(container.read(sleepTimerControllerProvider).isFadingOut, isTrue);
    expect(fakePlayer.transientVolumeCalls.last, lessThan(1.0));

    container.read(sleepTimerControllerProvider.notifier).cancel();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(container.read(sleepTimerControllerProvider).isFadingOut, isFalse);
    expect(fakePlayer.volumeCalls.last, 1.0);

    final int callsAfterCancel = fakePlayer.transientVolumeCalls.length;
    await Future<void>.delayed(const Duration(milliseconds: 320));
    expect(fakePlayer.pauseCallCount, 0);
    expect(fakePlayer.transientVolumeCalls.length, callsAfterCancel);
  });

  test('渐弱中手动调音量：以新音量为基准，不跟用户抢', () async {
    final ProviderContainer container = _container(
      fadeTick: const Duration(milliseconds: 20),
    );
    addTearDown(container.dispose);
    final _FakePlayerController fakePlayer = _fakePlayerOf(container);

    container
        .read(sleepTimerControllerProvider.notifier)
        .start(const Duration(milliseconds: 600));
    await Future<void>.delayed(const Duration(milliseconds: 330));

    // 模拟用户手动把音量调到 50%。
    await fakePlayer.setVolume(0.5);
    final int callsBeforeUserChange = fakePlayer.transientVolumeCalls.length;
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(
      fakePlayer.transientVolumeCalls.length,
      greaterThan(callsBeforeUserChange),
    );
    // 新基准 0.5，曲线上此刻仍接近 1，所以音量应停在 0.5 附近而不是被拉回 1.0。
    expect(fakePlayer.transientVolumeCalls.last, lessThan(0.6));
    expect(fakePlayer.transientVolumeCalls.last, greaterThan(0.2));
  });

  test('后台过期（expireIfDue）不渐弱，直接暂停', () async {
    final ProviderContainer container = _container(
      fadeTick: const Duration(milliseconds: 20),
    );
    addTearDown(container.dispose);
    final _FakePlayerController fakePlayer = _fakePlayerOf(container);

    container.read(sleepTimerControllerProvider.notifier).start(Duration.zero);
    await container.read(sleepTimerControllerProvider.notifier).expireIfDue();
    await Future<void>.delayed(Duration.zero);

    expect(fakePlayer.pauseCallCount, 1);
    expect(fakePlayer.transientVolumeCalls, isEmpty);
  });
}

_FakePlayerController _fakePlayerOf(ProviderContainer container) {
  return container.read(playerControllerProvider.notifier)
      as _FakePlayerController;
}

ProviderContainer _container({Duration? fadeTick}) {
  return ProviderContainer(
    overrides: [
      playerControllerProvider.overrideWith(_FakePlayerController.new),
      appSettingsStoreProvider.overrideWithValue(AppSettingsStore(prefsBox)),
      if (fadeTick != null)
        sleepTimerFadeTickIntervalProvider.overrideWithValue(fadeTick),
    ],
  );
}

class _FakePlayerController extends PlayerController {
  int pauseCallCount = 0;
  bool autoCompletePause = true;
  final List<double> volumeCalls = <double>[];
  final List<double> transientVolumeCalls = <double>[];
  final List<Completer<void>> _pauseCompleters = <Completer<void>>[];

  @override
  PlayerState build() {
    return const PlayerState();
  }

  @override
  Future<void> setVolume(double volume) async {
    volumeCalls.add(volume);
    state = state.copyWith(volume: volume);
  }

  @override
  Future<void> applyTransientVolume(double volume) async {
    transientVolumeCalls.add(volume);
    state = state.copyWith(volume: volume);
  }

  @override
  Future<void> pause() async {
    pauseCallCount += 1;
    final Completer<void> completer = Completer<void>();
    _pauseCompleters.add(completer);
    if (autoCompletePause) {
      completer.complete();
    }
    await completer.future;
  }

  Future<void> waitForPauseCall(int expectedCount) async {
    while (pauseCallCount < expectedCount) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  void completeNextPause() {
    final Completer<void> completer = _pauseCompleters.removeAt(0);
    completer.complete();
  }
}

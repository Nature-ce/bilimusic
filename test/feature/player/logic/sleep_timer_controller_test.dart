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

  test('剩余时长不足渐弱时长时不做渐弱，到点直接暂停', () async {
    final ProviderContainer container = _container();
    addTearDown(container.dispose);
    final _FakePlayerController fakePlayer = _fakePlayerOf(container);

    container
        .read(sleepTimerControllerProvider.notifier)
        .start(const Duration(milliseconds: 120));

    await Future<void>.delayed(const Duration(milliseconds: 220));

    expect(fakePlayer.pauseCallCount, 1);
    expect(fakePlayer.volumeCalls, isEmpty);
    expect(container.read(sleepTimerControllerProvider).isActive, isFalse);
  });

  test('到点前音量逐步降为 0，暂停后恢复原音量', () async {
    final ProviderContainer container = _container(
      fadeDuration: const Duration(milliseconds: 90),
    );
    addTearDown(container.dispose);
    final _FakePlayerController fakePlayer = _fakePlayerOf(container);

    container
        .read(sleepTimerControllerProvider.notifier)
        .start(const Duration(milliseconds: 300));

    // 总时长 300ms、渐弱 90ms → 210ms 开始渐弱，300ms 到点暂停。
    await Future<void>.delayed(const Duration(milliseconds: 250));
    // 渐弱已经开始，但还没到暂停时刻。
    expect(container.read(sleepTimerControllerProvider).isFadingOut, isTrue);
    expect(fakePlayer.volumeCalls, isNotEmpty);
    expect(fakePlayer.volumeCalls.last, lessThan(1.0));

    await Future<void>.delayed(const Duration(milliseconds: 250));

    expect(fakePlayer.pauseCallCount, 1);
    expect(container.read(sleepTimerControllerProvider).isActive, isFalse);
    // 渐弱过程至少写了两次音量，且最终回到起始音量。
    expect(fakePlayer.volumeCalls.length, greaterThan(2));
    expect(fakePlayer.volumeCalls.last, 1.0);
    // 中间的音量应单调下降（最后一个是恢复值）。
    final List<double> fadeValues = fakePlayer.volumeCalls.sublist(
      0,
      fakePlayer.volumeCalls.length - 1,
    );
    for (int index = 1; index < fadeValues.length; index += 1) {
      expect(fadeValues[index], lessThanOrEqualTo(fadeValues[index - 1]));
    }
    expect(fadeValues.last, lessThan(0.1));
  });

  test('渐弱过程中取消定时会立即恢复音量', () async {
    final ProviderContainer container = _container(
      fadeDuration: const Duration(milliseconds: 200),
    );
    addTearDown(container.dispose);
    final _FakePlayerController fakePlayer = _fakePlayerOf(container);

    container
        .read(sleepTimerControllerProvider.notifier)
        .start(const Duration(milliseconds: 600));

    // 渐弱进行中（总时长 600ms，渐弱在 400ms 开始）。
    await Future<void>.delayed(const Duration(milliseconds: 480));
    expect(container.read(sleepTimerControllerProvider).isFadingOut, isTrue);
    expect(fakePlayer.volumeCalls.last, lessThan(1.0));

    container.read(sleepTimerControllerProvider.notifier).cancel();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(container.read(sleepTimerControllerProvider).isFadingOut, isFalse);
    expect(fakePlayer.volumeCalls.last, 1.0);

    // 取消之后不会再暂停，也不会继续改音量。
    final int volumeCallsAfterCancel = fakePlayer.volumeCalls.length;
    await Future<void>.delayed(const Duration(milliseconds: 260));
    expect(fakePlayer.pauseCallCount, 0);
    expect(fakePlayer.volumeCalls.length, volumeCallsAfterCancel);
  });

  test('后台过期（expireIfDue）不渐弱，直接暂停', () async {
    final ProviderContainer container = _container(
      fadeDuration: const Duration(milliseconds: 200),
    );
    addTearDown(container.dispose);
    final _FakePlayerController fakePlayer = _fakePlayerOf(container);

    container.read(sleepTimerControllerProvider.notifier).start(Duration.zero);
    await container.read(sleepTimerControllerProvider.notifier).expireIfDue();
    await Future<void>.delayed(Duration.zero);

    expect(fakePlayer.pauseCallCount, 1);
    expect(fakePlayer.volumeCalls, isEmpty);
  });
}

_FakePlayerController _fakePlayerOf(ProviderContainer container) {
  return container.read(playerControllerProvider.notifier)
      as _FakePlayerController;
}

ProviderContainer _container({Duration? fadeDuration}) {
  return ProviderContainer(
    overrides: [
      playerControllerProvider.overrideWith(_FakePlayerController.new),
      appSettingsStoreProvider.overrideWithValue(AppSettingsStore(prefsBox)),
      if (fadeDuration != null)
        sleepTimerFadeDurationProvider.overrideWithValue(fadeDuration),
    ],
  );
}

class _FakePlayerController extends PlayerController {
  int pauseCallCount = 0;
  bool autoCompletePause = true;
  final List<double> volumeCalls = <double>[];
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

import 'dart:async';

import 'package:bilimusic/core/app/app_foreground.dart';
import 'package:bilimusic/feature/player/domain/player_state.dart';
import 'package:bilimusic/feature/player/logic/player_controller.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'player_progress_provider.g.dart';

typedef PlayerProgressSnapshot = ({
  Duration position,
  Duration? duration,
  bool isReady,
});

bool _advancingOf(PlayerState state) {
  return state.isPlaying || state.isBuffering || state.isLoading;
}

/// 进度打点的三个前置条件：有人在看、应用在前台、播放确实在推进。
bool shouldRunProgressTicker(
  PlayerState state, {
  required bool hasListener,
  required bool isForeground,
}) {
  if (!hasListener || !isForeground) {
    return false;
  }
  return _advancingOf(state);
}

/// 播放进度流：只在「有人在看 + 前台 + 真的在推进」时才按 250ms 打点。
///
/// 暂停、切到别的页面、或者退出前台都会停掉定时器，避免在没人需要进度时
/// 仍然每秒唤醒主线程 4 次。暂停期间拖动进度会把新位置补推一次。
@Riverpod(keepAlive: true)
Stream<PlayerProgressSnapshot> playerProgress(Ref ref) {
  final StreamController<PlayerProgressSnapshot> controller =
      StreamController<PlayerProgressSnapshot>.broadcast(sync: true);
  Timer? timer;
  bool hasListener = true;
  bool syncScheduled = false;
  bool pendingIdleEmit = false;

  void emitCurrentSnapshot() {
    if (controller.isClosed) {
      return;
    }

    final PlayerState state = ref.read(playerControllerProvider);
    controller.add((
      position: state.position,
      duration: state.duration,
      isReady: state.isReady,
    ));
  }

  void stopTimer() {
    timer?.cancel();
    timer = null;
  }

  void syncTimer({bool emitIdle = false}) {
    final PlayerState state = ref.read(playerControllerProvider);
    final bool isForeground = ref.read(appForegroundProvider);
    final bool shouldTick = shouldRunProgressTicker(
      state,
      hasListener: hasListener,
      isForeground: isForeground,
    );

    if (!shouldTick) {
      if (timer != null) {
        stopTimer();
        emitCurrentSnapshot();
        return;
      }
      if (emitIdle && hasListener && isForeground) {
        emitCurrentSnapshot();
      }
      return;
    }

    if (timer != null) {
      return;
    }
    emitCurrentSnapshot();
    timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      emitCurrentSnapshot();
    });
  }

  // Riverpod 3 不允许在生命周期回调里使用 ref，统一推到微任务里同步。
  void scheduleSync({bool emitIdle = false}) {
    if (emitIdle) {
      pendingIdleEmit = true;
    }
    if (syncScheduled) {
      return;
    }
    syncScheduled = true;
    scheduleMicrotask(() {
      syncScheduled = false;
      final bool emitIdleNow = pendingIdleEmit;
      pendingIdleEmit = false;
      if (!ref.mounted) {
        return;
      }
      syncTimer(emitIdle: emitIdleNow);
    });
  }

  syncTimer();
  ref.listen<bool>(appForegroundProvider, (_, _) => scheduleSync());
  ref.listen<PlayerState>(playerControllerProvider, (
    PlayerState? previous,
    PlayerState next,
  ) {
    if (_advancingOf(previous ?? next) != _advancingOf(next)) {
      scheduleSync();
      return;
    }
    if (next.position != previous?.position) {
      scheduleSync(emitIdle: true);
    }
  });
  ref.onCancel(() {
    hasListener = false;
    stopTimer();
  });
  ref.onResume(() {
    hasListener = true;
    scheduleSync();
  });

  ref.onDispose(() {
    stopTimer();
    unawaited(controller.close());
  });

  return controller.stream;
}

// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'player_progress_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 播放进度流：只在「有人在看 + 前台 + 真的在推进」时才按 250ms 打点。
///
/// 暂停、切到别的页面、或者退出前台都会停掉定时器，避免在没人需要进度时
/// 仍然每秒唤醒主线程 4 次。暂停期间拖动进度会把新位置补推一次。

@ProviderFor(playerProgress)
final playerProgressProvider = PlayerProgressProvider._();

/// 播放进度流：只在「有人在看 + 前台 + 真的在推进」时才按 250ms 打点。
///
/// 暂停、切到别的页面、或者退出前台都会停掉定时器，避免在没人需要进度时
/// 仍然每秒唤醒主线程 4 次。暂停期间拖动进度会把新位置补推一次。

final class PlayerProgressProvider
    extends
        $FunctionalProvider<
          AsyncValue<PlayerProgressSnapshot>,
          PlayerProgressSnapshot,
          Stream<PlayerProgressSnapshot>
        >
    with
        $FutureModifier<PlayerProgressSnapshot>,
        $StreamProvider<PlayerProgressSnapshot> {
  /// 播放进度流：只在「有人在看 + 前台 + 真的在推进」时才按 250ms 打点。
  ///
  /// 暂停、切到别的页面、或者退出前台都会停掉定时器，避免在没人需要进度时
  /// 仍然每秒唤醒主线程 4 次。暂停期间拖动进度会把新位置补推一次。
  PlayerProgressProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'playerProgressProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$playerProgressHash();

  @$internal
  @override
  $StreamProviderElement<PlayerProgressSnapshot> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<PlayerProgressSnapshot> create(Ref ref) {
    return playerProgress(ref);
  }
}

String _$playerProgressHash() => r'420022140e0599e0edea782d9c79b84a2e09b148';

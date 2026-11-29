// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sleep_timer_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 渐弱推进的节拍：每 5 秒算一次目标音量。
///
/// 抽成 provider 是为了让测试用毫秒级节拍验证整条曲线。

@ProviderFor(sleepTimerFadeTickInterval)
final sleepTimerFadeTickIntervalProvider =
    SleepTimerFadeTickIntervalProvider._();

/// 渐弱推进的节拍：每 5 秒算一次目标音量。
///
/// 抽成 provider 是为了让测试用毫秒级节拍验证整条曲线。

final class SleepTimerFadeTickIntervalProvider
    extends $FunctionalProvider<Duration, Duration, Duration>
    with $Provider<Duration> {
  /// 渐弱推进的节拍：每 5 秒算一次目标音量。
  ///
  /// 抽成 provider 是为了让测试用毫秒级节拍验证整条曲线。
  SleepTimerFadeTickIntervalProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'sleepTimerFadeTickIntervalProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$sleepTimerFadeTickIntervalHash();

  @$internal
  @override
  $ProviderElement<Duration> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Duration create(Ref ref) {
    return sleepTimerFadeTickInterval(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Duration value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Duration>(value),
    );
  }
}

String _$sleepTimerFadeTickIntervalHash() =>
    r'4b42b4b1593be8b99c3ce65755968336b605301e';

@ProviderFor(SleepTimerController)
final sleepTimerControllerProvider = SleepTimerControllerProvider._();

final class SleepTimerControllerProvider
    extends $NotifierProvider<SleepTimerController, SleepTimerState> {
  SleepTimerControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'sleepTimerControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$sleepTimerControllerHash();

  @$internal
  @override
  SleepTimerController create() => SleepTimerController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SleepTimerState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SleepTimerState>(value),
    );
  }
}

String _$sleepTimerControllerHash() =>
    r'fe6c6254815406a332d6ad570cec729e9f5c5210';

abstract class _$SleepTimerController extends $Notifier<SleepTimerState> {
  SleepTimerState build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<SleepTimerState, SleepTimerState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SleepTimerState, SleepTimerState>,
              SleepTimerState,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

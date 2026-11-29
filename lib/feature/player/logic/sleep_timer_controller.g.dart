// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sleep_timer_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 睡眠定时到点前的渐弱时长。
///
/// 抽成 provider 是为了让测试能用一个极短的时长验证渐弱与恢复。

@ProviderFor(sleepTimerFadeDuration)
final sleepTimerFadeDurationProvider = SleepTimerFadeDurationProvider._();

/// 睡眠定时到点前的渐弱时长。
///
/// 抽成 provider 是为了让测试能用一个极短的时长验证渐弱与恢复。

final class SleepTimerFadeDurationProvider
    extends $FunctionalProvider<Duration, Duration, Duration>
    with $Provider<Duration> {
  /// 睡眠定时到点前的渐弱时长。
  ///
  /// 抽成 provider 是为了让测试能用一个极短的时长验证渐弱与恢复。
  SleepTimerFadeDurationProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'sleepTimerFadeDurationProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$sleepTimerFadeDurationHash();

  @$internal
  @override
  $ProviderElement<Duration> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Duration create(Ref ref) {
    return sleepTimerFadeDuration(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Duration value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Duration>(value),
    );
  }
}

String _$sleepTimerFadeDurationHash() =>
    r'f7480b672c1f1d45f2c42f22e6ef8877731dd675';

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
    r'abfc5629fe8dde7246c917ef11b863c46ad5a935';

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

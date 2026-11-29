import 'package:bilimusic/core/app/app_foreground.dart';
import 'package:bilimusic/feature/player/domain/player_state.dart';
import 'package:bilimusic/feature/player/logic/player_controller.dart';
import 'package:bilimusic/feature/player/logic/player_progress_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePlayerController extends PlayerController {
  @override
  PlayerState build() => const PlayerState(
    position: Duration(seconds: 1),
    duration: Duration(seconds: 30),
    isReady: true,
    isPlaying: true,
  );

  void setPlaying(bool value) => state = state.copyWith(isPlaying: value);

  void setPosition(Duration position) =>
      state = state.copyWith(position: position);
}

class _Recorder extends ConsumerStatefulWidget {
  const _Recorder({required this.sink});

  final List<Duration> sink;

  @override
  ConsumerState<_Recorder> createState() => _RecorderState();
}

class _RecorderState extends ConsumerState<_Recorder> {
  @override
  void initState() {
    super.initState();
    ref.listenManual<AsyncValue<PlayerProgressSnapshot>>(
      playerProgressProvider,
      (
        AsyncValue<PlayerProgressSnapshot>? previous,
        AsyncValue<PlayerProgressSnapshot> next,
      ) {
        final PlayerProgressSnapshot? value = next.asData?.value;
        if (value != null) {
          widget.sink.add(value.position);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _Harness {
  _Harness(this.tester) : positions = <Duration>[];

  final WidgetTester tester;
  final List<Duration> positions;

  Future<void> mount() async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          playerControllerProvider.overrideWith(_FakePlayerController.new),
        ],
        child: _Recorder(sink: positions),
      ),
    );
  }

  ProviderContainer get container =>
      ProviderScope.containerOf(tester.element(find.byType(_Recorder)));

  _FakePlayerController get player =>
      container.read(playerControllerProvider.notifier)
          as _FakePlayerController;

  Future<void> tick() => tester.pump(const Duration(milliseconds: 250));

  Future<void> settle() => tester.pump();
}

void main() {
  group('shouldRunProgressTicker', () {
    const PlayerState playing = PlayerState(isPlaying: true);
    const PlayerState idle = PlayerState();

    test('只有前台 + 有监听者 + 播放推进时成立', () {
      expect(
        shouldRunProgressTicker(playing, hasListener: true, isForeground: true),
        isTrue,
      );
      expect(
        shouldRunProgressTicker(
          playing,
          hasListener: false,
          isForeground: true,
        ),
        isFalse,
      );
      expect(
        shouldRunProgressTicker(
          playing,
          hasListener: true,
          isForeground: false,
        ),
        isFalse,
      );
      expect(
        shouldRunProgressTicker(idle, hasListener: true, isForeground: true),
        isFalse,
      );
    });

    test('缓冲与加载中也算在推进', () {
      expect(
        shouldRunProgressTicker(
          const PlayerState(isBuffering: true),
          hasListener: true,
          isForeground: true,
        ),
        isTrue,
      );
      expect(
        shouldRunProgressTicker(
          const PlayerState(isLoading: true),
          hasListener: true,
          isForeground: true,
        ),
        isTrue,
      );
    });
  });

  testWidgets('播放中位置变化要等到 250ms 打点才推到界面', (WidgetTester tester) async {
    final _Harness harness = _Harness(tester);
    await harness.mount();
    await harness.tick();
    harness.positions.clear();

    harness.player.setPosition(const Duration(seconds: 4));
    await harness.settle();
    expect(harness.positions, isEmpty, reason: '播放中由定时器统一打点，不在状态变化时立刻推');

    await harness.tick();
    expect(harness.positions.last, const Duration(seconds: 4));
  });

  testWidgets('暂停中位置变化立刻推到界面', (WidgetTester tester) async {
    final _Harness harness = _Harness(tester);
    await harness.mount();
    harness.player.setPlaying(false);
    await harness.settle();
    harness.positions.clear();

    harness.player.setPosition(const Duration(seconds: 9));
    await harness.settle();
    expect(harness.positions.last, const Duration(seconds: 9));
  });

  testWidgets('恢复播放后回到定时打点', (WidgetTester tester) async {
    final _Harness harness = _Harness(tester);
    await harness.mount();
    harness.player.setPlaying(false);
    await harness.settle();
    harness.player.setPlaying(true);
    await harness.settle();
    harness.positions.clear();

    harness.player.setPosition(const Duration(seconds: 6));
    await harness.settle();
    expect(harness.positions, isEmpty);

    await harness.tick();
    expect(harness.positions.last, const Duration(seconds: 6));
  });

  testWidgets('回到前台后恢复打点', (WidgetTester tester) async {
    final _Harness harness = _Harness(tester);
    await harness.mount();
    await harness.tick();

    harness.container.read(appForegroundProvider.notifier).update(false);
    await harness.settle();
    harness.positions.clear();

    harness.player.setPosition(const Duration(seconds: 7));
    await harness.settle();
    await harness.tick();
    expect(harness.positions, isEmpty, reason: '后台不应继续打点');

    harness.container.read(appForegroundProvider.notifier).update(true);
    await harness.settle();
    expect(harness.positions.last, const Duration(seconds: 7));
  });
}

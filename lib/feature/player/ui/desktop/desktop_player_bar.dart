import 'dart:math' as math;

import 'package:bilimusic/common/bm_icons.dart';
import 'package:bilimusic/common/components/badged_icon_button.dart';
import 'package:bilimusic/common/components/bar_icon_button.dart';
import 'package:bilimusic/common/components/cached_image.dart';
import 'package:bilimusic/common/components/desktop/volumn_attach.dart';
import 'package:bilimusic/common/components/glass_menu.dart';
import 'package:bilimusic/common/util/color_util.dart';
import 'package:bilimusic/common/util/platform_util.dart';
import 'package:bilimusic/core/theme/app_design.dart';
import 'package:bilimusic/core/theme/theme_colors.dart';
import 'package:bilimusic/feature/comment/domain/comment_target.dart';
import 'package:bilimusic/feature/favorites/logic/favorites_controller.dart';
import 'package:bilimusic/feature/favorites/logic/favorites_index.dart';
import 'package:bilimusic/feature/player/domain/audio_stream_info.dart';
import 'package:bilimusic/feature/player/domain/playable_item.dart';
import 'package:bilimusic/feature/player/domain/player_display_info.dart';
import 'package:bilimusic/feature/player/domain/player_playback_speed.dart';
import 'package:bilimusic/feature/player/domain/player_state.dart';
import 'package:bilimusic/feature/player/logic/display/player_display_provider.dart';
import 'package:bilimusic/feature/player/logic/lyrics/desktop_lyrics_controller.dart';
import 'package:bilimusic/feature/player/logic/player_controller.dart';
import 'package:bilimusic/feature/player/logic/sleep_timer_controller.dart';
import 'package:bilimusic/feature/player/logic/utils/player_ui_helpers.dart';
import 'package:bilimusic/feature/player/ui/components/player_chapter_selector.dart';
import 'package:bilimusic/feature/player/ui/components/player_part_selector.dart';
import 'package:bilimusic/feature/player/ui/components/player_queue_sheet.dart';
import 'package:bilimusic/feature/player/ui/desktop/components/play_pause_button.dart';
import 'package:bilimusic/feature/player/ui/desktop/components/quality_attach.dart';
import 'package:bilimusic/feature/player/ui/desktop/components/queue_mode_attach.dart';
import 'package:bilimusic/feature/player/ui/mini/mini_player_content.dart';
import 'package:bilimusic/feature/player/ui/sleep_timer_page.dart';
import 'package:bilimusic/router/util/player_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';

const double _barHeight = 76;
const double _coverSize = 56;
const double _actionSize = 32;
const double _playButtonSize = 40;
const double _speedWidth = 44;
const double _qualityWidth = 44;
const double _shortTimeLabelWidth = 40;
const double _longTimeLabelWidth = 52;
const double _metaLineHeight = 24;
const double _maxTitleTextWidth = 352;
const double _minTitleTextWidth = 130;
const double _minSliderWidth = 48;
const double _titleTextShare = 0.55;
const double _fullBreakpoint = 1100;
const double _compactBreakpoint = 820;

const double _leftChromeWidth =
    _coverSize + AppSpacing.md + AppSpacing.sm + _actionSize;
const double _transportWidth =
    _actionSize +
    AppSpacing.md +
    _actionSize +
    AppSpacing.sm +
    _playButtonSize +
    AppSpacing.sm +
    _actionSize;
const double _lyricsActionWidth = _actionSize + AppSpacing.xs;
const double _expandedActionsWidth =
    _lyricsActionWidth +
    _speedWidth +
    AppSpacing.xs +
    _actionSize +
    AppSpacing.xs +
    _qualityWidth +
    AppSpacing.xs +
    _actionSize +
    AppSpacing.xs +
    _actionSize;
const double _compactActionsWidth =
    _speedWidth +
    AppSpacing.xs +
    _qualityWidth +
    AppSpacing.xs +
    _actionSize +
    AppSpacing.xs +
    _actionSize;
const double _minimalActionsWidth =
    _speedWidth + AppSpacing.xs + _qualityWidth + AppSpacing.xs + _actionSize;
const double _volumeWidth = AppSpacing.sm + _actionSize;

enum _BarDensity { full, compact, minimal }

enum _MoreAction { toggleDesktopLyrics, openSleepTimer, openParts, openQueue }

_BarDensity _densityFor(double width) {
  if (width >= _fullBreakpoint) {
    return _BarDensity.full;
  }
  if (width >= _compactBreakpoint) {
    return _BarDensity.compact;
  }
  return _BarDensity.minimal;
}

double _reservedWidth({
  required _BarDensity density,
  required double timeLabelWidth,
}) {
  final double actionsWidth = switch (density) {
    _BarDensity.full =>
      _expandedActionsWidth -
          (PlatformUtil.isDesktopLyricsSupported ? 0 : _lyricsActionWidth),
    _BarDensity.compact => _compactActionsWidth,
    _BarDensity.minimal => _minimalActionsWidth,
  };
  return _transportWidth +
      actionsWidth +
      _volumeWidth +
      AppSpacing.sm * 3 +
      timeLabelWidth * 2 +
      AppSpacing.sm * 2;
}

class DesktopPlayerBar extends ConsumerWidget {
  const DesktopPlayerBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PlayerState state = ref.watch(playerControllerProvider);
    final PlayerDisplayInfo display = ref.watch(playerDisplayProvider);
    final PlayerController controller = ref.read(
      playerControllerProvider.notifier,
    );
    final PlayableItem? item = state.currentItem;
    final bool isFavorite = ref.watch(
      favoritesIndexProvider.select(
        (FavoritesIndex index) => item != null && index.isLiked(item),
      ),
    );
    final Duration total =
        state.duration ?? state.audioStream?.duration ?? Duration.zero;
    final double progress = total.inMilliseconds <= 0
        ? 0
        : (state.position.inMilliseconds / total.inMilliseconds).clamp(
            0.0,
            1.0,
          );
    final bool canTogglePlayback = state.hasQueue && !state.isLoading;
    final bool canGoPrevious = state.isReady && state.hasPrevious;
    final bool canGoNext =
        state.isReady &&
        (state.queueMode == PlayerQueueMode.singleRepeat || state.hasNext);
    final double timeLabelWidth =
        total.inHours > 0 || state.position.inHours > 0
        ? _longTimeLabelWidth
        : _shortTimeLabelWidth;

    return Container(
      height: _barHeight,
      decoration: BoxDecoration(
        color: appSurfaceContainerColor(context, alpha: 0.52),
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final _BarDensity density = _densityFor(constraints.maxWidth);
            final double reservedWidth = _reservedWidth(
              density: density,
              timeLabelWidth: timeLabelWidth,
            );
            final double flexibleWidth = math.max(
              0.0,
              constraints.maxWidth - reservedWidth,
            );

            return Row(
              children: <Widget>[
                SizedBox(
                  width: _leftChromeWidth + _titleTextWidth(flexibleWidth),
                  child: _TrackSection(
                    item: item,
                    display: display,
                    state: state,
                    isFavorite: isFavorite,
                    onFavoritePressed: item == null
                        ? null
                        : () {
                            ref
                                .read(favoritesControllerProvider.notifier)
                                .toggleLiked(item);
                          },
                    onCommentPressed: item == null || item.aid <= 0
                        ? null
                        : () {
                            context.push(
                              '/comments',
                              extra: CommentTarget.video(
                                aid: item.aid,
                                bvid: item.bvid,
                                title: item.title,
                                coverUrl: item.coverUrl,
                              ),
                            );
                          },
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                _TransportCluster(
                  state: state,
                  canGoPrevious: canGoPrevious,
                  canGoNext: canGoNext,
                  canTogglePlayback: canTogglePlayback,
                  onSelectQueueMode: controller.setQueueMode,
                  onPrevious: controller.skipToPrevious,
                  onTogglePlayback: controller.togglePlayback,
                  onNext: controller.skipToNext,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _ProgressSection(
                    state: state,
                    progress: progress,
                    total: total,
                    timeLabelWidth: timeLabelWidth,
                    onSeek: (double value) {
                      final Duration target = Duration(
                        milliseconds: (total.inMilliseconds * value).round(),
                      );
                      controller.seekFromProgressBar(target);
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                _ActionGroup(
                  density: density,
                  item: item,
                  state: state,
                  onOpenParts:
                      item == null ||
                          (state.availableParts.length < 2 &&
                              state.chapters.length < 2)
                      ? null
                      : () {
                          if (state.availableParts.length > 1) {
                            showDesktopPlayerPartSelectorPanel(
                              context: context,
                              parts: state.availableParts,
                              currentItem: item,
                              state: state,
                              controller: controller,
                            );
                            return;
                          }
                          showDesktopPlayerChapterSelectorPanel(
                            context: context,
                            chapters: state.chapters,
                            position: state.position,
                            isPlaying: state.isPlaying,
                            onSeek: controller.seek,
                          );
                        },
                  onOpenQueue: () => showDesktopPlayerQueuePanel(
                    context: context,
                    state: state,
                  ),
                  onSelectQuality: (int? qualityId) {
                    controller.switchCurrentAudioQuality(qualityId);
                  },
                ),
                const SizedBox(width: AppSpacing.sm),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: _actionSize,
                    minHeight: _actionSize,
                  ),
                  child: DesktopVolumnAttach(
                    enabled: state.hasQueue,
                    volume: state.volume,
                    onVolumeChanged: controller.setVolume,
                    onToggleMute: controller.toggleMute,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

double _titleTextWidth(double flexibleWidth) {
  final double availableWidth = math.max(0.0, flexibleWidth - _leftChromeWidth);
  if (availableWidth <= 0) {
    return 0;
  }
  final double preferredWidth = math.max(
    _minTitleTextWidth,
    math.min(availableWidth * _titleTextShare, _maxTitleTextWidth),
  );
  return math.min(
    preferredWidth,
    math.max(0.0, availableWidth - _minSliderWidth),
  );
}

class _TrackSection extends StatelessWidget {
  const _TrackSection({
    required this.item,
    required this.display,
    required this.state,
    required this.isFavorite,
    required this.onFavoritePressed,
    required this.onCommentPressed,
  });

  final PlayableItem? item;
  final PlayerDisplayInfo display;
  final PlayerState state;
  final bool isFavorite;
  final VoidCallback? onFavoritePressed;
  final VoidCallback? onCommentPressed;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String title = display.title ?? '未选择播放内容';
    final String subtitle = buildMiniPlayerSubtitle(
      state,
      displayArtist: display.artist,
    );

    return Row(
      children: <Widget>[
        _ArtworkButton(item: item, display: display),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Tooltip(
                message: title,
                waitDuration: const Duration(milliseconds: 600),
                child: Text(
                  title,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.listTitle(theme),
                ),
              ),
              SizedBox(
                height: _metaLineHeight,
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        subtitle,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.meta(theme),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    _CommentChip(
                      count: formatCommentBadgeCount(item?.replyCount),
                      onPressed: onCommentPressed,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        BarIconButton(
          onPressed: onFavoritePressed,
          icon: isFavorite
              ? Icons.favorite_rounded
              : Icons.favorite_border_rounded,
          iconSize: 20,
          width: _actionSize,
          height: _actionSize,
          isActive: isFavorite,
          activeColor: appFavoriteColor,
          tooltip: isFavorite ? '取消收藏' : '收藏',
        ),
      ],
    );
  }
}

class _CommentChip extends StatefulWidget {
  const _CommentChip({required this.count, required this.onPressed});

  final String? count;
  final VoidCallback? onPressed;

  @override
  State<_CommentChip> createState() => _CommentChipState();
}

class _CommentChipState extends State<_CommentChip> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isEnabled = widget.onPressed != null;
    final String? count = widget.count;
    final Color foreground = isEnabled
        ? appChipForegroundColor(context, selected: _isHovered)
        : colorScheme.onSurface.withValues(alpha: 0.38);

    return Tooltip(
      waitDuration: const Duration(milliseconds: 600),
      message: '评论',
      child: MouseRegion(
        cursor: isEnabled ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: isEnabled ? (_) => setState(() => _isHovered = true) : null,
        onExit: isEnabled ? (_) => setState(() => _isHovered = false) : null,
        child: GestureDetector(
          onTap: widget.onPressed,
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: _metaLineHeight - AppSpacing.xs / 2,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            decoration: BoxDecoration(
              color: appChipBackgroundColor(
                context,
                selected: isEnabled && _isHovered,
              ),
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.mode_comment_outlined, size: 13, color: foreground),
                if (count != null) ...<Widget>[
                  const SizedBox(width: 3),
                  Text(
                    count,
                    maxLines: 1,
                    style: AppTextStyles.meta(theme, fontSize: 11).copyWith(
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                      color: foreground,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ArtworkButton extends StatefulWidget {
  const _ArtworkButton({required this.item, required this.display});

  final PlayableItem? item;
  final PlayerDisplayInfo display;

  @override
  State<_ArtworkButton> createState() => _ArtworkButtonState();
}

class _ArtworkButtonState extends State<_ArtworkButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool isEnabled = widget.item != null;
    final BorderRadius borderRadius = BorderRadius.circular(AppRadius.sm);

    return MouseRegion(
      cursor: isEnabled ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: isEnabled ? (_) => setState(() => _isHovered = true) : null,
      onExit: isEnabled ? (_) => setState(() => _isHovered = false) : null,
      child: GestureDetector(
        onTap: isEnabled
            ? () => openPlayerPage(context, item: widget.item)
            : null,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: _coverSize,
          height: _coverSize,
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            color: colorScheme.surfaceContainerHigh,
          ),
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: borderRadius,
                  child: CommonCachedImage(
                    imageUrl: widget.display.coverUrl,
                    fit: BoxFit.cover,
                    fallbackIcon: Icons.music_note_rounded,
                    iconColor: colorScheme.onSurfaceVariant,
                    backgroundColor: colorScheme.surfaceContainerHigh,
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: _isHovered ? 1 : 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.4),
                        borderRadius: borderRadius,
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.open_in_full_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TransportCluster extends StatelessWidget {
  const _TransportCluster({
    required this.state,
    required this.canGoPrevious,
    required this.canGoNext,
    required this.canTogglePlayback,
    required this.onSelectQueueMode,
    required this.onPrevious,
    required this.onTogglePlayback,
    required this.onNext,
  });

  final PlayerState state;
  final bool canGoPrevious;
  final bool canGoNext;
  final bool canTogglePlayback;
  final ValueChanged<PlayerQueueMode> onSelectQueueMode;
  final VoidCallback onPrevious;
  final VoidCallback onTogglePlayback;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color playButtonColor = ColorUtil.getShade(colorScheme.primary, 400);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: _actionSize,
            minHeight: _actionSize,
          ),
          child: DesktopQueueModeAttach(
            enabled: state.hasQueue,
            mode: state.queueMode,
            onSelected: onSelectQueueMode,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        BarIconButton(
          onPressed: canGoPrevious ? onPrevious : null,
          icon: Icons.skip_previous_rounded,
          iconSize: 22,
          width: _actionSize,
          height: _actionSize,
          tooltip: '上一首',
        ),
        const SizedBox(width: AppSpacing.sm),
        DesktopPlayPauseButton(
          isPlaying: state.isPlaying,
          onPressed: canTogglePlayback ? onTogglePlayback : null,
          backgroundColor: playButtonColor,
          foregroundColor: onColorFor(playButtonColor),
        ),
        const SizedBox(width: AppSpacing.sm),
        BarIconButton(
          onPressed: canGoNext ? onNext : null,
          icon: Icons.skip_next_rounded,
          iconSize: 22,
          width: _actionSize,
          height: _actionSize,
          tooltip: '下一首',
        ),
      ],
    );
  }
}

class _ProgressSection extends StatelessWidget {
  const _ProgressSection({
    required this.state,
    required this.progress,
    required this.total,
    required this.timeLabelWidth,
    required this.onSeek,
  });

  final PlayerState state;
  final double progress;
  final Duration total;
  final double timeLabelWidth;
  final ValueChanged<double> onSeek;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final TextStyle timeStyle = AppTextStyles.meta(theme, fontSize: 11)
        .copyWith(
          fontWeight: FontWeight.w600,
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        );

    return Row(
      children: <Widget>[
        SizedBox(
          width: timeLabelWidth,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              formatPlayerDuration(state.position),
              maxLines: 1,
              style: timeStyle,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              activeTrackColor: colorScheme.primary,
              inactiveTrackColor: colorScheme.outlineVariant,
              thumbColor: colorScheme.primary,
              overlayColor: colorScheme.primary.withValues(alpha: 0.12),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
            ),
            child: Slider(
              value: progress,
              onChanged: total > Duration.zero && state.isReady ? onSeek : null,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        SizedBox(
          width: timeLabelWidth,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatPlayerDuration(total),
              maxLines: 1,
              style: timeStyle,
            ),
          ),
        ),
      ],
    );
  }
}

class _ActionGroup extends ConsumerWidget {
  const _ActionGroup({
    required this.density,
    required this.item,
    required this.state,
    required this.onOpenParts,
    required this.onOpenQueue,
    required this.onSelectQuality,
  });

  final _BarDensity density;
  final PlayableItem? item;
  final PlayerState state;
  final VoidCallback? onOpenParts;
  final VoidCallback onOpenQueue;
  final ValueChanged<int?> onSelectQuality;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<AudioQualityOption> qualities =
        state.audioStream?.availableQualities ?? const <AudioQualityOption>[];
    final bool isDesktopLyricsEnabled = PlatformUtil.isDesktopLyricsSupported
        ? ref.watch(desktopLyricsControllerProvider)
        : false;
    final bool isSleepTimerActive = ref.watch(
      sleepTimerControllerProvider.select(
        (SleepTimerState state) => state.isActive,
      ),
    );
    final bool isFullDensity = density == _BarDensity.full;
    final bool showQueueAction = density != _BarDensity.minimal;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (isFullDensity && PlatformUtil.isDesktopLyricsSupported) ...<Widget>[
          BarIconButton(
            onPressed: () =>
                ref.read(desktopLyricsControllerProvider.notifier).toggle(),
            icon: BmIcons.desktopLyrics,
            iconSize: 20,
            width: _actionSize,
            height: _actionSize,
            tooltip: isDesktopLyricsEnabled ? '关闭桌面歌词' : '开启桌面歌词',
            isActive: isDesktopLyricsEnabled,
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
        _PlaybackSpeedAttach(speed: state.speed),
        const SizedBox(width: AppSpacing.xs),
        if (isFullDensity) ...<Widget>[
          BarIconButton(
            onPressed: () => _openSleepTimer(context),
            icon: Icons.bedtime_outlined,
            iconSize: 20,
            width: _actionSize,
            height: _actionSize,
            tooltip: isSleepTimerActive ? '睡眠定时（进行中）' : '睡眠定时',
            isActive: isSleepTimerActive,
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
        ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: _actionSize,
            minHeight: _actionSize,
          ),
          child: DesktopQualityAttach(
            qualities: qualities,
            onSelected: onSelectQuality,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        if (isFullDensity) ...<Widget>[
          BadgedIconButton(
            noBadgeIcon: HugeIcon(
              icon: HugeIcons.strokeRoundedListVideo,
              size: 20,
            ),
            badgeIcon: const Icon(BmIcons.partListWithBadge, size: 24),
            badge: formatJumpBadge(
              item: item,
              chapters: state.chapters,
              position: state.position,
            ),
            onPressed: onOpenParts,
            tooltip: '选择分 P',
            size: _actionSize,
            iconSize: 22,
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
        if (showQueueAction)
          BarIconButton(
            onPressed: state.hasQueue ? onOpenQueue : null,
            icon: HugeIcon(icon: HugeIcons.strokeRoundedListMusic, size: 20),
            iconSize: 20,
            width: _actionSize,
            height: _actionSize,
            tooltip: '播放队列',
          ),
        if (!isFullDensity) ...<Widget>[
          const SizedBox(width: AppSpacing.xs),
          Builder(
            builder: (BuildContext menuContext) {
              return BarIconButton(
                onPressed: () => _showMoreMenu(
                  context: menuContext,
                  ref: ref,
                  isDesktopLyricsEnabled: isDesktopLyricsEnabled,
                  isSleepTimerActive: isSleepTimerActive,
                  onOpenParts: onOpenParts,
                  onOpenQueue: onOpenQueue,
                  includeQueueEntry: !showQueueAction,
                ),
                icon: Icons.more_horiz_rounded,
                iconSize: 20,
                width: _actionSize,
                height: _actionSize,
                tooltip: '更多',
              );
            },
          ),
        ],
      ],
    );
  }

  void _openSleepTimer(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => const SleepTimerPage(),
      ),
    );
  }

  Future<void> _showMoreMenu({
    required BuildContext context,
    required WidgetRef ref,
    required bool isDesktopLyricsEnabled,
    required bool isSleepTimerActive,
    required VoidCallback? onOpenParts,
    required VoidCallback onOpenQueue,
    required bool includeQueueEntry,
  }) async {
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    if (box == null) {
      return;
    }
    final Offset anchor = box.localToGlobal(
      Offset(box.size.width, box.size.height),
    );

    final _MoreAction? action = await showGlassMenu<_MoreAction>(
      context: context,
      globalPosition: anchor,
      entries: <GlassMenuEntry<_MoreAction>>[
        if (includeQueueEntry)
          const GlassMenuEntry<_MoreAction>(
            value: _MoreAction.openQueue,
            icon: Icons.queue_music_rounded,
            label: '播放队列',
          ),
        if (PlatformUtil.isDesktopLyricsSupported)
          GlassMenuEntry<_MoreAction>(
            value: _MoreAction.toggleDesktopLyrics,
            icon: BmIcons.desktopLyrics,
            label: isDesktopLyricsEnabled ? '关闭桌面歌词' : '开启桌面歌词',
          ),
        GlassMenuEntry<_MoreAction>(
          value: _MoreAction.openSleepTimer,
          icon: Icons.bedtime_outlined,
          label: isSleepTimerActive ? '睡眠定时（进行中）' : '睡眠定时',
        ),
        if (onOpenParts != null)
          GlassMenuEntry<_MoreAction>(
            value: _MoreAction.openParts,
            icon: BmIcons.partListWithBadge,
            label: '选择分 P',
          ),
      ],
    );

    if (action == null || !context.mounted) {
      return;
    }

    switch (action) {
      case _MoreAction.toggleDesktopLyrics:
        ref.read(desktopLyricsControllerProvider.notifier).toggle();
      case _MoreAction.openSleepTimer:
        _openSleepTimer(context);
      case _MoreAction.openParts:
        onOpenParts?.call();
      case _MoreAction.openQueue:
        onOpenQueue();
    }
  }
}

class _PlaybackSpeedAttach extends ConsumerWidget {
  const _PlaybackSpeedAttach({required this.speed});

  final double speed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    return PopupMenuButton<double>(
      tooltip: '播放倍速',
      initialValue: speed,
      onSelected: (double value) {
        ref.read(playerControllerProvider.notifier).setSpeed(value);
      },
      itemBuilder: (BuildContext context) => <PopupMenuEntry<double>>[
        for (final double value in kPlayerPlaybackSpeedPresets)
          PopupMenuItem<double>(
            value: value,
            child: Row(
              children: <Widget>[
                Icon(
                  value == speed ? Icons.check_rounded : Icons.speed_rounded,
                  size: 16,
                  color: value == speed
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Text(formatPlaybackSpeed(value)),
              ],
            ),
          ),
      ],
      child: SizedBox(
        width: _speedWidth,
        height: _actionSize,
        child: Center(
          child: Text(
            formatPlaybackSpeed(speed),
            maxLines: 1,
            style: AppTextStyles.meta(theme, fontSize: 12).copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

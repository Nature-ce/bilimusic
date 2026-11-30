import 'dart:math' as math;

import 'package:bilimusic/common/bm_icons.dart';
import 'package:bilimusic/common/components/badged_icon_button.dart';
import 'package:bilimusic/common/components/bar_icon_button.dart';
import 'package:bilimusic/common/components/cached_image.dart';
import 'package:bilimusic/common/components/desktop/desktop_side_panel.dart';
import 'package:bilimusic/common/components/desktop/volumn_attach.dart';
import 'package:bilimusic/common/components/glass_panel.dart';
import 'package:bilimusic/common/util/platform_util.dart';
import 'package:bilimusic/common/util/toast_util.dart';
import 'package:bilimusic/core/theme/app_design.dart';
import 'package:bilimusic/core/theme/theme_colors.dart';
import 'package:bilimusic/feature/comment/domain/comment_target.dart';
import 'package:bilimusic/feature/comment/ui/comment_page.dart';
import 'package:bilimusic/feature/favorites/logic/favorites_controller.dart';
import 'package:bilimusic/feature/favorites/ui/components/favorite_like_button.dart';
import 'package:bilimusic/feature/metadata/domain/metadata_state.dart';
import 'package:bilimusic/feature/metadata/logic/metadata_controller.dart';
import 'package:bilimusic/feature/metadata/ui/components/lyric_offset_sheet.dart';
import 'package:bilimusic/feature/metadata/ui/components/lyric_search_sheet.dart';
import 'package:bilimusic/feature/player/domain/audio_stream_info.dart';
import 'package:bilimusic/feature/player/domain/playable_item.dart';
import 'package:bilimusic/feature/player/domain/player_state.dart';
import 'package:bilimusic/feature/player/domain/player_subtitle_state.dart';
import 'package:bilimusic/feature/player/logic/lyrics/player_subtitle_controller.dart';
import 'package:bilimusic/feature/player/logic/lyrics/desktop_lyrics_controller.dart';
import 'package:bilimusic/feature/player/logic/lyrics/player_lyric_settings_logic.dart';
import 'package:bilimusic/feature/player/logic/player_controller.dart';
import 'package:bilimusic/feature/player/logic/display/player_cover_color_provider.dart';
import 'package:bilimusic/feature/player/domain/player_display_info.dart';
import 'package:bilimusic/feature/player/logic/display/player_display_provider.dart';
import 'package:bilimusic/feature/player/logic/display/player_display_source_logic.dart';
import 'package:bilimusic/feature/player/ui/desktop/components/play_pause_button.dart';
import 'package:bilimusic/feature/player/ui/desktop/components/quality_attach.dart';
import 'package:bilimusic/feature/player/ui/desktop/components/queue_mode_attach.dart';
import 'package:bilimusic/feature/player/ui/components/player_collection_sheet.dart';
import 'package:bilimusic/feature/player/logic/display/player_display_metadata.dart';
import 'package:bilimusic/feature/player/ui/components/player_dynamic_backdrop.dart';
import 'package:bilimusic/feature/player/ui/lyrics/player_lyric_panel.dart';
import 'package:bilimusic/feature/player/ui/lyrics/player_lyric_settings_sheet.dart';
import 'package:bilimusic/feature/player/ui/lyrics/player_subtitle_sheet.dart';
import 'package:bilimusic/feature/player/ui/components/player_chapter_selector.dart';
import 'package:bilimusic/feature/player/ui/components/player_part_selector.dart';
import 'package:bilimusic/feature/player/ui/components/player_queue_sheet.dart';
import 'package:bilimusic/feature/player/logic/utils/player_ui_helpers.dart';
import 'package:bilimusic/router/util/player_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:window_manager/window_manager.dart';

const double _controlHitSize = 40;
const double _railWidth = _controlHitSize + AppSpacing.xs * 2;
const double _consoleHeight = _controlHitSize + AppSpacing.md * 2;
const double _consoleStackedHeight =
    _controlHitSize * 2 + AppSpacing.xs + AppSpacing.md * 2;
const double _railIconSize = 20;
const double _consoleIconSize = 20;
const double _transportIconSize = 24;
const double _maxArtworkSize = 420;
const double _minArtworkSize = 160;
const double _artworkActionsHeight = AppSpacing.md + _controlHitSize;
const double _shortTimeLabelWidth = 46;
const double _longTimeLabelWidth = 58;
const double _sideBySideBreakpoint = 880;
const double _consoleStackBreakpoint = 700;
const double _stackedArtworkMinHeight = 400;
const double _stackedArtworkMinWidth = 320;
const double _centerColumnSidePadding = 132;

class DesktopPlayerPage extends ConsumerStatefulWidget {
  const DesktopPlayerPage({super.key, this.initialItem});

  final PlayableItem? initialItem;

  @override
  ConsumerState<DesktopPlayerPage> createState() => _DesktopPlayerPageState();
}

class _DesktopPlayerPageState extends ConsumerState<DesktopPlayerPage> {
  @override
  void initState() {
    super.initState();
    markPlayerPageVisible();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInitialItem();
    });
  }

  @override
  void dispose() {
    markPlayerPageHidden();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant DesktopPlayerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialItem != widget.initialItem) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadInitialItem();
      });
    }
  }

  void _loadInitialItem() {
    final PlayableItem? item = widget.initialItem;
    if (item == null) {
      return;
    }
    final PlayerState state = ref.read(playerControllerProvider);
    if (state.currentItem?.stableId == item.stableId && state.isReady) {
      return;
    }
    ref
        .read(playerControllerProvider.notifier)
        .setQueue(<PlayableItem>[item], startIndex: 0, sourceLabel: '当前播放');
  }

  @override
  Widget build(BuildContext context) {
    final bool showTranslation = ref.watch(
      playerLyricSettingsLogicProvider.select(
        (settings) => settings.showTranslation,
      ),
    );
    final PlayerState state = ref.watch(playerControllerProvider);
    final PlayerController controller = ref.read(
      playerControllerProvider.notifier,
    );
    final PlayableItem? item = state.currentItem ?? widget.initialItem;
    final MetadataState metadataState = ref.watch(metadataControllerProvider);
    final PlayerSubtitleState subtitleState = ref.watch(
      playerSubtitleControllerProvider,
    );
    final bool usesSubtitles =
        subtitleState.stableId == item?.stableId && subtitleState.usesSubtitles;
    final bool canSelectSubtitles =
        item != null &&
        subtitleState.stableId == item.stableId &&
        subtitleState.hasTracks;
    final bool canToggleTranslation =
        !usesSubtitles &&
        item != null &&
        metadataState.stableId == item.stableId &&
        resolveDisplayTranslationLyrics(
              metadataState.metadata,
            )?.trim().isNotEmpty ==
            true;
    final bool isFavorite = item != null
        ? ref.watch(favoritesControllerProvider).isLiked(item)
        : false;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color? coverColor = ref.watch(playerCoverColorControllerProvider);
    final PlayerDisplayInfo display = ref.watch(playerDisplayProvider);
    final bool isDesktopLyricsEnabled = ref.watch(
      desktopLyricsControllerProvider,
    );

    return Theme(
      data: _desktopPlayerTheme(context),
      child: Scaffold(
        backgroundColor: colorScheme.surface,
        body: SafeArea(
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: PlayerDynamicBackdrop(
                  baseColor: coverColor,
                  variant: PlayerBackdropVariant.desktop,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _DesktopPlayerTopBar(
                    title: display.title ?? '还没有播放内容',
                    artist: display.artist ?? '',
                    onBack: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: _DesktopPlayerStage(
                      state: state,
                      item: item,
                      display: display,
                      activeColor: coverColor,
                      showTranslation: showTranslation && !usesSubtitles,
                      isFavorite: isFavorite,
                      onSeek: controller.seek,
                      onToggleSource: () {
                        ref
                            .read(playerDisplaySourceLogicProvider.notifier)
                            .toggle();
                      },
                      onFavoriteToggle: item == null
                          ? null
                          : () => _toggleFavorite(item),
                      onOpenComments: item == null || item.aid <= 0
                          ? null
                          : () => _openComments(item),
                      onOpenCollectionSheet: item == null
                          ? null
                          : () => showPlayerCollectionSheet(
                              context: context,
                              item: item,
                            ),
                      lyricToolRail: _DesktopLyricToolRail(
                        onSearch: item == null
                            ? null
                            : () {
                                ref
                                    .read(
                                      playerSubtitleControllerProvider.notifier,
                                    )
                                    .useMeting();
                                showManualLyricSearchSheet(
                                  context: context,
                                  initialKeyword: resolveLyricSearchKeyword(
                                    metadataState: metadataState,
                                    item: item,
                                  ),
                                );
                              },
                        onOffset: item == null
                            ? null
                            : () => showLyricOffsetSheet(context),
                        onAppearance: () => showPlayerLyricSettings(
                          context,
                          activeColor: coverColor,
                        ),
                        toggleTranslation: canToggleTranslation
                            ? () async {
                                try {
                                  await ref
                                      .read(
                                        playerLyricSettingsLogicProvider
                                            .notifier,
                                      )
                                      .setShowTranslation(!showTranslation);
                                } on Object {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('译文设置保存失败，请重试'),
                                      ),
                                    );
                                  }
                                }
                              }
                            : null,
                        showTranslation: showTranslation,
                        onSubtitles: canSelectSubtitles
                            ? () => showPlayerSubtitleSheet(context)
                            : null,
                        usesSubtitles: usesSubtitles,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  _DesktopPlayerControlDeck(
                    state: state,
                    item: item,
                    onPartTap:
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
                    onSelectQuality: controller.switchCurrentAudioQuality,
                    onSelectQueueMode: controller.setQueueMode,
                    onPrevious: controller.skipToPrevious,
                    onTogglePlayback: controller.togglePlayback,
                    onNext: controller.skipToNext,
                    onVolumeChanged: controller.setVolume,
                    onToggleMute: controller.toggleMute,
                    isDesktopLyricsEnabled: isDesktopLyricsEnabled,
                    onDesktopLyricsToggle: () => ref
                        .read(desktopLyricsControllerProvider.notifier)
                        .toggle(),
                    onSeek: (double value) {
                      final Duration total = _resolveTotalDuration(state);
                      controller.seekFromProgressBar(
                        Duration(
                          milliseconds: (total.inMilliseconds * value).round(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleFavorite(PlayableItem item) async {
    final bool isLiked = await ref
        .read(favoritesControllerProvider.notifier)
        .toggleLiked(item);
    if (!mounted) {
      return;
    }
    ToastUtil.show(isLiked ? '已加入“我喜欢”' : '已从“我喜欢”移除');
  }

  Future<void> _openComments(PlayableItem item) async {
    await showDesktopSidePanel(
      tag: 'player_comments_panel',
      context: context,
      width: 520,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) => CommentPage(
        target: CommentTarget.video(
          aid: item.aid,
          bvid: item.bvid,
          title: item.title,
          coverUrl: item.coverUrl,
        ),
      ),
    );
  }
}

class _DesktopPlayerTopBar extends StatefulWidget {
  const _DesktopPlayerTopBar({
    required this.onBack,
    required this.title,
    required this.artist,
  });

  final VoidCallback onBack;
  final String title;
  final String artist;

  @override
  State<_DesktopPlayerTopBar> createState() => _DesktopPlayerTopBarState();
}

class _DesktopPlayerTopBarState extends State<_DesktopPlayerTopBar>
    with WindowListener {
  bool _isMaximized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    _syncWindowState();
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowMaximize() {
    _syncWindowState();
  }

  @override
  void onWindowUnmaximize() {
    _syncWindowState();
  }

  @override
  Widget build(BuildContext context) {
    final bool isMacOS = PlatformUtil.isMacOS;

    return SizedBox(
      height: isMacOS ? 80 : 56,
      child: DragToMoveArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTap: _toggleMaximize,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.xl,
              isMacOS ? AppSpacing.xxl : 0,
              AppSpacing.lg,
              0,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: _centerColumnSidePadding,
                  ),
                  child: _DesktopPlayerTrackTitle(
                    title: widget.title,
                    artist: widget.artist,
                  ),
                ),
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Tooltip(
                      waitDuration: const Duration(seconds: 1),
                      message: '收起播放页',
                      child: BarIconButton(
                        icon: Icons.keyboard_arrow_down_rounded,
                        iconSize: 26,
                        width: _controlHitSize,
                        height: _controlHitSize,
                        onPressed: widget.onBack,
                      ),
                    ),
                  ),
                ),
                if (!isMacOS)
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Tooltip(
                            waitDuration: const Duration(seconds: 1),
                            message: '最小化',
                            child: BarIconButton(
                              icon: Icons.remove_rounded,
                              iconSize: 18,
                              onPressed: () => windowManager.minimize(),
                            ),
                          ),
                          Tooltip(
                            waitDuration: const Duration(seconds: 1),
                            message: _isMaximized ? '还原' : '最大化',
                            child: BarIconButton(
                              icon: _isMaximized
                                  ? Icons.filter_none_rounded
                                  : Icons.crop_square_rounded,
                              iconSize: 16,
                              onPressed: _toggleMaximize,
                            ),
                          ),
                          Tooltip(
                            waitDuration: const Duration(seconds: 1),
                            message: '关闭',
                            child: BarIconButton(
                              icon: Icons.close_rounded,
                              iconSize: 18,
                              onPressed: () => windowManager.close(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _syncWindowState() async {
    final bool isMaximized = await windowManager.isMaximized();
    if (!mounted || isMaximized == _isMaximized) {
      return;
    }

    setState(() {
      _isMaximized = isMaximized;
    });
  }

  Future<void> _toggleMaximize() async {
    if (await windowManager.isMaximized()) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
    await _syncWindowState();
  }
}

class _DesktopPlayerTrackTitle extends StatelessWidget {
  const _DesktopPlayerTrackTitle({required this.title, required this.artist});

  final String title;
  final String artist;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Tooltip(
          waitDuration: const Duration(milliseconds: 600),
          message: title,
          child: Text(
            title,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTextStyles.listTitle(theme),
          ),
        ),
        const SizedBox(height: AppSpacing.xs / 2),
        Text(
          artist,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppTextStyles.meta(
            theme,
          ).copyWith(color: colorScheme.onSurface.withValues(alpha: 0.7)),
        ),
      ],
    );
  }
}

class _DesktopPlayerStage extends StatelessWidget {
  const _DesktopPlayerStage({
    required this.state,
    required this.item,
    required this.display,
    required this.activeColor,
    required this.showTranslation,
    required this.isFavorite,
    required this.onSeek,
    required this.onToggleSource,
    required this.onFavoriteToggle,
    required this.onOpenComments,
    required this.onOpenCollectionSheet,
    required this.lyricToolRail,
  });

  final PlayerState state;
  final PlayableItem? item;
  final PlayerDisplayInfo display;
  final Color? activeColor;
  final bool showTranslation;
  final bool isFavorite;
  final ValueChanged<Duration> onSeek;
  final VoidCallback onToggleSource;
  final VoidCallback? onFavoriteToggle;
  final VoidCallback? onOpenComments;
  final VoidCallback? onOpenCollectionSheet;
  final Widget lyricToolRail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xxxl,
        AppSpacing.md,
        AppSpacing.xxxl,
        0,
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          if (constraints.maxWidth < _sideBySideBreakpoint) {
            return _buildStacked(constraints);
          }
          return _buildSideBySide(constraints);
        },
      ),
    );
  }

  Widget _buildSideBySide(BoxConstraints constraints) {
    final double artworkBudget = math.min(
      constraints.maxWidth * 0.34,
      constraints.maxHeight - _artworkActionsHeight,
    );
    final bool showArtwork = artworkBudget >= _minArtworkSize;
    final double artworkSize = artworkBudget.clamp(
      _minArtworkSize,
      _maxArtworkSize,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showArtwork) ...<Widget>[
          Center(
            child: _DesktopArtworkColumn(
              coverUrl: display.coverUrl,
              artworkSize: artworkSize,
              canToggleSource: display.canToggleSource,
              onToggleSource: onToggleSource,
              isFavorite: isFavorite,
              onFavoriteToggle: onFavoriteToggle,
              commentBadge: formatCommentBadgeCount(item?.replyCount),
              onOpenComments: onOpenComments,
              onOpenCollectionSheet: onOpenCollectionSheet,
            ),
          ),
          const SizedBox(width: AppSpacing.xxl),
        ],
        Expanded(child: _buildLyricArea()),
      ],
    );
  }

  Widget _buildStacked(BoxConstraints constraints) {
    final bool showArtwork =
        constraints.maxHeight >= _stackedArtworkMinHeight &&
        constraints.maxWidth >= _stackedArtworkMinWidth;
    final double artworkSize = math
        .min(constraints.maxWidth * 0.42, constraints.maxHeight * 0.34)
        .clamp(120.0, 200.0);

    return Column(
      children: <Widget>[
        if (showArtwork) ...<Widget>[
          Center(
            child: _DesktopArtworkColumn(
              coverUrl: display.coverUrl,
              artworkSize: artworkSize,
              canToggleSource: display.canToggleSource,
              onToggleSource: onToggleSource,
              isFavorite: isFavorite,
              onFavoriteToggle: onFavoriteToggle,
              commentBadge: formatCommentBadgeCount(item?.replyCount),
              onOpenComments: onOpenComments,
              onOpenCollectionSheet: onOpenCollectionSheet,
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
        ],
        Expanded(child: _buildLyricArea()),
      ],
    );
  }

  Widget _buildLyricArea() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: PlayerLyricPanel(
            state: state,
            item: item,
            isActive: true,
            onSeek: onSeek,
            activeColor: activeColor,
            variant: PlayerLyricPanelVariant.desktop,
            showTranslation: showTranslation,
          ),
        ),
        const SizedBox(width: AppSpacing.lg),
        Center(child: lyricToolRail),
      ],
    );
  }
}

class _DesktopArtworkColumn extends StatelessWidget {
  const _DesktopArtworkColumn({
    required this.coverUrl,
    required this.artworkSize,
    required this.canToggleSource,
    required this.onToggleSource,
    required this.isFavorite,
    required this.onFavoriteToggle,
    required this.commentBadge,
    required this.onOpenComments,
    required this.onOpenCollectionSheet,
  });

  final String? coverUrl;
  final double artworkSize;
  final bool canToggleSource;
  final VoidCallback onToggleSource;
  final bool isFavorite;
  final VoidCallback? onFavoriteToggle;
  final String? commentBadge;
  final VoidCallback? onOpenComments;
  final VoidCallback? onOpenCollectionSheet;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox.square(
          dimension: artworkSize,
          child: GestureDetector(
            onDoubleTap: canToggleSource ? onToggleSource : null,
            child: _DesktopArtwork(coverUrl: coverUrl),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.sm,
          children: <Widget>[
            SizedBox.square(
              dimension: _controlHitSize,
              child: Center(
                child: FavoriteLikeBarButton(
                  isLiked: isFavorite,
                  onPressed: onFavoriteToggle,
                ),
              ),
            ),
            BadgedIconButton(
              noBadgeIcon: const HugeIcon(
                icon: HugeIcons.strokeRoundedComment01,
                size: _railIconSize,
                strokeWidth: 2,
              ),
              badgeIcon: const Icon(BmIcons.commentWithBadge, size: 26),
              badge: commentBadge,
              size: _controlHitSize,
              tooltip: '评论',
              onPressed: onOpenComments,
            ),
            BarIconButton(
              icon: const HugeIcon(
                icon: HugeIcons.strokeRoundedFolderAdd,
                size: _railIconSize,
              ),
              tooltip: '收藏到歌单',
              width: _controlHitSize,
              height: _controlHitSize,
              onPressed: onOpenCollectionSheet,
            ),
          ],
        ),
      ],
    );
  }
}

class _DesktopArtwork extends StatelessWidget {
  const _DesktopArtwork({required this.coverUrl});

  final String? coverUrl;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final BorderRadius borderRadius = BorderRadius.circular(AppRadius.card);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surface.withValues(alpha: 0.76),
        borderRadius: borderRadius,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: colorScheme.shadow.withValues(alpha: 0.32),
            blurRadius: 42,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: CommonCachedImage(
          imageUrl: coverUrl,
          fit: BoxFit.cover,
          fallbackIcon: Icons.music_note_rounded,
          iconSize: 72,
          iconColor: colorScheme.primary.withValues(alpha: 0.58),
          backgroundGradient: LinearGradient(
            colors: <Color>[
              colorScheme.primary.withValues(alpha: 0.16),
              colorScheme.surfaceContainerHighest.withValues(alpha: 0.52),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
      ),
    );
  }
}

class _DesktopLyricToolRail extends StatelessWidget {
  const _DesktopLyricToolRail({
    required this.onSearch,
    required this.onOffset,
    required this.onAppearance,
    this.toggleTranslation,
    this.onSubtitles,
    required this.usesSubtitles,
    required this.showTranslation,
  });

  final VoidCallback? onSearch;
  final VoidCallback? onOffset;
  final VoidCallback onAppearance;
  final VoidCallback? toggleTranslation;
  final VoidCallback? onSubtitles;
  final bool usesSubtitles;
  final bool showTranslation;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _railWidth,
      child: GlassPanel(
        tone: GlassTone.smoke,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.sm,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.sm,
          children: <Widget>[
            if (onSubtitles != null)
              BarIconButton(
                icon: Icons.subtitles_outlined,
                tooltip: '字幕',
                iconSize: _railIconSize,
                width: _controlHitSize,
                height: _controlHitSize,
                isActive: usesSubtitles,
                onPressed: onSubtitles,
              ),
            if (toggleTranslation != null)
              BarIconButton(
                icon: BmIcons.translate,
                tooltip: showTranslation ? '隐藏译文' : '显示译文',
                iconSize: _railIconSize,
                width: _controlHitSize,
                height: _controlHitSize,
                isActive: showTranslation,
                onPressed: toggleTranslation,
              ),
            if (onSearch != null)
              BarIconButton(
                icon: Icons.search_rounded,
                tooltip: '手动匹配歌词',
                iconSize: _railIconSize,
                width: _controlHitSize,
                height: _controlHitSize,
                onPressed: onSearch,
              ),
            if (onOffset != null)
              BarIconButton(
                icon: Icons.hourglass_empty_rounded,
                tooltip: '歌词偏移',
                iconSize: _railIconSize,
                width: _controlHitSize,
                height: _controlHitSize,
                onPressed: onOffset,
              ),
            BarIconButton(
              icon: const HugeIcon(
                icon: HugeIcons.strokeRoundedPreferenceHorizontal,
                size: _railIconSize,
              ),
              tooltip: '歌词外观',
              width: _controlHitSize,
              height: _controlHitSize,
              onPressed: onAppearance,
            ),
          ],
        ),
      ),
    );
  }
}

class _DesktopPlayerControlDeck extends StatelessWidget {
  const _DesktopPlayerControlDeck({
    required this.state,
    required this.item,
    required this.onPartTap,
    required this.onOpenQueue,
    required this.onSelectQuality,
    required this.onSelectQueueMode,
    required this.onPrevious,
    required this.onTogglePlayback,
    required this.onNext,
    required this.onVolumeChanged,
    required this.onToggleMute,
    required this.isDesktopLyricsEnabled,
    required this.onDesktopLyricsToggle,
    required this.onSeek,
  });

  final PlayerState state;
  final PlayableItem? item;
  final VoidCallback? onPartTap;
  final VoidCallback onOpenQueue;
  final ValueChanged<int?> onSelectQuality;
  final ValueChanged<PlayerQueueMode> onSelectQueueMode;
  final VoidCallback onPrevious;
  final VoidCallback onTogglePlayback;
  final VoidCallback onNext;
  final ValueChanged<double> onVolumeChanged;
  final Future<double> Function() onToggleMute;
  final bool isDesktopLyricsEnabled;
  final VoidCallback onDesktopLyricsToggle;
  final ValueChanged<double> onSeek;

  @override
  Widget build(BuildContext context) {
    final Duration total = _resolveTotalDuration(state);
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
    final List<AudioQualityOption> qualities =
        state.audioStream?.availableQualities ?? const <AudioQualityOption>[];

    final Widget progressSection = _DesktopProgressSection(
      state: state,
      total: total,
      progress: progress,
      onSeek: onSeek,
    );
    final Widget controls = _DesktopConsoleControls(
      state: state,
      item: item,
      qualities: qualities,
      canGoPrevious: canGoPrevious,
      canGoNext: canGoNext,
      canTogglePlayback: canTogglePlayback,
      isDesktopLyricsEnabled: isDesktopLyricsEnabled,
      onDesktopLyricsToggle: onDesktopLyricsToggle,
      onSelectQueueMode: onSelectQueueMode,
      onPrevious: onPrevious,
      onTogglePlayback: onTogglePlayback,
      onNext: onNext,
      onVolumeChanged: onVolumeChanged,
      onToggleMute: onToggleMute,
      onSelectQuality: onSelectQuality,
      onPartTap: onPartTap,
      onOpenQueue: onOpenQueue,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xxxl,
        0,
        AppSpacing.xxxl,
        AppSpacing.xl,
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool stacked =
              constraints.maxWidth <
              _consoleStackBreakpoint + AppSpacing.lg * 2;
          return SizedBox(
            height: stacked ? _consoleStackedHeight : _consoleHeight,
            child: GlassPanel(
              tone: GlassTone.smoke,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: stacked
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        progressSection,
                        const SizedBox(height: AppSpacing.xs),
                        controls,
                      ],
                    )
                  : Row(
                      children: <Widget>[
                        Expanded(child: progressSection),
                        const SizedBox(width: AppSpacing.xl),
                        controls,
                      ],
                    ),
            ),
          );
        },
      ),
    );
  }
}

class _DesktopProgressSection extends StatelessWidget {
  const _DesktopProgressSection({
    required this.state,
    required this.total,
    required this.progress,
    required this.onSeek,
  });

  final PlayerState state;
  final Duration total;
  final double progress;
  final ValueChanged<double> onSeek;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final Color neutralColor = neutralColorOf(context);
    final double timeLabelWidth =
        total.inHours > 0 || state.position.inHours > 0
        ? _longTimeLabelWidth
        : _shortTimeLabelWidth;
    final TextStyle timeStyle = AppTextStyles.meta(theme, fontSize: 12)
        .copyWith(
          color: colorScheme.onSurface.withValues(alpha: 0.72),
          fontWeight: FontWeight.w600,
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        );

    return Row(
      children: <Widget>[
        SizedBox(
          width: timeLabelWidth,
          child: Text(
            formatPlayerDuration(state.position),
            maxLines: 1,
            textAlign: TextAlign.center,
            style: timeStyle,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: SizedBox(
            height: _controlHitSize,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                inactiveTrackColor: neutralColor.withValues(alpha: 0.18),
                activeTrackColor: neutralColor,
                thumbColor: neutralColor,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 3),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                overlayColor: neutralColor.withValues(alpha: 0.14),
              ),
              child: Slider(
                value: progress,
                onChanged: total > Duration.zero && state.isReady
                    ? onSeek
                    : null,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        SizedBox(
          width: timeLabelWidth,
          child: Text(
            formatPlayerDuration(total),
            maxLines: 1,
            textAlign: TextAlign.center,
            style: timeStyle,
          ),
        ),
      ],
    );
  }
}

class _DesktopConsoleControls extends StatelessWidget {
  const _DesktopConsoleControls({
    required this.state,
    required this.item,
    required this.qualities,
    required this.canGoPrevious,
    required this.canGoNext,
    required this.canTogglePlayback,
    required this.isDesktopLyricsEnabled,
    required this.onDesktopLyricsToggle,
    required this.onSelectQueueMode,
    required this.onPrevious,
    required this.onTogglePlayback,
    required this.onNext,
    required this.onVolumeChanged,
    required this.onToggleMute,
    required this.onSelectQuality,
    required this.onPartTap,
    required this.onOpenQueue,
  });

  final PlayerState state;
  final PlayableItem? item;
  final List<AudioQualityOption> qualities;
  final bool canGoPrevious;
  final bool canGoNext;
  final bool canTogglePlayback;
  final bool isDesktopLyricsEnabled;
  final VoidCallback onDesktopLyricsToggle;
  final ValueChanged<PlayerQueueMode> onSelectQueueMode;
  final VoidCallback onPrevious;
  final VoidCallback onTogglePlayback;
  final VoidCallback onNext;
  final ValueChanged<double> onVolumeChanged;
  final Future<double> Function() onToggleMute;
  final ValueChanged<int?> onSelectQuality;
  final VoidCallback? onPartTap;
  final VoidCallback onOpenQueue;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.sm,
          children: <Widget>[
            _DesktopControlSlot(
              child: DesktopQueueModeAttach(
                mode: state.queueMode,
                enabled: state.hasQueue,
                onSelected: onSelectQueueMode,
                iconSize: _consoleIconSize,
              ),
            ),
            BarIconButton(
              icon: Icons.skip_previous_rounded,
              tooltip: '上一首',
              iconSize: _transportIconSize,
              width: _controlHitSize,
              height: _controlHitSize,
              onPressed: canGoPrevious ? onPrevious : null,
            ),
            _DesktopControlSlot(
              child: DesktopPlayPauseButton(
                isPlaying: state.isPlaying,
                onPressed: canTogglePlayback ? onTogglePlayback : null,
                backgroundColor: colorScheme.primary,
                disabledBackgroundColor: colorScheme.primary.withValues(
                  alpha: 0.32,
                ),
                foregroundColor: colorScheme.onPrimary,
              ),
            ),
            BarIconButton(
              icon: Icons.skip_next_rounded,
              tooltip: '下一首',
              iconSize: _transportIconSize,
              width: _controlHitSize,
              height: _controlHitSize,
              onPressed: canGoNext ? onNext : null,
            ),
          ],
        ),
        const SizedBox(width: AppSpacing.xl),
        _DesktopControlSlot(
          child: DesktopVolumnAttach(
            enabled: state.hasQueue,
            volume: state.volume,
            onVolumeChanged: onVolumeChanged,
            onToggleMute: onToggleMute,
            iconSize: _consoleIconSize,
          ),
        ),
        const SizedBox(width: AppSpacing.xl),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.sm,
          children: <Widget>[
            if (PlatformUtil.isDesktopLyricsSupported)
              BarIconButton(
                icon: BmIcons.desktopLyrics,
                tooltip: isDesktopLyricsEnabled ? '关闭桌面歌词' : '开启桌面歌词',
                iconSize: _consoleIconSize,
                width: _controlHitSize,
                height: _controlHitSize,
                isActive: isDesktopLyricsEnabled,
                onPressed: onDesktopLyricsToggle,
              ),
            _DesktopControlSlot(
              child: DesktopQualityAttach(
                qualities: qualities,
                onSelected: onSelectQuality,
              ),
            ),
            BadgedIconButton(
              noBadgeIcon: const HugeIcon(
                icon: HugeIcons.strokeRoundedListVideo,
                size: _consoleIconSize,
              ),
              badgeIcon: const Icon(BmIcons.partListWithBadge, size: 26),
              badge: formatJumpBadge(
                item: item,
                chapters: state.chapters,
                position: state.position,
              ),
              badgeOffset: const Offset(-4, -2),
              size: _controlHitSize,
              tooltip: '选择分 P',
              onPressed: onPartTap,
            ),
            BarIconButton(
              icon: const HugeIcon(
                icon: HugeIcons.strokeRoundedListMusic,
                size: _consoleIconSize,
              ),
              tooltip: '播放队列',
              width: _controlHitSize,
              height: _controlHitSize,
              onPressed: state.hasQueue ? onOpenQueue : null,
            ),
          ],
        ),
      ],
    );
  }
}

class _DesktopControlSlot extends StatelessWidget {
  const _DesktopControlSlot({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _controlHitSize,
      height: _controlHitSize,
      child: Center(child: child),
    );
  }
}

Duration _resolveTotalDuration(PlayerState state) {
  return state.duration ?? state.audioStream?.duration ?? Duration.zero;
}

const Color _desktopPlayerBackground = Color(0xFF15100E);

ThemeData _desktopPlayerTheme(BuildContext context) {
  final ThemeData theme = Theme.of(context);
  if (theme.brightness == Brightness.dark) {
    return theme;
  }
  final ColorScheme scheme = theme.colorScheme;
  return theme.copyWith(
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: scheme.primary,
      brightness: Brightness.dark,
    ),
    scaffoldBackgroundColor: _desktopPlayerBackground,
    canvasColor: _desktopPlayerBackground,
  );
}

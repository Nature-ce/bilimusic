import 'dart:async';
import 'dart:math' as math;

import 'package:bilimusic/common/components/cached_image.dart';
import 'package:bilimusic/common/components/desktop/desktop_page_header.dart';
import 'package:bilimusic/common/components/glass_panel.dart';
import 'package:bilimusic/common/components/status_view.dart';
import 'package:bilimusic/common/util/display_text.dart';
import 'package:bilimusic/common/util/player_util.dart';
import 'package:bilimusic/core/theme/app_design.dart';
import 'package:bilimusic/core/theme/theme_colors.dart';
import 'package:bilimusic/feature/player/domain/playable_item.dart';
import 'package:bilimusic/feature/recent/domain/recent_playback_entry.dart';
import 'package:bilimusic/feature/recent/logic/recent_playback_controller.dart';
import 'package:bilimusic/feature/recent/logic/recent_playback_progress_controller.dart';
import 'package:bilimusic/feature/recent/ui/components/recent_playback_grouping.dart';
import 'package:bilimusic/feature/setting/logic/appearance_setting_logic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class DesktopRecentPlaybackPage extends ConsumerWidget {
  const DesktopRecentPlaybackPage({super.key});

  static const String _sourceLabel = '最近播放';
  static const double _contentMaxWidth = 960;
  static const double _emptyCardMaxWidth = 420;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<RecentPlaybackEntry> entries = ref.watch(
      recentPlaybackControllerProvider,
    );
    final Map<String, int> progress = ref.watch(
      recentPlaybackProgressControllerProvider,
    );
    final bool useGlass = ref.watch(appearanceSettingLogicProvider);

    return Scaffold(
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double horizontalPadding = _horizontalPaddingFor(
            constraints.maxWidth,
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              DesktopPageHeader(
                title: _sourceLabel,
                subtitle: entries.isEmpty
                    ? null
                    : '共 ${entries.length} 条 · 点击任意一条从上次的位置继续播放',
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  AppSpacing.md,
                  horizontalPadding,
                  AppSpacing.md,
                ),
                actions: entries.isEmpty
                    ? const <Widget>[]
                    : <Widget>[
                        DesktopHeaderAction(
                          label: '清空',
                          icon: Icons.delete_outline_rounded,
                          onPressed: () => _clearAll(context, ref),
                        ),
                      ],
              ),
              Expanded(
                child: entries.isEmpty
                    ? _RecentPlaybackEmptyState(useGlass: useGlass)
                    : _buildGroupedList(
                        context,
                        ref,
                        entries: entries,
                        progress: progress,
                        useGlass: useGlass,
                        horizontalPadding: horizontalPadding,
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  double _horizontalPaddingFor(double maxWidth) {
    if (!maxWidth.isFinite) {
      return AppSpacing.xl;
    }
    return math.max(AppSpacing.xl, (maxWidth - _contentMaxWidth) / 2);
  }

  Widget _buildGroupedList(
    BuildContext context,
    WidgetRef ref, {
    required List<RecentPlaybackEntry> entries,
    required Map<String, int> progress,
    required bool useGlass,
    required double horizontalPadding,
  }) {
    final List<RecentPlaybackDayGroup> groups = groupRecentPlaybackEntries(
      entries,
    );
    final List<RecentPlaybackEntry> orderedEntries = groups
        .expand((RecentPlaybackDayGroup group) => group.entries)
        .toList(growable: false);
    final List<PlayableItem> queue = orderedEntries
        .map((RecentPlaybackEntry entry) => entry.toPlayableItem())
        .toList(growable: false);
    final List<int> groupStartIndexes = <int>[];
    int nextIndex = 0;
    for (final RecentPlaybackDayGroup group in groups) {
      groupStartIndexes.add(nextIndex);
      nextIndex += group.entries.length;
    }

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        AppSpacing.xs,
        horizontalPadding,
        AppSpacing.xxxl,
      ),
      itemCount: groups.length * 2,
      itemBuilder: (BuildContext context, int position) {
        final int groupIndex = position ~/ 2;
        final RecentPlaybackDayGroup group = groups[groupIndex];

        if (position.isOdd) {
          return _RecentPlaybackGroupCard(
            group: group,
            startIndex: groupStartIndexes[groupIndex],
            progress: progress,
            useGlass: useGlass,
            onPlay: (int index) => _play(
              context,
              ref,
              queue,
              index,
              progress[orderedEntries[index].stableId],
            ),
            onDelete: (RecentPlaybackEntry entry) => unawaited(
              ref
                  .read(recentPlaybackControllerProvider.notifier)
                  .removeEntry(entry.stableId),
            ),
          );
        }

        return DesktopSectionHeader(
          title: group.label,
          padding: EdgeInsets.only(
            top: groupIndex == 0 ? AppSpacing.sm : AppSpacing.xl,
            bottom: AppSpacing.sm,
          ),
        );
      },
    );
  }

  Future<void> _play(
    BuildContext context,
    WidgetRef ref,
    List<PlayableItem> queue,
    int index,
    int? progressMs,
  ) {
    return PlayerUtil.playQueueAndOpenPlayer(
      context,
      ref,
      items: queue,
      startIndex: index,
      sourceLabel: _sourceLabel,
      initialPosition: progressMs == null
          ? Duration.zero
          : Duration(milliseconds: progressMs),
    );
  }

  Future<void> _clearAll(BuildContext context, WidgetRef ref) async {
    final bool useGlass = ref.read(appearanceSettingLogicProvider);
    final bool? confirmed = useGlass
        ? await showAppGlassDialog<bool>(
            context: context,
            builder: (BuildContext dialogContext) => const AppGlassAlertDialog(
              title: '清空最近播放？',
              message: '将删除全部最近播放记录与收听进度，且无法恢复。',
              cancelLabel: '取消',
              confirmLabel: '清空',
            ),
          )
        : await showDialog<bool>(
            context: context,
            builder: (BuildContext dialogContext) => AlertDialog(
              title: const Text('清空最近播放？'),
              content: const Text('将删除全部最近播放记录与收听进度，且无法恢复。'),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('清空'),
                ),
              ],
            ),
          );
    if (confirmed != true) {
      return;
    }
    await ref.read(recentPlaybackControllerProvider.notifier).clear();
    await ref
        .read(recentPlaybackProgressControllerProvider.notifier)
        .clearAll();
  }
}

class _RecentPlaybackGroupCard extends StatelessWidget {
  const _RecentPlaybackGroupCard({
    required this.group,
    required this.startIndex,
    required this.progress,
    required this.useGlass,
    required this.onPlay,
    required this.onDelete,
  });

  final RecentPlaybackDayGroup group;
  final int startIndex;
  final Map<String, int> progress;
  final bool useGlass;
  final ValueChanged<int> onPlay;
  final ValueChanged<RecentPlaybackEntry> onDelete;

  @override
  Widget build(BuildContext context) {
    return _RecentSurfaceCard(
      useGlass: useGlass,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: _buildRows(context),
      ),
    );
  }

  List<Widget> _buildRows(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final List<Widget> rows = <Widget>[];

    for (int index = 0; index < group.entries.length; index += 1) {
      if (index > 0) {
        rows.add(
          Divider(
            height: 1,
            thickness: 0.6,
            indent: AppSpacing.lg,
            endIndent: AppSpacing.lg,
            color: colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        );
      }
      final RecentPlaybackEntry entry = group.entries[index];
      rows.add(
        _RecentPlaybackRow(
          entry: entry,
          progressMs: progress[entry.stableId],
          onTap: () => onPlay(startIndex + index),
          onDelete: () => onDelete(entry),
        ),
      );
    }

    return rows;
  }
}

class _RecentPlaybackRow extends StatelessWidget {
  const _RecentPlaybackRow({
    required this.entry,
    required this.progressMs,
    required this.onTap,
    required this.onDelete,
  });

  static const double _coverSize = AppSizes.listCover;
  static const double _deleteButtonSize = 32;

  final RecentPlaybackEntry entry;
  final int? progressMs;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final String title = normalizeDisplayTextOrEmpty(entry.title);
    final String author = normalizeDisplayTextOrEmpty(entry.author);
    final int? listenedMs = progressMs != null && progressMs! > 0
        ? progressMs
        : null;

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        mouseCursor: SystemMouseCursors.click,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm + 2,
            AppSpacing.sm,
            AppSpacing.sm + 2,
          ),
          child: Row(
            children: <Widget>[
              CommonCachedImage(
                imageUrl: entry.coverUrl,
                width: _coverSize,
                height: _coverSize,
                fit: BoxFit.cover,
                borderRadius: BorderRadius.circular(AppRadius.sm + 2),
                fallbackIcon: Icons.music_note_rounded,
                iconColor: colorScheme.primary,
                backgroundColor: colorScheme.primary.withValues(alpha: 0.14),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      title.isEmpty ? '未命名内容' : title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.listTitleFrom(colorScheme),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      author.isEmpty ? '未知UP主' : author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.metaFrom(colorScheme, fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (listenedMs != null) ...<Widget>[
                const SizedBox(width: AppSpacing.md),
                Text(
                  '已听 ${_formatListened(listenedMs)}',
                  style: AppTextStyles.metaFrom(
                    colorScheme,
                    fontSize: 12,
                  ).copyWith(fontWeight: FontWeight.w500),
                ),
              ],
              const SizedBox(width: AppSpacing.xs),
              IconButton(
                onPressed: onDelete,
                tooltip: '删除',
                iconSize: 18,
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: _deleteButtonSize,
                  height: _deleteButtonSize,
                ),
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatListened(int positionMs) {
    final Duration position = Duration(milliseconds: positionMs);
    final int minutes = position.inMinutes;
    final int seconds = position.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}

class _RecentPlaybackEmptyState extends StatelessWidget {
  const _RecentPlaybackEmptyState({required this.useGlass});

  final bool useGlass;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: DesktopRecentPlaybackPage._emptyCardMaxWidth,
          ),
          child: _RecentSurfaceCard(
            useGlass: useGlass,
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                StatusView(
                  icon: Icons.history_rounded,
                  iconColor: colorScheme.primary,
                  title: '还没有最近播放',
                  description: '播放过的内容会按时间出现在这里。',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecentSurfaceCard extends StatelessWidget {
  const _RecentSurfaceCard({
    required this.useGlass,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  final bool useGlass;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    if (useGlass) {
      return GlassPanel(
        settings: appFrostGlassSettings(context),
        shape: const LiquidRoundedSuperellipse(borderRadius: AppRadius.card),
        padding: padding,
        child: child,
      );
    }

    return Material(
      color: appSurfaceContainerColor(context),
      borderRadius: BorderRadius.circular(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}

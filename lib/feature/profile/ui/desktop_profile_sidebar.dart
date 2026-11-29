import 'package:bilimusic/common/components/cached_avatar.dart';
import 'package:bilimusic/common/components/login_required.dart';
import 'package:bilimusic/common/util/toast_util.dart';
import 'package:bilimusic/core/bili/session/bili_session.dart';
import 'package:bilimusic/core/bili/session/bili_session_controller.dart';
import 'package:bilimusic/core/theme/app_design.dart';
import 'package:bilimusic/core/theme/theme_colors.dart';
import 'package:bilimusic/feature/auth/data/bili_auth_repository.dart';
import 'package:bilimusic/feature/auth/logic/bili_auth_controller.dart';
import 'package:bilimusic/feature/download/logic/download_controller.dart';
import 'package:bilimusic/feature/favorites/domain/favorite_collection.dart';
import 'package:bilimusic/feature/favorites/domain/favorites_state.dart';
import 'package:bilimusic/feature/favorites/logic/favorites_controller.dart';
import 'package:bilimusic/feature/favorites/logic/favorites_index.dart';
import 'package:bilimusic/feature/favorites/ui/components/desktop/desktop_collection_actions.dart';
import 'package:bilimusic/feature/recent/domain/recent_playback_entry.dart';
import 'package:bilimusic/feature/recent/logic/recent_playback_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

const double _sidebarWidth = 232;
const double _sidebarRowHeight = 44;
const double _sidebarRowGap = 2;
const double _sidebarRowInset = AppSpacing.sm + 2;
const double _sidebarLeadingGap = AppSpacing.sm + 2;

class DesktopProfileSidebar extends ConsumerStatefulWidget {
  const DesktopProfileSidebar({super.key, required this.currentLocation});

  final String currentLocation;

  @override
  ConsumerState<DesktopProfileSidebar> createState() =>
      _DesktopProfileSidebarState();
}

class _DesktopProfileSidebarState extends ConsumerState<DesktopProfileSidebar> {
  bool _didRefreshRemoteCollections = false;
  bool _isRefreshingRemoteCollections = false;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_refreshRemoteCollectionsOnEnter);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<BiliSession?>(biliSessionControllerProvider, (
      BiliSession? previous,
      BiliSession? next,
    ) {
      if ((previous?.isLoggedIn ?? false) || !(next?.isLoggedIn ?? false)) {
        return;
      }
      _didRefreshRemoteCollections = false;
      _refreshRemoteCollectionsOnEnter();
    });
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final FavoritesState favoritesState = ref.watch(
      favoritesControllerProvider,
    );
    final int likedCount = ref.watch(
      favoritesIndexProvider.select(
        (FavoritesIndex index) =>
            index.itemCountForCollection(FavoriteCollection.likedCollectionId),
      ),
    );
    final int recentCount = ref.watch(
      recentPlaybackControllerProvider.select(
        (List<RecentPlaybackEntry> entries) => entries.length,
      ),
    );
    final int downloadCount = ref.watch(
      downloadControllerProvider.select(
        (DownloadState state) => state.tracks.length,
      ),
    );
    final bool isLikedSelected =
        widget.currentLocation ==
        '/profile/favorites/${FavoriteCollection.likedCollectionId}';
    final bool isRecentSelected = widget.currentLocation == '/profile/recent';
    final bool isDownloadsSelected =
        widget.currentLocation == '/profile/downloads';
    final bool isPlaylistsSelected =
        widget.currentLocation == '/profile/playlists' ||
        (widget.currentLocation.startsWith('/profile/favorites/') &&
            !isLikedSelected);
    final bool isSettingsSelected = widget.currentLocation.startsWith(
      '/settings',
    );

    return Container(
      width: _sidebarWidth,
      padding: const EdgeInsets.fromLTRB(
        _sidebarRowInset,
        AppSpacing.md,
        _sidebarRowInset,
        _sidebarRowInset,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer.withValues(alpha: 0.52),
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                const _SidebarAccountCard(),
                const SizedBox(height: AppSpacing.md),
                _SidebarStatsCard(
                  likedCount: likedCount,
                  recentCount: recentCount,
                  downloadCount: downloadCount,
                  onLikedTap: () => context.go(
                    '/profile/favorites/${FavoriteCollection.likedCollectionId}',
                  ),
                  onRecentTap: () => context.go('/profile/recent'),
                  onDownloadTap: () => context.go('/profile/downloads'),
                ),
                const SizedBox(height: AppSpacing.md),
                _SidebarQuickGroup(
                  children: <Widget>[
                    _SidebarRow(
                      leading: _sidebarIcon(
                        widget.currentLocation == '/home'
                            ? Icons.home_rounded
                            : Icons.home_outlined,
                        widget.currentLocation == '/home',
                        colorScheme,
                      ),
                      title: '首页',
                      tooltip: '首页',
                      isSelected: widget.currentLocation == '/home',
                      onTap: () => context.go('/home'),
                    ),
                    _SidebarRow(
                      leading: _sidebarIcon(
                        widget.currentLocation == '/radar'
                            ? Icons.radar_rounded
                            : Icons.radar_outlined,
                        widget.currentLocation == '/radar',
                        colorScheme,
                      ),
                      title: '刷歌',
                      tooltip: '刷歌',
                      isSelected: widget.currentLocation == '/radar',
                      onTap: () => context.go('/radar'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                _SidebarRow(
                  leading: _sidebarIcon(
                    Icons.favorite_rounded,
                    isLikedSelected,
                    colorScheme,
                  ),
                  title: '我喜欢',
                  isSelected: isLikedSelected,
                  onTap: () => context.go(
                    '/profile/favorites/${FavoriteCollection.likedCollectionId}',
                  ),
                  onSecondaryTapDown: (TapDownDetails details) =>
                      showCollectionContextMenu(
                        context: context,
                        ref: ref,
                        collection: favoritesState.likedCollection,
                        globalPosition: details.globalPosition,
                        onRemoteCollectionRemoved:
                            _handleRemoteCollectionRemoved,
                      ),
                ),
                const SizedBox(height: _sidebarRowGap),
                _SidebarRow(
                  leading: _sidebarIcon(
                    Icons.history_rounded,
                    isRecentSelected,
                    colorScheme,
                  ),
                  title: '历史记录',
                  isSelected: isRecentSelected,
                  onTap: () => context.go('/profile/recent'),
                ),
                const SizedBox(height: _sidebarRowGap),
                _SidebarRow(
                  leading: _sidebarIcon(
                    Icons.library_music_rounded,
                    isDownloadsSelected,
                    colorScheme,
                  ),
                  title: '本地',
                  isSelected: isDownloadsSelected,
                  onTap: () => context.go('/profile/downloads'),
                ),
                const SizedBox(height: _sidebarRowGap),
                _SidebarRow(
                  leading: _sidebarIcon(
                    Icons.queue_music_rounded,
                    isPlaylistsSelected,
                    colorScheme,
                  ),
                  title: '我的歌单',
                  isSelected: isPlaylistsSelected,
                  onTap: () => context.go('/profile/playlists'),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _SidebarFooter(
            isSettingsSelected: isSettingsSelected,
            onSettings: () => context.go('/settings'),
          ),
        ],
      ),
    );
  }

  Future<void> _refreshRemoteCollectionsOnEnter() async {
    if (_didRefreshRemoteCollections || _isRefreshingRemoteCollections) {
      return;
    }

    final BiliSession? session = ref.read(biliSessionControllerProvider);
    if (!(session?.isLoggedIn ?? false)) {
      return;
    }

    _didRefreshRemoteCollections = true;
    _isRefreshingRemoteCollections = true;
    try {
      await ref
          .read(favoritesControllerProvider.notifier)
          .refreshRemoteCollections();
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      if (LoginPrompt.handle(context, error, reason: '网络歌单需要重新登录')) {
        return;
      }
      ToastUtil.show('网络歌单同步失败，请稍后重试');
    } finally {
      _isRefreshingRemoteCollections = false;
    }
  }

  void _handleRemoteCollectionRemoved(FavoriteCollection collection) {
    if (widget.currentLocation != '/profile/favorites/${collection.id}') {
      return;
    }
    context.go('/profile/favorites/${FavoriteCollection.likedCollectionId}');
  }
}

Widget _sidebarIcon(IconData icon, bool isSelected, ColorScheme colorScheme) {
  return Icon(
    icon,
    size: 20,
    color: isSelected ? colorScheme.primary : colorScheme.onSurfaceVariant,
  );
}

class _SidebarAccountCard extends ConsumerWidget {
  const _SidebarAccountCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final BiliSession? session = ref.watch(biliSessionControllerProvider);
    final bool isLoggedIn = session?.isLoggedIn ?? false;
    final String title = isLoggedIn
        ? (session?.uname?.isNotEmpty == true ? session!.uname! : '已登录')
        : '未登录';
    final int? mid = session?.mid;
    final String subtitle = isLoggedIn
        ? (mid == null ? 'B站账号' : 'UID $mid')
        : '点击登录';

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: appSurfaceContainerColor(context, alpha: 0.55),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          onTap: isLoggedIn ? null : () => context.push('/auth'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.sm + 2,
              AppSpacing.sm,
              6,
              AppSpacing.sm,
            ),
            child: Row(
              children: <Widget>[
                CommonCachedAvatar(
                  imageUrl: isLoggedIn ? session?.face : null,
                  size: 40,
                  backgroundColor: colorScheme.primary.withValues(alpha: 0.12),
                  fallbackIcon: Icons.person_rounded,
                  iconColor: colorScheme.primary,
                  iconSize: 20,
                ),
                const SizedBox(width: _sidebarLeadingGap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.metaFrom(
                          colorScheme,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isLoggedIn)
                  SizedBox(
                    width: 30,
                    height: 30,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      tooltip: '退出登录',
                      onPressed: () => _handleLogoutPressed(context, ref),
                      icon: Icon(
                        Icons.logout_rounded,
                        color: colorScheme.onSurfaceVariant,
                        size: 18,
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

  Future<void> _handleLogoutPressed(BuildContext context, WidgetRef ref) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('退出登录'),
          content: const Text('确认退出当前 B 站账号吗？'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('退出'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    final LogoutResult result = await ref
        .read(biliAuthControllerProvider.notifier)
        .logout();
    if (!context.mounted) {
      return;
    }

    final String message = result.remoteLoggedOut
        ? '已退出登录'
        : (result.message?.isNotEmpty == true
              ? '服务端退出失败，已清除本地登录状态'
              : '已清除本地登录状态');
    ToastUtil.show(message);
  }
}

class _SidebarStatsCard extends StatelessWidget {
  const _SidebarStatsCard({
    required this.likedCount,
    required this.recentCount,
    required this.downloadCount,
    required this.onLikedTap,
    required this.onRecentTap,
    required this.onDownloadTap,
  });

  final int likedCount;
  final int recentCount;
  final int downloadCount;
  final VoidCallback onLikedTap;
  final VoidCallback onRecentTap;
  final VoidCallback onDownloadTap;

  @override
  Widget build(BuildContext context) {
    final Color dividerColor = appDividerColor(context).withValues(alpha: 0.55);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: appElevatedCardDecoration(context, radius: AppRadius.md),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _SidebarStatCell(
              label: '喜欢',
              count: likedCount,
              onTap: onLikedTap,
            ),
          ),
          _SidebarStatDivider(color: dividerColor),
          Expanded(
            child: _SidebarStatCell(
              label: '最近',
              count: recentCount,
              onTap: onRecentTap,
            ),
          ),
          _SidebarStatDivider(color: dividerColor),
          Expanded(
            child: _SidebarStatCell(
              label: '下载',
              count: downloadCount,
              onTap: onDownloadTap,
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarStatDivider extends StatelessWidget {
  const _SidebarStatDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 24, color: color);
  }
}

class _SidebarStatCell extends StatelessWidget {
  const _SidebarStatCell({
    required this.label,
    required this.count,
    required this.onTap,
  });

  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(AppRadius.xs),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                '$count',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  height: 1.05,
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurface,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.metaFrom(
                  colorScheme,
                  fontSize: 11.5,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarQuickGroup extends StatelessWidget {
  const _SidebarQuickGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: appSurfaceContainerColor(context, alpha: 0.5),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int index = 0; index < children.length; index += 1) ...<Widget>[
            if (index > 0) const SizedBox(height: _sidebarRowGap),
            children[index],
          ],
        ],
      ),
    );
  }
}

class _SidebarRow extends StatelessWidget {
  const _SidebarRow({
    required this.leading,
    required this.title,
    required this.isSelected,
    required this.onTap,
    this.tooltip,
    this.onSecondaryTapDown,
  });

  final Widget leading;
  final String title;
  final bool isSelected;
  final VoidCallback onTap;
  final String? tooltip;
  final GestureTapDownCallback? onSecondaryTapDown;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final BorderRadius radius = BorderRadius.circular(AppRadius.sm);
    final Color foregroundColor = isSelected
        ? colorScheme.primary
        : colorScheme.onSurface;

    final Widget content = SizedBox(
      height: _sidebarRowHeight,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: Material(
              color: isSelected
                  ? colorScheme.primary.withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: radius,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                mouseCursor: SystemMouseCursors.click,
                borderRadius: radius,
                onTap: onTap,
                onSecondaryTapDown: onSecondaryTapDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: _sidebarRowInset,
                  ),
                  child: Row(
                    children: <Widget>[
                      leading,
                      const SizedBox(width: _sidebarLeadingGap),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.listTitleFrom(
                            colorScheme,
                          ).copyWith(color: foregroundColor),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (isSelected)
            Positioned(
              left: 0,
              top: 11,
              bottom: 11,
              child: Container(
                width: 3,
                decoration: BoxDecoration(
                  color: colorScheme.primary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
        ],
      ),
    );

    final String? message = tooltip;
    if (message == null) {
      return content;
    }

    return Tooltip(
      message: message,
      waitDuration: const Duration(milliseconds: 600),
      child: content,
    );
  }
}

class _SidebarFooter extends StatelessWidget {
  const _SidebarFooter({
    required this.isSettingsSelected,
    required this.onSettings,
  });

  final bool isSettingsSelected;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          height: 1,
          color: appDividerColor(context).withValues(alpha: 0.45),
        ),
        const SizedBox(height: AppSpacing.xs),
        _SidebarFooterRow(
          icon: Icons.settings_rounded,
          label: '设置',
          isSelected: isSettingsSelected,
          onTap: onSettings,
        ),
      ],
    );
  }
}

class _SidebarFooterRow extends StatelessWidget {
  const _SidebarFooterRow({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final BorderRadius radius = BorderRadius.circular(AppRadius.sm);
    final Color foregroundColor = isSelected
        ? colorScheme.primary
        : colorScheme.onSurfaceVariant;

    return SizedBox(
      height: 32,
      child: Material(
        color: isSelected
            ? colorScheme.primary.withValues(alpha: 0.10)
            : Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _sidebarRowInset),
            child: Row(
              children: <Widget>[
                Icon(icon, size: 17, color: foregroundColor),
                const SizedBox(width: _sidebarLeadingGap),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: foregroundColor,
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
}

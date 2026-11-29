import 'package:bilimusic/common/components/cached_avatar.dart';
import 'package:bilimusic/common/components/cached_image.dart';
import 'package:bilimusic/common/components/common_attach_menu.dart';
import 'package:bilimusic/common/components/desktop/desktop_page_header.dart';
import 'package:bilimusic/common/components/glass_panel.dart';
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
import 'package:bilimusic/feature/favorites/domain/favorite_entry.dart';
import 'package:bilimusic/feature/favorites/domain/favorites_state.dart';
import 'package:bilimusic/feature/favorites/logic/favorites_controller.dart';
import 'package:bilimusic/feature/favorites/logic/favorites_index.dart';
import 'package:bilimusic/feature/favorites/ui/components/collection_name_dialog.dart';
import 'package:bilimusic/feature/profile/ui/components/remote_collection_import_dialog.dart';
import 'package:bilimusic/feature/recent/domain/recent_playback_entry.dart';
import 'package:bilimusic/feature/recent/logic/recent_playback_controller.dart';
import 'package:bilimusic/feature/setting/logic/appearance_setting_logic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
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
    final bool isThemeSelected = widget.currentLocation.startsWith(
      '/settings/theme',
    );
    final bool isAboutSelected = widget.currentLocation.startsWith(
      '/settings/about',
    );
    final bool isSettingsSelected =
        widget.currentLocation.startsWith('/settings') &&
        !isThemeSelected &&
        !isAboutSelected;
    final bool isLoggedIn =
        (ref.watch(biliSessionControllerProvider)?.isLoggedIn ?? false);
    final List<FavoriteCollection> visibleCollections =
        <FavoriteCollection>[
          ...favoritesState.collections.where(
            (FavoriteCollection collection) =>
                collection.isLocal && !collection.isSystem,
          ),
          if (isLoggedIn)
            ...favoritesState.collections.where(
              (FavoriteCollection collection) => collection.isRemote,
            ),
        ]..sort(
          (FavoriteCollection left, FavoriteCollection right) =>
              right.updatedAt.compareTo(left.updatedAt),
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
                        Icons.home_outlined,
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
                        Icons.shuffle_rounded,
                        widget.currentLocation == '/radar',
                        colorScheme,
                      ),
                      title: '刷歌',
                      tooltip: '刷歌',
                      isSelected: widget.currentLocation == '/radar',
                      onTap: () => context.go('/radar'),
                    ),
                    _SidebarRow(
                      leading: _sidebarIcon(
                        Icons.search_rounded,
                        widget.currentLocation == '/search',
                        colorScheme,
                      ),
                      title: '搜索',
                      tooltip: '搜索',
                      isSelected: widget.currentLocation == '/search',
                      onTap: () => context.go('/search'),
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
                      _showCollectionContextMenu(
                        context: context,
                        ref: ref,
                        collection: favoritesState.likedCollection,
                        globalPosition: details.globalPosition,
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
                _SidebarPlaylistSection(
                  collections: visibleCollections,
                  currentLocation: widget.currentLocation,
                  onAddPressed: () => _handleAddPressed(context, ref),
                  onCollectionSecondaryTap:
                      (FavoriteCollection collection, TapDownDetails details) {
                        _showCollectionContextMenu(
                          context: context,
                          ref: ref,
                          collection: collection,
                          globalPosition: details.globalPosition,
                        );
                      },
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _SidebarFooter(
            isSettingsSelected: isSettingsSelected,
            isAppearanceSelected: isThemeSelected,
            isAboutSelected: isAboutSelected,
            onSettings: () => context.go('/settings'),
            onAppearance: () => context.go('/settings/theme'),
            onAbout: () => context.go('/settings/about'),
          ),
        ],
      ),
    );
  }

  Future<void> _showCreateCollectionDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final bool useGlass = ref.read(appearanceSettingLogicProvider);
    final String? result = await showDialog<String>(
      context: context,
      useRootNavigator: true,
      barrierColor: useGlass ? appGlassBarrierColor() : null,
      builder: (BuildContext context) {
        return CollectionNameDialog(
          title: '新建歌单',
          hintText: '例如：深夜循环',
          confirmText: '创建',
          glass: ref.read(appearanceSettingLogicProvider),
        );
      },
    );

    if (result == null) {
      return;
    }

    final String trimmedName = result.trim();
    if (trimmedName.isEmpty) {
      ToastUtil.show('歌单名称不能为空');
      return;
    }

    if (!context.mounted) return;

    final FavoriteCollection? collection = await ref
        .read(favoritesControllerProvider.notifier)
        .createCollection(trimmedName);
    if (collection == null) {
      ToastUtil.show('歌单名称已存在');
    }
  }

  Future<void> _showRemoteImportDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final FavoritesController controller = ref.read(
      favoritesControllerProvider.notifier,
    );
    final bool useGlass = ref.read(appearanceSettingLogicProvider);
    final Color? barrierColor = useGlass ? appGlassBarrierColor() : null;
    final FavoriteCollection? collection = await showDialog<FavoriteCollection>(
      context: context,
      useRootNavigator: true,
      barrierColor: barrierColor,
      builder: (BuildContext context) {
        return RemoteCollectionImportDialog(
          collectionsFuture: controller.fetchImportableRemoteCollections(),
          glass: ref.read(appearanceSettingLogicProvider),
        );
      },
    );

    if (!context.mounted || collection == null) {
      return;
    }

    final _RemoteImportMode? mode = await showDialog<_RemoteImportMode>(
      context: context,
      barrierColor: barrierColor,
      builder: (BuildContext context) {
        return SimpleDialog(
          title: Text('导入“${collection.name}”'),
          children: <Widget>[
            SimpleDialogOption(
              onPressed: () =>
                  Navigator.of(context).pop(_RemoteImportMode.localCopy),
              child: const ListTile(
                leading: Icon(Icons.playlist_add_check_rounded),
                title: Text('导入为本地歌单'),
                subtitle: Text('拷贝一份到本地，之后 B 站改动不影响这里'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            SimpleDialogOption(
              onPressed: () =>
                  Navigator.of(context).pop(_RemoteImportMode.bindAndSync),
              child: const ListTile(
                leading: Icon(Icons.sync_rounded),
                title: Text('绑定并保持同步'),
                subtitle: Text('与 B 站收藏夹双向同步，增删会同步到 B 站'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ],
        );
      },
    );
    if (!context.mounted || mode == null) return;

    if (mode == _RemoteImportMode.localCopy) {
      final FavoriteCollection? created = await controller
          .importRemoteCollectionAsLocal(collection);
      if (!context.mounted) {
        return;
      }
      ToastUtil.show(
        created == null ? '导入失败，请稍后重试' : '已导入为本地歌单“${created.name}”',
      );
      return;
    }

    await controller.bindRemoteCollection(collection);
    await controller.refreshRemoteCollectionItems(collectionId: collection.id);
    if (!context.mounted) {
      return;
    }
    ToastUtil.show('已绑定“${collection.name}”，将保持同步');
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

  Future<void> _handleAddPressed(BuildContext context, WidgetRef ref) async {
    final bool isLoggedIn =
        (ref.read(biliSessionControllerProvider)?.isLoggedIn ?? false);
    final _AddAction? action = await showDialog<_AddAction>(
      context: context,
      builder: (BuildContext context) {
        return SimpleDialog(
          title: const Text('添加歌单'),
          children: <Widget>[
            SimpleDialogOption(
              onPressed: () =>
                  Navigator.of(context).pop(_AddAction.localCreate),
              child: const ListTile(
                leading: Icon(Icons.playlist_add_rounded),
                title: Text('新建歌单'),
                subtitle: Text('只在本地保存，不同步 B 站'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            if (isLoggedIn)
              SimpleDialogOption(
                onPressed: () =>
                    Navigator.of(context).pop(_AddAction.remoteImport),
                child: const ListTile(
                  leading: Icon(Icons.cloud_download_outlined),
                  title: Text('从 B站收藏夹导入'),
                  subtitle: Text('默认拷贝一份到本地，也可选择绑定同步'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
          ],
        );
      },
    );

    if (!context.mounted || action == null) {
      return;
    }

    switch (action) {
      case _AddAction.localCreate:
        await _showCreateCollectionDialog(context, ref);
      case _AddAction.remoteImport:
        if (!isLoggedIn) {
          LoginPrompt.show(context, reason: '导入 B站收藏夹需要登录 B 站账号');
          return;
        }
        await _showRemoteImportDialog(context, ref);
    }
  }

  void _showCollectionContextMenu({
    required BuildContext context,
    required WidgetRef ref,
    required FavoriteCollection collection,
    required Offset globalPosition,
  }) {
    if (collection.isSystem && !collection.isRemote) {
      return;
    }
    final BuildContext sidebarContext = context;

    SmartDialog.showAttach<void>(
      maskColor: Colors.transparent,
      targetContext: null,
      targetBuilder: (Offset targetOffset, Size targetSize) {
        return Offset(globalPosition.dx + 70, globalPosition.dy);
      },
      alignment: Alignment.bottomLeft,
      clickMaskDismiss: true,
      keepSingle: true,
      builder: (BuildContext menuContext) {
        return Material(
          color: Theme.of(menuContext).colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: SizedBox(
              width: 144,
              child: CommonAttachMenu<_CollectionAction>(
                itemHeight: 40,
                items: <CommonAttachMenuItem<_CollectionAction>>[
                  if (!collection.isSystem)
                    CommonAttachMenuItem<_CollectionAction>(
                      value: _CollectionAction.rename,
                      label: '重命名',
                      icon: const SizedBox.shrink(),
                    ),
                  if (collection.isRemote)
                    const CommonAttachMenuItem<_CollectionAction>(
                      value: _CollectionAction.sync,
                      label: '同步',
                      icon: Icons.sync_rounded,
                    ),
                  if (collection.isRemote)
                    const CommonAttachMenuItem<_CollectionAction>(
                      value: _CollectionAction.remove,
                      label: '解除绑定',
                      icon: Icons.remove_circle_outline_rounded,
                    ),
                  if (!collection.isSystem && !collection.isRemote)
                    const CommonAttachMenuItem<_CollectionAction>(
                      value: _CollectionAction.uploadToRemote,
                      label: '上传到 B 站并同步',
                      icon: Icons.cloud_upload_outlined,
                    ),
                  if (!collection.isSystem)
                    const CommonAttachMenuItem<_CollectionAction>(
                      value: _CollectionAction.delete,
                      label: '删除',
                      icon: Icons.delete_outline_rounded,
                    ),
                ],
                onSelected: (_CollectionAction action) async {
                  switch (action) {
                    case _CollectionAction.rename:
                      await _showRenameCollectionDialog(
                        sidebarContext,
                        ref,
                        collection,
                      );
                    case _CollectionAction.delete:
                      await _showDeleteCollectionDialog(
                        sidebarContext,
                        ref,
                        collection,
                      );
                    case _CollectionAction.remove:
                      await _showRemoveRemoteCollectionDialog(
                        sidebarContext,
                        ref,
                        collection,
                      );
                    case _CollectionAction.sync:
                      SmartDialog.dismiss<void>();
                      await _syncRemoteCollection(
                        sidebarContext,
                        ref,
                        collection,
                      );
                    case _CollectionAction.uploadToRemote:
                      SmartDialog.dismiss<void>();
                      await _uploadCollectionToRemote(
                        sidebarContext,
                        ref,
                        collection,
                      );
                  }
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showRenameCollectionDialog(
    BuildContext context,
    WidgetRef ref,
    FavoriteCollection collection,
  ) async {
    final bool useGlass = ref.read(appearanceSettingLogicProvider);
    final String? result = await showDialog<String>(
      context: context,
      useRootNavigator: true,
      barrierColor: useGlass ? appGlassBarrierColor() : null,
      builder: (BuildContext context) {
        return CollectionNameDialog(
          title: '重命名歌单',
          hintText: '请输入歌单名称',
          confirmText: '保存',
          initialValue: collection.name,
          glass: ref.read(appearanceSettingLogicProvider),
        );
      },
    );

    if (result == null) {
      return;
    }

    final String trimmedName = result.trim();
    if (trimmedName.isEmpty) {
      ToastUtil.show('歌单名称不能为空');
      return;
    }

    if (trimmedName == collection.name.trim()) {
      return;
    }

    final bool renamed = await ref
        .read(favoritesControllerProvider.notifier)
        .renameCollection(collectionId: collection.id, name: trimmedName);
    if (!context.mounted) {
      return;
    }

    ToastUtil.show(renamed ? '已重命名歌单' : '歌单名称已存在');
  }

  Future<void> _showDeleteCollectionDialog(
    BuildContext context,
    WidgetRef ref,
    FavoriteCollection collection,
  ) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('删除歌单'),
          content: Text(
            collection.isRemote
                ? '确认删除“${collection.name}”？这会同时删除 B 站收藏夹，无法恢复。'
                : '确认删除“${collection.name}”？删除后无法恢复。',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('删除'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    final bool deleted = await ref
        .read(favoritesControllerProvider.notifier)
        .deleteCollection(collection.id);
    if (!context.mounted) {
      return;
    }

    ToastUtil.show(deleted ? '已删除歌单' : '删除失败');
  }

  Future<void> _showRemoveRemoteCollectionDialog(
    BuildContext context,
    WidgetRef ref,
    FavoriteCollection collection,
  ) async {
    if (!collection.isRemote) {
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('解除绑定'),
          content: Text(
            '确认解除“${collection.name}”与 App 的绑定？只会从列表移除，不会删除 B 站收藏夹。',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('解除绑定'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    final bool removed = await ref
        .read(favoritesControllerProvider.notifier)
        .removeRemoteCollection(collection.id);
    if (!context.mounted) {
      return;
    }

    if (removed &&
        widget.currentLocation == '/profile/favorites/${collection.id}') {
      context.go('/profile/favorites/${FavoriteCollection.likedCollectionId}');
    }
    ToastUtil.show(removed ? '已解除绑定' : '解除绑定失败');
  }

  Future<void> _syncRemoteCollection(
    BuildContext context,
    WidgetRef ref,
    FavoriteCollection collection,
  ) async {
    if (!collection.isRemote) {
      return;
    }

    ToastUtil.show('正在同步…');
    try {
      final RemoteCollectionSyncResult result = await ref
          .read(favoritesControllerProvider.notifier)
          .syncRemoteCollectionIfStale(collection.id, force: true);
      if (!context.mounted) {
        return;
      }

      switch (result) {
        case RemoteCollectionSyncResult.completed:
          ToastUtil.show('同步完成');
        case RemoteCollectionSyncResult.incomplete:
          ToastUtil.show('同步未完成，已使用本地数据');
        case RemoteCollectionSyncResult.skipped:
          return;
      }
    } on Object {
      if (!context.mounted) {
        return;
      }
      ToastUtil.show('网络歌单同步失败，请稍后重试');
    }
  }

  Future<void> _uploadCollectionToRemote(
    BuildContext context,
    WidgetRef ref,
    FavoriteCollection collection,
  ) async {
    if (collection.isRemote) {
      return;
    }
    final bool isLoggedIn =
        ref.read(biliSessionControllerProvider)?.isLoggedIn ?? false;
    if (!isLoggedIn) {
      LoginPrompt.show(context, reason: '上传到 B 站需要登录 B 站账号');
      return;
    }

    ToastUtil.show('正在上传“${collection.name}”到 B 站…');
    try {
      final FavoriteCollection? uploaded = await ref
          .read(favoritesControllerProvider.notifier)
          .uploadLocalCollectionToRemote(collection.id);
      if (!context.mounted) {
        return;
      }
      ToastUtil.show(uploaded == null ? '上传失败，请稍后重试' : '已上传到 B 站，之后增删会双向同步');
    } on Object catch (error) {
      if (!context.mounted) {
        return;
      }
      ToastUtil.show('上传失败：$error');
    }
  }
}

enum _CollectionAction { rename, delete, remove, sync, uploadToRemote }

enum _AddAction { localCreate, remoteImport }

enum _RemoteImportMode { localCopy, bindAndSync }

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
    this.count,
    this.trailing,
    this.tooltip,
    this.onSecondaryTapDown,
  });

  final Widget leading;
  final String title;
  final bool isSelected;
  final VoidCallback onTap;
  final int? count;
  final Widget? trailing;
  final String? tooltip;
  final GestureTapDownCallback? onSecondaryTapDown;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final BorderRadius radius = BorderRadius.circular(AppRadius.sm);
    final Color foregroundColor = isSelected
        ? colorScheme.primary
        : colorScheme.onSurface;
    final int? resolvedCount = count;
    final Widget? extraTrailing = trailing;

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
                      if (resolvedCount != null) ...<Widget>[
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          '$resolvedCount',
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.2,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurfaceVariant,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ],
                      if (extraTrailing != null) ...<Widget>[
                        const SizedBox(width: 6),
                        extraTrailing,
                      ],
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

class _SidebarPlaylistSection extends ConsumerWidget {
  const _SidebarPlaylistSection({
    required this.collections,
    required this.currentLocation,
    required this.onAddPressed,
    required this.onCollectionSecondaryTap,
  });

  final List<FavoriteCollection> collections;
  final String currentLocation;
  final VoidCallback onAddPressed;
  final void Function(FavoriteCollection collection, TapDownDetails details)
  onCollectionSecondaryTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final FavoritesIndex favoritesIndex = ref.watch(favoritesIndexProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DesktopSectionHeader(
          title: '我的歌单',
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xs + 2,
            AppSpacing.lg,
            AppSpacing.xs,
            AppSpacing.xs,
          ),
          trailing: SizedBox(
            width: 28,
            height: 28,
            child: IconButton(
              padding: EdgeInsets.zero,
              tooltip: '添加歌单',
              onPressed: onAddPressed,
              icon: Icon(
                Icons.add_rounded,
                size: 18,
                color: colorScheme.primary,
              ),
            ),
          ),
        ),
        if (collections.isEmpty)
          _EmptyPlaylistCard(onTap: onAddPressed)
        else
          for (
            int index = 0;
            index < collections.length;
            index += 1
          ) ...<Widget>[
            if (index > 0) const SizedBox(height: _sidebarRowGap),
            _buildCollectionRow(
              context: context,
              colorScheme: colorScheme,
              collection: collections[index],
              favoritesIndex: favoritesIndex,
            ),
          ],
      ],
    );
  }

  Widget _buildCollectionRow({
    required BuildContext context,
    required ColorScheme colorScheme,
    required FavoriteCollection collection,
    required FavoritesIndex favoritesIndex,
  }) {
    final List<FavoriteEntry> items = favoritesIndex.itemsForCollection(
      collection.id,
    );
    final FavoriteEntry? latestItem = items.isEmpty ? null : items.first;
    final int count = favoritesIndex.itemCountForCollection(collection.id);

    return _SidebarRow(
      leading: _SidebarPlaylistCover(coverUrl: latestItem?.coverUrl),
      title: collection.name,
      count: count > 0 ? count : null,
      trailing: collection.isRemote
          ? Tooltip(
              message: 'B站收藏夹同步',
              child: Icon(
                Icons.sync_rounded,
                size: 12,
                color: colorScheme.onSurfaceVariant,
              ),
            )
          : null,
      isSelected: currentLocation == '/profile/favorites/${collection.id}',
      onTap: () => context.go('/profile/favorites/${collection.id}'),
      onSecondaryTapDown: (TapDownDetails details) =>
          onCollectionSecondaryTap(collection, details),
    );
  }
}

class _SidebarFooter extends StatelessWidget {
  const _SidebarFooter({
    required this.isSettingsSelected,
    required this.isAppearanceSelected,
    required this.isAboutSelected,
    required this.onSettings,
    required this.onAppearance,
    required this.onAbout,
  });

  final bool isSettingsSelected;
  final bool isAppearanceSelected;
  final bool isAboutSelected;
  final VoidCallback onSettings;
  final VoidCallback onAppearance;
  final VoidCallback onAbout;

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
        _SidebarFooterRow(
          icon: Icons.palette_outlined,
          label: '外观',
          isSelected: isAppearanceSelected,
          onTap: onAppearance,
        ),
        _SidebarFooterRow(
          icon: Icons.info_outline_rounded,
          label: '关于',
          isSelected: isAboutSelected,
          onTap: onAbout,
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

class _SidebarPlaylistCover extends StatelessWidget {
  const _SidebarPlaylistCover({required this.coverUrl});

  final String? coverUrl;

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;

    return CommonCachedImage(
      imageUrl: coverUrl,
      width: 28,
      height: 28,
      fit: BoxFit.cover,
      borderRadius: BorderRadius.circular(8),
      placeholder: _SidebarPlaylistPlaceholder(primary: primary),
      errorWidget: _SidebarPlaylistPlaceholder(primary: primary),
    );
  }
}

class _SidebarPlaylistPlaceholder extends StatelessWidget {
  const _SidebarPlaylistPlaceholder({required this.primary});

  final Color primary;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            primary.withValues(alpha: 0.18),
            primary.withValues(alpha: 0.08),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Icon(Icons.queue_music_rounded, color: primary, size: 15),
    );
  }
}

class _EmptyPlaylistCard extends StatelessWidget {
  const _EmptyPlaylistCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: appSurfaceContainerColor(context, alpha: 0.45),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: appDividerColor(context).withValues(alpha: 0.6),
          width: 0.8,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm + 2),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.playlist_add_rounded,
                  size: 22,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: _sidebarLeadingGap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        '新建歌单',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '把喜欢的歌整理成歌单',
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

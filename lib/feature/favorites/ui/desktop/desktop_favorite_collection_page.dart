import 'dart:async';

import 'package:bilimusic/common/components/bottom_page_spacer.dart';
import 'package:bilimusic/common/components/cached_image.dart';
import 'package:bilimusic/common/components/desktop/desktop_page_header.dart';
import 'package:bilimusic/common/components/desktop/desktop_tab_switcher.dart';
import 'package:bilimusic/common/components/glass_panel.dart';
import 'package:bilimusic/common/components/page_app_bar.dart';
import 'package:bilimusic/common/components/status_view.dart';
import 'package:bilimusic/common/logger.dart';
import 'package:bilimusic/common/util/player_util.dart';
import 'package:bilimusic/common/util/toast_util.dart';
import 'package:bilimusic/core/theme/app_design.dart';
import 'package:bilimusic/feature/download/logic/download_controller.dart';
import 'package:bilimusic/feature/favorites/domain/favorite_collection.dart';
import 'package:bilimusic/feature/favorites/domain/favorite_entry.dart';
import 'package:bilimusic/feature/favorites/domain/favorites_state.dart';
import 'package:bilimusic/feature/favorites/domain/remote_collection_sync_state.dart';
import 'package:bilimusic/feature/favorites/logic/favorite_entry_search.dart';
import 'package:bilimusic/feature/favorites/logic/favorites_controller.dart';
import 'package:bilimusic/feature/favorites/logic/remote_collection_sync_controller.dart';
import 'package:bilimusic/feature/favorites/ui/components/desktop/desktop_favorite_collection_items_list.dart';
import 'package:bilimusic/feature/favorites/ui/components/favorite_collection_play_button.dart';
import 'package:bilimusic/feature/favorites/ui/components/favorite_collection_search_field.dart';
import 'package:bilimusic/feature/favorites/ui/components/favorite_entry_subtitle.dart';
import 'package:bilimusic/feature/favorites/ui/components/favorites_metadata_toolbar_buttons.dart';
import 'package:bilimusic/feature/favorites/ui/components/remote_collection_sync_status_bar.dart';
import 'package:bilimusic/feature/home/ui/components/collection_detail_header.dart';
import 'package:bilimusic/feature/player/domain/playable_item.dart';
import 'package:bilimusic/feature/player/domain/player_state.dart';
import 'package:bilimusic/feature/player/logic/player_controller.dart';
import 'package:bilimusic/feature/player/ui/components/player_collection_sheet.dart';
import 'package:bilimusic/feature/setting/logic/appearance_setting_logic.dart';
import 'package:bilimusic/feature/up/ui/components/favorite_up_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class DesktopFavoriteCollectionPage extends ConsumerStatefulWidget {
  const DesktopFavoriteCollectionPage({super.key, required this.collectionId});

  static final AppLogger _logger = AppLogger('DesktopFavoriteCollectionPage');

  final String collectionId;

  @override
  ConsumerState<DesktopFavoriteCollectionPage> createState() =>
      _DesktopFavoriteCollectionPageState();
}

class _DesktopFavoriteCollectionPageState
    extends ConsumerState<DesktopFavoriteCollectionPage> {
  static const double _pagePadding = 14;
  static const double _compactToolbarWidth = 560;
  static const double _actionRowMaxWidth = 400;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  Set<String> _selectedItemIds = <String>{};
  bool _selectionMode = false;
  int _selectedSection = 0;

  @override
  void initState() {
    super.initState();
    _scheduleSync();
  }

  @override
  void didUpdateWidget(covariant DesktopFavoriteCollectionPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.collectionId != widget.collectionId) {
      _resetSearchState();
      _selectedItemIds = <String>{};
      _selectionMode = false;
      _scheduleSync();
    }
  }

  RemoteCollectionSyncState get _syncState =>
      ref.watch(remoteCollectionSyncControllerProvider(widget.collectionId));

  Future<void> _triggerSync({bool force = false}) {
    return ref
        .read(
          remoteCollectionSyncControllerProvider(widget.collectionId).notifier,
        )
        .sync(force: force);
  }

  Future<void> _forceSync() => _triggerSync(force: true);

  void _scheduleSync() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(_triggerSync());
    });
  }

  Future<void> _loadMoreRemoteItems() {
    return ref
        .read(
          remoteCollectionSyncControllerProvider(widget.collectionId).notifier,
        )
        .loadMore();
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.metrics.extentAfter <= 200) {
      unawaited(_loadMoreRemoteItems());
    }
    return false;
  }

  Widget _buildRemoteLoadMoreFooter(bool isRemote) {
    if (!isRemote || !_syncState.hasMoreRemotePages) {
      return const BottomPageSpacer();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Center(
        child: _syncState.isLoadingMore
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : TextButton(
                onPressed: () => unawaited(_loadMoreRemoteItems()),
                child: const Text('加载更多'),
              ),
      ),
    );
  }

  @override
  void deactivate() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _resetSearchState();
    });
    super.deactivate();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _updateSearchQuery(String value) {
    setState(() {
      _searchQuery = value;
    });
  }

  void _clearSearchQuery() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
    });
  }

  void _resetSearchState() {
    if (_searchQuery.isEmpty && _searchController.text.isEmpty) {
      return;
    }

    _searchController.clear();
    setState(() {
      _searchQuery = '';
    });
  }

  void _setSelectionMode(bool enabled) {
    setState(() {
      _selectionMode = enabled;
      if (!enabled) {
        _selectedItemIds = <String>{};
      }
    });
  }

  void _setSelectedItemIds(Set<String> itemIds) {
    setState(() => _selectedItemIds = itemIds);
  }

  List<FavoriteEntry> _selectedItems(List<FavoriteEntry> items) {
    return items
        .where((FavoriteEntry item) => _selectedItemIds.contains(item.itemId))
        .toList(growable: false);
  }

  Future<void> _downloadSelectedItems(
    FavoriteCollection collection,
    List<FavoriteEntry> items,
  ) async {
    final List<PlayableItem> selectedItems = _selectedItems(items)
        .map(
          (FavoriteEntry item) => item.toPlayableItem(collection: collection),
        )
        .toList(growable: false);
    if (selectedItems.isEmpty) {
      return;
    }

    final DownloadController controller = ref.read(
      downloadControllerProvider.notifier,
    );
    int queuedCount = 0;
    for (final PlayableItem item in selectedItems) {
      if (await controller.download(item)) {
        queuedCount += 1;
      }
    }
    if (!mounted) {
      return;
    }
    _setSelectionMode(false);
    ToastUtil.show(queuedCount == 0 ? '已下载或正在下载' : '已加入下载队列 $queuedCount 首');
  }

  Future<void> _addSelectedItems(
    FavoriteCollection collection,
    List<FavoriteEntry> items,
  ) async {
    final List<PlayableItem> selectedItems = _selectedItems(items)
        .map(
          (FavoriteEntry item) => item.toPlayableItem(collection: collection),
        )
        .toList(growable: false);
    if (selectedItems.isEmpty) {
      return;
    }

    final bool? added = await showPlayerCollectionItemsSheet(
      context: context,
      items: selectedItems,
      glass: ref.read(appearanceSettingLogicProvider) ? GlassTone.frost : null,
    );
    if (added == true && mounted) {
      _setSelectionMode(false);
    }
  }

  Future<void> _deleteSelectedItems({
    required FavoriteCollection collection,
    required List<FavoriteEntry> items,
  }) async {
    final List<FavoriteEntry> selectedItems = _selectedItems(items);
    if (selectedItems.isEmpty) {
      return;
    }

    final bool? confirmed = await showAppConfirmDialog(
      context: context,
      useGlass: ref.read(appearanceSettingLogicProvider),
      title: '删除收藏',
      message: '确定从“${collection.name}”移除 ${selectedItems.length} 项吗？',
      confirmLabel: '删除',
    );
    if (confirmed != true || !mounted) {
      return;
    }

    int removedCount = 0;
    for (final FavoriteEntry item in selectedItems) {
      final bool removed = await ref
          .read(favoritesControllerProvider.notifier)
          .removeFromCollection(
            collectionId: collection.id,
            itemId: item.itemId,
          );
      if (removed) {
        removedCount++;
      }
    }

    if (!mounted) {
      return;
    }
    _setSelectionMode(false);
    ToastUtil.show(
      removedCount == selectedItems.length
          ? '已移除 $removedCount 项'
          : '已移除 $removedCount / ${selectedItems.length} 项',
    );
  }

  @override
  Widget build(BuildContext context) {
    final FavoritesState state = ref.watch(favoritesControllerProvider);
    FavoriteCollection? collection;
    for (final FavoriteCollection item in state.collections) {
      if (item.id == widget.collectionId) {
        collection = item;
        break;
      }
    }

    if (collection == null) {
      return Scaffold(
        appBar: const PageAppBar(title: Text('歌单')),
        body: const StatusView(icon: Icons.folder_off_outlined, title: '歌单不存在'),
      );
    }

    final FavoriteCollection resolvedCollection = collection;
    final List<FavoriteEntry> items = state.itemsForCollection(
      resolvedCollection.id,
    );
    final List<FavoriteEntry> visibleItems = filterFavoriteEntries(
      items,
      _searchQuery,
    );
    final List<PlayableItem> queueItems = visibleItems
        .map(
          (FavoriteEntry item) =>
              item.toPlayableItem(collection: resolvedCollection),
        )
        .toList(growable: false);
    final bool showLikedTabs = resolvedCollection.isLikedCollection;
    final Widget songsBody = _buildSongsBody(
      collection: resolvedCollection,
      items: items,
      visibleItems: visibleItems,
      queueItems: queueItems,
    );

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DesktopPageHeader(
            title: resolvedCollection.name,
            subtitle: resolvedCollection.isRemote ? 'B站 · 收藏夹' : '本地 · 歌单',
            padding: const EdgeInsets.fromLTRB(
              _pagePadding,
              AppSpacing.md,
              _pagePadding,
              0,
            ),
          ),
          if (showLikedTabs)
            DesktopTabSwitcher(
              labels: const <String>['歌曲', 'UP主'],
              selectedIndex: _selectedSection,
              onChanged: (int index) {
                setState(() {
                  _selectedSection = index;
                });
              },
              padding: const EdgeInsets.fromLTRB(
                _pagePadding,
                AppSpacing.sm,
                _pagePadding,
                AppSpacing.sm,
              ),
            ),
          Expanded(
            child: showLikedTabs
                ? switch (_selectedSection) {
                    1 => const FavoriteUpList(),
                    _ => songsBody,
                  }
                : songsBody,
          ),
        ],
      ),
    );
  }

  Widget _buildSongsBody({
    required FavoriteCollection collection,
    required List<FavoriteEntry> items,
    required List<FavoriteEntry> visibleItems,
    required List<PlayableItem> queueItems,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        RemoteCollectionSyncStatusBar(status: _syncState.status),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            _pagePadding,
            AppSpacing.md,
            _pagePadding,
            0,
          ),
          child: _buildCollectionCard(
            collection: collection,
            items: items,
            queueItems: queueItems,
          ),
        ),
        Expanded(
          child: _buildSongsContent(
            collection: collection,
            items: items,
            visibleItems: visibleItems,
            queueItems: queueItems,
          ),
        ),
      ],
    );
  }

  Widget _buildCollectionCard({
    required FavoriteCollection collection,
    required List<FavoriteEntry> items,
    required List<PlayableItem> queueItems,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return GlassPanel(
      settings: appFrostGlassSettings(context),
      shape: LiquidRoundedSuperellipse(
        borderRadius: AppRadius.xl,
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.45),
          width: 0.8,
        ),
      ),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          CollectionDetailHeader(
            coverUrl: _resolveCoverUrl(collection, items),
            chipLabel: collection.isRemote ? 'B站 · 收藏夹' : '本地 · 歌单',
            title: collection.name,
            meta: _buildMetaLabel(collection, items.length),
            subMeta: collection.isRemote ? '已与 B 站同步' : '仅保存在本机',
            coverFallbackIcon: collection.isLikedCollection
                ? Icons.favorite_rounded
                : Icons.queue_music_rounded,
          ),
          const SizedBox(height: AppSpacing.lg),
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _actionRowMaxWidth),
              child: CollectionActionRow(
                playAllKey: const Key('desktopFavoriteCollectionPlayAll'),
                canPlayAll: queueItems.isNotEmpty,
                onPlayAll: () =>
                    unawaited(_promptPlayCollection(collection, queueItems)),
                downloadKey: const Key('desktopFavoriteCollectionDownload'),
                onDownload: () =>
                    unawaited(_downloadCollection(collection, queueItems)),
                playAllLabel: '播放全部',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSongsContent({
    required FavoriteCollection collection,
    required List<FavoriteEntry> items,
    required List<FavoriteEntry> visibleItems,
    required List<PlayableItem> queueItems,
  }) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    if (items.isEmpty) {
      if (_syncState.hasFailed) {
        return StatusView(
          icon: Icons.wifi_off_rounded,
          iconColor: colorScheme.error,
          title: '网络歌单同步失败',
          description: '请检查网络后重试。',
          isRetrying: _syncState.isSyncing,
          onRetry: _triggerSync,
        );
      }
      return StatusView(
        icon: collection.isLikedCollection
            ? Icons.favorite_border_rounded
            : Icons.folder_open_rounded,
        iconColor: colorScheme.primary,
        title: '这个歌单还是空的',
        description: '先去搜索页或者播放器点亮爱心，喜欢的内容会出现在这里。',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildItemsToolbar(
          collection: collection,
          visibleItems: visibleItems,
          queueItems: queueItems,
        ),
        DesktopSectionHeader(
          title: '歌曲',
          padding: const EdgeInsets.fromLTRB(
            _pagePadding,
            AppSpacing.md,
            _pagePadding,
            AppSpacing.xs,
          ),
          trailing: visibleItems.isEmpty
              ? null
              : Text(
                  '共 ${visibleItems.length} 首',
                  style: AppTextStyles.meta(
                    theme,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
        ),
        Expanded(
          child: visibleItems.isEmpty
              ? CustomScrollView(
                  slivers: <Widget>[
                    SliverStatusView(
                      child: StatusView(
                        icon: Icons.search_off_rounded,
                        title: '没有结果？前往在线搜索试试',
                        actions: <Widget>[
                          TextButton.icon(
                            onPressed: () => context.go('/search'),
                            label: const Text('搜索'),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : DesktopFavoriteCollectionItemsList(
                  items: visibleItems,
                  footer: _buildRemoteLoadMoreFooter(collection.isRemote),
                  onNotification: _onScrollNotification,
                  selectedItemIds: _selectedItemIds,
                  selectionMode: _selectionMode,
                  onSelectionModeChanged: _setSelectionMode,
                  onSelectionChanged: _setSelectedItemIds,
                  onTapItem: (int itemIndex, FavoriteEntry item) async {
                    await _playCollectionItem(
                      context,
                      ref,
                      collection: collection,
                      queueItems: queueItems,
                      item: item,
                      index: itemIndex,
                    );
                  },
                  onPlayItem: (int itemIndex, FavoriteEntry item) async {
                    await _playCollectionItem(
                      context,
                      ref,
                      collection: collection,
                      queueItems: queueItems,
                      item: item,
                      index: itemIndex,
                    );
                  },
                  onMoreItem: (int itemIndex, FavoriteEntry item) async {
                    await _showItemActionSheet(
                      context,
                      ref,
                      collection: collection,
                      item: item,
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildItemsToolbar({
    required FavoriteCollection collection,
    required List<FavoriteEntry> visibleItems,
    required List<PlayableItem> queueItems,
  }) {
    if (_selectionMode) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          _pagePadding,
          AppSpacing.md,
          _pagePadding,
          0,
        ),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return _DesktopFavoriteBatchActionBar(
              selectedCount: _selectedItemIds.length,
              compact: constraints.maxWidth < _compactToolbarWidth,
              onAdd: () => _addSelectedItems(collection, visibleItems),
              onDownload: () =>
                  _downloadSelectedItems(collection, visibleItems),
              onDelete: () => _deleteSelectedItems(
                collection: collection,
                items: visibleItems,
              ),
              onExit: () => _setSelectionMode(false),
            );
          },
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        _pagePadding,
        AppSpacing.md,
        _pagePadding,
        0,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: FavoriteCollectionSearchField(
              controller: _searchController,
              query: _searchQuery,
              onChanged: _updateSearchQuery,
              onClear: _clearSearchQuery,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          MetadataBackfillButton(items: queueItems),
          if (collection.isRemote) ...<Widget>[
            const SizedBox(width: AppSpacing.sm),
            Tooltip(
              message: '同步网络歌单',
              child: IconButton(
                onPressed: _syncState.isSyncing ? null : _forceSync,
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 32,
                  height: 32,
                ),
                icon: _syncState.isSyncing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : HugeIcon(
                        icon: HugeIcons.strokeRoundedRefresh03,
                        size: 22,
                        strokeWidth: 1.8,
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _resolveCoverUrl(
    FavoriteCollection collection,
    List<FavoriteEntry> items,
  ) {
    final String cover = collection.coverUrl?.trim() ?? '';
    if (cover.isNotEmpty) {
      return cover;
    }
    for (final FavoriteEntry item in items) {
      if (item.coverUrl.trim().isNotEmpty) {
        return item.coverUrl;
      }
    }
    return '';
  }

  String _buildMetaLabel(FavoriteCollection collection, int count) {
    final String countLabel = '共 $count 首';
    final String? updatedLabel = _relativeUpdatedLabel(collection.updatedAt);
    if (updatedLabel == null) {
      return countLabel;
    }
    return '$countLabel · $updatedLabel';
  }

  Future<void> _promptPlayCollection(
    FavoriteCollection collection,
    List<PlayableItem> queueItems,
  ) async {
    if (queueItems.isEmpty) {
      return;
    }
    final FavoriteCollectionPlayMode? mode =
        await showFavoriteCollectionPlayModeSheet(context);
    if (mode == null) {
      return;
    }
    if (!mounted) {
      return;
    }
    await _playCollection(context, ref, collection, queueItems, mode);
  }

  Future<void> _downloadCollection(
    FavoriteCollection collection,
    List<PlayableItem> queueItems,
  ) async {
    if (queueItems.isEmpty) {
      return;
    }
    final bool? confirmed = await showAppConfirmDialog(
      context: context,
      useGlass: ref.read(appearanceSettingLogicProvider),
      title: '下载整个收藏夹？',
      message: '将把 ${queueItems.length} 首加入下载队列。',
      confirmLabel: '开始下载',
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final DownloadController controller = ref.read(
      downloadControllerProvider.notifier,
    );
    int queuedCount = 0;
    for (final PlayableItem item in queueItems) {
      if (await controller.download(item)) {
        queuedCount += 1;
      }
    }
    if (!mounted) {
      return;
    }
    ToastUtil.show(queuedCount == 0 ? '已下载或正在下载' : '已加入下载队列 $queuedCount 首');
  }

  Future<void> _playCollection(
    BuildContext context,
    WidgetRef ref,
    FavoriteCollection collection,
    List<PlayableItem> queueItems,
    FavoriteCollectionPlayMode mode,
  ) async {
    final bool shuffle = mode == FavoriteCollectionPlayMode.shuffle;
    final List<PlayableItem> items = shuffle
        ? (List<PlayableItem>.of(queueItems)..shuffle())
        : queueItems;
    await PlayerUtil.playQueueAndOpenPlayer(
      context,
      ref,
      items: items,
      sourceLabel: shuffle ? '${collection.name} · 随机' : collection.name,
    );
    ref.read(playerControllerProvider.notifier).setQueueMode(switch (mode) {
      FavoriteCollectionPlayMode.shuffle => PlayerQueueMode.shuffle,
      FavoriteCollectionPlayMode.loop => PlayerQueueMode.sequence,
    });
  }

  Future<void> _playCollectionItem(
    BuildContext context,
    WidgetRef ref, {
    required FavoriteCollection collection,
    required List<PlayableItem> queueItems,
    required FavoriteEntry item,
    required int index,
  }) async {
    final PlayableItem playableItem = item.toPlayableItem(
      collection: collection,
    );
    final int stableIndex = queueItems.indexWhere(
      (PlayableItem candidate) =>
          candidate.stableId == playableItem.stableId ||
          candidate.stableId == item.itemId,
    );
    if (stableIndex >= 0) {
      index = stableIndex;
    }
    if (queueItems.isEmpty || index < 0 || index >= queueItems.length) {
      return;
    }
    DesktopFavoriteCollectionPage._logger.d(
      '[FavoriteDebug] tapPlay | collection=${collection.name}, '
      'index=$index, queueLength=${queueItems.length}, '
      'itemStableId=${queueItems[index].stableId}, '
      'itemTitle=${queueItems[index].title}',
    );
    if (!context.mounted) {
      return;
    }
    await PlayerUtil.playQueueAndOpenPlayer(
      context,
      ref,
      items: queueItems,
      startIndex: index,
      sourceLabel: collection.name,
    );
  }

  Future<void> _showItemActionSheet(
    BuildContext context,
    WidgetRef ref, {
    required FavoriteCollection collection,
    required FavoriteEntry item,
  }) async {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final PlayableItem playableItem = item.toPlayableItem(
      collection: collection,
    );

    final bool useGlass = ref.read(appearanceSettingLogicProvider);
    Widget buildSheet(BuildContext sheetContext) {
      final double bottomInset = MediaQuery.of(sheetContext).viewInsets.bottom;

      return SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + bottomInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                  leading: CommonCachedImage(
                    imageUrl: item.coverUrl,
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                    borderRadius: BorderRadius.circular(14),
                    fallbackIcon: Icons.music_note_rounded,
                    iconColor: colorScheme.primary,
                    backgroundColor: colorScheme.primary.withValues(
                      alpha: 0.14,
                    ),
                  ),
                  title: Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  subtitle: Text(
                    buildFavoriteEntrySubtitle(item),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 2),
                _FavoriteActionTile(
                  icon: Icons.heart_broken_rounded,
                  title: '取消收藏',
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    final bool removed = await ref
                        .read(favoritesControllerProvider.notifier)
                        .removeFromCollection(
                          collectionId: collection.id,
                          itemId: item.itemId,
                        );
                    if (!context.mounted) {
                      return;
                    }
                    ToastUtil.show(
                      removed ? '已从“${collection.name}”移除' : '取消收藏失败',
                    );
                  },
                ),
                _FavoriteActionTile(
                  icon: Icons.playlist_add_rounded,
                  title: '加到歌单',
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    await showPlayerCollectionSheet(
                      context: context,
                      item: playableItem,
                      glass: ref.read(appearanceSettingLogicProvider)
                          ? GlassTone.frost
                          : null,
                    );
                  },
                ),
                _FavoriteActionTile(
                  icon: Icons.person_rounded,
                  title: '查看UP主',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _openOwnerPage(context, item);
                  },
                ),
                _FavoriteActionTile(
                  icon: Icons.bar_chart_rounded,
                  title: '统计',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    if (context.mounted) {
                      context.push('/statistics/song', extra: playableItem);
                    }
                  },
                ),
                _FavoriteActionTile(
                  icon: Icons.skip_next_rounded,
                  title: '下一首播放',
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    await ref
                        .read(playerControllerProvider.notifier)
                        .playNext(playableItem);
                    if (!context.mounted) {
                      return;
                    }
                    ToastUtil.show('已加入下一首');
                  },
                ),
                _FavoriteActionTile(
                  icon: Icons.library_add_rounded,
                  title: '添加全部分P',
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    await _enqueueAllParts(
                      context,
                      ref,
                      playableItem: playableItem,
                    );
                  },
                ),
                _FavoriteActionTile(
                  icon: Icons.share_rounded,
                  title: '分享',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    ToastUtil.show('分享功能暂未开放');
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (useGlass) {
      await showAppHalfSheet<void>(context: context, builder: buildSheet);
      return;
    }
    await showModalBottomSheet<void>(
      useRootNavigator: true,
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.66,
        ),
        child: buildSheet(sheetContext),
      ),
    );
  }

  Future<void> _enqueueAllParts(
    BuildContext context,
    WidgetRef ref, {
    required PlayableItem playableItem,
  }) async {
    try {
      final int addedCount = await PlayerUtil.enqueueAllParts(
        ref,
        playableItem,
      );
      if (!context.mounted) {
        return;
      }
      ToastUtil.show(addedCount > 0 ? '已加入 $addedCount 个分P' : '全部分P已在播放队列中');
    } on Object catch (error) {
      if (!context.mounted) {
        return;
      }
      ToastUtil.show('操作失败: $error');
    }
  }

  void _openOwnerPage(BuildContext context, FavoriteEntry item) {
    final int? ownerMid = item.ownerMid;
    if (ownerMid == null || ownerMid <= 0) {
      ToastUtil.show('暂无UP主信息');
      return;
    }
    context.push('/up/$ownerMid');
  }
}

class _DesktopFavoriteBatchActionBar extends StatelessWidget {
  const _DesktopFavoriteBatchActionBar({
    required this.selectedCount,
    required this.compact,
    required this.onAdd,
    required this.onDownload,
    required this.onDelete,
    required this.onExit,
  });

  final int selectedCount;
  final bool compact;
  final VoidCallback onAdd;
  final VoidCallback onDownload;
  final VoidCallback onDelete;
  final VoidCallback onExit;

  static const Size _buttonMinSize = Size(0, 36);
  static const EdgeInsetsGeometry _buttonPadding = EdgeInsets.symmetric(
    horizontal: AppSpacing.md,
  );
  static const TextStyle _buttonTextStyle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
  );
  static const RoundedRectangleBorder _buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.sm)),
  );

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool hasSelection = selectedCount > 0;
    final Color disabledForeground = colorScheme.onSurfaceVariant;

    final Widget selectionLabel = Text(
      '已选 $selectedCount 项',
      style: AppTextStyles.listTitleFrom(colorScheme),
    );
    final Widget addButton = FilledButton.icon(
      onPressed: hasSelection ? onAdd : null,
      icon: const Icon(Icons.playlist_add_rounded, size: 18),
      label: const Text('添加'),
      style: FilledButton.styleFrom(
        minimumSize: _buttonMinSize,
        padding: _buttonPadding,
        textStyle: _buttonTextStyle,
        shape: _buttonShape,
        disabledForegroundColor: disabledForeground,
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
    final Widget downloadButton = OutlinedButton.icon(
      onPressed: hasSelection ? onDownload : null,
      icon: const Icon(Icons.download_outlined, size: 18),
      label: const Text('下载'),
      style: OutlinedButton.styleFrom(
        minimumSize: _buttonMinSize,
        padding: _buttonPadding,
        textStyle: _buttonTextStyle,
        shape: _buttonShape,
        disabledForegroundColor: disabledForeground,
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
    final Widget deleteButton = OutlinedButton.icon(
      onPressed: hasSelection ? onDelete : null,
      icon: const Icon(Icons.delete_outline_rounded, size: 18),
      label: const Text('删除'),
      style: OutlinedButton.styleFrom(
        minimumSize: _buttonMinSize,
        padding: _buttonPadding,
        textStyle: _buttonTextStyle,
        shape: _buttonShape,
        foregroundColor: colorScheme.error,
        disabledForegroundColor: disabledForeground,
        side: BorderSide(color: colorScheme.error.withValues(alpha: 0.6)),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
    final Widget exitButton = TextButton.icon(
      onPressed: onExit,
      icon: const Icon(Icons.close_rounded, size: 18),
      label: const Text('退出批量操作'),
      style: TextButton.styleFrom(
        minimumSize: _buttonMinSize,
        padding: _buttonPadding,
        textStyle: _buttonTextStyle,
        shape: _buttonShape,
        foregroundColor: colorScheme.onSurfaceVariant,
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: selectionLabel),
              exitButton,
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[addButton, downloadButton, deleteButton],
          ),
        ],
      );
    }

    return Row(
      children: <Widget>[
        selectionLabel,
        const SizedBox(width: AppSpacing.lg),
        addButton,
        const SizedBox(width: AppSpacing.sm),
        downloadButton,
        const SizedBox(width: AppSpacing.sm),
        deleteButton,
        const Spacer(),
        exitButton,
      ],
    );
  }
}

class _FavoriteActionTile extends StatelessWidget {
  const _FavoriteActionTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onTap: onTap,
    );
  }
}

String? _relativeUpdatedLabel(DateTime? updatedAt) {
  if (updatedAt == null) {
    return null;
  }
  final DateTime now = DateTime.now();
  final DateTime today = DateTime(now.year, now.month, now.day);
  final DateTime updatedDay = DateTime(
    updatedAt.year,
    updatedAt.month,
    updatedAt.day,
  );
  final int days = today.difference(updatedDay).inDays;
  if (days <= 0) {
    return '今天更新';
  }
  if (days == 1) {
    return '昨天更新';
  }
  if (days < 7) {
    return '$days 天前更新';
  }
  if (days < 30) {
    return '${days ~/ 7} 周前更新';
  }
  if (days < 365) {
    return '${days ~/ 30} 个月前更新';
  }
  return '${days ~/ 365} 年前更新';
}

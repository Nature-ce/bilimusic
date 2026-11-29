import 'package:bilimusic/common/components/cached_image.dart';
import 'package:bilimusic/core/theme/app_design.dart';
import 'package:bilimusic/common/components/glass_panel.dart';
import 'package:bilimusic/common/util/toast_util.dart';
import 'package:bilimusic/common/components/status_view.dart';
import 'package:bilimusic/feature/favorites/domain/favorite_collection.dart';
import 'package:bilimusic/feature/favorites/domain/favorites_state.dart';
import 'package:bilimusic/feature/favorites/logic/favorites_controller.dart';
import 'package:bilimusic/feature/favorites/logic/favorites_index.dart';
import 'package:bilimusic/feature/player/domain/playable_item.dart';
import 'package:bilimusic/feature/player/ui/components/player_queue_sheet.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<bool?> showPlayerCollectionSheet({
  required BuildContext context,
  required PlayableItem item,
  GlassTone? glass,
}) {
  return showPlayerCollectionItemsSheet(
    context: context,
    items: <PlayableItem>[item],
    glass: glass,
  );
}

Future<bool?> showPlayerCollectionItemsSheet({
  required BuildContext context,
  required List<PlayableItem> items,
  GlassTone? glass,
}) async {
  if (items.isEmpty) {
    return false;
  }

  if (glass != null) {
    final bool frost = glass == GlassTone.frost;
    return showModalBottomSheet<bool>(
      useRootNavigator: true,
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      // 白雾玻璃和首页播放队列用同一套：无遮罩、顶部圆角、带拖拽手柄。
      barrierColor: frost
          ? Colors.transparent
          : Colors.black.withValues(alpha: 0.34),
      clipBehavior: frost ? Clip.none : Clip.antiAlias,
      shape: frost ? null : const RoundedRectangleBorder(),
      builder: (BuildContext sheetContext) {
        if (frost) {
          return GlassPanel(
            settings: homeQueueSheetGlassSettings(sheetContext),
            shape: const LiquidVerticalRoundedSuperellipse(
              topRadius: AppRadius.xl,
              bottomRadius: 0,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const GlassDragHandle(tone: GlassTone.frost),
                Flexible(
                  child: SafeArea(
                    top: false,
                    child: _PlayerCollectionSheet(items: items),
                  ),
                ),
              ],
            ),
          );
        }
        // 烟熏玻璃（深色语境）用深色主题。
        return Theme(
          data: glassSurfaceTheme(sheetContext),
          child: GlassSheetPanel(
            tone: glass,
            child: Flexible(
              child: SafeArea(
                top: false,
                child: _PlayerCollectionSheet(items: items),
              ),
            ),
          ),
        );
      },
    );
  }

  return showModalBottomSheet<bool>(
    useRootNavigator: true,
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    // 和其它底部弹层保持一致：优先用主题的 bottomSheetTheme 背景（纯白），
    // 否则 colorScheme.surface 带种子色，和长按菜单的白底对不上。
    backgroundColor:
        Theme.of(context).bottomSheetTheme.backgroundColor ??
        Theme.of(context).colorScheme.surface,
    builder: (BuildContext context) {
      return SafeArea(child: _PlayerCollectionSheet(items: items));
    },
  );
}

class _PlayerCollectionSheet extends ConsumerStatefulWidget {
  const _PlayerCollectionSheet({required this.items});

  final List<PlayableItem> items;

  @override
  ConsumerState<_PlayerCollectionSheet> createState() =>
      _PlayerCollectionSheetState();
}

class _PlayerCollectionSheetState
    extends ConsumerState<_PlayerCollectionSheet> {
  @override
  Widget build(BuildContext context) {
    final FavoritesState favoritesState = ref.watch(
      favoritesControllerProvider,
    );
    final FavoritesIndex favoritesIndex = ref.watch(favoritesIndexProvider);
    final List<FavoriteCollection> collections = _collections(favoritesState);
    final ThemeData theme = Theme.of(context);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.5,
      minChildSize: 0.28,
      maxChildSize: 0.9,
      builder: (BuildContext context, ScrollController scrollController) {
        return Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '添加 ${widget.items.length} 首到歌单',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
              ),
            ),
            Expanded(
              child: collections.isEmpty
                  ? const StatusView(
                      icon: Icons.queue_music_outlined,
                      title: '暂无歌单',
                    )
                  : ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.only(bottom: 24),
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemCount: collections.length,
                      itemBuilder: (BuildContext context, int index) {
                        final FavoriteCollection collection =
                            collections[index];
                        final int addedItemCount = widget.items
                            .where(
                              (PlayableItem item) =>
                                  favoritesIndex.containsItemInCollection(
                                    collectionId: collection.id,
                                    item: item,
                                  ),
                            )
                            .length;
                        final int count = favoritesIndex.itemCountForCollection(
                          collection.id,
                        );

                        final String coverUrl =
                            collection.coverUrl?.trim() ?? '';
                        return _CollectionTile(
                          collection: collection,
                          coverUrl: coverUrl.isNotEmpty
                              ? coverUrl
                              : favoritesIndex
                                    .itemsForCollection(collection.id)
                                    .map((entry) => entry.coverUrl.trim())
                                    .firstWhere(
                                      (String url) => url.isNotEmpty,
                                      orElse: () => '',
                                    ),
                          count: collection.isRemote
                              ? collection.itemCount
                              : count,
                          addedItemCount: addedItemCount,
                          totalItemCount: widget.items.length,
                          onTap: () => _handleCollectionTap(
                            context: context,
                            collection: collection,
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  List<FavoriteCollection> _collections(FavoritesState state) {
    final List<FavoriteCollection> collections = state.collections
        .where((FavoriteCollection collection) {
          return collection.isRemote ||
              (collection.isLocal && !collection.isLikedCollection);
        })
        .toList(growable: false);
    collections.sort(
      (FavoriteCollection a, FavoriteCollection b) =>
          b.updatedAt.compareTo(a.updatedAt),
    );
    return collections;
  }

  Future<void> _handleCollectionTap({
    required BuildContext context,
    required FavoriteCollection collection,
  }) async {
    final FavoritesIndex favoritesIndex = ref.read(favoritesIndexProvider);
    final List<PlayableItem> itemsToAdd = widget.items
        .where(
          (PlayableItem item) => !favoritesIndex.containsItemInCollection(
            collectionId: collection.id,
            item: item,
          ),
        )
        .toList(growable: false);
    if (itemsToAdd.isEmpty) {
      ToastUtil.showCenter('已经添加过了', icon: Icons.error_outline_rounded);
      return;
    }
    Navigator.of(context).pop(true);

    int addedCount = 0;
    for (final PlayableItem item in itemsToAdd) {
      final bool added = await ref
          .read(favoritesControllerProvider.notifier)
          .addToCollection(collectionId: collection.id, item: item);
      if (added) {
        addedCount++;
      }
    }

    if (!context.mounted) {
      return;
    }
    ToastUtil.show(
      '已新增 $addedCount / ${itemsToAdd.length} 项到“${collection.name}”',
    );
  }
}

class _CollectionTile extends StatelessWidget {
  const _CollectionTile({
    required this.collection,
    required this.coverUrl,
    required this.count,
    required this.addedItemCount,
    required this.totalItemCount,
    required this.onTap,
  });

  final FavoriteCollection collection;
  final String coverUrl;
  final int count;
  final int addedItemCount;
  final int totalItemCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool allAdded = addedItemCount == totalItemCount;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: ColorFiltered(
            colorFilter: ColorFilter.mode(
              colorScheme.onSurface.withValues(alpha: allAdded ? 0.38 : 0),
              BlendMode.srcATop,
            ),
            child: Row(
              children: <Widget>[
                CommonCachedImage(
                  imageUrl: coverUrl,
                  width: 48,
                  height: 48,
                  borderRadius: BorderRadius.circular(4),
                  backgroundColor: colorScheme.surfaceContainerHighest,
                  iconColor: colorScheme.onSurfaceVariant.withValues(
                    alpha: 0.45,
                  ),
                  fallbackIcon: Icons.library_music_outlined,
                  iconSize: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        collection.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$count 首',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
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

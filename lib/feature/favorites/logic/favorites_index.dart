import 'package:bilimusic/feature/favorites/domain/favorite_collection.dart';
import 'package:bilimusic/feature/favorites/domain/favorite_entry.dart';
import 'package:bilimusic/feature/favorites/domain/favorite_membership.dart';
import 'package:bilimusic/feature/favorites/domain/favorites_state.dart';
import 'package:bilimusic/feature/favorites/logic/favorites_controller.dart';
import 'package:bilimusic/feature/player/domain/playable_item.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'favorites_index.g.dart';

@riverpod
FavoritesIndex favoritesIndex(Ref ref) {
  return FavoritesIndex.fromState(ref.watch(favoritesControllerProvider));
}

/// [FavoritesState] 的派生索引：列表行的「是否已收藏 / 每歌单计数 / 封面」
/// 查询全部变成 O(1)，不用每行重建 Set、Map 或排序。
class FavoritesIndex {
  FavoritesIndex._({
    required this.likedItemIds,
    required this.countByCollection,
    required this.itemsByCollection,
    required this.likedVideoPageKeys,
    required this.remoteCollectionIds,
    required this.itemIdsByCollection,
    required this.itemAidsByCollection,
    required this.itemBvidsByCollection,
  });

  factory FavoritesIndex.fromState(FavoritesState state) {
    final Map<String, FavoriteEntry> entriesByItemId = <String, FavoriteEntry>{
      for (final FavoriteEntry entry in state.entries) entry.itemId: entry,
    };
    final Map<String, List<FavoriteMembership>> membershipsByCollection =
        <String, List<FavoriteMembership>>{};
    for (final FavoriteMembership membership in state.memberships) {
      membershipsByCollection
          .putIfAbsent(membership.collectionId, () => <FavoriteMembership>[])
          .add(membership);
    }

    final Set<String> likedItemIds = <String>{};
    final Map<String, int> countByCollection = <String, int>{};
    final Map<String, Set<String>> itemIdsByCollection =
        <String, Set<String>>{};
    final Map<String, List<FavoriteEntry>> itemsByCollection =
        <String, List<FavoriteEntry>>{};
    for (final MapEntry<String, List<FavoriteMembership>> group
        in membershipsByCollection.entries) {
      final String collectionId = group.key;
      final List<FavoriteMembership> memberships = group.value;
      final Set<String> itemIds = <String>{
        for (final FavoriteMembership membership in memberships)
          membership.itemId,
      };
      itemIdsByCollection[collectionId] = itemIds;
      countByCollection[collectionId] = memberships.length;
      if (collectionId == FavoriteCollection.likedCollectionId) {
        likedItemIds.addAll(itemIds);
      }

      final List<FavoriteMembership> sorted =
          List<FavoriteMembership>.of(memberships)..sort(
            (FavoriteMembership left, FavoriteMembership right) =>
                right.addedAt.compareTo(left.addedAt),
          );
      final List<FavoriteEntry> items = <FavoriteEntry>[];
      for (final FavoriteMembership membership in sorted) {
        final FavoriteEntry? entry = entriesByItemId[membership.itemId];
        if (entry != null) {
          items.add(entry);
        }
      }
      itemsByCollection[collectionId] = items;
    }

    final Map<String, Set<int>> itemAidsByCollection = <String, Set<int>>{};
    final Map<String, Set<String>> itemBvidsByCollection =
        <String, Set<String>>{};
    for (final MapEntry<String, List<FavoriteEntry>> group
        in itemsByCollection.entries) {
      final Set<int> aids = <int>{};
      final Set<String> bvids = <String>{};
      for (final FavoriteEntry entry in group.value) {
        aids.add(entry.aid);
        if (entry.bvid.isNotEmpty) {
          bvids.add(entry.bvid);
        }
      }
      itemAidsByCollection[group.key] = aids;
      itemBvidsByCollection[group.key] = bvids;
    }

    // 与原实现一致：查询带 bvid 时只按 bvid 匹配，没有 bvid 时只按 aid 匹配，
    // 所以每个已收藏项要同时登记 aid 和 bvid 两个 key。
    final Set<String> likedVideoPageKeys = <String>{};
    for (final FavoriteEntry entry in state.entries) {
      if (!likedItemIds.contains(entry.itemId)) {
        continue;
      }
      final int? page = entry.page;
      if (page == null) {
        continue;
      }
      likedVideoPageKeys.add('a|${entry.aid}|$page');
      if (entry.bvid.isNotEmpty) {
        likedVideoPageKeys.add('b|${entry.bvid}|$page');
      }
    }

    return FavoritesIndex._(
      likedItemIds: likedItemIds,
      countByCollection: countByCollection,
      itemsByCollection: itemsByCollection,
      likedVideoPageKeys: likedVideoPageKeys,
      remoteCollectionIds: <String>{
        for (final FavoriteCollection collection in state.collections)
          if (collection.isRemote) collection.id,
      },
      itemIdsByCollection: itemIdsByCollection,
      itemAidsByCollection: itemAidsByCollection,
      itemBvidsByCollection: itemBvidsByCollection,
    );
  }

  final Set<String> likedItemIds;
  final Map<String, int> countByCollection;
  final Map<String, List<FavoriteEntry>> itemsByCollection;
  final Set<String> likedVideoPageKeys;
  final Set<String> remoteCollectionIds;
  final Map<String, Set<String>> itemIdsByCollection;
  final Map<String, Set<int>> itemAidsByCollection;
  final Map<String, Set<String>> itemBvidsByCollection;

  bool isLiked(PlayableItem item) {
    return likedItemIds.contains(item.stableId);
  }

  bool isLikedVideoPage({
    required int aid,
    required String bvid,
    required int page,
  }) {
    if (aid <= 0 && bvid.isEmpty) {
      return false;
    }
    final String key = bvid.isNotEmpty ? 'b|$bvid|$page' : 'a|$aid|$page';
    return likedVideoPageKeys.contains(key);
  }

  int itemCountForCollection(String collectionId) {
    return countByCollection[collectionId] ?? 0;
  }

  List<FavoriteEntry> itemsForCollection(String collectionId) {
    return itemsByCollection[collectionId] ?? const <FavoriteEntry>[];
  }

  bool isItemInCollection({
    required String collectionId,
    required String itemId,
  }) {
    return itemIdsByCollection[collectionId]?.contains(itemId) ?? false;
  }

  bool containsItemInCollection({
    required String collectionId,
    required PlayableItem item,
  }) {
    if (remoteCollectionIds.contains(collectionId)) {
      final Set<int>? aids = itemAidsByCollection[collectionId];
      final Set<String>? bvids = itemBvidsByCollection[collectionId];
      return (item.aid > 0 && (aids?.contains(item.aid) ?? false)) ||
          (item.bvid.isNotEmpty && (bvids?.contains(item.bvid) ?? false));
    }
    return isItemInCollection(
      collectionId: collectionId,
      itemId: item.stableId,
    );
  }
}

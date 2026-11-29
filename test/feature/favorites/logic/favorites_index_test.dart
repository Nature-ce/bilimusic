import 'package:bilimusic/feature/favorites/domain/favorite_collection.dart';
import 'package:bilimusic/feature/favorites/domain/favorite_entry.dart';
import 'package:bilimusic/feature/favorites/domain/favorite_membership.dart';
import 'package:bilimusic/feature/favorites/domain/favorites_state.dart';
import 'package:bilimusic/feature/favorites/logic/favorites_controller.dart';
import 'package:bilimusic/feature/favorites/logic/favorites_index.dart';
import 'package:bilimusic/feature/player/domain/playable_item.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime now = DateTime(2026);

  FavoriteCollection collection(String id, {bool isRemote = false}) {
    return FavoriteCollection(
      id: id,
      name: id,
      source: isRemote
          ? FavoriteCollectionSource.remote
          : FavoriteCollectionSource.local,
      remoteId: isRemote ? '1' : null,
      createdAt: now,
      updatedAt: now,
    );
  }

  FavoriteEntry entry({
    required String itemId,
    required int aid,
    required String bvid,
    required int? page,
    required String coverUrl,
  }) {
    return FavoriteEntry(
      itemId: itemId,
      aid: aid,
      bvid: bvid,
      title: itemId,
      author: 'author',
      coverUrl: coverUrl,
      page: page,
      createdAt: now,
      updatedAt: now,
    );
  }

  FavoriteMembership membership(String collectionId, String itemId, int day) {
    return FavoriteMembership.create(
      collectionId: collectionId,
      itemId: itemId,
      addedAt: now.add(Duration(days: day)),
    );
  }

  FavoritesState buildState() {
    return FavoritesState(
      collections: <FavoriteCollection>[
        FavoriteCollection.liked(now: now),
        collection('local:1'),
        collection('remote:1', isRemote: true),
      ],
      entries: <FavoriteEntry>[
        entry(
          itemId: 'bvid:BV1:cid:10',
          aid: 11,
          bvid: 'BV1',
          page: 1,
          coverUrl: 'cover-11',
        ),
        entry(
          itemId: 'aid:22',
          aid: 22,
          bvid: '',
          page: 1,
          coverUrl: 'cover-22',
        ),
        entry(
          itemId: 'bvid:BV3:cid:30',
          aid: 33,
          bvid: 'BV3',
          page: null,
          coverUrl: 'cover-33',
        ),
        entry(
          itemId: 'bvid:BV4:cid:40',
          aid: 44,
          bvid: 'BV4',
          page: 2,
          coverUrl: 'cover-44',
        ),
        entry(
          itemId: 'bvid:BV9:cid:90',
          aid: 99,
          bvid: 'BV9',
          page: 1,
          coverUrl: 'cover-99',
        ),
      ],
      memberships: <FavoriteMembership>[
        membership(FavoriteCollection.likedCollectionId, 'bvid:BV1:cid:10', 1),
        membership(FavoriteCollection.likedCollectionId, 'bvid:BV3:cid:30', 2),
        membership(FavoriteCollection.likedCollectionId, 'bvid:BV4:cid:40', 3),
        membership(FavoriteCollection.likedCollectionId, 'aid:22', 4),
        membership('local:1', 'bvid:BV1:cid:10', 5),
        membership('local:1', 'bvid:BV9:cid:90', 6),
        membership('local:1', 'missing-entry', 7),
        membership('remote:1', 'aid:22', 8),
        membership('remote:1', 'bvid:BV9:cid:90', 9),
      ],
    );
  }

  group('FavoritesIndex 派生数据', () {
    test('与 FavoritesState 的查询结果一一对应', () {
      final FavoritesState state = buildState();
      final FavoritesIndex index = FavoritesIndex.fromState(state);

      expect(_sorted(index.likedItemIds), _sorted(state.likedItemIds));
      for (final FavoriteCollection item in state.collections) {
        expect(
          index.itemCountForCollection(item.id),
          state.itemCountForCollection(item.id),
        );
        expect(
          index.itemsForCollection(item.id),
          state.itemsForCollection(item.id),
        );
      }
      expect(
        index.itemCountForCollection('unknown'),
        state.itemCountForCollection('unknown'),
      );
      expect(
        index.itemsForCollection('unknown'),
        state.itemsForCollection('unknown'),
      );
      expect(index.countByCollection, <String, int>{
        for (final FavoriteCollection item in state.collections)
          item.id: state.itemCountForCollection(item.id),
      });
    });

    test('itemsByCollection 按 addedAt 倒序排列', () {
      final FavoritesIndex index = FavoritesIndex.fromState(buildState());

      final List<FavoriteEntry> liked = index.itemsForCollection(
        FavoriteCollection.likedCollectionId,
      );
      expect(liked.map((FavoriteEntry item) => item.itemId).toList(), <String>[
        'aid:22',
        'bvid:BV4:cid:40',
        'bvid:BV3:cid:30',
        'bvid:BV1:cid:10',
      ]);

      final List<FavoriteEntry> local = index.itemsForCollection('local:1');
      expect(local.map((FavoriteEntry item) => item.itemId).toList(), <String>[
        'bvid:BV9:cid:90',
        'bvid:BV1:cid:10',
      ]);
      expect(
        index.itemCountForCollection('local:1'),
        local.length + 1,
        reason: '缺失 entry 的 membership 只计入数量，不出现在列表里',
      );
    });
  });

  group('FavoritesIndex 收藏判断', () {
    test('isLiked 与原实现一致', () {
      final FavoritesState state = buildState();
      final FavoritesIndex index = FavoritesIndex.fromState(state);
      for (final PlayableItem item in _items) {
        expect(index.isLiked(item), state.isLiked(item));
      }
    });

    test('isLikedVideoPage 与原实现语义一致（含 aid<=0 且 bvid 为空的边界）', () {
      final FavoritesState state = buildState();
      final FavoritesIndex index = FavoritesIndex.fromState(state);

      final List<(int, String, int, bool)> cases = <(int, String, int, bool)>[
        (11, 'BV1', 1, true),
        (11, '', 1, true),
        (11, 'BV1', 2, false),
        (11, 'BVother', 1, false),
        (22, '', 1, true),
        (22, 'BV2', 1, false),
        (0, 'BV1', 1, true),
        (-5, 'BV4', 2, true),
        (0, '', 1, false),
        (-1, '', 1, false),
        (99, 'BV9', 1, false),
        (33, 'BV3', 1, false),
        (44, 'BV4', 2, true),
        (44, '', 2, true),
        (123, 'BV123', 1, false),
      ];
      for (final (int aid, String bvid, int page, bool expected) in cases) {
        final String reason = 'aid=$aid bvid=$bvid page=$page';
        expect(
          index.isLikedVideoPage(aid: aid, bvid: bvid, page: page),
          state.isLikedVideoPage(aid: aid, bvid: bvid, page: page),
          reason: '$reason 与原实现不一致',
        );
        expect(
          index.isLikedVideoPage(aid: aid, bvid: bvid, page: page),
          expected,
          reason: '$reason 与预期不一致',
        );
      }
    });

    test('containsItemInCollection 与原实现一致（本地 / 网络歌单）', () {
      final FavoritesState state = buildState();
      final FavoritesIndex index = FavoritesIndex.fromState(state);
      for (final PlayableItem item in _items) {
        for (final String collectionId in <String>['local:1', 'remote:1']) {
          expect(
            index.containsItemInCollection(
              collectionId: collectionId,
              item: item,
            ),
            state.containsItemInCollection(
              collectionId: collectionId,
              item: item,
            ),
            reason: '${item.stableId} @ $collectionId',
          );
          expect(
            index.isItemInCollection(
              collectionId: collectionId,
              itemId: item.stableId,
            ),
            state.isItemInCollection(
              collectionId: collectionId,
              itemId: item.stableId,
            ),
            reason: '${item.stableId} @ $collectionId',
          );
        }
      }
    });
  });

  group('favoritesIndexProvider', () {
    test('同一份 state 只构造一次索引', () {
      final ProviderContainer container = ProviderContainer(
        overrides: [
          favoritesControllerProvider.overrideWithValue(buildState()),
        ],
      );
      addTearDown(container.dispose);
      final ProviderSubscription<FavoritesIndex> subscription = container
          .listen(favoritesIndexProvider, (_, _) {});
      addTearDown(subscription.close);

      final FavoritesIndex first = container.read(favoritesIndexProvider);
      final FavoritesIndex second = container.read(favoritesIndexProvider);
      expect(identical(first, second), isTrue);
      expect(
        identical(first.itemsByCollection, second.itemsByCollection),
        isTrue,
      );
      expect(
        identical(first.countByCollection, second.countByCollection),
        isTrue,
      );
      expect(
        first.itemCountForCollection(FavoriteCollection.likedCollectionId),
        4,
      );
    });

    test('收藏状态变化后会重建索引', () {
      final ProviderContainer container = ProviderContainer(
        overrides: [favoritesControllerProvider.overrideWith(_Favorites.new)],
      );
      addTearDown(container.dispose);
      final ProviderSubscription<FavoritesIndex> subscription = container
          .listen(favoritesIndexProvider, (_, _) {});
      addTearDown(subscription.close);

      final FavoritesIndex empty = container.read(favoritesIndexProvider);
      expect(
        empty.itemCountForCollection(FavoriteCollection.likedCollectionId),
        0,
      );

      (container.read(favoritesControllerProvider.notifier) as _Favorites).set(
        buildState(),
      );
      final FavoritesIndex filled = container.read(favoritesIndexProvider);
      expect(identical(empty, filled), isFalse);
      expect(
        filled.itemCountForCollection(FavoriteCollection.likedCollectionId),
        4,
      );
      expect(filled.isLikedVideoPage(aid: 22, bvid: '', page: 1), isTrue);
    });
  });
}

List<String> _sorted(Set<String> values) {
  return values.toList(growable: false)..sort();
}

const List<PlayableItem> _items = <PlayableItem>[
  PlayableItem(
    aid: 11,
    bvid: 'BV1',
    title: 'title',
    author: 'author',
    coverUrl: '',
    cid: 10,
  ),
  PlayableItem(
    aid: 11,
    bvid: 'BV1',
    title: 'title',
    author: 'author',
    coverUrl: '',
  ),
  PlayableItem(
    aid: 22,
    bvid: '',
    title: 'title',
    author: 'author',
    coverUrl: '',
  ),
  PlayableItem(
    aid: 99,
    bvid: 'BV9',
    title: 'title',
    author: 'author',
    coverUrl: '',
  ),
  PlayableItem(
    aid: 123,
    bvid: 'BV123',
    title: 'title',
    author: 'author',
    coverUrl: '',
  ),
  PlayableItem(
    aid: 0,
    bvid: '',
    title: 'title',
    author: 'author',
    coverUrl: '',
  ),
];

class _Favorites extends FavoritesController {
  @override
  FavoritesState build() => const FavoritesState();

  void set(FavoritesState next) => state = next;
}

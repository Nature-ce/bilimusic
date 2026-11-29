import 'package:bilimusic/common/components/cached_image.dart';
import 'package:bilimusic/common/components/desktop/desktop_page_header.dart';
import 'package:bilimusic/core/bili/session/bili_session_controller.dart';
import 'package:bilimusic/core/theme/app_design.dart';
import 'package:bilimusic/core/theme/theme_colors.dart';
import 'package:bilimusic/feature/favorites/domain/favorite_collection.dart';
import 'package:bilimusic/feature/favorites/domain/favorite_entry.dart';
import 'package:bilimusic/feature/favorites/domain/favorites_state.dart';
import 'package:bilimusic/feature/favorites/logic/favorites_controller.dart';
import 'package:bilimusic/feature/favorites/logic/favorites_index.dart';
import 'package:bilimusic/feature/favorites/ui/components/desktop/desktop_collection_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class DesktopPlaylistsPage extends ConsumerWidget {
  const DesktopPlaylistsPage({super.key});

  static const double _gridMaxCrossAxisExtent = 220;
  static const double _gridMainAxisExtent = 176;
  static const double _gridSpacing = AppSpacing.md;
  static const double _pagePadding = AppSpacing.xl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FavoritesState favoritesState = ref.watch(
      favoritesControllerProvider,
    );
    final FavoritesIndex favoritesIndex = ref.watch(favoritesIndexProvider);
    final bool isLoggedIn =
        ref.watch(biliSessionControllerProvider)?.isLoggedIn ?? false;
    final List<FavoriteCollection> collections = _visibleCollections(
      favoritesState: favoritesState,
      isLoggedIn: isLoggedIn,
    );

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DesktopPageHeader(
            title: '我的歌单',
            subtitle: '共 ${collections.length} 个歌单',
            actions: <Widget>[
              DesktopHeaderAction(
                label: '新建',
                icon: Icons.add_rounded,
                onPressed: () =>
                    showAddCollectionMenu(context: context, ref: ref),
              ),
            ],
          ),
          Expanded(
            child: collections.isEmpty
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(
                      _pagePadding,
                      0,
                      _pagePadding,
                      AppSpacing.xxl,
                    ),
                    child: Center(
                      child: _EmptyPlaylistsCard(
                        onTap: () =>
                            showAddCollectionMenu(context: context, ref: ref),
                      ),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      _pagePadding,
                      0,
                      _pagePadding,
                      AppSpacing.xxl,
                    ),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: _gridMaxCrossAxisExtent,
                          mainAxisExtent: _gridMainAxisExtent,
                          mainAxisSpacing: _gridSpacing,
                          crossAxisSpacing: _gridSpacing,
                        ),
                    itemCount: collections.length,
                    // 右键菜单里的对话框和 Toast 用页面 context：删掉卡片后卡片 context 会失效。
                    itemBuilder: (BuildContext _, int index) {
                      final FavoriteCollection collection = collections[index];
                      final List<FavoriteEntry> items = favoritesIndex
                          .itemsForCollection(collection.id);
                      return _PlaylistCard(
                        collection: collection,
                        count: favoritesIndex.itemCountForCollection(
                          collection.id,
                        ),
                        coverUrl: items.firstOrNull?.coverUrl,
                        onTap: () =>
                            context.go('/profile/favorites/${collection.id}'),
                        onSecondaryTapDown: (TapDownDetails details) =>
                            showCollectionContextMenu(
                              context: context,
                              ref: ref,
                              collection: collection,
                              globalPosition: details.globalPosition,
                            ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  List<FavoriteCollection> _visibleCollections({
    required FavoritesState favoritesState,
    required bool isLoggedIn,
  }) {
    return <FavoriteCollection>[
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
  }
}

class _PlaylistCard extends StatelessWidget {
  const _PlaylistCard({
    required this.collection,
    required this.count,
    required this.coverUrl,
    required this.onTap,
    required this.onSecondaryTapDown,
  });

  static const double _contentPadding = AppSpacing.sm + 2;

  final FavoriteCollection collection;
  final int count;
  final String? coverUrl;
  final VoidCallback onTap;
  final GestureTapDownCallback onSecondaryTapDown;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: appCardSurfaceColor(context),
      borderRadius: BorderRadius.circular(AppRadius.md),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        onTap: onTap,
        onSecondaryTapDown: onSecondaryTapDown,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: SizedBox.expand(
                child: CommonCachedImage(
                  imageUrl: coverUrl,
                  fit: BoxFit.cover,
                  placeholder: _PlaylistCoverPlaceholder(
                    primary: colorScheme.primary,
                  ),
                  errorWidget: _PlaylistCoverPlaceholder(
                    primary: colorScheme.primary,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                _contentPadding,
                AppSpacing.sm,
                _contentPadding,
                _contentPadding,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    collection.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: <Widget>[
                      if (collection.isRemote) ...<Widget>[
                        Icon(
                          Icons.sync_rounded,
                          size: 12,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                      ],
                      Expanded(
                        child: Text(
                          '$count 首',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.metaFrom(
                            colorScheme,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaylistCoverPlaceholder extends StatelessWidget {
  const _PlaylistCoverPlaceholder({required this.primary});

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
      child: Center(
        child: Icon(Icons.queue_music_rounded, color: primary, size: 28),
      ),
    );
  }
}

class _EmptyPlaylistsCard extends StatelessWidget {
  const _EmptyPlaylistsCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Material(
        color: appCardSurfaceColor(context),
        borderRadius: BorderRadius.circular(AppRadius.md),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Icon(
                    Icons.playlist_add_rounded,
                    size: 22,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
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
                          fontSize: 14,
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

import 'package:bilimusic/common/components/common_attach_menu.dart';
import 'package:bilimusic/common/components/glass_panel.dart';
import 'package:bilimusic/common/components/login_required.dart';
import 'package:bilimusic/common/util/toast_util.dart';
import 'package:bilimusic/core/bili/session/bili_session_controller.dart';
import 'package:bilimusic/feature/favorites/domain/favorite_collection.dart';
import 'package:bilimusic/feature/favorites/logic/favorites_controller.dart';
import 'package:bilimusic/feature/favorites/ui/components/collection_name_dialog.dart';
import 'package:bilimusic/feature/profile/ui/components/remote_collection_import_dialog.dart';
import 'package:bilimusic/feature/setting/logic/appearance_setting_logic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';

enum _CollectionAction { rename, delete, remove, sync, uploadToRemote }

enum _AddAction { localCreate, remoteImport }

enum _RemoteImportMode { localCopy, bindAndSync }

void showCollectionContextMenu({
  required BuildContext context,
  required WidgetRef ref,
  required FavoriteCollection collection,
  required Offset globalPosition,
  ValueChanged<FavoriteCollection>? onRemoteCollectionRemoved,
}) {
  if (collection.isSystem && !collection.isRemote) {
    return;
  }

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
                      context: context,
                      ref: ref,
                      collection: collection,
                    );
                  case _CollectionAction.delete:
                    await _showDeleteCollectionDialog(
                      context: context,
                      ref: ref,
                      collection: collection,
                    );
                  case _CollectionAction.remove:
                    await _showRemoveRemoteCollectionDialog(
                      context: context,
                      ref: ref,
                      collection: collection,
                      onRemoteCollectionRemoved: onRemoteCollectionRemoved,
                    );
                  case _CollectionAction.sync:
                    SmartDialog.dismiss<void>();
                    await _syncRemoteCollection(
                      context: context,
                      ref: ref,
                      collection: collection,
                    );
                  case _CollectionAction.uploadToRemote:
                    SmartDialog.dismiss<void>();
                    await _uploadCollectionToRemote(
                      context: context,
                      ref: ref,
                      collection: collection,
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

Future<void> showAddCollectionMenu({
  required BuildContext context,
  required WidgetRef ref,
}) async {
  final bool isLoggedIn =
      ref.read(biliSessionControllerProvider)?.isLoggedIn ?? false;
  final _AddAction? action = await showDialog<_AddAction>(
    context: context,
    builder: (BuildContext context) {
      return SimpleDialog(
        title: const Text('添加歌单'),
        children: <Widget>[
          SimpleDialogOption(
            onPressed: () => Navigator.of(context).pop(_AddAction.localCreate),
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
      await _showCreateCollectionDialog(context: context, ref: ref);
    case _AddAction.remoteImport:
      if (!isLoggedIn) {
        LoginPrompt.show(context, reason: '导入 B站收藏夹需要登录 B 站账号');
        return;
      }
      await _showRemoteImportDialog(context: context, ref: ref);
  }
}

Future<void> _showCreateCollectionDialog({
  required BuildContext context,
  required WidgetRef ref,
}) async {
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

Future<void> _showRemoteImportDialog({
  required BuildContext context,
  required WidgetRef ref,
}) async {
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

Future<void> _showRenameCollectionDialog({
  required BuildContext context,
  required WidgetRef ref,
  required FavoriteCollection collection,
}) async {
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

Future<void> _showDeleteCollectionDialog({
  required BuildContext context,
  required WidgetRef ref,
  required FavoriteCollection collection,
}) async {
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

Future<void> _showRemoveRemoteCollectionDialog({
  required BuildContext context,
  required WidgetRef ref,
  required FavoriteCollection collection,
  ValueChanged<FavoriteCollection>? onRemoteCollectionRemoved,
}) async {
  if (!collection.isRemote) {
    return;
  }

  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) {
      return AlertDialog(
        title: const Text('解除绑定'),
        content: Text('确认解除“${collection.name}”与 App 的绑定？只会从列表移除，不会删除 B 站收藏夹。'),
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

  if (removed) {
    onRemoteCollectionRemoved?.call(collection);
  }
  ToastUtil.show(removed ? '已解除绑定' : '解除绑定失败');
}

Future<void> _syncRemoteCollection({
  required BuildContext context,
  required WidgetRef ref,
  required FavoriteCollection collection,
}) async {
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

Future<void> _uploadCollectionToRemote({
  required BuildContext context,
  required WidgetRef ref,
  required FavoriteCollection collection,
}) async {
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

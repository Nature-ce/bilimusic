import 'package:bilimusic/common/util/platform_util.dart';
import 'package:bilimusic/core/hive/hive_keys.dart';
import 'package:bilimusic/core/settings/app_settings_store.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'appearance_setting_logic.g.dart';

@riverpod
class AppearanceSettingLogic extends _$AppearanceSettingLogic {
  @override
  bool build() {
    if (PlatformUtil.isDesktop) {
      return false;
    }
    return ref
        .read(appSettingsStoreProvider)
        .readBool(HiveKeys.appearanceUseGlassBar, defaultValue: true);
  }

  Future<void> setUseGlassBar(bool value) async {
    await ref
        .read(appSettingsStoreProvider)
        .writeBool(HiveKeys.appearanceUseGlassBar, value);
    if (PlatformUtil.isDesktop) {
      return;
    }
    state = value;
  }
}

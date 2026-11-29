// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'favorites_index.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(favoritesIndex)
final favoritesIndexProvider = FavoritesIndexProvider._();

final class FavoritesIndexProvider
    extends $FunctionalProvider<FavoritesIndex, FavoritesIndex, FavoritesIndex>
    with $Provider<FavoritesIndex> {
  FavoritesIndexProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'favoritesIndexProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$favoritesIndexHash();

  @$internal
  @override
  $ProviderElement<FavoritesIndex> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  FavoritesIndex create(Ref ref) {
    return favoritesIndex(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FavoritesIndex value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FavoritesIndex>(value),
    );
  }
}

String _$favoritesIndexHash() => r'205a790612fe1febc81989bb7ca93bf64e8477f0';

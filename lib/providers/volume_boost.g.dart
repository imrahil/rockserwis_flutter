// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'volume_boost.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(VolumeBoostNotifier)
final volumeBoostProvider = VolumeBoostNotifierProvider._();

final class VolumeBoostNotifierProvider
    extends $NotifierProvider<VolumeBoostNotifier, VolumeBoost> {
  VolumeBoostNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'volumeBoostProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$volumeBoostNotifierHash();

  @$internal
  @override
  VolumeBoostNotifier create() => VolumeBoostNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(VolumeBoost value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<VolumeBoost>(value),
    );
  }
}

String _$volumeBoostNotifierHash() =>
    r'f122ead94f60a53632bdd4aa57a56427470b143f';

abstract class _$VolumeBoostNotifier extends $Notifier<VolumeBoost> {
  VolumeBoost build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<VolumeBoost, VolumeBoost>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<VolumeBoost, VolumeBoost>,
              VolumeBoost,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

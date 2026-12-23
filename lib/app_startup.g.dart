// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_startup.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(AppStartupNotifier)
final appStartupProvider = AppStartupNotifierProvider._();

final class AppStartupNotifierProvider
    extends $AsyncNotifierProvider<AppStartupNotifier, void> {
  AppStartupNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appStartupProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appStartupNotifierHash();

  @$internal
  @override
  AppStartupNotifier create() => AppStartupNotifier();
}

String _$appStartupNotifierHash() =>
    r'1e1db6fe3a9a27ce720e60e29b264091bd603411';

abstract class _$AppStartupNotifier extends $AsyncNotifier<void> {
  FutureOr<void> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<void>, void>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<void>, void>,
              AsyncValue<void>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

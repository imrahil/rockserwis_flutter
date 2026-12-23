// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'podcast_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(podcastRepository)
final podcastRepositoryProvider = PodcastRepositoryProvider._();

final class PodcastRepositoryProvider
    extends
        $FunctionalProvider<
          PodcastJsonRepository,
          PodcastJsonRepository,
          PodcastJsonRepository
        >
    with $Provider<PodcastJsonRepository> {
  PodcastRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'podcastRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$podcastRepositoryHash();

  @$internal
  @override
  $ProviderElement<PodcastJsonRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  PodcastJsonRepository create(Ref ref) {
    return podcastRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PodcastJsonRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PodcastJsonRepository>(value),
    );
  }
}

String _$podcastRepositoryHash() => r'e75ebd53b832a0dc7107c1eac64f8e44559fee4f';

@ProviderFor(fetchPodcasts)
final fetchPodcastsProvider = FetchPodcastsProvider._();

final class FetchPodcastsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Podcast>>,
          List<Podcast>,
          FutureOr<List<Podcast>>
        >
    with $FutureModifier<List<Podcast>>, $FutureProvider<List<Podcast>> {
  FetchPodcastsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'fetchPodcastsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$fetchPodcastsHash();

  @$internal
  @override
  $FutureProviderElement<List<Podcast>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<Podcast>> create(Ref ref) {
    return fetchPodcasts(ref);
  }
}

String _$fetchPodcastsHash() => r'087ad5e3daad76214b7d1427c91f0940fc0c7de6';

@ProviderFor(AllPodcasts)
final allPodcastsProvider = AllPodcastsProvider._();

final class AllPodcastsProvider
    extends $AsyncNotifierProvider<AllPodcasts, List<Podcast>> {
  AllPodcastsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'allPodcastsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$allPodcastsHash();

  @$internal
  @override
  AllPodcasts create() => AllPodcasts();
}

String _$allPodcastsHash() => r'b709464520dfab1d51e1deaa46e2e5c0040789fd';

abstract class _$AllPodcasts extends $AsyncNotifier<List<Podcast>> {
  FutureOr<List<Podcast>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<List<Podcast>>, List<Podcast>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<Podcast>>, List<Podcast>>,
              AsyncValue<List<Podcast>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Podcasts by [Podcast.podcastId], empty until they are loaded. Used for the
/// name and cover of an episode's podcast.

@ProviderFor(podcastsById)
final podcastsByIdProvider = PodcastsByIdProvider._();

/// Podcasts by [Podcast.podcastId], empty until they are loaded. Used for the
/// name and cover of an episode's podcast.

final class PodcastsByIdProvider
    extends
        $FunctionalProvider<
          Map<int, Podcast>,
          Map<int, Podcast>,
          Map<int, Podcast>
        >
    with $Provider<Map<int, Podcast>> {
  /// Podcasts by [Podcast.podcastId], empty until they are loaded. Used for the
  /// name and cover of an episode's podcast.
  PodcastsByIdProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'podcastsByIdProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$podcastsByIdHash();

  @$internal
  @override
  $ProviderElement<Map<int, Podcast>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Map<int, Podcast> create(Ref ref) {
    return podcastsById(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<int, Podcast> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<int, Podcast>>(value),
    );
  }
}

String _$podcastsByIdHash() => r'ad8c9909efecc5d18894faf0cadb6e1c4398a4c2';

@ProviderFor(favoritedPodcasts)
final favoritedPodcastsProvider = FavoritedPodcastsProvider._();

final class FavoritedPodcastsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Podcast>>,
          List<Podcast>,
          FutureOr<List<Podcast>>
        >
    with $FutureModifier<List<Podcast>>, $FutureProvider<List<Podcast>> {
  FavoritedPodcastsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'favoritedPodcastsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$favoritedPodcastsHash();

  @$internal
  @override
  $FutureProviderElement<List<Podcast>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<Podcast>> create(Ref ref) {
    return favoritedPodcasts(ref);
  }
}

String _$favoritedPodcastsHash() => r'8e9b3bb1eb06bdb26fe4c84febe045fa515e452f';

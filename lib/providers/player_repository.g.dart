// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'player_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(PlayerRepository)
final playerRepositoryProvider = PlayerRepositoryProvider._();

final class PlayerRepositoryProvider
    extends $NotifierProvider<PlayerRepository, EpisodePlayerState> {
  PlayerRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'playerRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$playerRepositoryHash();

  @$internal
  @override
  PlayerRepository create() => PlayerRepository();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EpisodePlayerState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EpisodePlayerState>(value),
    );
  }
}

String _$playerRepositoryHash() => r'd488bcaa30368674bb743c306c0a4affb8416986';

abstract class _$PlayerRepository extends $Notifier<EpisodePlayerState> {
  EpisodePlayerState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<EpisodePlayerState, EpisodePlayerState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<EpisodePlayerState, EpisodePlayerState>,
              EpisodePlayerState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The id of the episode in the player, or null when there is none. Lists
/// watch this rather than the player state, which changes during playback.

@ProviderFor(currentEpisodeId)
final currentEpisodeIdProvider = CurrentEpisodeIdProvider._();

/// The id of the episode in the player, or null when there is none. Lists
/// watch this rather than the player state, which changes during playback.

final class CurrentEpisodeIdProvider
    extends $FunctionalProvider<int?, int?, int?>
    with $Provider<int?> {
  /// The id of the episode in the player, or null when there is none. Lists
  /// watch this rather than the player state, which changes during playback.
  CurrentEpisodeIdProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentEpisodeIdProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentEpisodeIdHash();

  @$internal
  @override
  $ProviderElement<int?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  int? create(Ref ref) {
    return currentEpisodeId(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int?>(value),
    );
  }
}

String _$currentEpisodeIdHash() => r'69024545c5690fdbed4e1929ecceae63f68eb5b6';

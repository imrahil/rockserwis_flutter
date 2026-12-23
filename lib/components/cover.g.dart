// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cover.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Creates the image for a cover's URL. Tests override it.

@ProviderFor(coverImage)
final coverImageProvider = CoverImageProvider._();

/// Creates the image for a cover's URL. Tests override it.

final class CoverImageProvider
    extends
        $FunctionalProvider<
          ImageProvider<Object> Function(String url),
          ImageProvider<Object> Function(String url),
          ImageProvider<Object> Function(String url)
        >
    with $Provider<ImageProvider<Object> Function(String url)> {
  /// Creates the image for a cover's URL. Tests override it.
  CoverImageProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'coverImageProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$coverImageHash();

  @$internal
  @override
  $ProviderElement<ImageProvider<Object> Function(String url)> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ImageProvider<Object> Function(String url) create(Ref ref) {
    return coverImage(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ImageProvider<Object> Function(String url) value) {
    return $ProviderOverride(
      origin: this,
      providerOverride:
          $SyncValueProvider<ImageProvider<Object> Function(String url)>(value),
    );
  }
}

String _$coverImageHash() => r'88d4b8797f8bda9636a683ed96bcb1c2b6e992e9';

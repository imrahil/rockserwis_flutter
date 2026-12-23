import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:rockserwis_podcaster/api/api.dart';
import 'package:rockserwis_podcaster/models/episode.dart';
import 'package:rockserwis_podcaster/providers/podcast_repository.dart';
import 'package:rockserwis_podcaster/utils/app_theme_data.dart';

part 'cover.g.dart';

/// Creates the image for a cover's URL. Tests override it.
@Riverpod(keepAlive: true)
ImageProvider Function(String url) coverImage(Ref ref) =>
    (url) => CachedNetworkImageProvider(url);

/// The episode's own cover, or its podcast's when it has none.
String episodeCoverPath(WidgetRef ref, Episode episode) {
  if (episode.imgPath != '') return episode.imgPath;

  return ref.watch(
    podcastsByIdProvider.select(
      (podcasts) => podcasts[episode.podcastId]?.image ?? '',
    ),
  );
}

/// A square podcast or episode cover that fills the width it is given.
class Cover extends ConsumerWidget {
  const Cover({super.key, required this.path, this.size, this.radius = 12});

  final String path;
  final double? size;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: Icon(Icons.podcasts, color: scheme.onSurfaceVariant),
      ),
    );

    Widget image(double width) {
      if (path == '') return placeholder;

      // Covers are 1000 px wide: decode them no larger than they are shown.
      final cacheWidth = (width * MediaQuery.devicePixelRatioOf(context))
          .round();
      final url = ref.watch(apiRepositoryProvider).getImagePath(path);

      return Image(
        image: ResizeImage.resizeIfNeeded(
          cacheWidth,
          null,
          ref.watch(coverImageProvider)(url),
        ),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (context, error, stackTrace) => placeholder,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded) return child;
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            layoutBuilder: (current, previous) =>
                Stack(fit: StackFit.expand, children: [...previous, ?current]),
            child: frame == null ? placeholder : child,
          );
        },
      );
    }

    return SizedBox(
      width: size,
      child: AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: LayoutBuilder(
            builder: (context, constraints) => image(constraints.maxWidth),
          ),
        ),
      ),
    );
  }
}

/// Themes [child] with colours taken from a cover. Until the cover is loaded,
/// or when it has no colour of its own, [child] keeps the app's neutral theme.
class CoverTheme extends ConsumerStatefulWidget {
  const CoverTheme({super.key, required this.path, required this.child});

  final String path;
  final Widget child;

  @override
  ConsumerState<CoverTheme> createState() => _CoverThemeState();
}

class _CoverThemeState extends ConsumerState<CoverTheme> {
  /// Null for covers without a usable colour.
  static final Map<(String, Brightness), ThemeData?> _themes = {};

  (String, Brightness)? _key;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(CoverTheme oldWidget) {
    super.didUpdateWidget(oldWidget);
    _load();
  }

  Future<void> _load() async {
    final key = (widget.path, Theme.of(context).brightness);
    if (key == _key) return;
    _key = key;
    if (widget.path == '' || _themes.containsKey(key)) return;

    final url = ref.read(apiRepositoryProvider).getImagePath(widget.path);
    try {
      final scheme = await ColorScheme.fromImageProvider(
        provider: ref.read(coverImageProvider)(url),
        brightness: key.$2,
      );
      _themes[key] = _isFallback(scheme) ? null : buildAppTheme(scheme);
    } catch (_) {
      // Offline or a broken image: stay neutral and try again next time.
      return;
    }

    if (mounted && _key == key) setState(() {});
  }

  /// For black-and-white covers Flutter returns a scheme based on this blue,
  /// which has nothing to do with the cover.
  static bool _isFallback(ColorScheme scheme) =>
      scheme.primary ==
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF4285F4),
        brightness: scheme.brightness,
      ).primary;

  @override
  Widget build(BuildContext context) {
    final neutral = Theme.of(context).brightness == Brightness.dark
        ? darkTheme
        : lightTheme;

    return AnimatedTheme(
      data: _themes[_key] ?? neutral,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
      child: widget.child,
    );
  }
}

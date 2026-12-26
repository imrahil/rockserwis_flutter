import 'dart:async';
import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rockserwis_podcaster/api/api.dart';
import 'package:rockserwis_podcaster/app_routes.dart';
import 'package:rockserwis_podcaster/app_startup.dart';
import 'package:rockserwis_podcaster/components/scaffold.dart';
import 'package:rockserwis_podcaster/models/podcast.dart';
import 'package:rockserwis_podcaster/providers/audio_service.dart';
import 'package:rockserwis_podcaster/providers/download_repository.dart';
import 'package:rockserwis_podcaster/providers/download_settings.dart';
import 'package:rockserwis_podcaster/providers/media_library.dart';
import 'package:rockserwis_podcaster/screens/episodes_page.dart';
import 'package:rockserwis_podcaster/screens/favorites.dart';
import 'package:rockserwis_podcaster/screens/history_page.dart';
import 'package:rockserwis_podcaster/screens/login_page.dart';
import 'package:rockserwis_podcaster/screens/player.dart';
import 'package:rockserwis_podcaster/screens/podcasts_page.dart';
import 'package:rockserwis_podcaster/screens/settings_page.dart';
import 'package:rockserwis_podcaster/utils/app_theme_data.dart';
import 'package:rockserwis_podcaster/utils/app_theme_mode.dart';
import 'package:rockserwis_podcaster/utils/analytics.dart';
import 'package:rockserwis_podcaster/utils/diagnostics.dart';
import 'package:rockserwis_podcaster/utils/logger.dart';
import 'package:rockserwis_podcaster/utils/shared_preferences_provider.dart';

import 'utils/firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Diagnostics.start();

  // Firebase initialization & settings
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  Diagnostics.log('app', 'Firebase ready');

  FlutterError.onError = (errorDetails) {
    Diagnostics.log('app', 'UNCAUGHT Flutter error $errorDetails');
    FirebaseCrashlytics.instance.recordFlutterFatalError(errorDetails);
  };

  // Pass all uncaught asynchronous errors that aren't handled by the Flutter framework to Crashlytics
  PlatformDispatcher.instance.onError = (error, stack) {
    Diagnostics.log('app', 'UNCAUGHT $error\n$stack');
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };
  // -- Firebase

  final container = ProviderContainer();

  // * Preload SharedPreferences before calling runApp, as the AppStartupWidget
  // * depends on it in order to load the themeMode
  await container.read(sharedPreferencesProvider.future);

  // * Start the audio service and connect the media library Android Auto
  // * browses before runApp. When Android Auto starts the app in the
  // * background there is no activity, so the widget tree (and with it
  // * appStartupProvider) can't be relied on to do it.
  try {
    await container.read(mediaLibraryProvider.future);
  } catch (e, st) {
    // AppStartupWidget shows the error and offers a retry.
    logger.e('Could not start the audio service', error: e, stackTrace: st);
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: AppStartupWidget(
        onLoaded: (context) => const MusicPlayer(),
      ),
    ),
  );
}

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorPodcastsKey = GlobalKey<NavigatorState>();
final _shellNavigatorFavoritesKey = GlobalKey<NavigatorState>();
final _shellNavigatorHistoryKey = GlobalKey<NavigatorState>();
final _scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Slides the player up over the current screen, or fades it in when the
/// user turned animations off.
Widget _playerTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  if (MediaQuery.disableAnimationsOf(context)) {
    return FadeTransition(opacity: animation, child: child);
  }

  return SlideTransition(
    position: animation.drive(
      Tween(begin: const Offset(0, 1), end: Offset.zero)
          .chain(CurveTween(curve: Curves.easeOutQuart)),
    ),
    child: child,
  );
}

class MusicPlayer extends ConsumerStatefulWidget {
  const MusicPlayer({super.key});
  @override
  ConsumerState<MusicPlayer> createState() => _MusicPlayerState();
}

class _MusicPlayerState extends ConsumerState<MusicPlayer> {
  late final GoRouter _routerConfig;
  StreamSubscription<void>? _playbackErrorsSubscription;
  StreamSubscription<void>? _waitingForWifiSubscription;

  @override
  void initState() {
    super.initState();

    // Tell the user when playback stops because of an error (usually a lost
    // connection) instead of the player silently stopping. The audio service
    // is null if it failed to start.
    _playbackErrorsSubscription = ref
        .read(audioServiceProvider)
        .value
        ?.playbackErrors
        .listen((_) => _showPlaybackError());

    // Tell the user when a download waits for Wi-Fi ("Wi-Fi only" is on),
    // instead of showing a download that never starts.
    _waitingForWifiSubscription = ref
        .read(downloadRepositoryProvider)
        .waitingForWifi
        .listen((_) => _showWaitingForWifi());

    final isLogged = ref.read(apiRepositoryProvider).isLogged();

    _routerConfig = GoRouter(
      initialLocation: isLogged ? AppRoutes.podcasts : AppRoutes.login,
      navigatorKey: _rootNavigatorKey,
      routes: [
        GoRoute(
          path: AppRoutes.login,
          parentNavigatorKey: _rootNavigatorKey,
          builder: (BuildContext context, GoRouterState state) =>
              const LoginPage(),
        ),
        GoRoute(
          path: AppRoutes.settings,
          parentNavigatorKey: _rootNavigatorKey,
          builder: (BuildContext context, GoRouterState state) =>
              const SettingsPage(),
        ),
        GoRoute(
          path: AppRoutes.player,
          parentNavigatorKey: _rootNavigatorKey,
          pageBuilder: (context, state) => CustomTransitionPage(
            key: state.pageKey,
            transitionDuration: const Duration(milliseconds: 350),
            reverseTransitionDuration: const Duration(milliseconds: 250),
            transitionsBuilder: _playerTransition,
            child: const Player(),
          ),
        ),
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) {
            return ScaffoldWithNestedNavigation(
              navigationShell: navigationShell,
            );
          },
          branches: [
            StatefulShellBranch(
              navigatorKey: _shellNavigatorPodcastsKey,
              routes: [
                GoRoute(
                  path: AppRoutes.podcasts,
                  pageBuilder: (context, state) => const NoTransitionPage(
                    child: PodcastsPage(),
                  ),
                  routes: [
                    GoRoute(
                      path: AppRoutes.episodes,
                      builder: (context, state) {
                        Podcast currentPodcast = state.extra as Podcast;
                        return EpisodesPage(currentPodcast: currentPodcast);
                      },
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              navigatorKey: _shellNavigatorFavoritesKey,
              routes: [
                GoRoute(
                  path: '/favorites',
                  pageBuilder: (context, state) => const NoTransitionPage(
                    child: FavoritesPage(),
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              navigatorKey: _shellNavigatorHistoryKey,
              routes: [
                GoRoute(
                  path: AppRoutes.history,
                  pageBuilder: (context, state) => const NoTransitionPage(
                    child: HistoryPage(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );

    // Log a screen view on every navigation, including bottom-tab switches
    // inside the StatefulShellRoute, using the route pattern as screen name
    // (e.g. /podcasts/episodes).
    _routerConfig.routerDelegate.addListener(_logScreenView);
    WidgetsBinding.instance.addPostFrameCallback((_) => _logScreenView());
  }

  void _logScreenView() {
    final screenName =
        _routerConfig.routerDelegate.currentConfiguration.fullPath;
    if (screenName.isEmpty) return;
    ref.read(analyticsProvider).logScreenView(screenName);
  }

  void _showPlaybackError() {
    final messenger = _scaffoldMessengerKey.currentState;
    final audioHandler = ref.read(audioServiceProvider).value;
    if (messenger == null || audioHandler == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(audioHandler.isStreaming
            ? 'Connection lost. Check your network.'
            : "Couldn't play this episode."),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 10),
        action: SnackBarAction(
          label: 'Retry',
          onPressed: audioHandler.play,
        ),
      ));
  }

  void _showWaitingForWifi() {
    final messenger = _scaffoldMessengerKey.currentState;
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: const Text(
            'Download waits for Wi-Fi: "Wi-Fi only" is on in Settings.'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 10),
        action: SnackBarAction(
          label: 'Use mobile data',
          // Turning "Wi-Fi only" off also starts the queued downloads.
          onPressed: () =>
              ref.read(downloadSettingsProvider.notifier).setWifiOnly(false),
        ),
      ));
  }

  @override
  void dispose() {
    _playbackErrorsSubscription?.cancel();
    _waitingForWifiSubscription?.cancel();
    _routerConfig.routerDelegate.removeListener(_logScreenView);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(appThemeModeProvider);

    return MaterialApp.router(
      title: 'Rockserwis.fm Podcast Player',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _scaffoldMessengerKey,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      routerConfig: _routerConfig,
    );
  }
}

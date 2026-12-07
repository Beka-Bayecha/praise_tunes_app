import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/app/app.dart';
import 'package:app/app/localized_text.dart';
import 'package:app/app/theme.dart';
import 'package:app/models/song.dart';
import 'package:app/screens/equalizer_screen.dart';
import 'package:app/screens/player_screen.dart';
import 'package:app/screens/profile_screen.dart';
import 'package:app/screens/settings_screen.dart';
import 'package:app/services/audio_service.dart';
import 'package:app/widgets/album_artwork.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

late _FakeWebViewPlatform _webViewPlatform;

Future<void> _pumpUi(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _pumpApp(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

class _SwipeRecordingMusicPlayerService extends MusicPlayerService {
  int nextSkipRequests = 0;
  int previousSkipRequests = 0;

  @override
  Future<void> skipToNext() async {
    nextSkipRequests++;
  }

  @override
  Future<void> skipToPrevious() async {
    previousSkipRequests++;
  }
}

class _FakeWebViewPlatform extends WebViewPlatform {
  bool deferPageFinished = false;
  String? loadedHtml;
  _FakePlatformNavigationDelegate? navigationDelegate;

  @override
  PlatformWebViewController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams params,
  ) => _FakePlatformWebViewController(params, this);

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
    PlatformNavigationDelegateCreationParams params,
  ) => _FakePlatformNavigationDelegate(params);

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams params,
  ) => _FakePlatformWebViewWidget(params);
}

class _FakePlatformWebViewController extends PlatformWebViewController {
  _FakePlatformWebViewController(super.params, this.platform)
    : super.implementation();

  final _FakeWebViewPlatform platform;

  @override
  Future<void> setJavaScriptMode(JavaScriptMode javaScriptMode) async {}

  @override
  Future<void> setBackgroundColor(Color color) async {}

  @override
  Future<void> setPlatformNavigationDelegate(
    PlatformNavigationDelegate handler,
  ) async {
    platform.navigationDelegate = handler as _FakePlatformNavigationDelegate;
  }

  @override
  Future<void> loadHtmlString(String html, {String? baseUrl}) async {
    platform.loadedHtml = html;
    if (!platform.deferPageFinished) {
      platform.navigationDelegate?.onPageFinished?.call('about:blank');
    }
  }
}

class _FakePlatformNavigationDelegate extends PlatformNavigationDelegate {
  _FakePlatformNavigationDelegate(super.params) : super.implementation();

  PageEventCallback? onPageFinished;

  @override
  Future<void> setOnPageFinished(PageEventCallback onPageFinished) async {
    this.onPageFinished = onPageFinished;
  }

  @override
  Future<void> setOnWebResourceError(
    WebResourceErrorCallback onWebResourceError,
  ) async {}
}

class _FakePlatformWebViewWidget extends PlatformWebViewWidget {
  _FakePlatformWebViewWidget(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

Future<void> _openSettings(WidgetTester tester) async {
  await tester.tap(find.text('Settings').last);
  await _pumpUi(tester);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _webViewPlatform = _FakeWebViewPlatform();
    WebViewPlatform.instance = _webViewPlatform;
  });

  test('light mode preference is persisted and restored', () async {
    final appearance = AppAppearance();
    await appearance.load();
    expect(appearance.isLightMode, isFalse);

    await appearance.setLightMode(true);
    expect(appearance.isLightMode, isTrue);
    expect(appearance.themeMode, ThemeMode.light);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('praisetunes_light_mode'), isTrue);

    final restoredAppearance = AppAppearance();
    await restoredAppearance.load();
    expect(restoredAppearance.isLightMode, isTrue);
    expect(restoredAppearance.themeMode, ThemeMode.light);
    expect(AppTheme.background, const Color(0xFFF6F1E7));

    appearance.dispose();
    restoredAppearance.dispose();
  });

  test(
    'six additional languages map to supported locales and labels',
    () async {
      final appearance = AppAppearance();
      const languages = {
        'Español': 'es',
        'Français': 'fr',
        'العربية': 'ar',
        'हिन्दी': 'hi',
        'Português': 'pt',
        '中文': 'zh',
      };
      for (final entry in languages.entries) {
        await appearance.setLanguage(entry.key);
        expect(appearance.locale, Locale(entry.value));
        expect(
          AppTranslations.translate(entry.key, 'Play next'),
          isNot('Play next'),
        );
      }
      appearance.dispose();
    },
  );

  test('music player persists newly played songs', () async {
    final service = MusicPlayerService();
    final song = Song(
      title: 'Recent Song',
      artist: 'Recent Artist',
      category: 'Gospel',
      icon: '♫',
      path: 'content://media/external/audio/media/recent',
    );
    final savedHistory = Completer<void>();
    service.addListener(() {
      if (service.recentlyPlayedIds.firstOrNull == song.id &&
          !savedHistory.isCompleted) {
        savedHistory.complete();
      }
    });

    service.songQueue.add(song);
    service.notifyListeners();
    await savedHistory.future.timeout(const Duration(seconds: 2));

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getStringList('praisetunes_recently_played_song_ids'), [
      song.id,
    ]);
    service.dispose();
  });

  testWidgets('Melos app loads', (WidgetTester tester) async {
    final serviceFuture = Completer<MusicPlayerService>();
    await tester.pumpWidget(
      PraiseTunesApp(audioServiceFuture: serviceFuture.future),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('startup-svg-webview')), findsOneWidget);
    expect(_webViewPlatform.loadedHtml, contains('@keyframes d'));
    expect(_webViewPlatform.loadedHtml, contains('class="m"'));
    expect(_webViewPlatform.loadedHtml, contains('class="n"'));
    expect(_webViewPlatform.loadedHtml, contains('class="w"'));
    expect(find.text('My Music'), findsNothing);
    expect(find.byKey(const ValueKey('startup-splash-logo')), findsNothing);
    serviceFuture.complete(_SwipeRecordingMusicPlayerService());
    await tester.pump();
    await _pumpApp(tester);
    expect(find.text('My Music'), findsWidgets);
    expect(find.text('Tracks'), findsOneWidget);
    expect(find.text('Melos'), findsWidgets);
    expect(find.text('Your collection, all in one place.'), findsNothing);

    await tester.pump(const Duration(milliseconds: 3400));
    expect(find.byKey(const ValueKey('startup-svg-webview')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byKey(const ValueKey('startup-svg-webview')), findsNothing);
  });

  testWidgets('startup splash plays for 4 seconds from visibility and waits for services', (
    WidgetTester tester,
  ) async {
    _webViewPlatform.deferPageFinished = true;
    final serviceFuture = Completer<MusicPlayerService>();
    await tester.pumpWidget(
      PraiseTunesApp(audioServiceFuture: serviceFuture.future),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const ValueKey('startup-svg-webview')), findsOneWidget);
    expect(find.byKey(const ValueKey('startup-splash-cover')), findsOneWidget);

    // Timer must not start before the SVG becomes visible.
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.byKey(const ValueKey('startup-splash-cover')), findsOneWidget);

    _webViewPlatform.navigationDelegate?.onPageFinished?.call('about:blank');
    await tester.pump();
    expect(find.byKey(const ValueKey('startup-splash-cover')), findsNothing);

    await tester.pump(const Duration(milliseconds: 3900));
    expect(find.byKey(const ValueKey('startup-svg-webview')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('startup-svg-webview')), findsOneWidget);

    serviceFuture.complete(_SwipeRecordingMusicPlayerService());
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byKey(const ValueKey('startup-svg-webview')), findsNothing);
    expect(find.text('My Music'), findsWidgets);
  });

  testWidgets('startup splash falls back cleanly if WebView never finishes loading', (
    WidgetTester tester,
  ) async {
    _webViewPlatform.deferPageFinished = true;
    final serviceFuture = Completer<MusicPlayerService>()
      ..complete(_SwipeRecordingMusicPlayerService());
    await tester.pumpWidget(
      PraiseTunesApp(audioServiceFuture: serviceFuture.future),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('startup-svg-webview')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 8100));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byKey(const ValueKey('startup-svg-webview')), findsNothing);
    expect(find.text('My Music'), findsWidgets);
  });

  testWidgets('light mode can be toggled from appearance settings', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpApp(tester);
    await _openSettings(tester);
    await tester.tap(find.text('Appearance').last);
    await _pumpUi(tester);

    expect(find.text('Light mode'), findsOneWidget);
    await tester.tap(find.text('Light mode'));
    await _pumpUi(tester);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('praisetunes_light_mode'), isTrue);
    expect(AppTheme.isLightMode, isTrue);

    await tester.tap(find.text('Dark mode'));
    await _pumpUi(tester);
    expect(preferences.getBool('praisetunes_light_mode'), isFalse);
    expect(AppTheme.isLightMode, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('equalizer UI fits a compact phone', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = MusicPlayerService();
    addTearDown(service.dispose);
    final parameters = AndroidEqualizerParameters(
      minDecibels: -15,
      maxDecibels: 15,
      bands: const [],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: AppLanguageScope(
          language: 'English',
          child: EqualizerScreen(service: service, parameters: parameters),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Equalizer & Effects'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('Bass'), findsOneWidget);
    expect(find.text('Mids'), findsOneWidget);
    expect(find.text('Treble'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing song artwork uses the circular app icon', (
    WidgetTester tester,
  ) async {
    final song = Song(
      title: 'Worship Song',
      artist: 'Singer',
      category: 'Gospel',
      icon: '♫',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AlbumArtwork(song: song, width: 64, height: 64)),
      ),
    );

    expect(find.byType(ClipOval), findsOneWidget);
    expect(find.byIcon(Icons.graphic_eq_rounded), findsNothing);
    expect(
      find.byWidgetPredicate((widget) {
        if (widget is! Image) return false;
        final image = widget.image;
        return image is AssetImage &&
            image.assetName == 'assets/images/praisetunes_app_icon.png';
      }),
      findsOneWidget,
    );
  });

  testWidgets('vertical player drags adjust volume without scrolling', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = MusicPlayerService();
    service.songQueue.add(
      Song(
        title: 'Worship Song',
        artist: 'Singer',
        category: 'Gospel',
        icon: '♫',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: PlayerScreen(
          service: service,
          onFavorite: (_) {},
          isFavoriteForSong: (_) => false,
          onEqualizer: () {},
          onSleepTimer: () {},
          onQueue: () {},
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    final titlePosition = tester.getCenter(find.text('Worship Song'));
    await tester.dragFrom(titlePosition, const Offset(0, 60));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('75%'), findsOneWidget);
    expect(tester.getCenter(find.text('Worship Song')), titlePosition);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    service.dispose();
    await tester.pump();
  });

  testWidgets('horizontal player swipes skip tracks', (
    WidgetTester tester,
  ) async {
    final service = _SwipeRecordingMusicPlayerService();
    service.songQueue.add(
      Song(
        title: 'Worship Song',
        artist: 'Singer',
        category: 'Gospel',
        icon: '♫',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: PlayerScreen(
          service: service,
          onFavorite: (_) {},
          isFavoriteForSong: (_) => false,
          onEqualizer: () {},
          onSleepTimer: () {},
          onQueue: () {},
        ),
      ),
    );
    await tester.pump();

    await tester.fling(find.byType(AlbumArtwork), const Offset(-200, 0), 1000);
    await tester.pump();
    expect(service.nextSkipRequests, 1);
    expect(service.previousSkipRequests, 0);

    await tester.fling(find.byType(AlbumArtwork), const Offset(200, 0), 1000);
    await tester.pump();
    expect(service.nextSkipRequests, 1);
    expect(service.previousSkipRequests, 1);

    await tester.pumpWidget(const SizedBox.shrink());
    service.dispose();
    await tester.pump();
  });

  test('media notification publishes artwork, shuffle, and repeat actions', () {
    final service = MusicPlayerService();
    service.songQueue.add(
      const Song(
        title: 'Worship Song',
        artist: 'Singer',
        category: 'Gospel',
        icon: '♫',
        artworkUrl: 'https://example.com/cover.jpg',
      ),
    );

    service.notifyListeners();

    expect(
      service.mediaItem.value?.artUri,
      Uri.parse('https://example.com/cover.jpg'),
    );
    final state = service.playbackState.value;
    expect(
      state.controls.any(
        (control) => control.customAction?.name == 'toggleShuffle',
      ),
      isTrue,
    );
    expect(
      state.controls.any(
        (control) => control.customAction?.name == 'cycleRepeatMode',
      ),
      isTrue,
    );
    expect(state.androidCompactActionIndices, [0, 1, 2]);

    service.dispose();
  });

  testWidgets('home exposes the Online music category', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpApp(tester);

    expect(find.text('My Music'), findsWidgets);
    expect(find.text('Online'), findsOneWidget);
    expect(find.text('Search'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    await tester.tap(find.text('Online'));
    await _pumpUi(tester);

    expect(find.textContaining('Could not load online music:'), findsOneWidget);
  });

  testWidgets('search filters songs and playlists can be created', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpApp(tester);

    expect(find.text('Scan this device'), findsNothing);
    expect(find.text('Choose audio files'), findsNothing);
    for (final section in [
      'Favorites',
      'Playlists',
      'Tracks',
      'Albums',
      'Artists',
      'Folders',
    ]) {
      expect(find.text(section), findsOneWidget);
    }

    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(find.text('Your favorites'), findsOneWidget);
    await tester.tap(find.text('Albums'));
    await tester.pumpAndSettle();
    expect(find.text('Album details unavailable'), findsNothing);
    expect(find.text('Nothing here yet'), findsOneWidget);
    await tester.tap(find.text('Artists'));
    await tester.pumpAndSettle();
    expect(find.text('Browse tracks by artist.'), findsOneWidget);
    await tester.ensureVisible(find.text('Folders'));
    await tester.tap(find.text('Folders'));
    await tester.pumpAndSettle();
    expect(
      find.text('Browse music by its folder on this device.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Tracks'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Search').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'amazing');
    await tester.pumpAndSettle();
    expect(find.text('No matches just yet'), findsOneWidget);
    expect(find.text('Waaqayyo Koo'), findsNothing);

    await tester.tap(find.text('My Music'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Playlists'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Create playlist'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Evening worship');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.text('Evening worship'), findsOneWidget);
  });

  testWidgets('My Music shows recently played songs', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'saved_praise_tunes_songs': jsonEncode([
        {
          'title': 'Recent Worship Song',
          'artist': 'Recent Singer',
          'category': 'Recent Album',
          'icon': '♫',
          'path': 'content://media/external/audio/media/recent',
        },
      ]),
      'praisetunes_recently_played_song_ids': [
        'content://media/external/audio/media/recent',
      ],
    });

    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpApp(tester);

    expect(find.text('Recently played'), findsOneWidget);
    expect(find.text('Recent Worship Song'), findsWidgets);
    expect(find.text('Recent Singer'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('local track options show queue actions and track details', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'saved_praise_tunes_songs': jsonEncode([
        {
          'title': 'Menu Song',
          'artist': 'Menu Artist',
          'category': 'Worship',
          'icon': '♫',
          'path': 'content://media/external/audio/media/menu-song',
        },
      ]),
    });

    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpApp(tester);
    await tester.tap(find.byTooltip('Song options').first);
    await _pumpUi(tester);

    expect(find.text('Play now'), findsOneWidget);
    expect(find.text('Play next'), findsOneWidget);
    expect(find.text('Add to queue'), findsOneWidget);
    expect(find.text('Add to playlist'), findsOneWidget);
    expect(find.text('Track details'), findsOneWidget);
    expect(find.text('Remove from library'), findsOneWidget);

    await tester.tap(find.text('Track details'));
    await _pumpUi(tester);
    expect(find.text('Menu Song'), findsWidgets);
    expect(find.text('Menu Artist'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Albums displays album metadata for local tracks', (
    WidgetTester tester,
  ) async {
    final artworkPath = File('assets/images/praisetunes_app_icon.png')
        .absolute
        .path;
    SharedPreferences.setMockInitialValues({
      'saved_praise_tunes_songs': jsonEncode([
        {
          'title': 'Worship Song',
          'artist': 'Singer',
          'category': 'Test Album',
          'album': 'Test Album',
          'icon': '♫',
          'path': 'content://media/external/audio/media/1',
        },
        {
          'title': 'Second Worship Song',
          'artist': 'Singer',
          'category': 'Test Album',
          'album': 'Test Album',
          'icon': '♫',
          'path': 'content://media/external/audio/media/2',
          'artworkPath': artworkPath,
        },
      ]),
    });

    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpApp(tester);
    await tester.tap(find.text('Albums'));
    await tester.pumpAndSettle();

    expect(find.byType(SliverGrid), findsOneWidget);
    expect(find.text('Test Album'), findsOneWidget);
    expect(
      find.byWidgetPredicate((widget) {
        if (widget is! Image) return false;
        final image = widget.image;
        return image is FileImage && image.file.path == artworkPath;
      }),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Test Album'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Test Album'));
    await tester.pumpAndSettle();
    expect(find.text('Worship Song'), findsOneWidget);

    Navigator.of(tester.element(find.text('Worship Song'))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Artists'));
    await tester.pumpAndSettle();
    expect(find.byType(SliverGrid), findsOneWidget);
    expect(find.text('Singer'), findsOneWidget);
  });

  testWidgets('settings are reachable from bottom navigation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpApp(tester);

    expect(find.text('Settings'), findsOneWidget);
    await _openSettings(tester);
    expect(find.text('Make Melos yours'), findsOneWidget);

    await tester.drag(find.byType(ListView).last, const Offset(0, -450));
    await tester.pumpAndSettle();
    expect(find.text('Playback'), findsOneWidget);
    await tester.tap(find.text('Playback').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crossfade').last);
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('praisetunes_crossfade_enabled'), isTrue);
  });

  testWidgets('language selection localizes home and persists', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpApp(tester);

    await _openSettings(tester);
    expect(find.text('Make Melos yours'), findsOneWidget);
    await tester.tap(find.text('Language').last);
    await _pumpUi(tester);
    await tester.tap(find.text('Afaan Oromo').last);
    await _pumpUi(tester);

    expect(find.text('Bifa'), findsOneWidget);
    expect(
      AppTranslations.translate('Afaan Oromo', 'Profile & account'),
      'Piroofaayilii fi herrega',
    );
    await tester.tap(find.text('Muuziqaa koo').last);
    await _pumpUi(tester);
    expect(find.text('Muuziqaa koo'), findsWidgets);
    expect(find.byTooltip('Piroofaayilii fi herrega'), findsNothing);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('praisetunes_language'), 'Afaan Oromo');
    final restoredAppearance = AppAppearance();
    await restoredAppearance.load();
    expect(restoredAppearance.language, 'Afaan Oromo');
    await restoredAppearance.setLanguage('Amharic');
    expect(preferences.getString('praisetunes_language'), 'Amharic');
    await restoredAppearance.setLanguage('Español');
    expect(restoredAppearance.locale, const Locale('es'));
    expect(
      AppTranslations.translate('Español', 'Play next'),
      'Reproducir a continuación',
    );
    expect(preferences.getString('praisetunes_language'), 'Español');
    restoredAppearance.dispose();
  });

  testWidgets('local profile creation sign-in logout and removal work', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AppLanguageScope(language: 'English', child: ProfileScreen()),
      ),
    );
    await _pumpUi(tester);
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('Sign in or create account'), findsWidgets);
    expect(find.text('Create account'), findsOneWidget);
    await tester.tap(find.text('Sign in'));
    await _pumpUi(tester);
    expect(
      find.text('No profile is saved on this device. Create a profile first.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField).at(0), 'Grace User');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'grace@example.com',
    );
    await tester.tap(find.text('Create account'));
    await _pumpUi(tester);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('praisetunes_profile_name'), 'Grace User');
    expect(
      preferences.getString('praisetunes_profile_email'),
      'grace@example.com',
    );
    expect(preferences.getBool('praisetunes_profile_active'), isTrue);

    expect(find.text('Log out'), findsOneWidget);
    await tester.tap(find.text('Log out'));
    await _pumpUi(tester);
    expect(preferences.getBool('praisetunes_profile_active'), isFalse);
    expect(find.text('Sign in on this device'), findsOneWidget);
    await tester.tap(find.text('Sign in on this device'));
    await _pumpUi(tester);
    expect(preferences.getBool('praisetunes_profile_active'), isTrue);

    await tester.tap(find.text('Remove local profile'));
    await _pumpUi(tester);
    expect(find.text('Remove profile?'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await _pumpUi(tester);
    expect(preferences.getString('praisetunes_profile_name'), isNull);
    expect(preferences.getBool('praisetunes_profile_active'), isNull);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('home shows app branding without a profile action', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'praisetunes_profile_name': 'Grace User',
      'praisetunes_profile_email': 'grace@example.com',
      'praisetunes_profile_active': true,
    });

    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpApp(tester);

    expect(find.text('Melos'), findsWidgets);
    expect(find.text('Grace User'), findsNothing);
    expect(find.text('LOCAL PROFILE'), findsNothing);
    expect(find.byTooltip('Profile & account'), findsNothing);
  });

  testWidgets('home and profile screens fit a compact phone without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpApp(tester);
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Profile & account'), findsNothing);

    await tester.pumpWidget(
      const MaterialApp(
        home: AppLanguageScope(language: 'English', child: ProfileScreen()),
      ),
    );
    await _pumpUi(tester);
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wallpaper options scroll on a compact screen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final appearance = AppAppearance();
    addTearDown(appearance.dispose);
    await appearance.setWallpaperPath(
      File('assets/images/praisetunes_app_icon.png').absolute.path,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: AppLanguageScope(
          language: 'English',
          child: SettingsScreen(
            appearance: appearance,
            supportsDeviceScan: false,
            isScanningDeviceMusic: false,
            deviceLibraryError: null,
            songCount: 0,
            onScanDeviceMusic: () async {},
            onOpenAppSettings: () async {},
            onOpenEqualizer: () async {},
            onOpenSleepTimer: () async {},
            onOpenLibrary: () {},
            onChooseAudioFiles: () async {},
            onPlaybackOptionsChanged: ({
              required bool crossfade,
              required bool autoplay,
              required bool resume,
            }) async {},
            onReminderChanged: ({
              required bool enabled,
              required TimeOfDay time,
            }) async {},
          ),
        ),
      ),
    );
    await _pumpUi(tester);

    await tester.tap(find.text('Background & Wallpaper'));
    await _pumpUi(tester);

    tester.view.physicalSize = const Size(320, 400);
    await _pumpUi(tester);

    expect(find.text('Choose a photo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('appearance follows the selected background and album color', () async {
    final appearance = AppAppearance();
    await appearance.load();
    await appearance.selectPreset('praisetunes');
    expect(AppTheme.background, const Color(0xFF14142B));
    expect(AppTheme.primary, const Color(0xFFFF6B4A));
    expect(AppTheme.gold, const Color(0xFFF6F1E7));

    await appearance.selectPreset('aurora');
    expect(AppTheme.primary, const Color(0xFF65E0C0));

    appearance.setCurrentAlbumColor('#123456');
    expect(AppTheme.primary, const Color(0xFF123456));
    expect(AppTheme.backgroundGradient[1], isNot(const Color(0xFF10241F)));

    await appearance.setFollowAlbumColors(false);
    expect(AppTheme.primary, const Color(0xFF65E0C0));
    await appearance.setLanguage('Amharic');
    expect(appearance.locale, const Locale('am'));
    await appearance.setLanguage('Afaan Oromo');
    expect(appearance.locale, const Locale('en'));
    appearance.dispose();
  });
}

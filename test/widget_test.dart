import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/app/app.dart';
import 'package:app/app/localized_text.dart';
import 'package:app/app/theme.dart';
import 'package:app/models/song.dart';
import 'package:app/screens/player_screen.dart';
import 'package:app/screens/profile_screen.dart';
import 'package:app/services/audio_service.dart';
import 'package:app/widgets/album_artwork.dart';

Future<void> _pumpUi(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _pumpApp(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1700));
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _openSettings(WidgetTester tester) async {
  await tester.tap(find.text('Settings').last);
  await _pumpUi(tester);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('PraiseTunes app loads', (WidgetTester tester) async {
    await tester.pumpWidget(const PraiseTunesApp());
    expect(find.byKey(const ValueKey('launch-icon')), findsOneWidget);
    await _pumpApp(tester);

    expect(find.text('My Music'), findsWidgets);
    expect(find.text('Tracks'), findsOneWidget);
    expect(find.text('PraiseTunes'), findsOneWidget);
    expect(find.text('Your collection, all in one place.'), findsNothing);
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

  testWidgets('dragging album artwork adjusts volume', (
    WidgetTester tester,
  ) async {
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
    await tester.dragFrom(
      tester.getCenter(find.byType(AlbumArtwork)),
      const Offset(0, 60),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('75%'), findsOneWidget);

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

  testWidgets('Albums displays album metadata for local tracks', (
    WidgetTester tester,
  ) async {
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
      ]),
    });

    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpApp(tester);
    await tester.tap(find.text('Albums'));
    await tester.pumpAndSettle();

    expect(find.byType(SliverGrid), findsOneWidget);
    expect(find.text('Test Album'), findsOneWidget);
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
    expect(find.text('Make PraiseTunes yours'), findsOneWidget);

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
    expect(find.text('Make PraiseTunes yours'), findsOneWidget);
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
    await tester.tap(find.byTooltip('Piroofaayilii fi herrega'));
    await _pumpUi(tester);
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('Seeni ykn herrega uumi'), findsWidgets);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('praisetunes_language'), 'Afaan Oromo');
    final restoredAppearance = AppAppearance();
    await restoredAppearance.load();
    expect(restoredAppearance.language, 'Afaan Oromo');
    await restoredAppearance.setLanguage('Amharic');
    restoredAppearance.dispose();
    expect(preferences.getString('praisetunes_language'), 'Amharic');
  });

  testWidgets('local profile creation sign-in logout and removal work', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpApp(tester);

    await tester.tap(find.byTooltip('Profile & account'));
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

  testWidgets('home shows app branding and keeps profile access', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'praisetunes_profile_name': 'Grace User',
      'praisetunes_profile_email': 'grace@example.com',
      'praisetunes_profile_active': true,
    });

    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpApp(tester);

    expect(find.text('PraiseTunes'), findsOneWidget);
    expect(find.text('Grace User'), findsNothing);
    expect(find.text('LOCAL PROFILE'), findsNothing);
    await tester.tap(find.byTooltip('Profile & account'));
    await _pumpUi(tester);
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).first)
          .controller
          ?.text,
      'Grace User',
    );
  });

  testWidgets('home and profile fit a compact phone without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpApp(tester);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Profile & account'));
    await _pumpUi(tester);
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('appearance follows the selected background and album color', () async {
    final appearance = AppAppearance();
    await appearance.load();
    await appearance.selectPreset('praisetunes');
    expect(AppTheme.primary, const Color(0xFF00BFFF));
    expect(AppTheme.gold, const Color(0xFFFFC942));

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

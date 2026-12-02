import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/app/app.dart';
import 'package:app/app/localized_text.dart';
import 'package:app/app/theme.dart';
import 'package:app/services/music_library_service.dart';
import 'package:app/screens/profile_screen.dart';

Future<void> _pumpUi(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('PraiseTunes app loads', (WidgetTester tester) async {
    await tester.pumpWidget(const PraiseTunesApp());
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('PraiseTunes'), findsWidgets);
    final initialHeights = List.generate(
      9,
      (index) =>
          tester.getSize(find.byKey(ValueKey('waveform-bar-$index'))).height,
    );
    await tester.pump(const Duration(milliseconds: 400));
    final animatedHeights = List.generate(
      9,
      (index) =>
          tester.getSize(find.byKey(ValueKey('waveform-bar-$index'))).height,
    );
    expect(animatedHeights, isNot(equals(initialHeights)));
  });

  testWidgets('home exposes the Online music category', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpUi(tester);

    expect(find.text('Online'), findsOneWidget);

    await tester.tap(find.text('Online'));
    await _pumpUi(tester);

    expect(find.textContaining('Could not load online music:'), findsOneWidget);
  });

  testWidgets('search filters songs and playlists can be created', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PraiseTunesApp());
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Library').last);
    await tester.pumpAndSettle();
    if (MusicLibraryService.supportsAutomaticDeviceScan) {
      expect(find.text('Scan this device'), findsOneWidget);
    } else {
      expect(find.text('Choose audio files'), findsOneWidget);
    }

    await tester.tap(find.text('Search').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'amazing');
    await tester.pumpAndSettle();
    expect(find.text('No matches just yet'), findsOneWidget);
    expect(find.text('Waaqayyo Koo'), findsNothing);

    await tester.tap(find.text('Playlists').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Create playlist'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Evening worship');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.text('Evening worship'), findsOneWidget);
  });

  testWidgets('settings are reachable from bottom navigation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PraiseTunesApp());
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byTooltip('Settings'), findsNothing);
    expect(find.text('Settings').last, findsOneWidget);
    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    expect(find.text('Make PraiseTunes yours'), findsOneWidget);

    await tester.ensureVisible(find.text('Playback').last);
    await tester.pumpAndSettle();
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
    await _pumpUi(tester);

    await tester.tap(find.text('Settings').last);
    await _pumpUi(tester);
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
    final settingsBackButton = find.descendant(
      of: find.byType(AppBar).last,
      matching: find.byIcon(Icons.arrow_back),
    );
    await tester.tap(settingsBackButton);
    await _pumpUi(tester);
    expect(find.text('Muuziqaa baay’ee dhaggeeffatamu'), findsOneWidget);
    expect(find.text('Seeni ykn herrega uumi'), findsOneWidget);

    await tester.tap(find.text('Qindaa’inoota').first);
    await _pumpUi(tester);
    await tester.tap(find.text('Afaan').last);
    await _pumpUi(tester);
    await tester.tap(find.text('Amharic').last);
    await _pumpUi(tester);

    expect(find.text('መልክ'), findsOneWidget);
    final amharicSettingsBackButton = find.descendant(
      of: find.byType(AppBar).last,
      matching: find.byIcon(Icons.arrow_back),
    );
    expect(amharicSettingsBackButton, findsOneWidget);
    await tester.tap(amharicSettingsBackButton);
    await _pumpUi(tester);
    expect(find.text('በጣም ተወዳጅ'), findsOneWidget);
    expect(find.text('መገለጫ እና መለያ'), findsWidgets);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('praisetunes_language'), 'Amharic');
    final restoredAppearance = AppAppearance();
    await restoredAppearance.load();
    expect(restoredAppearance.language, 'Amharic');
    restoredAppearance.dispose();
  });

  testWidgets('local profile creation sign-in logout and removal work', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpUi(tester);

    await tester.tap(find.text('Sign in or create account').first);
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

  testWidgets('home shows the saved local profile name', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'praisetunes_profile_name': 'Grace User',
      'praisetunes_profile_email': 'grace@example.com',
      'praisetunes_profile_active': true,
    });

    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpUi(tester);

    expect(find.text('Grace User'), findsOneWidget);
    expect(find.text('LOCAL PROFILE'), findsOneWidget);
  });

  testWidgets('home and profile fit a compact phone without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const PraiseTunesApp());
    await _pumpUi(tester);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Sign in or create account').first);
    await _pumpUi(tester);
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('appearance follows the selected background and album color', () async {
    final appearance = AppAppearance();
    await appearance.load();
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

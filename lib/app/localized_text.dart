import 'package:material_ui/material_ui.dart' as material;

class AppLanguageScope extends material.InheritedWidget {
  const AppLanguageScope({
    required this.language,
    required super.child,
    super.key,
  });

  final String language;

  static String of(material.BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<AppLanguageScope>()
          ?.language ??
      'English';

  @override
  bool updateShouldNotify(AppLanguageScope oldWidget) =>
      language != oldWidget.language;
}

extension PraiseTunesTranslations on material.BuildContext {
  String tr(String text) =>
      AppTranslations.translate(AppLanguageScope.of(this), text);
}

class AppTranslations {
  static const Map<String, Map<String, String>> _translations = {
    'Afaan Oromo': {
      'Settings': 'Qindaa’inoota',
      'Profile & account': 'Piroofaayilii fi herrega',
      'LOCAL PROFILE': 'PIROOFAAYILII MEESHAA KANAA',
      'SIGNED OUT': 'BAHEERA',
      'Sign in or create account': 'Seeni ykn herrega uumi',
      'Create account': 'Herrega uumi',
      'Sign in': 'Seeni',
      'Sign in on this device': 'Meeshaa kana irratti seeni',
      'Log out': 'Ba’i',
      'Remove local profile': 'Piroofaayilii meeshaa kanaa haqi',
      'Remove profile?': 'Piroofaayilii haqtaa?',
      'This permanently deletes this profile from this device.':
          'Kun piroofaayilii kana meeshaa kana irraa dhaabbataadhaan haqa.',
      'Remove': 'Haqi',
      'Local profile removed.': 'Piroofaayiliin meeshaa kanaa haqameera.',
      'Signed in on this device.': 'Meeshaa kana irratti seenteetta.',
      'Signed out from this device.': 'Meeshaa kana irraa baateetta.',
      'No profile is saved on this device. Create a profile first.': 'Meeshaa kana irratti piroofaayiliin hin jiru. Jalqaba piroofaayilii uumi.',
      'Online sign-in is not available yet.':
          'Ammaaf seensa intarneetii hin hojjetu.',
      'This profile is saved on this device only. Signing in here does not verify an online account.': 'Piroofaayiliin kun meeshaa kana irratti qofa olkaa’ama. Asitti seenuun herrega intarneetii hin mirkaneessu.',
      'PROFILE & ACCOUNT': 'PIROOFAAYILII FI HERREGA',
      'My profile': 'Piroofaayilii koo',
      'Account': 'Herrega',
      'Personal profile': 'Piroofaayilii dhuunfaa',
      'Your name': 'Maqaa kee',
      'Email address (optional)': 'Teessoo imeelii (dirqama miti)',
      'Save profile': 'Piroofaayilii olkaa’i',
      'Local account': 'Herrega bilisaa',
      'This profile is saved on this device.':
          'Piroofaayiliin kun meeshaa kana irratti olkaa’ama.',
      'Welcome back': 'Baga nagaan deebite',
      'My Music': 'Muuziqaa koo',
      'Online': 'Muuziqaa intarneetii',
      'Favorites': 'Filatamtoota',
      'Tracks': 'Sirboota',
      'Albums': 'Albamoota',
      'Artists': 'Artistoota',
      'Folders': 'Galmeewwan',
      'Discover': 'Sakatta’i',
      'Your library': 'Kuusaa kee',
      'Search': 'Barbaadi',
      'Playlists': 'Tarree sirbootaa',
      'Saved': 'Olkaa’aman',
      'Home': 'Mana',
      'Library': 'Kuusaa',
      'Profile': 'Piroofaayilii',
      'PERSONALIZE': 'NAMATTI MADAQSI',
      'LISTENING': 'DHAGGEEFFANNAA',
      'MORE': 'DABALATA',
      'Make PraiseTunes yours': 'PraiseTunes kan kee taasisi',
      'A listening space shaped around you.':
          'Iddoo dhaggeeffannaa siif qophaa’e.',
      'Appearance': 'Bifa',
      'Theme, colors and animations': 'Mata duree, halluu fi sochii',
      'Background & Wallpaper': 'Duubbee fi suuraa duubbee',
      'Choose a photo from your device': 'Meeshaa kee irraa suuraa filadhu',
      'Language': 'Afaan',
      'English, Afaan Oromo, Amharic': 'Ingiliffa, Afaan Oromoo, Amaariffa',
      'Audio & Equalizer': 'Sagalee fi qindeessaa sagalee',
      'Sound quality and audio effects':
          'Qulqullina sagalee fi miidhagina sagalee',
      'Playback': 'Taphachiisa',
      'Crossfade, queue repeat and resume':
          'Jijjiirama sirbaa, irra deebi’uu fi itti fufuu',
      'Downloads & Storage': 'Buufata fi kuusaa',
      'Manage your music library': 'Kuusaa muuziqaa kee bulchi',
      'Notifications': 'Beeksisa',
      'Daily inspiration and reminders':
          'Jajjabina guyyaa guyyaa fi yaadachiisa',
      'Sleep Timer': 'Yeroo hirribaa',
      'Manage automatic sleep settings': 'Qindaa’inoota yeroo hirribaa bulchi',
      'About PraiseTunes': 'Waa’ee PraiseTunes',
      'Version and app information':
          'Lakkoofsa fooyya’iinsaa fi odeeffannoo appii',
      'Follow album artwork': 'Halluu suuraa albamii hordofi',
      'Adapt app colors to the song you play.':
          'Halluu appii sirba taphattu waliin jijjiiri.',
      'Animated interface': 'Fuula socho’u',
      'Enable motion and waveform effects.':
          'Sochii fi mallattoo dambalii sagalee banu.',
      'Choose a photo': 'Suuraa filadhu',
      'Use an image as your app background':
          'Suuraa akka duubbee appii fayyadami',
      'Restore gradient background': 'Duubbee halluu walitti makame deebisi',
      'Crossfade': 'Jijjiirama sirba laafaa',
      'Smooth transitions between queued tracks':
          'Sirboota tarree keessa jiran gidduutti jijjiirama laafaa',
      'Loop queue': 'Tarree irra deebi’i',
      'Repeat from the start when the queue ends':
          'Tarreen yeroo xumuramu jalqaba irraa deebi’i',
      'Resume playback': 'Taphachiisa itti fufi',
      'Remember your last listening session':
          'Dhaggeeffannaa kee isa dhumaa yaadadhu',
      'Scan device music': 'Muuziqaa meeshaa sakatta’i',
      'Find tracks stored on this device':
          'Sirboota meeshaa kana irratti kuufaman barbaadi',
      'Find music already stored on your phone':
          'Muuziqaa bilbila kee keessa jiru barbaadi',
      'Choose audio files': 'Faayilota sagalee filadhu',
      'Add music from a folder or cloud drive':
          'Muuziqaa galmee ykn kuusaa marsariitii irraa dabali',
      'Browse files available to this app':
          'Faayilota appii kanaaf argaman ilaali',
      'Open music library': 'Kuusaa muuziqaa bani',
      'Manage audio permissions': 'Eeyyama sagalee bulchi',
      'Daily inspiration': 'Jajjabina guyyaa guyyaa',
      'Receive a gentle reminder to take a listening break':
          'Yeroo boqonnaa dhaggeeffannaa yaadachiisa argadhu',
      'Reminder time': 'Yeroo yaadachiisaa',
      'Make it personal': 'Akka fedhii keetti qopheessi',
      'Create a playlist for every moment': 'Yeroo hundaaf tarree sirbaa uumi',
      'Your playlists': 'Tarree sirboota kee',
      'Curate your own worship moments.': 'Yeroo waaqeffannaa kee qopheessi.',
      'Your favorites': 'Filatamtoota kee',
      'The songs you keep close.': 'Sirboota ati jaallattu.',
      'Nothing saved yet': 'Ammaaf homtuu hin olkaa’amne',
      'Tap the heart on a song to keep it here.':
          'Sirba olkaa’uuf mallattoo onnee tuqi.',
      'Your library is waiting': 'Kuusaan kee si eeggata',
      'A home for every song you love.': 'Sirba jaallattu hundaaf iddoo tokko.',
      'Search & discover': 'Barbaadi fi sakatta’i',
      'Find a song, artist, or style.':
          'Sirba, artistii ykn gosa muuziqaa barbaadi.',
      'Search your music': 'Muuziqaa kee barbaadi',
      'All styles': 'Gosa hunda',
      'Style': 'Gosa',
      'Sort by': 'Akkaataa tartiiba',
      'Recent': 'Kan dhihoo',
      'Title': 'Mata duree',
      'Artist': 'Artistii',
      'All songs': 'Sirboota hunda',
      'No matches just yet': 'Ammaaf walsimsiisaan hin jiru',
      'Try another title or style.': 'Mata duree ykn gosa biraa yaali.',
      'A playlist in the making': 'Tarreen sirbaa uumamaa jira',
      'Add songs from your library.': 'Kuusaa kee irraa sirboota dabali.',
      'Make it yours': 'Kan kee taasisi',
      'Find a song that lifts you.': 'Sirba si jajjabeessu barbaadi.',
      'A moment for music': 'Yeroo muuziqaaf',
      'Top trending': 'Muuziqaa baay’ee dhaggeeffatamu',
      'See all': 'Hunda ilaali',
      'Create': 'Uumi',
      'On device': 'Meeshaa irratti',
      'Popular': 'Jaallatamaa',
      'Ethiopian': 'Itoophiyaa',
      'On this device': 'Meeshaa kana irratti',
      'Recently added': 'Dhiheenya kana dabalame',
      'TRENDING NOW': 'AMMA JAALLATAMAA',
      'By you': 'Kan si irraa',
      'Add to playlist': 'Tarree sirbaatti dabali',
      'Choose where this song belongs': 'Sirbi kun eessa akka galuu filadhu',
      'Add to queue': 'Tarree taphachiisaatti dabali',
      'Sleep timer': 'Yeroo hirribaa',
      'Pause playback when the timer ends':
          'Yeroon yeroo hirribaa yeroo xumuramu dhaabi',
      'Cancel timer': 'Yeroo haqii',
      'Permissions': 'Eeyyama',
      'Sound studio': 'Mana qindeessa sagalee',
      'Play queue': 'Tarree taphachiisi',
      'Up next': 'Itti aansuun',
      'Drag to arrange your listening':
          'Tartiiba dhaggeeffannaa jijjiiruuf harkisi',
      'Your queue is empty': 'Tarreen kee duwwaa dha',
      'Create a playlist': 'Tarree sirbaa uumi',
      'e.g. Sunday worship': 'fakkeenyaaf: waaqeffannaa Dilbataa',
      'Cancel': 'Dhiisi',
      'Finding music on your device…':
          'Meeshaa kee irratti muuziqaa barbaadaa jira…',
      'Try again': 'Irra deebi’i',
      'Scan this device': 'Meeshaa kana sakatta’i',
      'Scanning your device…': 'Meeshaa kee sakatta’aa jira…',
      'No local tracks yet': 'Ammaaf sirboonni meeshaa keessa jiran hin jiran',
      'Scan your device to find music saved on your phone.': 'Muuziqaa bilbila kee irratti kuufame argachuuf meeshaa kee sakatta’i.',
      'Scan your device': 'Meeshaa kee sakatta’i',
      'No song selected': 'Sirbi hin filatamne',
      'Select a song from your library to begin listening.':
          'Dhaggeeffachuu jalqabuuf kuusaa kee keessaa sirba filadhu.',
      'Unable to load music': 'Muuziqaa fe’uu hin dandeenye',
      'Your music will appear here once it is available.':
          'Muuziqaan kee yeroo argamu asitti mul’ata.',
      'No songs found': 'Sirboonni hin argamne',
      'Try a different search.': 'Barbaacha biraa yaali.',
      'Add songs to this playlist': 'Tarree kanaatti sirboota dabali',
      'Playlist options': 'Filannoo tarree sirbaa',
      'Delete playlist': 'Tarree sirbaa haqi',
      'Remove favorite': 'Filatamaa keessaa haqi',
      'Add favorite': 'Filatamtootatti dabali',
      'Song options': 'Filannoo sirbaa',
      'Play song': 'Sirba taphachiisi',
      'Pause song': 'Sirba dhaabi',
      'Open playlist': 'Tarree sirbaa bani',
      'Play playlist': 'Tarree sirbaa taphachiisi',
      'Create playlist': 'Tarree sirbaa uumi',
      'More options': 'Filannoo dabalataa',
      'Clear search': 'Barbaacha qulqulleessi',
      'Back to playlists': 'Gara tarree sirbaatti deebi’i',
      'Remove from playlist': 'Tarree sirbaa keessaa haqi',
      'Remove from queue': 'Tarree taphachiisaa keessaa haqi',
      'Choose a playlist': 'Tarree sirbaa filadhu',
      'Shuffle': 'Tasuma taphachiisi',
      'Repeat': 'Irra deebi’i',
      'No playlists yet': 'Ammaaf tarreen sirbaa hin jiru',
      'Search music': 'Muuziqaa barbaadi',
      'No songs in this playlist yet':
          'Ammaaf tarree kana keessatti sirbi hin jiru',
      'Choose a song to start listening.':
          'Dhaggeeffachuu jalqabuuf sirba filadhu.',
      'NOW PLAYING': 'AMMA TAPHACHAA JIRA',
      'Volume down': 'Sagalee gadi buusi',
      'Volume up': 'Sagalee ol kaasi',
      'Previous track': 'Sirba duraa',
      'Next track': 'Sirba itti aanu',
      'Pause': 'Dhaabi',
      'Play': 'Taphachiisi',
      'Track': 'Sirba',
      'Lock-screen controls ready': 'To’annoon iskiriinii cufaa qophaa’eera',
      'PraiseTunes Studio': 'Mana Sagalee PraiseTunes',
      'SOUND EXPERIENCE': 'MUUXANNOO SAGALEE',
      'Shape your sound.': 'Sagalee kee qindeessi.',
      'Tune every frequency to your listening style.':
          'Sagalee hunda akkaataa dhaggeeffannaa keetti qindeessi.',
      'SOUND PRESETS': 'QINDaa’INOOTA SAGALEE',
      'Bass': 'Sagalee gadi-aanaa',
      'Add warmth and depth to the low end':
          'Sagalee gadi-aanaatti ho’aa fi gadi-fageenya dabali',
      'Treble': 'Sagalee ol-aanaa',
      'Bring clarity and sparkle to vocals':
          'Sagalee namaa ifaa fi miidhagaa taasisi',
      'FREQUENCY MIXER': 'QINDEESSAA DANGAA SAGALEE',
      'Reset sound': 'Sagalee deebisi',
      'Reset': 'Deebisi',
      'This device cannot apply Android equalizer effects. Music playback is unaffected.': 'Meeshaan kun miidhagina qindeessaa Android hojii irra oolchuu hin danda’u. Taphachiisni muuziqaa hin miidhamu.',
      'Tip: Try Worship or Vocal Clarity for a richer gospel listening experience.': 'Yaada: Muuxannoo wangeelaa bareedaaf Worship ykn Vocal Clarity yaali.',
      'Flat': 'Walqixa',
      'Worship': 'Waaqeffannaa',
      'Gospel Live': 'Wangeela kallattiin',
      'Bass Boost': 'Sagalee gadi-aanaa cimsuu',
      'Vocal Clarity': 'Ifa sagalee namaa',
      'Acoustic': 'Sagalee uumamaa',
      'Studio': 'Mana sagalee',
      'Custom': 'Kan dhuunfaa',
      'Local profile': 'Piroofaayilii meeshaa kanaa',
      'Display name': 'Maqaa mul’atu',
      'Save changes': 'Jijjiirama olkaa’i',
      'Account details stay on this device.':
          'Odeeffannoon herregaa meeshaa kana irratti hafa.',
      'Profile information saved.': 'Odeeffannoon piroofaayilii olkaa’ameera.',
      'Music for every moment.': 'Muuziqaa yeroo hundaaf.',
      'All': 'Hunda',
      'ON': 'BANAA',
      'OFF': 'CUFaa',
      'YOUR DAILY SOUNDTRACK': 'SIRBOOTA GUYYAA GUYYAAN',
      'Discover music\nmade for you.': 'Muuziqaa siif qophaa’e\nbarbaadi.',
      'Add files from another folder or cloud drive':
          'Faayilota galmee biraa ykn kuusaa marsariitii irraa dabali',
      'From your device': 'Meeshaa kee irraa',
      'Local Music': 'Muuziqaa meeshaa keessaa',
      'Photo': 'Suuraa',
      'On': 'Bane',
      'Off': 'Cufame',
      'Ocean glow': 'Ifa galaanaa',
      'Midnight blue': 'Cuquliisa halkan keessaa',
      'Aurora': 'Ifa kaabaa',
      'Graphite': 'Giraafaayitii',
      'Set a timer to pause playback automatically.':
          'Taphachiisa ofumaan dhaabuuf yeroo qindeessi.',
      'No music files were found on this device.':
          'Meeshaa kana irratti faayilli muuziqaa hin argamne.',
      'Start a track to open the sound studio.':
          'Mana qindeessa sagalee banuuf sirba taphachiisi.',
      'Equalizer effects are not supported by this device.':
          'Meeshaan kun miidhagina qindeessaa sagalee hin deeggaru.',
      'Equalizer is not supported by this device. Controls are disabled.': 'Meeshaan kun qindeessaa sagalee hin deeggaru. To’annoon dhaabbateera.',
      'Could not scan music on this device.':
          'Meeshaa kana irratti muuziqaa sakatta’uun hin danda’amne.',
      'Audio access is needed to find music stored on your device.': 'Muuziqaa meeshaa kee irratti kuufame argachuuf eeyyamni sagalee barbaachisa.',
      'Import an audio file to play this song.':
          'Sirba kana taphachiisuuf faayila sagalee galchi.',
      'Add a song to start your queue.':
          'Tarree taphachiisaa jalqabuuf sirba dabali.',
      'Could not update sound:': 'Sagalee haaromsuun hin danda’amne:',
      'Could not update setting:': 'Qindaa’ina haaromsuun hin danda’amne:',
      'Could not save profile:': 'Piroofaayilii olkaa’uun hin danda’amne:',
      'Could not load profile:': 'Piroofaayilii fe’uun hin danda’amne:',
      'Could not save appearance:': 'Bifa olkaa’uun hin danda’amne:',
      'Could not load settings:': 'Qindaa’inoota fe’uun hin danda’amne:',
      'Could not set wallpaper:': 'Suuraa duubbee qindeessuun hin danda’amne:',
      'Could not import music:': 'Muuziqaa galchuun hin danda’amne:',
      'Could not start playback:': 'Taphachiisa jalqabuun hin danda’amne:',
      'Could not resume playback:': 'Taphachiisa itti fufuun hin danda’amne:',
      'Could not open app permissions:': 'Eeyyama appii banuun hin danda’amne:',
      'Equalizer is unavailable:': 'Qindeessaan sagalee hin argamu:',
      'Found songs on this device:': 'Meeshaa kana irratti sirboota argame:',
      'Songs added to your library:': 'Sirboota kuusaa keetti dabalan:',
      'Could not restore your library:':
          'Kuusaa kee deebisanii fiduun hin danda’amne:',
      'Could not save your library:': 'Kuusaa kee olkaa’uun hin danda’amne:',
      'Could not scan device music:':
          'Muuziqaa meeshaa sakatta’uun hin danda’amne:',
      'Could not clear wallpaper:': 'Suuraa duubbee haqxuun hin danda’amne:',
      'Could not restore setting:': 'Qindaa’ina deebisuun hin danda’amne:',
      'Could not restore reminder time:':
          'Yeroo yaadachiisaa deebisuun hin danda’amne:',
      'Could not save reminder time:':
          'Yeroo yaadachiisaa olkaa’uun hin danda’amne:',
      'Added to playlist:': 'Tarree sirbaatti dabalame:',
      'Added to the queue:': 'Tarree taphachiisaatti dabalame:',
      'Timer set for minutes:': 'Yeroon daqiiqaa qindaa’e:',
      'Sleep timer ended. Playback paused.':
          'Yeroon hirribaa xumurameera. Taphachiisni dhaabbateera.',
      'Sleep timer cancelled.': 'Yeroon hirribaa haqameera.',
      'Play now': 'Amma taphachiisi',
      'Play next': 'Itti aansuun taphachiisi',
      'Track details': 'Odeeffannoo sirbaa',
      'Rename': 'Maqaa jijjiiri',
      'Delete imported file': 'Faayila galfame haqi',
      'Remove from library': 'Kuusaa keessaa haqi',
      'Set as ringtone': 'Akka sagalee bilbilaa qindeessi',
      'Album': 'Albamii',
      'Category': 'Ramaddii',
      'Source': 'Madda',
      'File location': 'Bakka faayilaa',
      'Back to folders': 'Gara galmeewwanitti deebi’i',
      'Your wallpaper has been updated.': 'Suuraan duubbee kee haaromfameera.',
      'Choose audio files to start your library.':
          'Kuusaa kee jalqabuuf faayilota sagalee filadhu.',
    },
    'Amharic': {
      'Settings': 'ቅንብሮች',
      'Profile & account': 'መገለጫ እና መለያ',
      'LOCAL PROFILE': 'የመሣሪያ መገለጫ',
      'SIGNED OUT': 'ወጥተዋል',
      'Sign in or create account': 'ይግቡ ወይም መለያ ይፍጠሩ',
      'Create account': 'መለያ ይፍጠሩ',
      'Sign in': 'ይግቡ',
      'Sign in on this device': 'በዚህ መሣሪያ ላይ ይግቡ',
      'Log out': 'ውጣ',
      'Remove local profile': 'የመሣሪያ መገለጫን አስወግድ',
      'Remove profile?': 'መገለጫውን ያስወግዱ?',
      'This permanently deletes this profile from this device.':
          'ይህ መገለጫውን ከዚህ መሣሪያ ላይ በቋሚነት ያጠፋል።',
      'Remove': 'አስወግድ',
      'Local profile removed.': 'የመሣሪያው መገለጫ ተወግዷል።',
      'Signed in on this device.': 'በዚህ መሣሪያ ላይ ገብተዋል።',
      'Signed out from this device.': 'ከዚህ መሣሪያ ወጥተዋል።',
      'No profile is saved on this device. Create a profile first.':
          'በዚህ መሣሪያ ላይ የተቀመጠ መገለጫ የለም። መጀመሪያ መገለጫ ይፍጠሩ።',
      'Online sign-in is not available yet.': 'የመስመር ላይ መግቢያ እስካሁን አልተዘጋጀም።',
      'This profile is saved on this device only. Signing in here does not verify an online account.':
          'ይህ መገለጫ በዚህ መሣሪያ ላይ ብቻ ይቀመጣል። እዚህ መግባት የመስመር ላይ መለያን አያረጋግጥም።',
      'PROFILE & ACCOUNT': 'መገለጫ እና መለያ',
      'My profile': 'የእኔ መገለጫ',
      'Account': 'መለያ',
      'Personal profile': 'የግል መገለጫ',
      'Your name': 'ስምዎ',
      'Email address (optional)': 'የኢሜይል አድራሻ (አማራጭ)',
      'Save profile': 'መገለጫውን አስቀምጥ',
      'Local account': 'የአካባቢ መለያ',
      'This profile is saved on this device.': 'ይህ መገለጫ በዚህ መሣሪያ ላይ ይቀመጣል።',
      'Welcome back': 'እንኳን ተመለሱ',
      'My Music': 'የእኔ ሙዚቃ',
      'Online': 'በመስመር ላይ',
      'Favorites': 'ተወዳጆች',
      'Tracks': 'ዘፈኖች',
      'Albums': 'አልበሞች',
      'Artists': 'አርቲስቶች',
      'Folders': 'አቃፊዎች',
      'Discover': 'ያስሱ',
      'Your library': 'የእርስዎ ሙዚቃ ቤተ-መዝገብ',
      'Search': 'ፈልግ',
      'Playlists': 'የዘፈን ዝርዝሮች',
      'Saved': 'የተቀመጡ',
      'Home': 'መነሻ',
      'Library': 'ቤተ-መዝገብ',
      'Profile': 'መገለጫ',
      'PERSONALIZE': 'ለግል አብጅ',
      'LISTENING': 'ማዳመጥ',
      'MORE': 'ተጨማሪ',
      'Make PraiseTunes yours': 'PraiseTunesን የእርስዎ ያድርጉ',
      'A listening space shaped around you.': 'ለእርስዎ የተዘጋጀ የማዳመጫ ቦታ።',
      'Appearance': 'መልክ',
      'Theme, colors and animations': 'ገጽታ፣ ቀለሞች እና እንቅስቃሴዎች',
      'Background & Wallpaper': 'የጀርባ ምስል',
      'Choose a photo from your device': 'ከመሣሪያዎ ፎቶ ይምረጡ',
      'Language': 'ቋንቋ',
      'English, Afaan Oromo, Amharic': 'እንግሊዝኛ፣ ኦሮምኛ፣ አማርኛ',
      'Audio & Equalizer': 'ድምፅ እና ኢኳላይዘር',
      'Sound quality and audio effects': 'የድምፅ ጥራት እና የድምፅ ተፅእኖዎች',
      'Playback': 'ማጫወት',
      'Crossfade, queue repeat and resume': 'ለስላሳ ሽግግር፣ ድግግሞሽ እና መቀጠል',
      'Downloads & Storage': 'ውርዶች እና ማከማቻ',
      'Manage your music library': 'የሙዚቃ ቤተ-መዝገብዎን ያስተዳድሩ',
      'Notifications': 'ማሳወቂያዎች',
      'Daily inspiration and reminders': 'ዕለታዊ ማበረታቻ እና ማስታወሻዎች',
      'Sleep Timer': 'የእንቅልፍ ሰዓት ቆጣሪ',
      'Manage automatic sleep settings': 'የራስ-ሰር እንቅልፍ ቅንብሮችን ያስተዳድሩ',
      'About PraiseTunes': 'ስለ PraiseTunes',
      'Version and app information': 'የስሪት እና የመተግበሪያ መረጃ',
      'Follow album artwork': 'የአልበም ምስልን ቀለም ተከተል',
      'Adapt app colors to the song you play.':
          'የመተግበሪያውን ቀለም ከሚጫወተው ዘፈን ጋር አስማማ።',
      'Animated interface': 'በእንቅስቃሴ የተሞላ ገጽታ',
      'Enable motion and waveform effects.': 'እንቅስቃሴን እና የድምፅ ሞገድ ተፅእኖዎችን አንቃ።',
      'Choose a photo': 'ፎቶ ይምረጡ',
      'Use an image as your app background': 'ምስልን እንደ መተግበሪያ ጀርባ ይጠቀሙ',
      'Restore gradient background': 'የቀለም ቅልቅሉን ጀርባ መልስ',
      'Crossfade': 'ለስላሳ የዘፈን ሽግግር',
      'Smooth transitions between queued tracks': 'በተደረደሩ ዘፈኖች መካከል ለስላሳ ሽግግር',
      'Loop queue': 'የዘፈን ዝርዝሩን ድገም',
      'Repeat from the start when the queue ends': 'ዝርዝሩ ሲያበቃ ከመጀመሪያው ድገም',
      'Resume playback': 'ማጫወቱን ቀጥል',
      'Remember your last listening session': 'የመጨረሻውን የማዳመጥ ጊዜ አስታውስ',
      'Scan device music': 'የመሣሪያውን ሙዚቃ ፈልግ',
      'Find tracks stored on this device': 'በዚህ መሣሪያ የተቀመጡ ዘፈኖችን ፈልግ',
      'Find music already stored on your phone': 'በስልክዎ ውስጥ ያለውን ሙዚቃ ፈልግ',
      'Choose audio files': 'የድምፅ ፋይሎችን ይምረጡ',
      'Add music from a folder or cloud drive': 'ከአቃፊ ወይም ከደመና ማከማቻ ሙዚቃ ያክሉ',
      'Browse files available to this app': 'ለዚህ መተግበሪያ የሚገኙ ፋይሎችን ይመልከቱ',
      'Open music library': 'የሙዚቃ ቤተ-መዝገቡን ክፈት',
      'Manage audio permissions': 'የድምፅ ፈቃዶችን ያስተዳድሩ',
      'Daily inspiration': 'ዕለታዊ ማበረታቻ',
      'Receive a gentle reminder to take a listening break':
          'ለማዳመጥ እረፍት የሚያስታውስ ማሳሰቢያ ተቀበል',
      'Reminder time': 'የማስታወሻ ሰዓት',
      'Make it personal': 'የግል አድርገው',
      'Create a playlist for every moment': 'ለእያንዳንዱ ጊዜ የዘፈን ዝርዝር ይፍጠሩ',
      'Your playlists': 'የእርስዎ የዘፈን ዝርዝሮች',
      'Curate your own worship moments.': 'የአምልኮ ጊዜዎን ያዘጋጁ።',
      'Your favorites': 'የሚወዷቸው',
      'The songs you keep close.': 'በጣም የሚወዷቸው ዘፈኖች።',
      'Nothing saved yet': 'እስካሁን ምንም አልተቀመጠም',
      'Tap the heart on a song to keep it here.':
          'ዘፈንን እዚህ ለማስቀመጥ የልብ ምልክቱን ይንኩ።',
      'Your library is waiting': 'የእርስዎ ቤተ-መዝገብ ይጠብቃል',
      'A home for every song you love.': 'ለሚወዱት ዘፈን ሁሉ ቦታ።',
      'Search & discover': 'ፈልግ እና አግኝ',
      'Find a song, artist, or style.': 'ዘፈን፣ ዘፋኝ ወይም ዘይቤ ፈልግ።',
      'Search your music': 'ሙዚቃዎን ይፈልጉ',
      'All styles': 'ሁሉም ዘይቤዎች',
      'Style': 'ዘይቤ',
      'Sort by': 'ደርድር በ',
      'Recent': 'የቅርብ',
      'Title': 'ርዕስ',
      'Artist': 'ዘፋኝ',
      'All songs': 'ሁሉም ዘፈኖች',
      'No matches just yet': 'እስካሁን ተዛማጅ የለም',
      'Try another title or style.': 'ሌላ ርዕስ ወይም ዘይቤ ይሞክሩ።',
      'A playlist in the making': 'የዘፈን ዝርዝር እየተዘጋጀ ነው',
      'Add songs from your library.': 'ከቤተ-መዝገብዎ ዘፈኖችን ያክሉ።',
      'Make it yours': 'የእርስዎ ያድርጉት',
      'Find a song that lifts you.': 'የሚያበረታታዎትን ዘፈን ያግኙ።',
      'A moment for music': 'ለሙዚቃ ጊዜ',
      'Top trending': 'በጣም ተወዳጅ',
      'See all': 'ሁሉንም ይመልከቱ',
      'Create': 'ፍጠር',
      'On device': 'በመሣሪያው ላይ',
      'Popular': 'ተወዳጅ',
      'Ethiopian': 'ኢትዮጵያዊ',
      'On this device': 'በዚህ መሣሪያ ላይ',
      'Recently added': 'በቅርቡ የተጨመረ',
      'TRENDING NOW': 'አሁን ተወዳጅ',
      'By you': 'በእርስዎ',
      'Add to playlist': 'ወደ የዘፈን ዝርዝር ጨምር',
      'Choose where this song belongs': 'ይህ ዘፈን የት እንደሚገባ ይምረጡ',
      'Add to queue': 'ወደ ማጫወቻ ዝርዝር ጨምር',
      'Sleep timer': 'የእንቅልፍ ሰዓት ቆጣሪ',
      'Pause playback when the timer ends': 'ሰዓት ቆጣሪው ሲያበቃ ማጫወቱን አቁም',
      'Cancel timer': 'ሰዓት ቆጣሪውን ሰርዝ',
      'Permissions': 'ፈቃዶች',
      'Sound studio': 'የድምፅ ስቱዲዮ',
      'Play queue': 'ዝርዝሩን አጫውት',
      'Up next': 'ቀጣይ',
      'Drag to arrange your listening': 'የማዳመጥ ቅደም ተከተሉን ለመቀየር ይጎትቱ',
      'Your queue is empty': 'የማጫወቻ ዝርዝርዎ ባዶ ነው',
      'Create a playlist': 'የዘፈን ዝርዝር ፍጠር',
      'e.g. Sunday worship': 'ለምሳሌ፦ የእሁድ አምልኮ',
      'Cancel': 'ሰርዝ',
      'Finding music on your device…': 'በመሣሪያዎ ላይ ሙዚቃ በመፈለግ ላይ…',
      'Try again': 'እንደገና ሞክር',
      'Scan this device': 'ይህን መሣሪያ ፈልግ',
      'Scanning your device…': 'መሣሪያዎን በመፈተሽ ላይ…',
      'Choose a song to start listening.': 'ማዳመጥ ለመጀመር ዘፈን ይምረጡ።',
      'NOW PLAYING': 'አሁን በማጫወት ላይ',
      'Volume down': 'ድምፅን ቀንስ',
      'Volume up': 'ድምፅን ጨምር',
      'Previous track': 'ቀዳሚ ዘፈን',
      'Next track': 'ቀጣይ ዘፈን',
      'Pause': 'አቁም',
      'Play': 'አጫውት',
      'Lock-screen controls ready': 'የመቆለፊያ ማያ መቆጣጠሪያዎች ዝግጁ ናቸው',
      'PraiseTunes Studio': 'PraiseTunes ስቱዲዮ',
      'SOUND EXPERIENCE': 'የድምፅ ተሞክሮ',
      'Shape your sound.': 'ድምፅዎን ያስተካክሉ።',
      'Tune every frequency to your listening style.':
          'እያንዳንዱን የድምፅ ድግግሞሽ ከማዳመጫ ዘይቤዎ ጋር ያስማሙ።',
      'SOUND PRESETS': 'የድምፅ ቅድመ-ቅንብሮች',
      'Bass': 'ዝቅተኛ ድምፅ',
      'Add warmth and depth to the low end': 'ለዝቅተኛ ድምፅ ሙቀት እና ጥልቀት ይጨምሩ',
      'Treble': 'ከፍተኛ ድምፅ',
      'Bring clarity and sparkle to vocals': 'ለድምፅ ግልጽነት እና ውበት ይጨምሩ',
      'FREQUENCY MIXER': 'የድግግሞሽ ማቀላቀያ',
      'Reset sound': 'ድምፅን መልስ',
      'Reset': 'መልስ',
      'This device cannot apply Android equalizer effects. Music playback is unaffected.':
          'ይህ መሣሪያ የAndroid ኢኳላይዘር ተፅእኖዎችን መተግበር አይችልም። ሙዚቃ ማጫወቱ አይጎዳም።',
      'Tip: Try Worship or Vocal Clarity for a richer gospel listening experience.':
          'ምክር፦ የተሻለ የወንጌል ማዳመጫ ልምድ ለማግኘት Worship ወይም Vocal Clarity ይሞክሩ።',
      'Flat': 'ጠፍጣፋ',
      'Worship': 'አምልኮ',
      'Gospel Live': 'የቀጥታ ወንጌል',
      'Bass Boost': 'ዝቅተኛ ድምፅ ማጠናከር',
      'Vocal Clarity': 'ግልጽ ድምፅ',
      'Acoustic': 'አኮስቲክ',
      'Studio': 'ስቱዲዮ',
      'Custom': 'ብጁ',
      'Local profile': 'የመሣሪያ መገለጫ',
      'Display name': 'የሚታይ ስም',
      'Save changes': 'ለውጦችን አስቀምጥ',
      'Account details stay on this device.': 'የመለያ መረጃዎች በዚህ መሣሪያ ላይ ይቀመጣሉ።',
      'Profile information saved.': 'የመገለጫ መረጃ ተቀምጧል።',
      'All': 'ሁሉም',
      'ON': 'በርቷል',
      'OFF': 'ጠፍቷል',
      'YOUR DAILY SOUNDTRACK': 'የዕለት ተዕለት ዜማዎ',
      'Discover music\nmade for you.': 'ለእርስዎ የተዘጋጀ\nሙዚቃ ያግኙ።',
      'Photo': 'ፎቶ',
      'On': 'በርቷል',
      'Off': 'ጠፍቷል',
      'Ocean glow': 'የውቅያኖስ ብርሃን',
      'Midnight blue': 'የእኩለ ሌሊት ሰማያዊ',
      'Aurora': 'የሰሜን ብርሃን',
      'Graphite': 'ግራፋይት',
      'PraiseTunes  •  Music for every moment': 'PraiseTunes • ለእያንዳንዱ ጊዜ ሙዚቃ',
      'Discover, organize and enjoy your favorite worship music in one place.':
          'የሚወዱትን የአምልኮ ሙዚቃ በአንድ ቦታ ያግኙ፣ ያደራጁ እና ይደሰቱ።',
      'Music for every moment.': 'ለእያንዳንዱ ጊዜ ሙዚቃ።',
      'Add files from another folder or cloud drive':
          'ከሌላ አቃፊ ወይም የደመና ማከማቻ ፋይሎችን ያክሉ',
      '1 song in your library': '1 ዘፈን በቤተ-መዝገብዎ ውስጥ',
      'song in your library': 'ዘፈን በቤተ-መዝገብዎ ውስጥ',
      'songs in your library': 'ዘፈኖች በቤተ-መዝገብዎ ውስጥ',
      'Set a timer to pause playback automatically.':
          'ማጫወቱን በራስ-ሰር ለማቆም ሰዓት ቆጣሪ ያዘጋጁ።',
      'Save': 'አስቀምጥ',
      'No music files were found on this device.':
          'በዚህ መሣሪያ ላይ የሙዚቃ ፋይሎች አልተገኙም።',
      'Start a track to open the sound studio.': 'የድምፅ ስቱዲዮን ለመክፈት ዘፈን ያጫውቱ።',
      'Equalizer effects are not supported by this device.':
          'ይህ መሣሪያ የኢኳላይዘር ተፅእኖዎችን አይደግፍም።',
      'Could not scan music on this device.': 'በዚህ መሣሪያ ላይ ሙዚቃ መፈለግ አልተቻለም።',
      'Audio access is needed to find music stored on your device.':
          'በመሣሪያዎ ላይ ያለ ሙዚቃን ለማግኘት የድምፅ ፈቃድ ያስፈልጋል።',
      'Could not update sound:': 'ድምፅን ማዘመን አልተቻለም፦',
      'Could not update setting:': 'ቅንብሩን ማዘመን አልተቻለም፦',
      'Could not save profile:': 'መገለጫውን ማስቀመጥ አልተቻለም፦',
      'No local tracks yet': 'እስካሁን በመሣሪያው ላይ ዘፈኖች የሉም',
      'Found songs on this device:': 'በዚህ መሣሪያ ላይ ዘፈኖች ተገኝተዋል፦',
      'Songs added to your library:': 'ወደ ቤተ-መዝገብዎ የተጨመሩ ዘፈኖች፦',
      'Added to playlist:': 'ወደ የዘፈን ዝርዝር ተጨምሯል፦',
      'Added to the queue:': 'ወደ ማጫወቻ ዝርዝሩ ተጨምሯል፦',
      'Timer set for minutes:': 'ሰዓት ቆጣሪው ለደቂቃ ተዘጋጅቷል፦',
      'Equalizer is unavailable:': 'ኢኳላይዘሩ አይገኝም፦',
      'Could not scan device music:': 'የመሣሪያውን ሙዚቃ መፈተሽ አልተቻለም፦',
      'Could not restore your library:': 'የሙዚቃ ቤተ-መዝገብዎን መመለስ አልተቻለም፦',
      'Could not save your library:': 'የሙዚቃ ቤተ-መዝገብዎን ማስቀመጥ አልተቻለም፦',
      'Could not clear wallpaper:': 'የጀርባ ምስሉን ማጥፋት አልተቻለም፦',
      'Could not restore reminder time:': 'የማስታወሻ ሰዓቱን መመለስ አልተቻለም፦',
      'Could not save reminder time:': 'የማስታወሻ ሰዓቱን ማስቀመጥ አልተቻለም፦',
      'Scan your device to find music saved on your phone.':
          'በስልክዎ የተቀመጠውን ሙዚቃ ለማግኘት መሣሪያዎን ይፈትሹ።',
      'Scan your device': 'መሣሪያዎን ይፈትሹ',
      'Could not set wallpaper:': 'የጀርባ ምስሉን ማዘጋጀት አልተቻለም፦',
      'Could not import music:': 'ሙዚቃን ማስገባት አልተቻለም፦',
      'Could not start playback:': 'ማጫወቱን መጀመር አልተቻለም፦',
      'Could not resume playback:': 'ማጫወቱን መቀጠል አልተቻለም፦',
      'Could not open app permissions:': 'የመተግበሪያ ፈቃዶችን መክፈት አልተቻለም፦',
      'Could not load profile:': 'መገለጫውን መጫን አልተቻለም፦',
      'Could not save appearance:': 'መልኩን ማስቀመጥ አልተቻለም፦',
      'Could not load settings:': 'ቅንብሮቹን መጫን አልተቻለም፦',
      'Could not restore setting:': 'ቅንብሩን መመለስ አልተቻለም፦',
      'Your wallpaper has been updated.': 'የጀርባ ምስልዎ ተዘምኗል።',
      'Choose audio files to start your library.':
          'ቤተ-መዝገብዎን ለመጀመር የድምፅ ፋይሎችን ይምረጡ።',
      'Equalizer is not supported by this device. Controls are disabled.':
          'ይህ መሣሪያ ኢኳላይዘርን አይደግፍም። መቆጣጠሪያዎቹ ተሰናክለዋል።',
      'Import an audio file to play this song.': 'ይህን ዘፈን ለማጫወት የድምፅ ፋይል ያስገቡ።',
      'Add a song to start your queue.': 'የማጫወቻ ዝርዝርዎን ለመጀመር ዘፈን ያክሉ።',
      'Sleep timer ended. Playback paused.': 'የእንቅልፍ ሰዓት ቆጣሪው አልቋል። ማጫወቱ ቆሟል።',
      'Sleep timer cancelled.': 'የእንቅልፍ ሰዓት ቆጣሪው ተሰርዟል።',
      'Play now': 'አሁን አጫውት',
      'Play next': 'ቀጣዩን አጫውት',
      'Track details': 'የዘፈን ዝርዝሮች',
      'Rename': 'ስም ቀይር',
      'Delete imported file': 'የገባውን ፋይል ሰርዝ',
      'Remove from library': 'ከቤተ-መዝገብ አስወግድ',
      'Set as ringtone': 'እንደ የጥሪ ድምፅ አድርግ',
      'Album': 'አልበም',
      'Category': 'ምድብ',
      'Source': 'ምንጭ',
      'File location': 'የፋይሉ ቦታ',
      'Back to folders': 'ወደ አቃፊዎች ተመለስ',
    },
    'Español': {
      'Settings': 'Configuración',
      'My Music': 'Mi música',
      'Online': 'En línea',
      'Search': 'Buscar',
      'Profile': 'Perfil',
      'Language': 'Idioma',
      'Appearance': 'Apariencia',
      'Audio & Equalizer': 'Audio y ecualizador',
      'Playback': 'Reproducción',
      'Downloads & Storage': 'Descargas y almacenamiento',
      'Notifications': 'Notificaciones',
      'Favorites': 'Favoritos',
      'Playlists': 'Listas de reproducción',
      'Tracks': 'Canciones',
      'Albums': 'Álbumes',
      'Artists': 'Artistas',
      'Folders': 'Carpetas',
      'Play now': 'Reproducir ahora',
      'Play next': 'Reproducir a continuación',
      'Add to queue': 'Añadir a la cola',
      'Add to playlist': 'Añadir a una lista',
      'Track details': 'Detalles de la canción',
      'Rename': 'Cambiar nombre',
      'Delete imported file': 'Eliminar archivo importado',
      'Remove from library': 'Quitar de la biblioteca',
      'Set as ringtone': 'Usar como tono de llamada',
      'Artist': 'Artista',
      'Album': 'Álbum',
      'Category': 'Categoría',
      'Source': 'Origen',
      'File location': 'Ubicación del archivo',
      'Cancel': 'Cancelar',
      'Delete': 'Eliminar',
      'Remove': 'Quitar',
      '9 languages available': '9 idiomas disponibles',
      'Back to folders': 'Volver a las carpetas',
      'PERSONALIZE': 'PERSONALIZA',
      'LISTENING': 'ESCUCHA',
      'MORE': 'MÁS',
      'Theme, colors and animations': 'Tema, colores y animaciones',
      'Background & Wallpaper': 'Fondo y pantalla',
      'Choose a photo from your device': 'Elige una foto de tu dispositivo',
      'Sound quality and audio effects': 'Calidad de sonido y efectos de audio',
      'Crossfade, queue repeat and resume':
          'Transición, repetición y reanudación',
      'Manage your music library': 'Administra tu biblioteca musical',
      'Daily inspiration and reminders': 'Inspiración diaria y recordatorios',
      'Track name': 'Nombre de la canción',
      'Delete imported file?': '¿Eliminar el archivo importado?',
      'Remove from library?': '¿Quitar de la biblioteca?',
      'This removes the imported audio file from this device.':
          'Esto eliminará el archivo de audio importado de este dispositivo.',
      'The original audio file stays on your device.':
          'El archivo de audio original permanecerá en tu dispositivo.',
    },
    'Français': {
      'Settings': 'Paramètres',
      'My Music': 'Ma musique',
      'Online': 'En ligne',
      'Search': 'Rechercher',
      'Profile': 'Profil',
      'Language': 'Langue',
      'Appearance': 'Apparence',
      'Audio & Equalizer': 'Audio et égaliseur',
      'Playback': 'Lecture',
      'Downloads & Storage': 'Téléchargements et stockage',
      'Notifications': 'Notifications',
      'Favorites': 'Favoris',
      'Playlists': 'Playlists',
      'Tracks': 'Morceaux',
      'Albums': 'Albums',
      'Artists': 'Artistes',
      'Folders': 'Dossiers',
      'Play now': 'Lire maintenant',
      'Play next': 'Lire ensuite',
      'Add to queue': 'Ajouter à la file',
      'Add to playlist': 'Ajouter à une playlist',
      'Track details': 'Détails du morceau',
      'Rename': 'Renommer',
      'Delete imported file': 'Supprimer le fichier importé',
      'Remove from library': 'Retirer de la bibliothèque',
      'Set as ringtone': 'Définir comme sonnerie',
      'Artist': 'Artiste',
      'Album': 'Album',
      'Category': 'Catégorie',
      'Source': 'Source',
      'File location': 'Emplacement du fichier',
      'Cancel': 'Annuler',
      'Delete': 'Supprimer',
      'Remove': 'Retirer',
      '9 languages available': '9 langues disponibles',
      'Back to folders': 'Retour aux dossiers',
      'PERSONALIZE': 'PERSONNALISER',
      'LISTENING': 'ÉCOUTE',
      'MORE': 'PLUS',
      'Theme, colors and animations': 'Thème, couleurs et animations',
      'Background & Wallpaper': 'Arrière-plan et fond d’écran',
      'Choose a photo from your device': 'Choisir une photo sur votre appareil',
      'Sound quality and audio effects': 'Qualité sonore et effets audio',
      'Crossfade, queue repeat and resume': 'Fondu, répétition et reprise',
      'Manage your music library': 'Gérer votre bibliothèque musicale',
      'Daily inspiration and reminders': 'Inspiration quotidienne et rappels',
      'Track name': 'Nom du morceau',
      'Delete imported file?': 'Supprimer le fichier importé ?',
      'Remove from library?': 'Retirer de la bibliothèque ?',
      'This removes the imported audio file from this device.':
          'Le fichier audio importé sera supprimé de cet appareil.',
      'The original audio file stays on your device.':
          'Le fichier audio original restera sur votre appareil.',
    },
    'العربية': {
      'Settings': 'الإعدادات',
      'My Music': 'موسيقاي',
      'Online': 'عبر الإنترنت',
      'Search': 'بحث',
      'Profile': 'الملف الشخصي',
      'Language': 'اللغة',
      'Appearance': 'المظهر',
      'Audio & Equalizer': 'الصوت والمعادل',
      'Playback': 'التشغيل',
      'Downloads & Storage': 'التنزيلات والتخزين',
      'Notifications': 'الإشعارات',
      'Favorites': 'المفضلة',
      'Playlists': 'قوائم التشغيل',
      'Tracks': 'المقاطع',
      'Albums': 'الألبومات',
      'Artists': 'الفنانون',
      'Folders': 'المجلدات',
      'Play now': 'تشغيل الآن',
      'Play next': 'تشغيل التالي',
      'Add to queue': 'إضافة إلى قائمة الانتظار',
      'Add to playlist': 'إضافة إلى قائمة تشغيل',
      'Track details': 'تفاصيل المقطع',
      'Rename': 'إعادة تسمية',
      'Delete imported file': 'حذف الملف المستورد',
      'Remove from library': 'إزالة من المكتبة',
      'Set as ringtone': 'تعيين كنغمة رنين',
      'Artist': 'الفنان',
      'Album': 'الألبوم',
      'Category': 'الفئة',
      'Source': 'المصدر',
      'File location': 'موقع الملف',
      'Cancel': 'إلغاء',
      'Delete': 'حذف',
      'Remove': 'إزالة',
      '9 languages available': '٩ لغات متاحة',
      'Back to folders': 'العودة إلى المجلدات',
      'PERSONALIZE': 'التخصيص',
      'LISTENING': 'الاستماع',
      'MORE': 'المزيد',
      'Theme, colors and animations': 'السمة والألوان والحركات',
      'Background & Wallpaper': 'الخلفية',
      'Choose a photo from your device': 'اختر صورة من جهازك',
      'Sound quality and audio effects': 'جودة الصوت والمؤثرات',
      'Crossfade, queue repeat and resume': 'تداخل التشغيل والتكرار والاستئناف',
      'Manage your music library': 'إدارة مكتبة الموسيقى',
      'Daily inspiration and reminders': 'إلهام يومي وتذكيرات',
      'Track name': 'اسم المقطع',
      'Delete imported file?': 'حذف الملف المستورد؟',
      'Remove from library?': 'إزالة من المكتبة؟',
      'This removes the imported audio file from this device.':
          'سيُحذف الملف الصوتي المستورد من هذا الجهاز.',
      'The original audio file stays on your device.':
          'سيبقى الملف الصوتي الأصلي على جهازك.',
    },
    'हिन्दी': {
      'Settings': 'सेटिंग्स',
      'My Music': 'मेरा संगीत',
      'Online': 'ऑनलाइन',
      'Search': 'खोजें',
      'Profile': 'प्रोफ़ाइल',
      'Language': 'भाषा',
      'Appearance': 'रूप',
      'Audio & Equalizer': 'ऑडियो और इक्वलाइज़र',
      'Playback': 'प्लेबैक',
      'Downloads & Storage': 'डाउनलोड और संग्रहण',
      'Notifications': 'सूचनाएँ',
      'Favorites': 'पसंदीदा',
      'Playlists': 'प्लेलिस्ट',
      'Tracks': 'ट्रैक',
      'Albums': 'एल्बम',
      'Artists': 'कलाकार',
      'Folders': 'फ़ोल्डर',
      'Play now': 'अभी चलाएँ',
      'Play next': 'अगला चलाएँ',
      'Add to queue': 'कतार में जोड़ें',
      'Add to playlist': 'प्लेलिस्ट में जोड़ें',
      'Track details': 'ट्रैक का विवरण',
      'Rename': 'नाम बदलें',
      'Delete imported file': 'आयातित फ़ाइल हटाएँ',
      'Remove from library': 'लाइब्रेरी से हटाएँ',
      'Set as ringtone': 'रिंगटोन बनाएँ',
      'Artist': 'कलाकार',
      'Album': 'एल्बम',
      'Category': 'श्रेणी',
      'Source': 'स्रोत',
      'File location': 'फ़ाइल का स्थान',
      'Cancel': 'रद्द करें',
      'Delete': 'हटाएँ',
      'Remove': 'हटाएँ',
      '9 languages available': '9 भाषाएँ उपलब्ध',
      'Back to folders': 'फ़ोल्डर पर वापस जाएँ',
      'PERSONALIZE': 'निजी बनाएँ',
      'LISTENING': 'सुनना',
      'MORE': 'अधिक',
      'Theme, colors and animations': 'थीम, रंग और एनिमेशन',
      'Background & Wallpaper': 'पृष्ठभूमि और वॉलपेपर',
      'Choose a photo from your device': 'अपने डिवाइस से फ़ोटो चुनें',
      'Sound quality and audio effects': 'ध्वनि गुणवत्ता और ऑडियो प्रभाव',
      'Crossfade, queue repeat and resume':
          'क्रॉसफ़ेड, कतार दोहराएँ और फिर शुरू करें',
      'Manage your music library': 'अपनी संगीत लाइब्रेरी प्रबंधित करें',
      'Daily inspiration and reminders': 'दैनिक प्रेरणा और रिमाइंडर',
      'Track name': 'ट्रैक का नाम',
      'Delete imported file?': 'आयातित फ़ाइल हटाएँ?',
      'Remove from library?': 'लाइब्रेरी से हटाएँ?',
      'This removes the imported audio file from this device.':
          'इससे आयातित ऑडियो फ़ाइल इस डिवाइस से हट जाएगी।',
      'The original audio file stays on your device.':
          'मूल ऑडियो फ़ाइल आपके डिवाइस पर बनी रहेगी।',
    },
    'Português': {
      'Settings': 'Configurações',
      'My Music': 'Minha música',
      'Online': 'Online',
      'Search': 'Pesquisar',
      'Profile': 'Perfil',
      'Language': 'Idioma',
      'Appearance': 'Aparência',
      'Audio & Equalizer': 'Áudio e equalizador',
      'Playback': 'Reprodução',
      'Downloads & Storage': 'Downloads e armazenamento',
      'Notifications': 'Notificações',
      'Favorites': 'Favoritos',
      'Playlists': 'Playlists',
      'Tracks': 'Faixas',
      'Albums': 'Álbuns',
      'Artists': 'Artistas',
      'Folders': 'Pastas',
      'Play now': 'Tocar agora',
      'Play next': 'Tocar a seguir',
      'Add to queue': 'Adicionar à fila',
      'Add to playlist': 'Adicionar à playlist',
      'Track details': 'Detalhes da faixa',
      'Rename': 'Renomear',
      'Delete imported file': 'Excluir arquivo importado',
      'Remove from library': 'Remover da biblioteca',
      'Set as ringtone': 'Definir como toque',
      'Artist': 'Artista',
      'Album': 'Álbum',
      'Category': 'Categoria',
      'Source': 'Origem',
      'File location': 'Local do arquivo',
      'Cancel': 'Cancelar',
      'Delete': 'Excluir',
      'Remove': 'Remover',
      '9 languages available': '9 idiomas disponíveis',
      'Back to folders': 'Voltar às pastas',
      'PERSONALIZE': 'PERSONALIZE',
      'LISTENING': 'OUVIR',
      'MORE': 'MAIS',
      'Theme, colors and animations': 'Tema, cores e animações',
      'Background & Wallpaper': 'Plano de fundo e papel de parede',
      'Choose a photo from your device': 'Escolha uma foto do seu dispositivo',
      'Sound quality and audio effects': 'Qualidade sonora e efeitos de áudio',
      'Crossfade, queue repeat and resume': 'Transição, repetição e retomada',
      'Manage your music library': 'Gerencie sua biblioteca de músicas',
      'Daily inspiration and reminders': 'Inspiração diária e lembretes',
      'Track name': 'Nome da faixa',
      'Delete imported file?': 'Excluir arquivo importado?',
      'Remove from library?': 'Remover da biblioteca?',
      'This removes the imported audio file from this device.':
          'Isso removerá o arquivo de áudio importado deste dispositivo.',
      'The original audio file stays on your device.':
          'O arquivo de áudio original permanecerá no dispositivo.',
    },
    '中文': {
      'Settings': '设置',
      'My Music': '我的音乐',
      'Online': '在线',
      'Search': '搜索',
      'Profile': '个人资料',
      'Language': '语言',
      'Appearance': '外观',
      'Audio & Equalizer': '音频和均衡器',
      'Playback': '播放',
      'Downloads & Storage': '下载和存储',
      'Notifications': '通知',
      'Favorites': '收藏',
      'Playlists': '播放列表',
      'Tracks': '曲目',
      'Albums': '专辑',
      'Artists': '艺术家',
      'Folders': '文件夹',
      'Play now': '立即播放',
      'Play next': '下一首播放',
      'Add to queue': '添加到队列',
      'Add to playlist': '添加到播放列表',
      'Track details': '曲目详情',
      'Rename': '重命名',
      'Delete imported file': '删除导入的文件',
      'Remove from library': '从音乐库移除',
      'Set as ringtone': '设为铃声',
      'Artist': '艺术家',
      'Album': '专辑',
      'Category': '类别',
      'Source': '来源',
      'File location': '文件位置',
      'Cancel': '取消',
      'Delete': '删除',
      'Remove': '移除',
      '9 languages available': '支持 9 种语言',
      'Back to folders': '返回文件夹',
      'PERSONALIZE': '个性化',
      'LISTENING': '聆听',
      'MORE': '更多',
      'Theme, colors and animations': '主题、颜色和动画',
      'Background & Wallpaper': '背景和壁纸',
      'Choose a photo from your device': '从设备中选择照片',
      'Sound quality and audio effects': '音质和音效',
      'Crossfade, queue repeat and resume': '淡入淡出、队列循环和继续播放',
      'Manage your music library': '管理音乐库',
      'Daily inspiration and reminders': '每日灵感和提醒',
      'Track name': '曲目名称',
      'Delete imported file?': '删除导入的文件？',
      'Remove from library?': '从音乐库移除？',
      'This removes the imported audio file from this device.':
          '这会从此设备中删除导入的音频文件。',
      'The original audio file stays on your device.': '原始音频文件仍保留在设备上。',
    },
  };

  static String translate(String language, String text) {
    if (language == 'English') return text;
    final translations = _translations[language];
    if (translations == null) return text;
    final direct = translations[text];
    if (direct != null) return direct;

    final countMatch = RegExp(
      r'^(\d+) (song|songs|track|tracks|minute|minutes|result|results)$',
    ).firstMatch(text);
    if (countMatch != null) {
      final number = countMatch.group(1)!;
      final unit = switch (countMatch.group(2)) {
        'song' => language == 'Amharic' ? 'ዘፈን' : 'sirba',
        'songs' => language == 'Amharic' ? 'ዘፈኖች' : 'sirboota',
        'track' => language == 'Amharic' ? 'ዘፈን' : 'sirba',
        'tracks' => language == 'Amharic' ? 'ዘፈኖች' : 'sirboota',
        'minute' => language == 'Amharic' ? 'ደቂቃ' : 'daqiiqaa',
        'minutes' => language == 'Amharic' ? 'ደቂቃዎች' : 'daqiiqaa',
        'result' => language == 'Amharic' ? 'ውጤት' : 'bu’aa',
        _ => language == 'Amharic' ? 'ውጤቶች' : 'bu’aawwan',
      };
      return '$number $unit';
    }

    final trackMatch = RegExp(r'^Track (\d+) of (\d+)$').firstMatch(text);
    if (trackMatch != null) {
      return language == 'Amharic'
          ? 'ዘፈን ${trackMatch.group(1)} ከ ${trackMatch.group(2)}'
          : 'Sirba ${trackMatch.group(1)} keessaa ${trackMatch.group(2)}';
    }

    final libraryCountMatch = RegExp(r'^(\d+) (song|songs) in your library$')
        .firstMatch(text);
    if (libraryCountMatch != null) {
      return language == 'Amharic'
          ? '${libraryCountMatch.group(1)} ዘፈኖች በቤተ-መዝገብዎ ውስጥ'
          : 'Sirboota ${libraryCountMatch.group(1)} kuusaa kee keessa';
    }

    final playlistCountMatch = RegExp(r'^By you\s+·\s+(\d+) songs$')
        .firstMatch(text);
    if (playlistCountMatch != null) {
      final byYou = translations['By you'] ?? 'By you';
      final songs = language == 'Amharic' ? 'ዘፈኖች' : 'sirboota';
      return '$byYou · ${playlistCountMatch.group(1)} $songs';
    }

    final foundSongsMatch = RegExp(r'^Found (\d+) songs on this device\.$')
        .firstMatch(text);
    if (foundSongsMatch != null) {
      final prefix =
          translations['Found songs on this device:'] ??
          'Found songs on this device:';
      return '$prefix ${foundSongsMatch.group(1)}';
    }

    final importedSongsMatch = RegExp(
      r'^(\d+) song\(s\) added to your library\.$',
    ).firstMatch(text);
    if (importedSongsMatch != null) {
      final prefix =
          translations['Songs added to your library:'] ??
          'Songs added to your library:';
      return '${importedSongsMatch.group(1)} $prefix';
    }

    final timerMatch = RegExp(r'^Sleep timer set for (\d+) minutes\.$')
        .firstMatch(text);
    if (timerMatch != null) {
      final prefix =
          translations['Timer set for minutes:'] ?? 'Timer set for minutes:';
      final unit = language == 'Amharic' ? 'ደቂቃ' : 'daqiiqaa';
      return '$prefix ${timerMatch.group(1)} $unit';
    }

    final addedToPlaylistMatch = RegExp(r'^Added to (.+)\.$').firstMatch(text);
    if (addedToPlaylistMatch != null) {
      final prefix = translations['Added to playlist:'] ?? 'Added to';
      return '$prefix ${addedToPlaylistMatch.group(1)}';
    }

    final queueAddMatch = RegExp(r'^Added “(.+)” to the queue\.$')
        .firstMatch(text);
    if (queueAddMatch != null) {
      final prefix = translations['Added to the queue:'] ?? 'Added to queue:';
      return '“${queueAddMatch.group(1)}” $prefix';
    }

    final messageSeparator = text.indexOf(': ');
    if (messageSeparator > 0) {
      final prefix = translations['${text.substring(0, messageSeparator)}:'];
      if (prefix != null) {
        return '$prefix ${text.substring(messageSeparator + 2)}';
      }
    }

    return text;
  }
}

class Text extends material.StatelessWidget {
  const Text(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.softWrap,
    this.overflow,
    this.maxLines,
  }) : _translate = true;

  const Text.raw(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.softWrap,
    this.overflow,
    this.maxLines,
  }) : _translate = false;

  final String data;
  final bool _translate;
  final material.TextStyle? style;
  final material.TextAlign? textAlign;
  final bool? softWrap;
  final material.TextOverflow? overflow;
  final int? maxLines;

  @override
  material.Widget build(material.BuildContext context) => material.Text(
    _translate
        ? AppTranslations.translate(AppLanguageScope.of(context), data)
        : data,
    key: key,
    style: style,
    textAlign: textAlign,
    softWrap: softWrap,
    overflow: overflow,
    maxLines: maxLines,
  );
}

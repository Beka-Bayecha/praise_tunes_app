import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/localized_text.dart';
import '../app/theme.dart';
import '../models/playlist.dart';
import '../models/song.dart';
import '../services/audio_service.dart';
import '../services/audius_service.dart';
import '../services/music_library_service.dart';
import '../services/reminder_service.dart';
import '../widgets/album_artwork.dart';
import '../widgets/animated_waveform.dart';
import 'equalizer_screen.dart';
import 'player_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({required this.appearance, super.key});

  final AppAppearance appearance;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _songsKey = 'saved_praise_tunes_songs';
  static const _favoritesKey = 'saved_praise_tunes_favorites';
  static const _playlistsKey = 'saved_praise_tunes_playlists';
  static const _profileNameKey = 'praisetunes_profile_name';
  static const _profileActiveKey = 'praisetunes_profile_active';

  final List<Song> _songs = [];

  final Set<String> _favorites = {};
  final List<Playlist> _playlists = [];
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _audiusSearchController = TextEditingController(
    text: 'gospel worship',
  );
  final AudiusService _audiusService = AudiusService();
  MusicPlayerService? _audio;
  Timer? _sleepTimer;
  Timer? _sleepTicker;
  Duration? _sleepRemaining;
  int _selectedTab = 0;
  String _homeFilter = 'All';
  String _searchText = '';
  String _selectedCategory = 'All styles';
  String _sortBy = 'Recently added';
  String? _openPlaylistId;
  String? _profileName;
  bool _isLoadingLibrary = true;
  bool _isLoadingOnline = false;
  bool _isSearchingAudius = false;
  bool _isScanningDeviceMusic = false;
  bool _isLocalProfileActive = false;
  String? _deviceLibraryError;
  String? _onlineError;
  String? _audiusError;
  String? _lastAppearanceSongId;

  @override
  void initState() {
    super.initState();
    unawaited(_loadLibrary());
    unawaited(_loadProfileIdentity());
    unawaited(ReminderService.restore());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _audiusSearchController.dispose();
    _audiusService.dispose();
    _sleepTimer?.cancel();
    _sleepTicker?.cancel();
    _audio?.removeListener(_refreshAudio);
    _audio?.dispose();
    super.dispose();
  }

  MusicPlayerService _ensureAudio() {
    final existing = _audio;
    if (existing != null) return existing;
    final service = MusicPlayerService()..addListener(_refreshAudio);
    _audio = service;
    return service;
  }

  void _refreshAudio() {
    final song = _audio?.currentSong;
    if (song?.id != _lastAppearanceSongId) {
      _lastAppearanceSongId = song?.id;
      widget.appearance.setCurrentAlbumColor(song?.dominantColor);
    }
    if (mounted) setState(() {});
  }

  Future<void> _loadProfileIdentity() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final storedName = preferences.getString(_profileNameKey)?.trim();
      final profileName = storedName == null || storedName.isEmpty
          ? null
          : storedName;
      final isActive = profileName != null
          ? preferences.getBool(_profileActiveKey) ?? true
          : false;
      if (!mounted) return;
      setState(() {
        _profileName = profileName;
        _isLocalProfileActive = isActive;
      });
    } catch (error) {
      if (mounted) _showMessage('Could not load profile: $error');
    }
  }

  Future<void> _loadLibrary() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final storedSongs = prefs.getString(_songsKey);
      if (storedSongs != null) {
        final decoded = jsonDecode(storedSongs);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is! Map) continue;
            final song = Song.fromJson(item);
            final path = song.path;
            if (path != null &&
                (path.startsWith('content://') || await File(path).exists())) {
              _songs.removeWhere((existing) => existing.id == song.id);
              _songs.add(song);
            }
          }
        }
      }

      // Fetch published online songs before restoring favorites so that
      // favorites saved for Supabase songs can be matched as well.
      await _loadOnlineSongs();

      final savedFavorites = prefs.getStringList(_favoritesKey) ?? [];
      for (final favorite in savedFavorites) {
        final song = _songs.where(
          (item) => item.id == favorite || item.title == favorite,
        );
        if (song.isNotEmpty) _favorites.add(song.first.id);
      }

      final storedPlaylists = prefs.getString(_playlistsKey);
      if (storedPlaylists != null) {
        final decoded = jsonDecode(storedPlaylists);
        if (decoded is List) {
          _playlists.addAll(decoded.whereType<Map>().map(Playlist.fromJson));
        }
      }
    } catch (error) {
      debugPrint('Could not restore the music library: $error');
      if (mounted) _showMessage('Could not restore your library: $error');
    } finally {
      if (mounted) setState(() => _isLoadingLibrary = false);
    }
    if (mounted && MusicLibraryService.supportsAutomaticDeviceScan) {
      await _scanDeviceMusic(silent: true);
    }
    if (mounted) await _restoreLastPlayback();
  }

  /// Loads published songs from Supabase and merges them into the library.
  /// Local/device songs remain stored locally; online songs are fetched again
  /// when the app starts so newly published tracks can appear automatically.
  Future<void> _loadOnlineSongs() async {
    if (_isLoadingOnline) return;
    if (mounted) {
      setState(() {
        _isLoadingOnline = true;
        _onlineError = null;
      });
    }

    try {
      final rows = await Supabase.instance.client
          .from('songs')
          .select('*, artists(name)')
          .eq('is_published', true)
          .order('created_at', ascending: false);

      final artworkUrls = await Future.wait(rows.map(_onlineArtworkUrl));
      final onlineSongs = <Song>[];

      for (var index = 0; index < rows.length; index++) {
        final row = rows[index];
        final audioPath = row['audio_path']?.toString().trim();
        final externalAudioUrl = row['external_audio_url']?.toString().trim();
        final hasStorageAudio = audioPath != null && audioPath.isNotEmpty;
        final hasExternalAudio =
            externalAudioUrl != null && externalAudioUrl.isNotEmpty;

        final artistData = row['artists'];
        String artistName = 'Unknown artist';
        if (artistData is Map && artistData['name'] != null) {
          artistName = artistData['name'].toString();
        } else if (artistData is List && artistData.isNotEmpty) {
          final firstArtist = artistData.first;
          if (firstArtist is Map && firstArtist['name'] != null) {
            artistName = firstArtist['name'].toString();
          }
        }

        onlineSongs.add(
          Song(
            supabaseId: row['id']?.toString(),
            title: row['title']?.toString() ?? 'Untitled song',
            artist: artistName,
            category: 'Gospel',
            icon: '🎵',
            artworkUrl: artworkUrls[index],
            audioPath: hasStorageAudio ? audioPath : null,
            externalAudioUrl: hasExternalAudio ? externalAudioUrl : null,
            source:
                row['source']?.toString() ??
                (hasStorageAudio ? 'upload' : 'external'),
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _songs.removeWhere(
          (song) => song.isSupabaseMusic || song.isExternalMusic,
        );
        for (final song in onlineSongs) {
          _songs.removeWhere((existing) => existing.id == song.id);
          _songs.add(song);
        }
        _onlineError = null;
      });
      debugPrint('Loaded ${onlineSongs.length} published songs from Supabase.');
    } catch (error) {
      debugPrint('Could not load online songs from Supabase: $error');
      if (mounted) {
        final errorMessage = error.toString();
        final displayMessage =
            errorMessage.contains('permission denied for table songs')
            ? 'Supabase is denying public song reads. Apply the online music '
                  'access SQL in supabase/online_music_access.sql.'
            : 'Could not load online music: $errorMessage';
        setState(() => _onlineError = displayMessage);
      }
    } finally {
      if (mounted) setState(() => _isLoadingOnline = false);
    }
  }

  Future<void> _searchAudius({String? query}) async {
    final searchTerm = (query ?? _audiusSearchController.text).trim();
    if (searchTerm.isEmpty || _isSearchingAudius) return;

    if (mounted) {
      setState(() {
        _isSearchingAudius = true;
        _audiusError = null;
      });
    }

    try {
      final audiusSongs = await _audiusService.searchTracks(searchTerm);
      if (!mounted) return;

      setState(() {
        _songs.removeWhere((song) => song.isAudiusMusic);
        _songs.addAll(audiusSongs);
        if (audiusSongs.isEmpty) {
          _audiusError = 'No streamable Audius tracks matched that search.';
        }
      });
    } catch (error) {
      debugPrint('Could not search Audius: $error');
      if (mounted) {
        setState(() => _audiusError = 'Audius search failed: $error');
      }
    } finally {
      if (mounted) setState(() => _isSearchingAudius = false);
    }
  }

  Future<String?> _onlineArtworkUrl(Map<String, dynamic> row) async {
    for (final field in [
      'artwork_url',
      'album_art_url',
      'cover_art_url',
      'album_artwork_url',
    ]) {
      final value = row[field]?.toString().trim();
      if (value != null && value.isNotEmpty) return value;
    }

    for (final field in ['artwork_path', 'album_art_path', 'cover_art_path']) {
      final path = row[field]?.toString().trim();
      if (path == null || path.isEmpty) continue;

      try {
        return await Supabase.instance.client.storage
            .from('music')
            .createSignedUrl(path, 86400);
      } catch (error) {
        debugPrint('Could not load artwork for online song: $error');
        return null;
      }
    }

    return null;
  }

  void _selectHomeFilter(String filter) {
    setState(() => _homeFilter = filter);
    if (filter == 'Online') unawaited(_loadOnlineSongs());
  }

  Future<void> _restoreLastPlayback() async {
    if (_songs.isEmpty || _audio?.queue.isNotEmpty == true) return;
    try {
      final service = _ensureAudio();
      if (await service.restoreLastSession(_songs)) _refreshAudio();
    } catch (error) {
      debugPrint('Could not resume playback: $error');
      if (mounted) _showMessage('Could not resume playback: $error');
    }
  }

  Future<void> _scanDeviceMusic({bool silent = false}) async {
    if (!mounted || _isScanningDeviceMusic) return;
    setState(() => _isScanningDeviceMusic = true);
    try {
      final deviceSongs = await MusicLibraryService.scanDeviceMusic();
      if (!mounted) return;
      final deviceIds = deviceSongs.map((song) => song.id).toSet();
      setState(() {
        _songs.removeWhere(
          (song) =>
              song.path?.startsWith('content://') == true &&
              !deviceIds.contains(song.id),
        );
        for (final song in deviceSongs) {
          _songs.removeWhere((existing) => existing.id == song.id);
          _songs.add(song);
        }
        _deviceLibraryError = null;
      });
      await _saveLibrary();
      if (!silent && mounted) {
        _showMessage(
          deviceSongs.isEmpty
              ? 'No music files were found on this device.'
              : 'Found ${deviceSongs.length} songs on this device.',
        );
      }
    } on PlatformException catch (error) {
      if (!mounted) return;
      final message = error.code == 'media_permission_denied'
          ? 'Audio access is needed to find music stored on your device.'
          : error.message ?? 'Could not scan music on this device.';
      setState(() => _deviceLibraryError = message);
      if (!silent) _showMessage(message);
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _deviceLibraryError = 'Could not scan device music: $error',
      );
      if (!silent) _showMessage('Could not scan device music: $error');
    } finally {
      if (mounted) setState(() => _isScanningDeviceMusic = false);
    }
  }

  Future<void> _saveLibrary() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final localSongs = _songs.where((song) => song.path != null);
      await prefs.setString(
        _songsKey,
        jsonEncode(localSongs.map((song) => song.toJson()).toList()),
      );
      await prefs.setStringList(_favoritesKey, _favorites.toList());
      await prefs.setString(
        _playlistsKey,
        jsonEncode(_playlists.map((playlist) => playlist.toJson()).toList()),
      );
    } on Exception catch (error) {
      debugPrint('Could not save the music library: $error');
      if (mounted) _showMessage('Could not save your library: $error');
    }
  }

  Future<void> _importMusic() async {
    try {
      final imported = await MusicLibraryService.pickMusic();
      if (!mounted || imported.isEmpty) return;
      setState(() {
        for (final file in imported) {
          final path = file['path'];
          final name = file['name'];
          if (path == null || name == null) continue;
          if (_songs.any((song) => song.path == path)) continue;
          _songs.add(
            Song(
              title: name,
              artist: 'From your device',
              category: 'Local Music',
              icon: '🎵',
              path: path,
            ),
          );
        }
      });
      await _saveLibrary();
      if (!mounted) return;
      _showMessage('${imported.length} song(s) added to your library.');
    } catch (error) {
      if (mounted) _showMessage('Could not import music: $error');
    }
  }

  void _toggleFavorite(Song song) {
    setState(() {
      if (!_favorites.add(song.id)) _favorites.remove(song.id);
    });
    unawaited(_saveLibrary());
  }

  Future<void> _playSong(Song song, {List<Song>? fromQueue}) async {
    if (!song.isLocal &&
        !song.isSupabaseMusic &&
        !song.isExternalMusic &&
        !song.isAudiusMusic) {
      _showMessage('This song has no playable audio source.');
      return;
    }
    try {
      final service = _ensureAudio();
      final songsToPlay =
          fromQueue ??
          (song.isAudiusMusic
              ? _songs.where((queuedSong) => queuedSong.isAudiusMusic).toList()
              : _songs);
      await service.playSongs(songsToPlay, song);
      if (!mounted) return;
      await _openPlayerScreen();
    } catch (error) {
      if (mounted) _showMessage('Could not start playback: $error');
    }
  }

  Future<void> _openPlayerScreen() async {
    final service = _audio;
    final song = service?.currentSong;
    if (service == null || song == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerScreen(
          service: service,
          isFavorite: _favorites.contains(song.id),
          onFavorite: () => _toggleFavorite(song),
          onSleepTimer: _chooseSleepTimer,
          onQueue: _showQueue,
        ),
      ),
    );
  }

  Future<void> _enqueueSong(Song song) async {
    try {
      await _ensureAudio().enqueue(song);
      if (mounted) {
        _showMessage('Added “${song.title}” to the queue.');
      }
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString().replaceFirst('Bad state: ', ''));
      }
    }
  }

  Future<void> _createPlaylist() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _PlaylistNameDialog(),
    );
    if (!mounted || name == null || name.isEmpty) return;
    setState(() {
      _playlists.add(
        Playlist(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          name: name,
          songIds: const [],
        ),
      );
    });
    await _saveLibrary();
  }

  Future<void> _addToPlaylist(Song song) async {
    if (_playlists.isEmpty) {
      await _createPlaylist();
      if (!mounted) return;
      if (_playlists.isEmpty) return;
    }
    final playlist = await showModalBottomSheet<Playlist>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text('Add to playlist'),
              subtitle: Text('Choose where this song belongs'),
            ),
            ..._playlists.map(
              (item) => ListTile(
                leading: const Icon(Icons.queue_music),
                title: Text.raw(item.name),
                subtitle: Text('${item.songIds.length} songs'),
                onTap: () => Navigator.pop(context, item),
              ),
            ),
          ],
        ),
      ),
    );
    if (playlist == null || !mounted) return;
    final index = _playlists.indexWhere((item) => item.id == playlist.id);
    if (index < 0 || _playlists[index].songIds.contains(song.id)) return;
    setState(() {
      final current = _playlists[index];
      _playlists[index] = Playlist(
        id: current.id,
        name: current.name,
        songIds: [...current.songIds, song.id],
      );
    });
    await _saveLibrary();
    if (mounted) _showMessage('Added to ${playlist.name}.');
  }

  Future<void> _chooseSleepTimer() async {
    final minutes = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              leading: Icon(Icons.bedtime_outlined),
              title: Text('Sleep timer'),
              subtitle: Text('Pause playback when the timer ends'),
            ),
            for (final duration in [15, 30, 45, 60, 90])
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: Text('$duration minutes'),
                onTap: () => Navigator.pop(context, duration),
              ),
            if (_sleepTimer != null)
              ListTile(
                leading: const Icon(Icons.timer_off_outlined),
                title: const Text('Cancel timer'),
                onTap: () => Navigator.pop(context, 0),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (minutes == null) return;
    _sleepTimer?.cancel();
    _sleepTicker?.cancel();
    if (minutes == 0) {
      setState(() => _sleepRemaining = null);
      _showMessage('Sleep timer cancelled.');
      return;
    }

    final endTime = DateTime.now().add(Duration(minutes: minutes));
    setState(() => _sleepRemaining = endTime.difference(DateTime.now()));
    _sleepTimer = Timer(endTime.difference(DateTime.now()), () async {
      await _audio?.pause();
      _sleepTicker?.cancel();
      if (mounted) {
        setState(() => _sleepRemaining = null);
        _showMessage('Sleep timer ended. Playback paused.');
      }
    });
    _sleepTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final remaining = endTime.difference(DateTime.now());
      setState(
        () =>
            _sleepRemaining = remaining.isNegative ? Duration.zero : remaining,
      );
    });
    _showMessage('Sleep timer set for $minutes minutes.');
  }

  Future<void> _showEqualizer() async {
    final service = _audio;
    if (service == null || service.queue.isEmpty) {
      _showMessage('Start a track to open the sound studio.');
      return;
    }
    if (!service.equalizerAvailable) {
      _showMessage('Equalizer effects are not supported by this device.');
      return;
    }
    try {
      final parameters = await service.getEqualizerParameters();
      try {
        await service.setEqualizerEnabled(true);
      } on StateError {
        if (service.equalizerAvailable) rethrow;
      }
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              EqualizerScreen(service: service, parameters: parameters),
        ),
      );
    } catch (error) {
      if (mounted) {
        _showMessage(
          service.equalizerAvailable
              ? 'Equalizer is unavailable: $error'
              : 'Equalizer effects are not supported by this device.',
        );
      }
    }
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          appearance: widget.appearance,
          supportsDeviceScan: MusicLibraryService.supportsAutomaticDeviceScan,
          isScanningDeviceMusic: _isScanningDeviceMusic,
          deviceLibraryError: _deviceLibraryError,
          songCount: _songs.length,
          onScanDeviceMusic: () => _scanDeviceMusic(),
          onOpenAppSettings: _openAppPermissionSettings,
          onOpenEqualizer: _showEqualizer,
          onOpenSleepTimer: _chooseSleepTimer,
          onChooseAudioFiles: _importMusic,
          onPlaybackOptionsChanged: _configurePlayback,
          onReminderChanged: ({
            required bool enabled,
            required TimeOfDay time,
          }) => ReminderService.configure(enabled: enabled, time: time),
          onOpenLibrary: () {
            Navigator.of(context).pop();
            setState(() => _selectedTab = 1);
          },
        ),
      ),
    );
  }

  Future<void> _openProfile() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
    await _loadProfileIdentity();
  }

  Future<void> _configurePlayback({
    required bool crossfade,
    required bool autoplay,
    required bool resume,
  }) async {
    final service = _audio;
    if (service != null) {
      await service.configurePlayback(
        crossfade: crossfade,
        autoplay: autoplay,
        resume: resume,
      );
    } else if (!resume) {
      await MusicPlayerService.clearSavedPlaybackSession();
    }
  }

  Future<void> _openAppPermissionSettings() async {
    try {
      await MusicLibraryService.openAppSettings();
    } catch (error) {
      if (mounted) _showMessage('Could not open app permissions: $error');
    }
  }

  void _showQueue() {
    final service = _audio;
    if (service == null) {
      _showMessage('Add a song to start your queue.');
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => QueueSheet(service: service),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _songTile(
    Song song, {
    bool allowRemove = false,
    VoidCallback? onRemove,
  }) {
    final favorite = _favorites.contains(song.id);
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      color: AppTheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ListTile(
        onTap: () => _playSong(song),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
        leading: AlbumArtwork(
          song: song,
          width: 48,
          height: 48,
          borderRadius: 14,
        ),
        title: Text.raw(
          song.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text.raw(
          '${song.artist} · ${song.category}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white60, fontSize: 12),
        ),
        trailing: allowRemove
            ? IconButton(
                tooltip: context.tr('Remove from playlist'),
                onPressed: onRemove,
                icon: const Icon(Icons.remove_circle_outline),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: context.tr(
                      favorite ? 'Remove favorite' : 'Add favorite',
                    ),
                    onPressed: () => _toggleFavorite(song),
                    icon: Icon(
                      favorite ? Icons.favorite : Icons.favorite_border,
                      color: favorite ? AppTheme.primary : Colors.white54,
                      size: 21,
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: context.tr('Song options'),
                    onSelected: (action) {
                      if (action == 'queue') unawaited(_enqueueSong(song));
                      if (action == 'playlist') unawaited(_addToPlaylist(song));
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'queue',
                        child: Text('Add to queue'),
                      ),
                      PopupMenuItem(
                        value: 'playlist',
                        child: Text('Add to playlist'),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  Widget _homeTab() {
    final visibleSongs = switch (_homeFilter) {
      'Popular' => _songs.take(3).toList(),
      'Ethiopian' =>
        _songs
            .where(
              (song) =>
                  song.category.toLowerCase().contains('ethiopian') ||
                  song.category.toLowerCase().contains('oromo'),
            )
            .toList(),
      'On device' => _songs.where((song) => song.path != null).toList(),
      'Online' =>
        _songs
            .where(
              (song) =>
                  song.isSupabaseMusic ||
                  song.isExternalMusic ||
                  song.isAudiusMusic,
            )
            .toList(),
      _ => _songs,
    };
    final featuredSongs =
        visibleSongs.isEmpty &&
            _homeFilter != 'On device' &&
            _homeFilter != 'Online'
        ? _songs
        : visibleSongs;
    final cardWidth = (MediaQuery.sizeOf(context).width - 72)
        .clamp(270.0, 360.0)
        .toDouble();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'PraiseTunes',
                    style: TextStyle(
                      color: AppTheme.gold,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'YOUR DAILY SOUNDTRACK',
                    style: TextStyle(
                      color: AppTheme.gold,
                      fontSize: 10,
                      letterSpacing: 1.8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Discover music\nmade for you.',
                    style: TextStyle(
                      fontSize: 30,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
            ),
            IconButton.filledTonal(
              tooltip: context.tr('Search music'),
              onPressed: () => setState(() => _selectedTab = 2),
              icon: const Icon(Icons.search_rounded),
              style: IconButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: AppTheme.surface,
                minimumSize: const Size(48, 48),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: ['All', 'Popular', 'Ethiopian', 'On device', 'Online']
                .map((filter) {
                  final selected = _homeFilter == filter;
                  return Padding(
                    padding: const EdgeInsets.only(right: 9),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () => _selectHomeFilter(filter),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: BoxDecoration(
                          color: selected ? AppTheme.primary : AppTheme.surface,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: selected
                                ? AppTheme.primary
                                : Colors.white.withValues(alpha: 0.07),
                          ),
                          boxShadow: selected
                              ? [
                                  BoxShadow(
                                    color: AppTheme.primary.withValues(
                                      alpha: 0.24,
                                    ),
                                    blurRadius: 15,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          filter,
                          style: TextStyle(
                            color: selected ? Colors.white : Colors.white60,
                            fontSize: 12,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  );
                })
                .toList(),
          ),
        ),
        const SizedBox(height: 25),
        if (_homeFilter == 'Online')
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Search Audius',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _audiusSearchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (query) =>
                      unawaited(_searchAudius(query: query)),
                  decoration: InputDecoration(
                    hintText: 'Song, artist, or worship style',
                    suffixIcon: IconButton(
                      tooltip: 'Search Audius',
                      onPressed: _isSearchingAudius
                          ? null
                          : () => unawaited(_searchAudius()),
                      icon: _isSearchingAudius
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.search_rounded),
                    ),
                  ),
                ),
                if (_audiusError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _audiusError!,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        if (_homeFilter == 'Online' &&
            (_isLoadingOnline || _onlineError != null))
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: _isLoadingOnline
                ? const Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 12),
                      Text('Loading online songs…'),
                    ],
                  )
                : Row(
                    children: [
                      const Icon(Icons.cloud_off_rounded),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _onlineError!,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton(
                        onPressed: () => unawaited(_loadOnlineSongs()),
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
          ),
        if (_isScanningDeviceMusic)
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Row(
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 12),
                Text(
                  'Finding music on your device…',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        if (_deviceLibraryError != null)
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppTheme.primary.withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, color: AppTheme.gold),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _deviceLibraryError!,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
                TextButton(
                  onPressed: _scanDeviceMusic,
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.headphones_rounded,
                  color: AppTheme.gold,
                  size: 19,
                ),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'A moment for music',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Find a song that lifts you.',
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                  ],
                ),
              ),
              AnimatedWaveform(
                isPlaying: widget.appearance.animationsEnabled,
                width: 54,
                height: 30,
                barCount: 9,
                visualizerKey: Key('home-waveform'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 21),
        _sectionHeading(
          'Top trending',
          'See all',
          () => setState(() => _selectedTab = 2),
        ),
        const SizedBox(height: 12),
        if (featuredSongs.isEmpty &&
            _homeFilter == 'Online' &&
            _onlineError == null &&
            !_isLoadingOnline)
          _emptyState(
            Icons.library_music_outlined,
            'No published online songs yet',
            'Published songs will appear here when available.',
          )
        else if (featuredSongs.isEmpty)
          _emptyState(
            Icons.library_music_outlined,
            'No local tracks yet',
            'Scan your device to find music saved on your phone.',
          )
        else
          SizedBox(
            height: 252,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: featuredSongs.length.clamp(1, 5),
              separatorBuilder: (_, _) => const SizedBox(width: 13),
              itemBuilder: (context, index) =>
                  _trendingCard(featuredSongs[index], index, cardWidth),
            ),
          ),
        const SizedBox(height: 24),
        _sectionHeading(
          'Your playlists',
          _playlists.isEmpty ? 'Create' : 'See all',
          _playlists.isEmpty
              ? _createPlaylist
              : () => setState(() => _selectedTab = 3),
        ),
        const SizedBox(height: 9),
        if (_playlists.isEmpty)
          _createPlaylistCard()
        else
          ..._playlists.take(3).map(_playlistPreview),
        const SizedBox(height: 22),
        _sectionHeading(
          _homeFilter == 'On device'
              ? 'On this device'
              : _homeFilter == 'Online'
              ? 'Online songs'
              : 'Recently added',
          'Library',
          () => setState(() => _selectedTab = 1),
        ),
        const SizedBox(height: 10),
        ...(_homeFilter == 'Online' ? visibleSongs : visibleSongs.take(3)).map(
          _songTile,
        ),
      ],
    );
  }

  Widget _sectionHeading(String title, String action, VoidCallback onTap) =>
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
          TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.gold,
              visualDensity: VisualDensity.compact,
            ),
            child: Text(action),
          ),
        ],
      );

  Widget _trendingCard(Song song, int index, double width) =>
      TweenAnimationBuilder<double>(
        key: ValueKey(song.id),
        tween: Tween(begin: 0.94, end: 1),
        duration: widget.appearance.animationsEnabled
            ? Duration(milliseconds: 420 + (index * 90))
            : Duration.zero,
        curve: Curves.easeOutCubic,
        builder: (context, scale, child) => Transform.scale(
          scale: scale,
          alignment: Alignment.center,
          child: child,
        ),
        child: SizedBox(
          width: width,
          child: Material(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(25),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _playSong(song),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AlbumArtwork(
                    song: song,
                    width: width,
                    height: 252,
                    borderRadius: 25,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x12000000),
                          Color(0x25000000),
                          Color(0xE808090D),
                        ],
                        stops: [0, 0.38, 1],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.14),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.trending_up_rounded,
                                    size: 14,
                                    color: AppTheme.gold,
                                  ),
                                  SizedBox(width: 5),
                                  Text(
                                    'TRENDING NOW',
                                    style: TextStyle(
                                      fontSize: 9,
                                      letterSpacing: 1,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: context.tr(
                                _favorites.contains(song.id)
                                    ? 'Remove favorite'
                                    : 'Add favorite',
                              ),
                              onPressed: () => _toggleFavorite(song),
                              icon: Icon(
                                _favorites.contains(song.id)
                                    ? Icons.favorite
                                    : Icons.favorite_border,
                                color: _favorites.contains(song.id)
                                    ? AppTheme.gold
                                    : Colors.white,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text.raw(
                                    song.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text.raw(
                                    song.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            IconButton.filled(
                              tooltip: '${context.tr('Play')} ${song.title}',
                              onPressed: () => _playSong(song),
                              icon: const Icon(Icons.play_arrow_rounded),
                              style: IconButton.styleFrom(
                                backgroundColor: AppTheme.primary,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(48, 48),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _createPlaylistCard() => Material(
    color: AppTheme.surface,
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      onTap: _createPlaylist,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  colors: [
                    AppTheme.primary,
                    Color.lerp(AppTheme.primary, Colors.black, 0.45)!,
                  ],
                ),
              ),
              child: const Icon(Icons.add_rounded, color: Colors.white),
            ),
            const SizedBox(width: 13),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Make it personal',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Create a playlist for every moment',
                    style: TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, size: 15),
          ],
        ),
      ),
    ),
  );

  Widget _playlistPreview(Playlist playlist) {
    final song = _songs
        .where((item) => playlist.songIds.contains(item.id))
        .firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(19),
        child: InkWell(
          onTap: () {
            setState(() {
              _selectedTab = 3;
              _openPlaylistId = playlist.id;
            });
          },
          borderRadius: BorderRadius.circular(19),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                if (song case final artworkSong?)
                  AlbumArtwork(
                    song: artworkSong,
                    width: 54,
                    height: 54,
                    borderRadius: 15,
                  )
                else
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppTheme.primary,
                          Color.lerp(AppTheme.primary, Colors.black, 0.45)!,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.queue_music_rounded,
                      color: Colors.white,
                    ),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.raw(
                        playlist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'By you  ·  ${playlist.songIds.length} songs',
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: context.tr('Open playlist'),
                  onPressed: () {
                    setState(() {
                      _selectedTab = 3;
                      _openPlaylistId = playlist.id;
                    });
                  },
                  icon: const Icon(Icons.play_arrow_rounded),
                  style: IconButton.styleFrom(
                    foregroundColor: AppTheme.gold,
                    backgroundColor: AppTheme.primary.withValues(alpha: 0.14),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _libraryTab() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      _pageTitle('Your library', 'A home for every song you love.'),
      const SizedBox(height: 22),
      if (MusicLibraryService.supportsAutomaticDeviceScan)
        _actionCard(
          icon: Icons.library_music_rounded,
          title: _isScanningDeviceMusic
              ? 'Scanning your device…'
              : 'Scan this device',
          subtitle: 'Find music already stored on your phone',
          onTap: _isScanningDeviceMusic ? null : _scanDeviceMusic,
        )
      else
        _actionCard(
          icon: Icons.audio_file_rounded,
          title: 'Choose audio files',
          subtitle: 'Browse files available to this app',
          onTap: _importMusic,
        ),
      if (_deviceLibraryError != null) ...[
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline_rounded, color: AppTheme.gold),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _deviceLibraryError!,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
              TextButton(
                onPressed: _openAppPermissionSettings,
                child: const Text('Permissions'),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 22),
      if (MusicLibraryService.supportsAutomaticDeviceScan)
        _actionCard(
          icon: Icons.add_circle_outline,
          title: 'Choose audio files',
          subtitle: 'Add files from another folder or cloud drive',
          onTap: _importMusic,
        ),
      const SizedBox(height: 22),
      _sectionHeading('All songs', '${_songs.length} tracks', () {}),
      const SizedBox(height: 8),
      if (_isLoadingLibrary)
        const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(),
          ),
        )
      else if (_songs.isEmpty)
        _emptyState(
          Icons.music_off,
          'Your library is waiting',
          MusicLibraryService.supportsAutomaticDeviceScan
              ? 'Scan your device to find music saved on your phone.'
              : 'Choose audio files to start your library.',
        )
      else
        ..._songs.map(_songTile),
    ],
  );

  Widget _searchTab() {
    final categories = {
      'All styles',
      ..._songs.map((song) => song.category),
    }.toList();
    final results = _songs.where((song) {
      final query = _searchText.trim().toLowerCase();
      final matchesQuery =
          query.isEmpty ||
          '${song.title} ${song.artist} ${song.category} ${song.path ?? ''}'
              .toLowerCase()
              .contains(query);
      final matchesCategory =
          _selectedCategory == 'All styles' ||
          song.category == _selectedCategory;
      return matchesQuery && matchesCategory;
    }).toList();
    switch (_sortBy) {
      case 'Title':
        results.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
      case 'Artist':
        results.sort(
          (a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()),
        );
      case 'Recently added':
        results.sort((a, b) => _songs.indexOf(b).compareTo(_songs.indexOf(a)));
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _pageTitle('Search & discover', 'Find a song, artist, or style.'),
        const SizedBox(height: 19),
        TextField(
          controller: _searchController,
          onChanged: (value) => setState(() => _searchText = value),
          decoration: InputDecoration(
            hintText: context.tr('Search your music'),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchText.isEmpty
                ? null
                : IconButton(
                    tooltip: context.tr('Clear search'),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchText = '');
                    },
                    icon: const Icon(Icons.close),
                  ),
            filled: true,
            fillColor: AppTheme.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(17),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _selectedCategory,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: context.tr('Style'),
                  filled: true,
                  fillColor: AppTheme.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: BorderSide.none,
                  ),
                ),
                items: categories
                    .map(
                      (category) => DropdownMenuItem(
                        value: category,
                        child: Text(category, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    setState(() => _selectedCategory = value ?? 'All styles'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _sortBy,
                decoration: InputDecoration(
                  labelText: context.tr('Sort by'),
                  filled: true,
                  fillColor: AppTheme.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: BorderSide.none,
                  ),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'Recently added',
                    child: Text('Recent'),
                  ),
                  DropdownMenuItem(value: 'Title', child: Text('Title')),
                  DropdownMenuItem(value: 'Artist', child: Text('Artist')),
                ],
                onChanged: (value) =>
                    setState(() => _sortBy = value ?? 'Recently added'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Text(
          '${results.length} ${results.length == 1 ? 'result' : 'results'}',
          style: const TextStyle(
            color: Colors.white60,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 11),
        if (results.isEmpty)
          _emptyState(
            Icons.search_off,
            'No matches just yet',
            'Try another title or style.',
          )
        else
          ...results.map(_songTile),
      ],
    );
  }

  Widget _playlistsTab() {
    final selected = _openPlaylistId == null
        ? null
        : _playlists
              .where((playlist) => playlist.id == _openPlaylistId)
              .firstOrNull;
    if (selected != null) {
      final tracks = selected.songIds
          .map((id) => _songs.where((song) => song.id == id).firstOrNull)
          .whereType<Song>()
          .toList();
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: context.tr('Back to playlists'),
                onPressed: () => setState(() => _openPlaylistId = null),
                icon: const Icon(Icons.arrow_back),
              ),
              Expanded(
                child: _pageTitle(
                  selected.name,
                  '${tracks.length} songs',
                  rawTitle: true,
                ),
              ),
              if (tracks.isNotEmpty)
                IconButton.filled(
                  tooltip: context.tr('Play playlist'),
                  onPressed: () => _playSong(tracks.first, fromQueue: tracks),
                  icon: const Icon(Icons.play_arrow),
                ),
            ],
          ),
          const SizedBox(height: 20),
          if (tracks.isEmpty)
            _emptyState(
              Icons.queue_music,
              'A playlist in the making',
              'Add songs from your library.',
            )
          else
            ...tracks.map(
              (song) => _songTile(
                song,
                allowRemove: true,
                onRemove: () => unawaited(_removeFromPlaylist(selected, song)),
              ),
            ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            Expanded(
              child: _pageTitle(
                'Your playlists',
                'Curate your own worship moments.',
              ),
            ),
            IconButton.filledTonal(
              tooltip: context.tr('Create playlist'),
              onPressed: _createPlaylist,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (_playlists.isEmpty)
          _emptyState(
            Icons.queue_music,
            'Make it yours',
            'Create a playlist for every moment.',
          )
        else
          ..._playlists.map(
            (playlist) => Card(
              margin: const EdgeInsets.only(bottom: 12),
              color: AppTheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(19),
              ),
              child: ListTile(
                onTap: () => setState(() => _openPlaylistId = playlist.id),
                contentPadding: const EdgeInsets.all(12),
                leading: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      colors: [
                        AppTheme.primary,
                        Color.lerp(AppTheme.primary, Colors.black, 0.45)!,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Icon(Icons.queue_music, color: AppTheme.gold),
                ),
                title: Text.raw(
                  playlist.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text('${playlist.songIds.length} songs'),
                trailing: PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'delete') unawaited(_deletePlaylist(playlist));
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete playlist'),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _removeFromPlaylist(Playlist playlist, Song song) async {
    setState(() {
      final index = _playlists.indexWhere((item) => item.id == playlist.id);
      final current = _playlists[index];
      _playlists[index] = Playlist(
        id: current.id,
        name: current.name,
        songIds: current.songIds.where((id) => id != song.id).toList(),
      );
    });
    await _saveLibrary();
  }

  Future<void> _deletePlaylist(Playlist playlist) async {
    setState(() => _playlists.removeWhere((item) => item.id == playlist.id));
    await _saveLibrary();
  }

  Widget _favoritesTab() {
    final favorites = _songs
        .where((song) => _favorites.contains(song.id))
        .toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _pageTitle('Your favorites', 'The songs you keep close.'),
        const SizedBox(height: 20),
        if (favorites.isEmpty)
          _emptyState(
            Icons.favorite_border,
            'Nothing saved yet',
            'Tap the heart on a song to keep it here.',
          )
        else
          ...favorites.map(_songTile),
      ],
    );
  }

  Widget _pageTitle(
    String title,
    String subtitle, {
    bool rawTitle = false,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      rawTitle
          ? Text.raw(
              title,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            )
          : Text(
              title,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            ),
      const SizedBox(height: 5),
      Text(subtitle, style: const TextStyle(color: Colors.white60)),
    ],
  );

  Widget _actionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
  }) => Card(
    color: AppTheme.surface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    child: ListTile(
      onTap: onTap,
      leading: Icon(icon, color: AppTheme.gold),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
    ),
  );

  Widget _emptyState(IconData icon, String title, String subtitle) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 18),
    child: Column(
      children: [
        Icon(icon, color: AppTheme.primary, size: 38),
        const SizedBox(height: 12),
        Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white60),
        ),
      ],
    ),
  );

  Widget _miniPlayer() {
    final service = _audio;
    if (service == null || service.queue.isEmpty) {
      return const SizedBox.shrink();
    }
    return AnimatedBuilder(
      animation: service,
      builder: (context, _) {
        final song = service.currentSong;
        if (song == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppTheme.primary.withValues(alpha: 0.18),
                  AppTheme.surface,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.1),
                  blurRadius: 18,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: InkWell(
              onTap: _openPlayerScreen,
              borderRadius: BorderRadius.circular(17),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    AlbumArtwork(
                      song: song,
                      width: 48,
                      height: 48,
                      borderRadius: 14,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.raw(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text.raw(
                            song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 4),
                          StreamBuilder<bool>(
                            stream: service.player.playingStream,
                            builder: (context, snapshot) => AnimatedWaveform(
                              isPlaying: snapshot.data ?? false,
                              width: 54,
                              height: 11,
                              barCount: 11,
                              barKeyPrefix: 'mini-waveform-bar',
                            ),
                          ),
                        ],
                      ),
                    ),
                    StreamBuilder<bool>(
                      stream: service.player.playingStream,
                      builder: (context, snapshot) => IconButton(
                        tooltip: context.tr(
                          snapshot.data == true ? 'Pause' : 'Play',
                        ),
                        onPressed: service.togglePlayback,
                        style: IconButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: AppTheme.primary,
                        ),
                        icon: Icon(
                          snapshot.data == true
                              ? Icons.pause
                              : Icons.play_arrow,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _homeTab(),
      _libraryTab(),
      _searchTab(),
      _playlistsTab(),
      _favoritesTab(),
    ];
    final remaining = _sleepRemaining;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        title: _selectedTab == 0
            ? InkWell(
                onTap: _openProfile,
                borderRadius: BorderRadius.circular(28),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            AppTheme.primary,
                            Color.lerp(AppTheme.primary, Colors.black, 0.45)!,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: const Icon(
                        Icons.graphic_eq_rounded,
                        color: Colors.white,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            context.tr(
                              _profileName == null
                                  ? 'PROFILE & ACCOUNT'
                                  : _isLocalProfileActive
                                  ? 'LOCAL PROFILE'
                                  : 'SIGNED OUT',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 9,
                              letterSpacing: 1.4,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 3),
                          if (_profileName != null && _isLocalProfileActive)
                            Text.raw(
                              _profileName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            )
                          else
                            Text(
                              context.tr('Sign in or create account'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            : Text(
                const [
                  'Discover',
                  'Your library',
                  'Search',
                  'Playlists',
                  'Saved',
                ][_selectedTab],
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
        actions: [
          PopupMenuButton<String>(
            tooltip: context.tr('More options'),
            onSelected: (option) {
              if (option == 'settings') {
                _openSettings();
              } else {
                _showEqualizer();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'studio',
                child: ListTile(
                  leading: Icon(Icons.tune_rounded),
                  title: Text('Sound studio'),
                  dense: true,
                ),
              ),
              PopupMenuItem(
                value: 'settings',
                child: ListTile(
                  leading: Icon(Icons.settings_rounded),
                  title: Text('Settings'),
                  dense: true,
                ),
              ),
            ],
            icon: const Icon(Icons.tune_rounded),
          ),
          IconButton(
            tooltip: remaining == null
                ? context.tr('Sleep timer')
                : '${context.tr('Sleep timer')} ${remaining.inMinutes}:${(remaining.inSeconds % 60).toString().padLeft(2, '0')}',
            onPressed: _chooseSleepTimer,
            icon: Icon(
              remaining == null ? Icons.bedtime_outlined : Icons.timer,
              color: remaining == null ? null : AppTheme.gold,
            ),
          ),
          IconButton(
            tooltip: context.tr('Play queue'),
            onPressed: _showQueue,
            icon: const Icon(Icons.queue_music_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: AnimatedSwitcher(
        duration: widget.appearance.animationsEnabled
            ? const Duration(milliseconds: 320)
            : Duration.zero,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.025),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: KeyedSubtree(
          key: ValueKey(_selectedTab),
          child: pages[_selectedTab],
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _miniPlayer(),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(25),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Container(
                    height: 74,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.035),
                      borderRadius: BorderRadius.circular(25),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.1),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.22),
                          blurRadius: 22,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: NavigationBar(
                      height: 74,
                      selectedIndex: _selectedTab,
                      onDestinationSelected: (index) {
                        if (index == 5) {
                          _openSettings();
                        } else {
                          setState(() => _selectedTab = index);
                        }
                      },
                      backgroundColor: Colors.transparent,
                      indicatorColor: Colors.transparent,
                      labelBehavior:
                          NavigationDestinationLabelBehavior.alwaysShow,
                      destinations: [
                        _navigationDestination(
                          Icons.home_outlined,
                          Icons.home_rounded,
                          'Home',
                        ),
                        _navigationDestination(
                          Icons.library_music_outlined,
                          Icons.library_music_rounded,
                          'Library',
                        ),
                        _navigationDestination(
                          Icons.search_rounded,
                          Icons.search_rounded,
                          'Search',
                        ),
                        _navigationDestination(
                          Icons.queue_music_rounded,
                          Icons.queue_music_rounded,
                          'Playlists',
                        ),
                        _navigationDestination(
                          Icons.favorite_border_rounded,
                          Icons.favorite_rounded,
                          'Saved',
                        ),
                        _navigationDestination(
                          Icons.settings_outlined,
                          Icons.settings_rounded,
                          'Settings',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  NavigationDestination _navigationDestination(
    IconData icon,
    IconData selectedIcon,
    String label,
  ) {
    Widget buildIcon(IconData data, bool selected) => AnimatedContainer(
      duration: widget.appearance.animationsEnabled
          ? const Duration(milliseconds: 220)
          : Duration.zero,
      width: 42,
      height: 30,
      decoration: BoxDecoration(
        color: selected
            ? AppTheme.primary.withValues(alpha: 0.18)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(
        data,
        size: selected ? 23 : 21,
        color: selected ? AppTheme.primary : Colors.white60,
      ),
    );

    return NavigationDestination(
      icon: buildIcon(icon, false),
      selectedIcon: buildIcon(selectedIcon, true),
      label: context.tr(label),
    );
  }
}

class QueueSheet extends StatelessWidget {
  const QueueSheet({required this.service, super.key});

  final MusicPlayerService service;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: AnimatedBuilder(
      animation: service,
      builder: (context, _) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.68,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 14),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Up next',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Drag to arrange your listening',
                          style: TextStyle(color: Colors.white60, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${service.queue.length} songs',
                    style: TextStyle(color: AppTheme.gold),
                  ),
                ],
              ),
            ),
            Expanded(
              child: service.queue.isEmpty
                  ? const Center(child: Text('Your queue is empty'))
                  : ReorderableListView.builder(
                      itemCount: service.queue.length,
                      onReorderItem: (oldIndex, newIndex) =>
                          service.moveInQueue(oldIndex, newIndex),
                      itemBuilder: (context, index) {
                        final song = service.queue[index];
                        return ListTile(
                          key: ValueKey(song.id),
                          leading: Text(
                            song.icon,
                            style: const TextStyle(fontSize: 24),
                          ),
                          title: Text.raw(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text.raw(
                            song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => service.playAt(index),
                          trailing: IconButton(
                            tooltip: context.tr('Remove from queue'),
                            onPressed: () => service.removeFromQueue(index),
                            icon: const Icon(Icons.close),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _PlaylistNameDialog extends StatefulWidget {
  const _PlaylistNameDialog();

  @override
  State<_PlaylistNameDialog> createState() => _PlaylistNameDialogState();
}

class _PlaylistNameDialogState extends State<_PlaylistNameDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Create a playlist'),
    content: TextField(
      controller: _controller,
      autofocus: true,
      maxLength: 32,
      decoration: InputDecoration(hintText: context.tr('e.g. Sunday worship')),
      onSubmitted: (value) => Navigator.pop(context, value.trim()),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text.trim()),
        child: const Text('Create'),
      ),
    ],
  );
}

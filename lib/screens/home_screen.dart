import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/localized_text.dart';
import '../app/theme.dart';
import '../models/playlist.dart';
import '../models/song.dart';
import '../services/audio_service.dart';
import '../services/music_library_service.dart';
import '../services/reminder_service.dart';
import '../widgets/album_artwork.dart';
import '../widgets/animated_waveform.dart';
import 'equalizer_screen.dart';
import 'player_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({required this.appearance, this.audioService, super.key});

  final AppAppearance appearance;
  final MusicPlayerService? audioService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _songsKey = 'saved_praise_tunes_songs';
  static const _favoritesKey = 'saved_praise_tunes_favorites';
  static const _playlistsKey = 'saved_praise_tunes_playlists';
  static const _hiddenDeviceSongsKey = 'hidden_praise_tunes_device_songs';

  final List<Song> _songs = [];
  Map<String, List<Song>>? _folderGroupsCache;

  final Set<String> _favorites = {};
  final Set<String> _hiddenDeviceSongIds = {};
  final List<Playlist> _playlists = [];
  final TextEditingController _searchController = TextEditingController();
  MusicPlayerService? _audio;
  Timer? _sleepTimer;
  Timer? _sleepTicker;
  Duration? _sleepRemaining;
  int _selectedTab = 0;
  String _myMusicSection = 'Tracks';
  String _searchText = '';
  String _selectedCategory = 'All styles';
  String _sortBy = 'Recently added';
  String? _openPlaylistId;
  String? _openFolderPath;
  bool _isLoadingLibrary = true;
  bool _isLoadingOnline = false;
  bool _isScanningDeviceMusic = false;
  String? _deviceLibraryError;
  String? _onlineError;
  String? _lastAppearanceSongId;

  @override
  void initState() {
    super.initState();
    _audio = widget.audioService?..addListener(_refreshAudio);
    unawaited(_loadLibrary());
    unawaited(ReminderService.restore());
  }

  @override
  void dispose() {
    _searchController.dispose();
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
    final playbackError = _audio?.takePlaybackError();
    if (playbackError != null && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showMessage(playbackError);
      });
    }
    if (mounted) setState(() {});
  }

  Future<void> _loadLibrary() async {
    List<String> savedFavorites = const [];
    try {
      final prefs = await SharedPreferences.getInstance();
      _hiddenDeviceSongIds.addAll(
        prefs.getStringList(_hiddenDeviceSongsKey) ?? const [],
      );
      final storedSongs = prefs.getString(_songsKey);
      if (storedSongs != null) {
        final decoded = jsonDecode(storedSongs);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is! Map) continue;
            final song = Song.fromJson(item);
            final path = song.path;
            if (_hiddenDeviceSongIds.contains(song.id)) continue;
            if (path != null &&
                (path.startsWith('content://') || await File(path).exists())) {
              _songs.removeWhere((existing) => existing.id == song.id);
              _songs.add(song);
            }
          }
        }
      }

      savedFavorites = prefs.getStringList(_favoritesKey) ?? [];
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
      _folderGroupsCache = null;
      if (mounted) setState(() => _isLoadingLibrary = false);
    }
    if (!mounted) return;
    unawaited(
      _loadOnlineSongs().then((_) async {
        var favoritesChanged = false;
        for (final favorite in savedFavorites) {
          final song = _songs.where(
            (item) => item.id == favorite || item.title == favorite,
          );
          if (song.isNotEmpty) {
            favoritesChanged =
                _favorites.add(song.first.id) || favoritesChanged;
          }
        }
        if (favoritesChanged) await _saveLibrary();
      }),
    );
    if (MusicLibraryService.supportsAutomaticDeviceScan) {
      unawaited(_scanDeviceMusic(silent: true));
    }
    unawaited(_restoreLastPlayback());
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

      final playableRows = rows.where((row) {
        final audioPath = row['audio_path']?.toString().trim();
        return audioPath != null && audioPath.isNotEmpty;
      }).toList();
      final artworkUrls = await Future.wait(
        playableRows.map(_onlineArtworkUrl),
      );
      final onlineSongs = <Song>[];

      for (var index = 0; index < playableRows.length; index++) {
        final row = playableRows[index];
        final audioPath = row['audio_path']?.toString().trim();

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
            album: row['album']?.toString(),
            audioPath: audioPath,
            source: row['source']?.toString() ?? 'upload',
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _songs.removeWhere((song) => song.isSupabaseMusic);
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

  Future<void> _restoreLastPlayback() async {
    if (_songs.isEmpty || _audio?.songQueue.isNotEmpty == true) return;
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
      final scannedSongs = await MusicLibraryService.scanDeviceMusic();
      final deviceSongs = scannedSongs
          .where((song) => !_hiddenDeviceSongIds.contains(song.id))
          .toList();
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
        _folderGroupsCache = null;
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
      await prefs.setStringList(
        _hiddenDeviceSongsKey,
        _hiddenDeviceSongIds.toList(),
      );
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
        _folderGroupsCache = null;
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
    if (!song.isLocal && !song.isSupabaseMusic) {
      _showMessage('This song has no playable audio source.');
      return;
    }
    try {
      final service = _ensureAudio();
      final songsToPlay = fromQueue ?? _songs;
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
          onFavorite: _toggleFavorite,
          isFavoriteForSong: (candidate) => _favorites.contains(candidate.id),
          onEqualizer: _showEqualizer,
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

  Future<void> _playNext(Song song) async {
    try {
      await _ensureAudio().playNext(song);
      if (mounted) _showMessage('Added “${song.title}” to play next.');
    } catch (error) {
      if (mounted) _showMessage('Could not queue song: $error');
    }
  }

  void _showSongDetails(Song song) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: AppTheme.surface,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.raw(
              song.title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            _detailRow('Artist', song.artist),
            _detailRow('Album', song.album ?? 'Unknown album'),
            _detailRow('Category', song.category),
            _detailRow(
              'Source',
              song.isSupabaseMusic ? 'Online' : 'On this device',
            ),
            if (song.path != null) _detailRow('File location', song.path!),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
          child: Text(label, style: TextStyle(color: AppTheme.textMuted)),
        ),
        Expanded(child: Text.raw(value)),
      ],
    ),
  );

  bool _isSongQueued(Song song) => _audio?.isQueued(song) == true;

  Future<void> _renameSong(Song song) async {
    final path = song.path;
    if (path == null || !await MusicLibraryService.ownsManagedMusicPath(path)) {
      if (!mounted) return;
      _showMessage('Only imported music files can be renamed.');
      return;
    }
    if (!mounted) return;
    if (_isSongQueued(song)) {
      _showMessage('Remove this track from the queue before renaming it.');
      return;
    }
    final file = File(path);
    final fileName = file.uri.pathSegments.last;
    final extensionIndex = fileName.lastIndexOf('.');
    final initialName = extensionIndex > 0
        ? fileName.substring(0, extensionIndex)
        : fileName;
    final newName = await showDialog<String>(
      context: context,
      builder: (context) => _RenameSongDialog(initialName: initialName),
    );
    if (!mounted || newName == null) return;
    final cleanedName = newName.trim().replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
    if (cleanedName.isEmpty || cleanedName == initialName) return;
    try {
      final extension = extensionIndex > 0
          ? fileName.substring(extensionIndex)
          : '';
      final destination = File(
        '${file.parent.path}${Platform.pathSeparator}$cleanedName$extension',
      );
      if (await destination.exists()) {
        if (!mounted) return;
        _showMessage('A file with that name already exists.');
        return;
      }
      await file.rename(destination.path);
      if (mounted) {
        _replaceSongReferences(
          song,
          song.copyWith(title: cleanedName, path: destination.path),
        );
      } else {
        _replaceSongData(
          song,
          song.copyWith(title: cleanedName, path: destination.path),
        );
      }
      await _saveLibrary();
      if (mounted) _showMessage('Track renamed.');
    } catch (error) {
      if (mounted) _showMessage('Could not rename track: $error');
    }
  }

  Future<void> _removeSong(Song song) async {
    if (_isSongQueued(song)) {
      _showMessage('Remove this track from the queue before deleting it.');
      return;
    }
    final managedFile = await MusicLibraryService.ownsManagedMusicPath(
      song.path,
    );
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          context.tr(
            managedFile ? 'Delete imported file?' : 'Remove from library?',
          ),
        ),
        content: Text(
          context.tr(
            managedFile
                ? 'This removes the imported audio file from this device.'
                : 'The original audio file stays on your device.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.tr(managedFile ? 'Delete' : 'Remove')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      if (managedFile && song.path != null) {
        await File(song.path!).delete();
      } else if (song.path?.startsWith('content://') == true) {
        _hiddenDeviceSongIds.add(song.id);
      }
      if (mounted) {
        _removeSongReferences(song);
      } else {
        _removeSongData(song);
      }
      await _saveLibrary();
      if (mounted) {
        _showMessage(
          managedFile ? 'Imported file deleted.' : 'Removed from library.',
        );
      }
    } catch (error) {
      if (mounted) _showMessage('Could not remove track: $error');
    }
  }

  void _replaceSongReferences(Song oldSong, Song newSong) {
    setState(() => _replaceSongData(oldSong, newSong));
  }

  void _removeSongReferences(Song song) {
    setState(() => _removeSongData(song));
  }

  void _replaceSongData(Song oldSong, Song newSong) {
    final index = _songs.indexWhere((item) => item.id == oldSong.id);
    if (index >= 0) _songs[index] = newSong;
    _folderGroupsCache = null;
    if (_favorites.remove(oldSong.id)) _favorites.add(newSong.id);
    for (var index = 0; index < _playlists.length; index++) {
      final playlist = _playlists[index];
      if (!playlist.songIds.contains(oldSong.id)) continue;
      _playlists[index] = Playlist(
        id: playlist.id,
        name: playlist.name,
        songIds: playlist.songIds
            .map((id) => id == oldSong.id ? newSong.id : id)
            .toList(),
      );
    }
  }

  void _removeSongData(Song song) {
    _songs.removeWhere((item) => item.id == song.id);
    _folderGroupsCache = null;
    _favorites.remove(song.id);
    for (var index = 0; index < _playlists.length; index++) {
      final playlist = _playlists[index];
      if (!playlist.songIds.contains(song.id)) continue;
      _playlists[index] = Playlist(
        id: playlist.id,
        name: playlist.name,
        songIds: playlist.songIds.where((id) => id != song.id).toList(),
      );
    }
  }

  Future<void> _setSongAsRingtone(Song song) async {
    final path = song.path;
    if (path == null) return;
    try {
      await MusicLibraryService.setAsRingtone(path);
      if (mounted) _showMessage('Ringtone updated.');
    } on PlatformException catch (error) {
      if (mounted) {
        _showMessage(error.message ?? 'Could not set the ringtone.');
      }
    } catch (error) {
      if (mounted) _showMessage('Could not set the ringtone: $error');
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
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => SingleChildScrollView(
        child: SafeArea(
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
    if (service == null || service.songQueue.isEmpty) {
      _showMessage('Start a track to open the sound studio.');
      return;
    }
    if (!service.equalizerAvailable) {
      _showMessage('Equalizer effects are not supported by this device.');
      return;
    }
    try {
      final parameters = await service.getEqualizerParameters();
      if (!service.hasSavedEqualizerSettings) {
        try {
          await service.setEqualizerEnabled(true);
        } on StateError {
          if (service.equalizerAvailable) rethrow;
        }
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

  Widget _settingsTab() => SettingsScreen(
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
    onReminderChanged: ({required bool enabled, required TimeOfDay time}) =>
        ReminderService.configure(enabled: enabled, time: time),
    onOpenLibrary: () {
      setState(() {
        _selectedTab = 0;
        _myMusicSection = 'Tracks';
      });
    },
  );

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
          style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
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
                      color: favorite ? AppTheme.primary : AppTheme.textMuted,
                      size: 21,
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: context.tr('Song options'),
                    onSelected: (action) {
                      if (action == 'play') unawaited(_playSong(song));
                      if (action == 'play_next') {
                        unawaited(_playNext(song));
                      }
                      if (action == 'queue') unawaited(_enqueueSong(song));
                      if (action == 'playlist') unawaited(_addToPlaylist(song));
                      if (action == 'details') _showSongDetails(song);
                      if (action == 'rename') unawaited(_renameSong(song));
                      if (action == 'delete') unawaited(_removeSong(song));
                      if (action == 'ringtone') {
                        unawaited(_setSongAsRingtone(song));
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'play',
                        child: ListTile(
                          leading: const Icon(Icons.play_arrow_rounded),
                          title: Text(context.tr('Play now')),
                          dense: true,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'play_next',
                        child: ListTile(
                          leading: const Icon(Icons.skip_next_rounded),
                          title: Text(context.tr('Play next')),
                          dense: true,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'queue',
                        child: ListTile(
                          leading: const Icon(Icons.queue_music_rounded),
                          title: Text(context.tr('Add to queue')),
                          dense: true,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'playlist',
                        child: ListTile(
                          leading: const Icon(Icons.playlist_add_rounded),
                          title: Text(context.tr('Add to playlist')),
                          dense: true,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'details',
                        child: ListTile(
                          leading: const Icon(Icons.info_outline_rounded),
                          title: Text(context.tr('Track details')),
                          dense: true,
                        ),
                      ),
                      if (MusicLibraryService.isManagedMusicPath(song.path))
                        PopupMenuItem(
                          value: 'rename',
                          child: ListTile(
                            leading: const Icon(
                              Icons.drive_file_rename_outline,
                            ),
                            title: Text(context.tr('Rename')),
                            dense: true,
                          ),
                        ),
                      if (song.isLocal)
                        PopupMenuItem(
                          value: 'delete',
                          child: ListTile(
                            leading: const Icon(Icons.delete_outline_rounded),
                            title: Text(
                              context.tr(
                                MusicLibraryService.isManagedMusicPath(
                                      song.path,
                                    )
                                    ? 'Delete imported file'
                                    : 'Remove from library',
                              ),
                            ),
                            dense: true,
                          ),
                        ),
                      if (Platform.isAndroid && song.isLocal)
                        PopupMenuItem(
                          value: 'ringtone',
                          child: ListTile(
                            leading: const Icon(
                              Icons.notifications_active_outlined,
                            ),
                            title: Text(context.tr('Set as ringtone')),
                            dense: true,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  Widget _onlineTab() {
    final featuredSongs = _songs.where((song) => song.isSupabaseMusic).toList();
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
                    'Melos',
                    style: TextStyle(
                      color: AppTheme.gold,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'LISTEN BEYOND YOUR LIBRARY',
                    style: TextStyle(
                      color: AppTheme.gold,
                      fontSize: 10,
                      letterSpacing: 1.8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Find music\nfor your spirit.',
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
                foregroundColor: AppTheme.textPrimary,
                backgroundColor: AppTheme.surface,
                minimumSize: const Size(48, 48),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        if (_isLoadingOnline || _onlineError != null)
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
              Expanded(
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
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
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
          'Online tracks',
          'Search',
          () => setState(() => _selectedTab = 2),
        ),
        const SizedBox(height: 12),
        if (featuredSongs.isEmpty && _onlineError == null && !_isLoadingOnline)
          _emptyState(
            Icons.library_music_outlined,
            'No published online songs yet',
            'Published songs will appear here when available.',
          )
        else if (featuredSongs.isNotEmpty)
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
      ],
    );
  }

  Widget _sectionHeading(String title, String action, VoidCallback onTap) =>
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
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
                                    : AppTheme.textMuted,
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
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text.raw(
                                    song.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppTheme.textSecondary,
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
                                foregroundColor: AppTheme.textPrimary,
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
            Expanded(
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
                    style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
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
              _selectedTab = 0;
              _myMusicSection = 'Playlists';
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
                        style: TextStyle(
                          color: AppTheme.textMuted,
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
                      _selectedTab = 0;
                      _myMusicSection = 'Playlists';
                      _openPlaylistId = playlist.id;
                    });
                  },
                  icon: const Icon(Icons.play_arrow_rounded),
                  style: IconButton.styleFrom(
                    foregroundColor: AppTheme.gold,
                    backgroundColor: AppTheme.primary.withValues(alpha: 0.14),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: context.tr('Playlist options'),
                  onSelected: (action) {
                    if (action == 'delete') {
                      unawaited(_deletePlaylist(playlist));
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete playlist'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _myMusicTab() => Column(
    children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Row(
          children: [
            for (final section in const [
              'Favorites',
              'Playlists',
              'Tracks',
              'Albums',
              'Artists',
              'Folders',
            ])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(context.tr(section)),
                  selected: _myMusicSection == section,
                  onSelected: (_) {
                    setState(() {
                      _myMusicSection = section;
                      if (section != 'Playlists') _openPlaylistId = null;
                      if (section != 'Folders') _openFolderPath = null;
                    });
                  },
                ),
              ),
          ],
        ),
      ),
      Expanded(
        child: switch (_myMusicSection) {
          'Favorites' => _favoritesTab(),
          'Playlists' => _playlistsTab(),
          'Albums' => _albumsTab(),
          'Artists' => _artistsTab(),
          'Folders' => _foldersTab(),
          _ => _libraryTab(),
        },
      ),
    ],
  );

  Widget _libraryTab() {
    final tracks = _songs.where((song) => song.isLocal).toList();
    final songsById = {for (final song in _songs) song.id: song};
    final recentlyPlayedSongs = (_audio?.recentlyPlayedIds ?? const [])
        .map((id) => songsById[id])
        .whereType<Song>()
        .toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _pageTitle('Your tracks', 'Music saved on this device.'),
        if (recentlyPlayedSongs.isNotEmpty) ...[
          const SizedBox(height: 22),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Recently played',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '${recentlyPlayedSongs.length} tracks',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 11),
          SizedBox(
            height: 176,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: recentlyPlayedSongs.length,
              separatorBuilder: (_, _) => const SizedBox(width: 11),
              itemBuilder: (context, index) =>
                  _recentlyPlayedCard(recentlyPlayedSongs[index]),
            ),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            const Expanded(
              child: Text(
                'All tracks',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            Text(
              '${tracks.length} tracks',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_isLoadingLibrary)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          )
        else if (tracks.isEmpty)
          _emptyState(
            Icons.music_off,
            'Your library is waiting',
            'Tracks saved on this device will appear here.',
          )
        else
          ...tracks.map(_songTile),
      ],
    );
  }

  Widget _recentlyPlayedCard(Song song) => SizedBox(
    width: 144,
    child: Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => unawaited(_playSong(song)),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Stack(
                  children: [
                    AlbumArtwork(
                      song: song,
                      width: 112,
                      height: 112,
                      borderRadius: 15,
                    ),
                    Positioned(
                      right: 7,
                      bottom: 7,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: AppTheme.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.primary.withValues(alpha: 0.35),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.play_arrow_rounded,
                          color: AppTheme.textPrimary,
                          size: 21,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 7),
              Text.raw(
                song.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text.raw(
                song.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppTheme.textMuted, fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Map<String, List<Song>> _groupSongs(
    Iterable<Song> songs,
    String Function(Song song) groupKey,
  ) {
    final groups = <String, List<Song>>{};
    for (final song in songs) {
      groups.putIfAbsent(groupKey(song), () => []).add(song);
    }
    return groups;
  }

  Widget _groupedSongsTab({
    required String title,
    required String subtitle,
    required IconData icon,
    required Map<String, List<Song>> groups,
    ValueChanged<String>? onGroupSelected,
    String Function(String key)? labelFor,
    Widget Function(Song song)? leadingForSong,
  }) {
    final entries = groups.entries.toList(growable: false);
    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: entries.isEmpty ? 2 : entries.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) return _pageTitle(title, subtitle);
        if (index == 1) {
          return entries.isEmpty
              ? _emptyState(
                  icon,
                  'Nothing here yet',
                  'Add music to see it here.',
                )
              : const SizedBox(height: 18);
        }
        final group = entries[index - 2];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          color: AppTheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: ListTile(
            onTap: onGroupSelected == null
                ? null
                : () => onGroupSelected(group.key),
            leading:
                leadingForSong?.call(group.value.first) ??
                Icon(icon, color: AppTheme.gold),
            title: Text(
              labelFor?.call(group.key) ?? group.key,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${group.value.length} ${group.value.length == 1 ? 'track' : 'tracks'}',
            ),
            trailing: onGroupSelected == null
                ? null
                : const Icon(Icons.chevron_right_rounded),
          ),
        );
      },
    );
  }

  Widget _groupedGridTab({
    required String title,
    required String subtitle,
    required IconData icon,
    required Map<String, List<Song>> groups,
    bool circularArtwork = false,
  }) {
    final entries = groups.entries.toList();
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(20),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              _pageTitle(title, subtitle),
              const SizedBox(height: 18),
              if (entries.isEmpty)
                _emptyState(
                  icon,
                  'Nothing here yet',
                  'Add music to see it here.',
                ),
            ]),
          ),
        ),
        if (entries.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            sliver: SliverLayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.crossAxisExtent >= 720
                    ? 4
                    : constraints.crossAxisExtent >= 520
                    ? 3
                    : 2;
                return SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.74,
                  ),
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final group = entries[index];
                    final label = group.key;
                    final artworkSong = group.value.firstWhere(
                      (song) =>
                          song.artworkUrl?.trim().isNotEmpty == true ||
                          song.artworkPath?.trim().isNotEmpty == true,
                      orElse: () => group.value.first,
                    );
                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final artworkSize = constraints.maxWidth;
                        return Material(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(18),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _showGroupSongs(label, group.value),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AlbumArtwork(
                                  song: artworkSong,
                                  width: artworkSize,
                                  height: artworkSize,
                                  circular: circularArtwork,
                                  borderRadius: 18,
                                ),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      10,
                                      6,
                                      10,
                                      8,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          '${group.value.length} ${group.value.length == 1 ? 'track' : 'tracks'}',
                                          style: TextStyle(
                                            color: AppTheme.textMuted,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
      ],
    );
  }

  void _showGroupSongs(String title, List<Song> songs) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.78,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${songs.length} ${songs.length == 1 ? 'track' : 'tracks'}',
                      style: TextStyle(color: AppTheme.textMuted),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: songs.length,
                  itemBuilder: (context, index) => _songTile(songs[index]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _albumsTab() {
    final albums = _groupSongs(
      _songs.where(
        (song) =>
            song.isLocal &&
            song.album?.trim().isNotEmpty == true &&
            song.album?.toLowerCase() != 'music' &&
            song.album?.toLowerCase() != 'unknown album',
      ),
      (song) => song.album!.trim(),
    );
    return _groupedGridTab(
      title: 'Albums',
      subtitle: 'Browse your music by album.',
      icon: Icons.album_rounded,
      groups: albums,
    );
  }

  Widget _artistsTab() {
    final tracks = _songs.where((song) => song.isLocal);
    final artists = _groupSongs(
      tracks,
      (song) => song.artist.trim().isEmpty ? 'Unknown artist' : song.artist,
    );
    return _groupedGridTab(
      title: 'Artists',
      subtitle: 'Browse tracks by artist.',
      icon: Icons.person_rounded,
      groups: artists,
      circularArtwork: true,
    );
  }

  Widget _foldersTab() {
    final folders = _folderGroupsCache ??= _groupSongs(
      _songs.where((song) => song.isLocal),
      (song) => File(song.path!).parent.path,
    );
    final selectedPath = _openFolderPath;
    final selectedSongs = selectedPath == null ? null : folders[selectedPath];
    if (selectedPath != null && selectedSongs != null) {
      final songs = selectedSongs;
      final folderName = selectedPath
          .split(RegExp(r'[\\/]'))
          .where((part) => part.isNotEmpty)
          .last;
      return Column(
        children: [
          ListTile(
            leading: IconButton(
              tooltip: context.tr('Back to folders'),
              onPressed: () => setState(() => _openFolderPath = null),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            title: Text(
              folderName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${songs.length} ${songs.length == 1 ? 'track' : 'tracks'}',
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              itemCount: songs.length,
              itemBuilder: (context, index) => _songTile(songs[index]),
            ),
          ),
        ],
      );
    }
    return _groupedSongsTab(
      title: 'Folders',
      subtitle: 'Browse music by its folder on this device.',
      icon: Icons.folder_rounded,
      groups: folders,
      onGroupSelected: (path) => setState(() => _openFolderPath = path),
      labelFor: (path) =>
          path.split(RegExp(r'[\\/]')).where((part) => part.isNotEmpty).last,
    );
  }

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
          style: TextStyle(
            color: AppTheme.textMuted,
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
          _createPlaylistCard()
        else
          ..._playlists.map(_playlistPreview),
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
      Text(subtitle, style: TextStyle(color: AppTheme.textMuted)),
    ],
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
          style: TextStyle(color: AppTheme.textMuted),
        ),
      ],
    ),
  );

  Widget _miniPlayer() {
    final service = _audio;
    if (service == null || service.songQueue.isEmpty) {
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
                      circular: true,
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
                            style: TextStyle(
                              color: AppTheme.textMuted,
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
                          foregroundColor: AppTheme.textPrimary,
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
    final pages = [_myMusicTab(), _onlineTab(), _searchTab(), _settingsTab()];
    final remaining = _sleepRemaining;
    return Scaffold(
      appBar: _selectedTab == 3
          ? null
          : AppBar(
              toolbarHeight: 72,
              title: _selectedTab == 0
                  ? Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.primary.withValues(alpha: 0.25),
                                blurRadius: 14,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: SvgPicture.asset(
                            'assets/images/melos-icon.svg',
                            width: 40,
                            height: 40,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Melos',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              Text(
                                'MUSIC FOR EVERY MOMENT',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppTheme.primary,
                                  fontSize: 8,
                                  letterSpacing: 1.1,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Text(
                      const ['My Music', 'Online', 'Search'][_selectedTab],
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
              actions: [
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
                        setState(() => _selectedTab = index);
                        if (index == 1) unawaited(_loadOnlineSongs());
                      },
                      backgroundColor: Colors.transparent,
                      indicatorColor: Colors.transparent,
                      labelBehavior:
                          NavigationDestinationLabelBehavior.alwaysShow,
                      destinations: [
                        _navigationDestination(
                          Icons.library_music_outlined,
                          Icons.library_music_rounded,
                          'My Music',
                        ),
                        _navigationDestination(
                          Icons.cloud_outlined,
                          Icons.cloud_rounded,
                          'Online',
                        ),
                        _navigationDestination(
                          Icons.search_rounded,
                          Icons.search_rounded,
                          'Search',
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
        color: selected ? AppTheme.primary : AppTheme.textMuted,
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
                  Expanded(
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
                          style: TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${service.songQueue.length} songs',
                    style: TextStyle(color: AppTheme.gold),
                  ),
                ],
              ),
            ),
            Expanded(
              child: service.songQueue.isEmpty
                  ? const Center(child: Text('Your queue is empty'))
                  : ReorderableListView.builder(
                      itemCount: service.songQueue.length,
                      onReorderItem: (oldIndex, newIndex) =>
                          service.moveInQueue(oldIndex, newIndex),
                      itemBuilder: (context, index) {
                        final song = service.songQueue[index];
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

class _RenameSongDialog extends StatefulWidget {
  const _RenameSongDialog({required this.initialName});

  final String initialName;

  @override
  State<_RenameSongDialog> createState() => _RenameSongDialogState();
}

class _RenameSongDialogState extends State<_RenameSongDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('Rename')),
    content: TextField(
      controller: _controller,
      autofocus: true,
      maxLength: 120,
      decoration: InputDecoration(hintText: context.tr('Track name')),
      onSubmitted: (value) => Navigator.pop(context, value.trim()),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.tr('Cancel')),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text.trim()),
        child: Text(context.tr('Save')),
      ),
    ],
  );
}

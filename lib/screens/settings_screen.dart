import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart' hide Text;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/localized_text.dart';
import '../app/theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    required this.appearance,
    required this.supportsDeviceScan,
    required this.isScanningDeviceMusic,
    required this.deviceLibraryError,
    required this.songCount,
    required this.onScanDeviceMusic,
    required this.onOpenAppSettings,
    required this.onOpenEqualizer,
    required this.onOpenSleepTimer,
    required this.onOpenLibrary,
    required this.onChooseAudioFiles,
    required this.onPlaybackOptionsChanged,
    required this.onReminderChanged,
    super.key,
  });

  final AppAppearance appearance;
  final bool supportsDeviceScan;
  final bool isScanningDeviceMusic;
  final String? deviceLibraryError;
  final int songCount;
  final Future<void> Function() onScanDeviceMusic;
  final Future<void> Function() onOpenAppSettings;
  final Future<void> Function() onOpenEqualizer;
  final Future<void> Function() onOpenSleepTimer;
  final VoidCallback onOpenLibrary;
  final Future<void> Function() onChooseAudioFiles;
  final Future<void> Function({
    required bool crossfade,
    required bool autoplay,
    required bool resume,
  })
  onPlaybackOptionsChanged;
  final Future<void> Function({required bool enabled, required TimeOfDay time})
  onReminderChanged;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const _crossfadeKey = 'praisetunes_crossfade_enabled';
  static const _autoplayKey = 'praisetunes_autoplay_enabled';
  static const _resumeKey = 'praisetunes_resume_enabled';
  static const _remindersKey = 'praisetunes_daily_reminders_enabled';
  static const _reminderTimeKey = 'praisetunes_daily_reminder_time';

  bool _crossfade = false;
  bool _autoplay = true;
  bool _resume = true;
  bool _dailyReminders = false;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 8, minute: 0);

  @override
  void initState() {
    super.initState();
    unawaited(_loadSettings());
  }

  Future<void> _loadSettings() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final storedTime = preferences.getString(_reminderTimeKey);
      final timeParts = storedTime?.split(':');
      if (!mounted) return;
      setState(() {
        _crossfade = preferences.getBool(_crossfadeKey) ?? false;
        _autoplay = preferences.getBool(_autoplayKey) ?? true;
        _resume = preferences.getBool(_resumeKey) ?? true;
        _dailyReminders = preferences.getBool(_remindersKey) ?? false;
        if (timeParts?.length == 2) {
          final hour = int.tryParse(timeParts![0]);
          final minute = int.tryParse(timeParts[1]);
          if (hour != null && minute != null && hour < 24 && minute < 60) {
            _reminderTime = TimeOfDay(hour: hour, minute: minute);
          }
        }
      });
    } catch (error) {
      if (mounted) _showMessage('Could not load settings: $error');
    }
  }

  Future<void> _saveBool(String key, bool value) async {
    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.setBool(key, value)) {
      throw StateError('Preference could not be saved.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _selectWallpaper() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (files.isEmpty || !mounted) return;
      final sourcePath = files.first.path;
      if (sourcePath == null) {
        throw StateError('The selected photo could not be opened.');
      }
      final documents = await getApplicationDocumentsDirectory();
      final directory = Directory(
        '${documents.path}${Platform.pathSeparator}PraiseTunes${Platform.pathSeparator}Wallpapers',
      );
      await directory.create(recursive: true);
      final extension = files.first.name.contains('.')
          ? files.first.name.split('.').last.toLowerCase()
          : 'jpg';
      final destination = File(
        '${directory.path}${Platform.pathSeparator}wallpaper_${DateTime.now().millisecondsSinceEpoch}.$extension',
      );
      await File(sourcePath).copy(destination.path);
      await widget.appearance.setWallpaperPath(destination.path);
      if (mounted) _showMessage('Your wallpaper has been updated.');
    } catch (error) {
      if (mounted) _showMessage('Could not set wallpaper: $error');
    }
  }

  Future<void> _clearWallpaper() async {
    try {
      await widget.appearance.setWallpaperPath(null);
    } catch (error) {
      if (mounted) _showMessage('Could not clear wallpaper: $error');
    }
  }

  Future<void> _showAppearance() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppTheme.surface,
    builder: (context) => AnimatedBuilder(
      animation: widget.appearance,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: ListView(
          shrinkWrap: true,
          children: [
            const Text(
              'Appearance',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 5),
            Text(
              'Theme, colors and animations',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _ThemeModeCard(
                    title: 'Light mode',
                    icon: Icons.light_mode_rounded,
                    isLight: true,
                    selected: widget.appearance.isLightMode,
                    onTap: () => _saveAppearance(
                      () => widget.appearance.setLightMode(true),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ThemeModeCard(
                    title: 'Dark mode',
                    icon: Icons.dark_mode_rounded,
                    isLight: false,
                    selected: !widget.appearance.isLightMode,
                    onTap: () => _saveAppearance(
                      () => widget.appearance.setLightMode(false),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = (constraints.maxWidth - 12) / 2;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: AppAppearance.presets
                      .map(
                        (preset) => SizedBox(
                          width: width,
                          child: _AppearanceCard(
                            preset: preset,
                            selected: widget.appearance.preset.id == preset.id,
                            onTap: () => _saveAppearance(
                              () => widget.appearance.selectPreset(preset.id),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                );
              },
            ),
            const SizedBox(height: 16),
            SwitchListTile.adaptive(
              value: widget.appearance.followAlbumColors,
              onChanged: (value) => _saveAppearance(
                () => widget.appearance.setFollowAlbumColors(value),
              ),
              activeTrackColor: AppTheme.primary,
              secondary: Icon(Icons.palette_outlined, color: AppTheme.gold),
              title: const Text('Follow album artwork'),
              subtitle: Text(
                'Adapt app colors to the song you play.',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
              ),
            ),
            SwitchListTile.adaptive(
              value: widget.appearance.animationsEnabled,
              onChanged: (value) => _saveAppearance(
                () => widget.appearance.setAnimationsEnabled(value),
              ),
              activeTrackColor: AppTheme.primary,
              secondary: Icon(
                Icons.motion_photos_on_outlined,
                color: AppTheme.gold,
              ),
              title: const Text('Animated interface'),
              subtitle: Text(
                'Enable motion and waveform effects.',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _saveAppearance(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) _showMessage('Could not save appearance: $error');
    }
  }

  Future<void> _showWallpaperOptions() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppTheme.surface,
    builder: (context) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Background & Wallpaper',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 5),
          Text(
            'Choose a photo from your device',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 18),
          if (widget.appearance.wallpaperPath != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.file(
                File(widget.appearance.wallpaperPath!),
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    const SizedBox(height: 24),
              ),
            ),
          const SizedBox(height: 12),
          ListTile(
            leading: Icon(Icons.photo_library_outlined, color: AppTheme.gold),
            title: const Text('Choose a photo'),
            subtitle: const Text('Use an image as your app background'),
            onTap: () {
              Navigator.pop(context);
              _selectWallpaper();
            },
          ),
          if (widget.appearance.wallpaperPath != null)
            ListTile(
              leading: const Icon(Icons.wallpaper_outlined),
              title: const Text('Restore gradient background'),
              onTap: () {
                Navigator.pop(context);
                _clearWallpaper();
              },
            ),
        ],
      ),
    ),
  );

  Future<void> _showLanguagePicker() async {
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(context.tr('Language')),
        children: [
          RadioGroup<String>(
            groupValue: widget.appearance.language,
            onChanged: (value) => Navigator.of(context).pop(value),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children:
                  [
                        'English',
                        'Afaan Oromo',
                        'Amharic',
                        'Español',
                        'Français',
                        'العربية',
                        'हिन्दी',
                        'Português',
                        '中文',
                      ]
                      .map(
                        (language) => RadioListTile<String>(
                          value: language,
                          title: Text(language),
                          activeColor: AppTheme.primary,
                        ),
                      )
                      .toList(),
            ),
          ),
        ],
      ),
    );
    if (selected == null) return;
    await _saveAppearance(() => widget.appearance.setLanguage(selected));
  }

  Future<void> _showPlaybackOptions() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppTheme.surface,
    builder: (context) => StatefulBuilder(
      builder: (context, setSheetState) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'Playback',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'Crossfade, queue repeat and resume',
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile.adaptive(
                value: _crossfade,
                onChanged: (value) => _updatePlaybackOption(
                  setSheetState,
                  () => _crossfade = value,
                  _crossfadeKey,
                  value,
                ),
                activeTrackColor: AppTheme.primary,
                title: const Text('Crossfade'),
                subtitle: Text(
                  'Smooth transitions between queued tracks',
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                ),
              ),
              SwitchListTile.adaptive(
                value: _autoplay,
                onChanged: (value) => _updatePlaybackOption(
                  setSheetState,
                  () => _autoplay = value,
                  _autoplayKey,
                  value,
                ),
                activeTrackColor: AppTheme.primary,
                title: const Text('Loop queue'),
                subtitle: Text(
                  'Repeat from the start when the queue ends',
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                ),
              ),
              SwitchListTile.adaptive(
                value: _resume,
                onChanged: (value) => _updatePlaybackOption(
                  setSheetState,
                  () => _resume = value,
                  _resumeKey,
                  value,
                ),
                activeTrackColor: AppTheme.primary,
                title: const Text('Resume playback'),
                subtitle: Text(
                  'Remember your last listening session',
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Future<void> _updatePlaybackOption(
    StateSetter setSheetState,
    VoidCallback update,
    String key,
    bool value,
  ) async {
    final previousValue = switch (key) {
      _crossfadeKey => _crossfade,
      _autoplayKey => _autoplay,
      _resumeKey => _resume,
      _remindersKey => _dailyReminders,
      _ => false,
    };
    setSheetState(update);
    try {
      await _saveBool(key, value);
      if (key == _remindersKey) {
        await widget.onReminderChanged(enabled: value, time: _reminderTime);
      } else {
        await widget.onPlaybackOptionsChanged(
          crossfade: _crossfade,
          autoplay: _autoplay,
          resume: _resume,
        );
      }
    } catch (error) {
      setSheetState(() {
        switch (key) {
          case _crossfadeKey:
            _crossfade = previousValue;
          case _autoplayKey:
            _autoplay = previousValue;
          case _resumeKey:
            _resume = previousValue;
          case _remindersKey:
            _dailyReminders = previousValue;
        }
      });
      try {
        await _saveBool(key, previousValue);
        if (key == _remindersKey) {
          await widget.onReminderChanged(
            enabled: previousValue,
            time: _reminderTime,
          );
        } else {
          await widget.onPlaybackOptionsChanged(
            crossfade: _crossfade,
            autoplay: _autoplay,
            resume: _resume,
          );
        }
      } catch (restoreError) {
        if (mounted) {
          _showMessage('Could not restore setting: $restoreError');
        }
      }
      if (mounted) _showMessage('Could not update setting: $error');
    }
  }

  Future<void> _showDownloads() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppTheme.surface,
    builder: (context) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Downloads & Storage',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 5),
          Text(
            'Manage your music library',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(Icons.library_music_rounded, color: AppTheme.gold),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${widget.songCount} ${widget.songCount == 1 ? 'song' : 'songs'} in your library',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (widget.supportsDeviceScan)
            ListTile(
              leading: Icon(Icons.sync_rounded, color: AppTheme.gold),
              title: const Text('Scan device music'),
              subtitle: Text(
                widget.deviceLibraryError ??
                    'Find tracks stored on this device',
              ),
              onTap: () {
                Navigator.pop(context);
                widget.onScanDeviceMusic();
              },
            ),
          ListTile(
            leading: const Icon(Icons.folder_open_rounded),
            title: const Text('Choose audio files'),
            subtitle: const Text('Add music from a folder or cloud drive'),
            onTap: () {
              Navigator.pop(context);
              widget.onChooseAudioFiles();
            },
          ),
          ListTile(
            leading: const Icon(Icons.library_music_outlined),
            title: const Text('Open music library'),
            onTap: () {
              Navigator.pop(context);
              widget.onOpenLibrary();
            },
          ),
          if (widget.supportsDeviceScan)
            ListTile(
              leading: const Icon(Icons.security_outlined),
              title: const Text('Manage audio permissions'),
              onTap: () {
                Navigator.pop(context);
                widget.onOpenAppSettings();
              },
            ),
        ],
      ),
    ),
  );

  Future<void> _showNotifications() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppTheme.surface,
    builder: (context) => StatefulBuilder(
      builder: (context, setSheetState) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'Notifications',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'Daily inspiration and reminders',
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile.adaptive(
                value: _dailyReminders,
                onChanged: (value) => _updatePlaybackOption(
                  setSheetState,
                  () => _dailyReminders = value,
                  _remindersKey,
                  value,
                ),
                activeTrackColor: AppTheme.primary,
                title: const Text('Daily inspiration'),
                subtitle: Text(
                  'Receive a gentle reminder to take a listening break',
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                ),
              ),
              ListTile(
                enabled: _dailyReminders,
                leading: Icon(Icons.schedule_rounded, color: AppTheme.gold),
                title: const Text('Reminder time'),
                trailing: Text(_reminderTime.format(context)),
                onTap: () async {
                  final time = await showTimePicker(
                    context: context,
                    initialTime: _reminderTime,
                  );
                  if (time == null) return;
                  final previousTime = _reminderTime;
                  setSheetState(() => _reminderTime = time);
                  try {
                    final preferences = await SharedPreferences.getInstance();
                    final value =
                        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
                    if (!await preferences.setString(_reminderTimeKey, value)) {
                      throw StateError('Reminder time could not be saved.');
                    }
                    if (_dailyReminders) {
                      await widget.onReminderChanged(enabled: true, time: time);
                    }
                  } catch (error) {
                    setSheetState(() => _reminderTime = previousTime);
                    try {
                      final preferences = await SharedPreferences.getInstance();
                      final previousValue =
                          '${previousTime.hour.toString().padLeft(2, '0')}:${previousTime.minute.toString().padLeft(2, '0')}';
                      await preferences.setString(
                        _reminderTimeKey,
                        previousValue,
                      );
                      if (_dailyReminders) {
                        await widget.onReminderChanged(
                          enabled: true,
                          time: previousTime,
                        );
                      }
                    } catch (restoreError) {
                      if (mounted) {
                        _showMessage(
                          'Could not restore reminder time: $restoreError',
                        );
                      }
                    }
                    if (mounted) {
                      _showMessage('Could not save reminder time: $error');
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );

  void _showAbout() => showAboutDialog(
    context: context,
    applicationName: 'PraiseTunes',
    applicationVersion: '1.0.0',
    applicationLegalese: context.tr('Music for every moment.'),
    children: const [
      SizedBox(height: 12),
      Text(
        'Discover, organize and enjoy your favorite worship music in one place.',
      ),
    ],
  );

  Future<void> _openEqualizer() async {
    await widget.onOpenEqualizer();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text(
        'Settings',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppTheme.primary.withValues(alpha: 0.3),
                AppTheme.surface.withValues(alpha: 0.94),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primary.withValues(alpha: 0.1),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.tune_rounded, color: AppTheme.gold),
              ),
              const SizedBox(height: 16),
              const Text(
                'Make PraiseTunes yours',
                style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 5),
              Text(
                'A listening space shaped around you.',
                style: TextStyle(color: AppTheme.textSecondary, height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const _SectionLabel('PERSONALIZE'),
        const SizedBox(height: 10),
        _SettingsGroup(
          children: [
            _SettingsTile(
              icon: Icons.palette_outlined,
              title: 'Appearance',
              subtitle: 'Theme, colors and animations',
              value: widget.appearance.preset.name,
              onTap: _showAppearance,
            ),
            _SettingsTile(
              icon: Icons.wallpaper_outlined,
              title: 'Background & Wallpaper',
              subtitle: 'Choose a photo from your device',
              value: widget.appearance.wallpaperPath == null ? null : 'Photo',
              onTap: _showWallpaperOptions,
            ),
            _SettingsTile(
              icon: Icons.language_rounded,
              title: 'Language',
              subtitle: context.tr('9 languages available'),
              value: widget.appearance.language,
              onTap: _showLanguagePicker,
              showDivider: false,
            ),
          ],
        ),
        const SizedBox(height: 22),
        const _SectionLabel('LISTENING'),
        const SizedBox(height: 10),
        _SettingsGroup(
          children: [
            _SettingsTile(
              icon: Icons.equalizer_rounded,
              title: 'Audio & Equalizer',
              subtitle: 'Sound quality and audio effects',
              onTap: _openEqualizer,
            ),
            _SettingsTile(
              icon: Icons.play_circle_outline_rounded,
              title: 'Playback',
              subtitle: 'Crossfade, queue repeat and resume',
              onTap: _showPlaybackOptions,
            ),
            _SettingsTile(
              icon: Icons.storage_rounded,
              title: 'Downloads & Storage',
              subtitle: 'Manage your music library',
              value: '${widget.songCount} songs',
              onTap: _showDownloads,
            ),
            _SettingsTile(
              icon: Icons.notifications_none_rounded,
              title: 'Notifications',
              subtitle: 'Daily inspiration and reminders',
              value: _dailyReminders ? 'On' : 'Off',
              onTap: _showNotifications,
            ),
            _SettingsTile(
              icon: Icons.bedtime_outlined,
              title: 'Sleep Timer',
              subtitle: 'Manage automatic sleep settings',
              onTap: widget.onOpenSleepTimer,
              showDivider: false,
            ),
          ],
        ),
        const SizedBox(height: 22),
        const _SectionLabel('MORE'),
        const SizedBox(height: 10),
        _SettingsGroup(
          children: [
            _SettingsTile(
              icon: Icons.info_outline_rounded,
              title: 'About PraiseTunes',
              subtitle: 'Version and app information',
              value: '1.0.0',
              onTap: _showAbout,
              showDivider: false,
            ),
          ],
        ),
        const SizedBox(height: 24),
        Center(
          child: Text(
            'PraiseTunes  •  Music for every moment',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
          ),
        ),
      ],
    ),
  );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Text(
    context.tr(title),
    style: TextStyle(
      color: AppTheme.gold,
      fontSize: 10,
      letterSpacing: 1.5,
      fontWeight: FontWeight.w800,
    ),
  );
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppTheme.surface.withValues(alpha: 0.88),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
    ),
    child: Material(
      color: Colors.transparent,
      child: Column(children: children),
    ),
  );
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.value,
    this.showDivider = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? value;
  final VoidCallback onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: AppTheme.primary.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: AppTheme.gold, size: 21),
        ),
        title: Text(
          context.tr(title),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          context.tr(subtitle),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (value != null) ...[
              Text(
                value!,
                style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
              ),
              const SizedBox(width: 5),
            ],
            Icon(Icons.chevron_right_rounded, color: AppTheme.textMuted),
          ],
        ),
      ),
      if (showDivider)
        Padding(
          padding: const EdgeInsets.only(left: 70),
          child: Divider(
            height: 1,
            color: Colors.white.withValues(alpha: 0.055),
          ),
        ),
    ],
  );
}

class _AppearanceCard extends StatelessWidget {
  const _AppearanceCard({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final AppearancePreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: AnimatedContainer(
        duration: AppTheme.animationsEnabled
            ? const Duration(milliseconds: 220)
            : Duration.zero,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: preset.surface,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
            color: selected ? AppTheme.primary : Colors.white12,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 64,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: preset.gradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Align(
                alignment: Alignment.bottomRight,
                child: Container(
                  width: 24,
                  height: 24,
                  margin: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: preset.highlight == null ? preset.accent : null,
                    gradient: preset.highlight == null
                        ? null
                        : LinearGradient(
                            colors: [preset.accent, preset.highlight!],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                    shape: BoxShape.circle,
                  ),
                  child: selected
                      ? const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: Colors.white,
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 9),
            Text(
              preset.name,
              style: TextStyle(
                color: selected ? AppTheme.gold : Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ThemeModeCard extends StatelessWidget {
  const _ThemeModeCard({
    required this.title,
    required this.icon,
    required this.isLight,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final bool isLight;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: title,
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: AppTheme.animationsEnabled
              ? const Duration(milliseconds: 220)
              : Duration.zero,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.primary.withValues(alpha: 0.1)
                : AppTheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? AppTheme.primary
                  : AppTheme.textMuted.withValues(alpha: 0.2),
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, size: 19, color: AppTheme.primary),
                  ),
                  const Spacer(),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    size: 19,
                    color: selected
                        ? AppTheme.primary
                        : AppTheme.textMuted.withValues(alpha: 0.55),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Text(
                title,
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 9),
              _ThemePreview(isLight: isLight),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ThemePreview extends StatelessWidget {
  const _ThemePreview({required this.isLight});

  final bool isLight;

  @override
  Widget build(BuildContext context) {
    final background = isLight
        ? const Color(0xFFF1F5FC)
        : const Color(0xFF0B1220);
    final lineColor = isLight
        ? const Color(0xFF53627A)
        : const Color(0xFFE2E8F0);

    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: AppTheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: lineColor.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: 0.58,
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  color: lineColor.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

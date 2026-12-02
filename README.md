# PraiseTunes

PraiseTunes is a Flutter gospel music player for local audio and curated
Ethiopian and international worship music.

## Features

- Animated listening screens and a compact, persistent player.
- Android equalizer presets with independent bass and treble controls.
- Background playback with Android notification and iOS lock-screen controls.
- Search across song titles, artists, styles, and local file names, with style
  filters and title, artist, or recent sorting.
- Sleep timer with 15, 30, 45, 60, and 90 minute options.
- User playlists and an editable, reorderable playback queue.
- Local audio import, saved favorites, and library persistence.

Import audio from the **Library** tab. Demo entries are for browsing; import an
audio file to play it. Use the top-right controls for sound settings, the sleep
timer, and the queue. Playlist actions are available from the song options menu.

## Online music

Run `supabase/online_music_access.sql` in the Supabase SQL Editor to let the app
read published songs and artist names and stream published audio from the
`music` storage bucket. Songs that use `external_audio_url` must point to a
direct HTTPS audio stream; video or web-page URLs are not streamable audio.
The Online category also searches Audius for streamable tracks and resolves
their stream URL when playback starts.

## Run

```shell
flutter pub get
flutter run
```

Run the analyzer and widget tests with:

```shell
flutter analyze
flutter test
```

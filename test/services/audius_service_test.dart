import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:app/services/audius_service.dart';

void main() {
  test(
    'search maps streamable Audius tracks and skips unstreamable tracks',
    () async {
      final service = AudiusService(
        client: MockClient((request) async {
          expect(request.url.host, 'api.audius.co');
          expect(request.url.path, '/v1/tracks/search');
          expect(request.url.queryParameters['query'], 'gospel');

          return http.Response(
            jsonEncode({
              'data': [
                {
                  'id': 'track-1',
                  'title': 'Worship Song',
                  'is_streamable': true,
                  'user': {'name': 'Artist Name'},
                  'artwork': {'480x480': 'https://images.example/cover.jpg'},
                  'stream': {'url': 'https://stream.audius.co/track-1.mp3'},
                },
                {
                  'id': 'track-2',
                  'title': 'Unavailable Song',
                  'is_streamable': false,
                },
              ],
            }),
            200,
          );
        }),
      );
      addTearDown(service.dispose);

      final tracks = await service.searchTracks('gospel');

      expect(tracks, hasLength(1));
      expect(tracks.single.id, 'audius:track-1');
      expect(tracks.single.title, 'Worship Song');
      expect(tracks.single.artist, 'Artist Name');
      expect(tracks.single.artworkUrl, 'https://images.example/cover.jpg');
      expect(
        tracks.single.audiusStreamUrl,
        'https://stream.audius.co/track-1.mp3',
      );
      expect(tracks.single.isAudiusMusic, isTrue);
    },
  );

  test('gets and validates the Audius stream URL', () async {
    final service = AudiusService(
      client: MockClient((request) async {
        expect(request.url.path, '/v1/tracks/track-1/stream');
        expect(request.url.queryParameters['no_redirect'], 'true');
        return http.Response(
          jsonEncode({'data': 'https://stream.audius.co/audio.mp3'}),
          200,
        );
      }),
    );
    addTearDown(service.dispose);

    expect(
      await service.getStreamUrl('track-1'),
      'https://stream.audius.co/audio.mp3',
    );
  });

  test(
    'uses the search stream URL when Audius rate-limits stream lookup',
    () async {
      final service = AudiusService(
        client: MockClient((_) async => http.Response('', 429)),
      );
      addTearDown(service.dispose);

      expect(
        await service.getStreamUrl(
          'track-1',
          fallbackUrl: 'https://stream.audius.co/track-1.mp3',
        ),
        'https://stream.audius.co/track-1.mp3',
      );
    },
  );
}

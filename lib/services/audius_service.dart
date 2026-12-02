import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/song.dart';

class AudiusService {
  AudiusService({http.Client? client}) : _client = client ?? http.Client();

  static const String _baseUrl = 'https://api.audius.co/v1';

  final http.Client _client;

  Future<List<Song>> searchTracks(String query) async {
    if (query.trim().isEmpty) return [];

    final url = Uri.parse('$_baseUrl/tracks/search')
        .replace(queryParameters: {'query': query.trim(), 'limit': '20'});

    final response = await _client
        .get(url, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw Exception('Audius search failed: ${response.statusCode}');
    }

    final responseData = jsonDecode(response.body);
    if (responseData is! Map || responseData['data'] is! List) {
      throw const FormatException(
        'Audius returned an invalid search response.',
      );
    }

    return (responseData['data'] as List)
        .whereType<Map>()
        .map((track) => Map<String, dynamic>.from(track))
        .where((track) => track['is_streamable'] != false)
        .map(_toSong)
        .whereType<Song>()
        .toList();
  }

  Future<String> getStreamUrl(String trackId, {String? fallbackUrl}) async {
    final url = Uri.parse(
      '$_baseUrl/tracks/${Uri.encodeComponent(trackId)}/stream',
    ).replace(queryParameters: {'no_redirect': 'true'});

    final response = await _client
        .get(url, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 20));

    if (response.statusCode == 429 && _isHttpsUrl(fallbackUrl)) {
      return fallbackUrl!;
    }

    if (response.statusCode != 200) {
      throw Exception('Could not get Audius stream: ${response.statusCode}');
    }

    final responseData = jsonDecode(response.body);
    final streamUrl = responseData is Map
        ? responseData['data']?.toString()
        : null;

    if (streamUrl == null || streamUrl.isEmpty) {
      throw Exception('Audius did not provide a stream URL.');
    }

    if (!_isHttpsUrl(streamUrl)) {
      throw Exception('Audius returned an invalid stream URL.');
    }

    return streamUrl;
  }

  bool _isHttpsUrl(String? value) {
    final uri = value == null ? null : Uri.tryParse(value);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  }

  Song? _toSong(Map<String, dynamic> track) {
    final trackId = (track['id'] ?? track['track_id'])?.toString();
    final title = track['title']?.toString().trim();
    if (trackId == null || trackId.isEmpty || title == null || title.isEmpty) {
      return null;
    }

    final user = track['user'];
    final artist = user is Map
        ? (user['name'] ?? user['handle'])?.toString()
        : null;
    final artwork = track['artwork'];
    final stream = track['stream'];
    final streamUrl = stream is Map ? stream['url']?.toString() : null;
    String? artworkUrl;
    if (artwork is Map) {
      artworkUrl =
          artwork['480x480']?.toString() ??
          artwork['1000x1000']?.toString() ??
          artwork['150x150']?.toString();
    }

    return Song(
      title: title,
      artist: artist == null || artist.isEmpty ? 'Unknown artist' : artist,
      category: 'Audius',
      icon: '🎵',
      artworkUrl: artworkUrl,
      audiusTrackId: trackId,
      audiusStreamUrl: _isHttpsUrl(streamUrl) ? streamUrl : null,
      source: 'audius',
    );
  }

  void dispose() => _client.close();
}

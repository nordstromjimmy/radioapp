import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/exceptions.dart';

final spotifyServiceProvider = Provider<SpotifyService>((ref) {
  return SpotifyService();
});

class SpotifyService {
  SpotifyService()
    : _dio = Dio(BaseOptions(baseUrl: AppConstants.spotifyApiBaseUrl)),
      _storage = const FlutterSecureStorage();

  final Dio _dio;
  final FlutterSecureStorage _storage;

  static const _accessTokenKey = 'spotify_access_token';
  static const _refreshTokenKey = 'spotify_refresh_token';

  // ── Basic auth header ─────────────────────────────────────────────────────

  /// Spotify requires client credentials as a Base64-encoded Basic auth header.
  String get _basicAuth {
    final creds =
        '${AppConstants.spotifyClientId}:${AppConstants.spotifyClientSecret}';
    return 'Basic ${base64Encode(utf8.encode(creds))}';
  }

  // ── Auth ──────────────────────────────────────────────────────────────────

  /// Opens the Spotify login page in an in-app browser and exchanges
  /// the returned code for an access token using the client secret.
  Future<void> authenticate() async {
    final uri = Uri.https('accounts.spotify.com', '/authorize', {
      'client_id': AppConstants.spotifyClientId,
      'response_type': 'code',
      'redirect_uri': AppConstants.spotifyRedirectUri,
      'scope': AppConstants.spotifyScopes.join(' '),
      // Forces the consent screen every time so scope changes are picked up.
      'show_dialog': 'true',
    });

    try {
      final result = await FlutterWebAuth2.authenticate(
        url: uri.toString(),
        callbackUrlScheme: 'worldradio',
        options: const FlutterWebAuth2Options(
          // Closes the browser tab immediately after redirect instead of
          // briefly reloading the page — fixes the visual glitch on Android.
          preferEphemeral: true,
        ),
      );

      final code = Uri.parse(result).queryParameters['code'];
      if (code == null) throw const SpotifyException('No code in callback');

      await _exchangeCode(code);
    } catch (e) {
      if (e is SpotifyException) rethrow;
      throw SpotifyException('Authentication failed: $e');
    }
  }

  Future<void> _exchangeCode(String code) async {
    try {
      final response = await Dio().post<Map<String, dynamic>>(
        AppConstants.spotifyTokenUrl,
        data: {
          'grant_type': 'authorization_code',
          'code': code,
          'redirect_uri': AppConstants.spotifyRedirectUri,
        },
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {'Authorization': _basicAuth},
        ),
      );
      final data = response.data!;
      // ignore: avoid_print
      print('[Spotify] ✅ Token exchange OK — granted scopes: ${data['scope']}');
      await _saveTokens(data);
    } catch (e) {
      // ignore: avoid_print
      print('[Spotify] ❌ Token exchange FAILED: $e');
      throw SpotifyException('Token exchange failed: $e');
    }
  }

  Future<void> refreshToken() async {
    final refresh = await _storage.read(key: _refreshTokenKey);
    if (refresh == null) throw const SpotifyException('No refresh token');

    try {
      final response = await Dio().post<Map<String, dynamic>>(
        AppConstants.spotifyTokenUrl,
        data: {'grant_type': 'refresh_token', 'refresh_token': refresh},
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {'Authorization': _basicAuth},
        ),
      );
      await _saveTokens(response.data!);
    } catch (_) {
      await logout();
      throw const SpotifyException('Session expired — please log in again');
    }
  }

  Future<void> _saveTokens(Map<String, dynamic> data) async {
    await _storage.write(
      key: _accessTokenKey,
      value: data['access_token'] as String,
    );
    if (data['refresh_token'] != null) {
      await _storage.write(
        key: _refreshTokenKey,
        value: data['refresh_token'] as String,
      );
    }
  }

  Future<String?> getAccessToken() => _storage.read(key: _accessTokenKey);

  Future<void> logout() async {
    // Delete all keys — not just ours — to ensure no stale token survives.
    await _storage.deleteAll();
  }

  Future<bool> get isAuthenticated async => (await getAccessToken()) != null;

  // ── Authenticated request helper ──────────────────────────────────────────

  Future<Options> _authOptions() async {
    final token = await getAccessToken();
    if (token == null) throw const SpotifyException('Not authenticated');
    return Options(headers: {'Authorization': 'Bearer $token'});
  }

  Future<T> _authed<T>(Future<T> Function(Options opts) call) async {
    try {
      return await call(await _authOptions());
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await refreshToken();
        return await call(await _authOptions());
      }
      final body = e.response?.data;
      final spotifyMsg = body is Map
          ? ((body['error'] as Map?)?['message'] as String?)
          : null;
      throw SpotifyException(
        '[${e.response?.statusCode}] ${spotifyMsg ?? e.message ?? 'API error'}',
      );
    }
  }

  // ── Spotify Web API ───────────────────────────────────────────────────────

  Future<Map<String, String>> getUserProfile() async {
    return _authed((opts) async {
      final res = await _dio.get<Map<String, dynamic>>('/me', options: opts);
      return {
        'id': res.data?['id'] as String? ?? '',
        'displayName': res.data?['display_name'] as String? ?? 'Spotify User',
      };
    });
  }

  /// Searches Spotify for tracks matching the given [artist] and/or [title].
  /// Uses Spotify's field filters (track: and artist:) when both are known
  /// for much more precise results than a plain text query.
  /// Returns an empty list if no relevant results are found.
  Future<List<SpotifyTrack>> searchTracks({
    required String title,
    String? artist,
  }) async {
    return _authed((opts) async {
      // Build a targeted query using Spotify's field syntax.
      // "track:Song artist:Artist" is far more precise than "Artist - Song".
      final query = artist != null && artist.isNotEmpty
          ? 'track:"$title" artist:"$artist"'
          : 'track:"$title"';

      final res = await _dio.get<Map<String, dynamic>>(
        '/search',
        queryParameters: {'q': query, 'type': 'track', 'limit': 5},
        options: opts,
      );
      final items = res.data?['tracks']?['items'] as List<dynamic>? ?? [];
      final results = items.map(SpotifyTrack.fromJson).toList();

      // Filter results for relevance — keep only tracks where the title
      // roughly matches what we're looking for. Spotify occasionally returns
      // unrelated tracks even with field filters, especially for short titles.
      return results.where((t) => _isRelevant(t, title, artist)).toList();
    });
  }

  /// Returns true if [track] is a plausible match for [title] and [artist].
  bool _isRelevant(SpotifyTrack track, String title, String? artist) {
    final tTitle = title.toLowerCase().trim();
    final tArtist = artist?.toLowerCase().trim() ?? '';
    final rTitle = track.name.toLowerCase();
    final rArtist = track.artist.toLowerCase();

    // Title must contain the search title or vice versa.
    final titleMatch = rTitle.contains(tTitle) || tTitle.contains(rTitle);

    // If we have an artist, it must also roughly match.
    if (tArtist.isNotEmpty) {
      final artistMatch =
          rArtist.contains(tArtist) || tArtist.contains(rArtist);
      return titleMatch && artistMatch;
    }

    return titleMatch;
  }

  Future<List<SpotifyPlaylist>> getUserPlaylists() async {
    return _authed((opts) async {
      final res = await _dio.get<Map<String, dynamic>>(
        '/me/playlists',
        queryParameters: {'limit': 50},
        options: opts,
      );
      final items = res.data?['items'] as List<dynamic>? ?? [];
      return items.map(SpotifyPlaylist.fromJson).toList();
    });
  }

  Future<void> addTrackToPlaylist(String playlistId, String trackUri) async {
    final token = await getAccessToken();
    if (token == null) throw const SpotifyException('Not authenticated');

    try {
      // Spotify renamed this endpoint from /tracks to /items in Feb 2026.
      // Development Mode apps using the old /tracks endpoint get 403 Forbidden.
      await _dio.post<dynamic>(
        '/playlists/$playlistId/items',
        data: jsonEncode({
          'uris': [trackUri],
        }),
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await refreshToken();
        final newToken = await getAccessToken();
        await _dio.post<dynamic>(
          '/playlists/$playlistId/items',
          data: jsonEncode({
            'uris': [trackUri],
          }),
          options: Options(
            headers: {
              'Authorization': 'Bearer $newToken',
              'Content-Type': 'application/json',
            },
          ),
        );
        return;
      }
      final body = e.response?.data;
      final spotifyMsg = body is Map
          ? ((body['error'] as Map?)?['message'] as String?)
          : null;
      throw SpotifyException(
        '[${e.response?.statusCode}] ${spotifyMsg ?? 'Request failed'}',
      );
    }
  }
}

// ── Data models ───────────────────────────────────────────────────────────────

class SpotifyTrack {
  const SpotifyTrack({
    required this.id,
    required this.name,
    required this.artist,
    required this.uri,
    this.albumArtUrl = '',
  });

  final String id;
  final String name;
  final String artist;
  final String uri;
  final String albumArtUrl;

  factory SpotifyTrack.fromJson(dynamic json) {
    final artists = (json['artists'] as List)
        .map((a) => a['name'] as String)
        .join(', ');
    final images = json['album']['images'] as List;
    return SpotifyTrack(
      id: json['id'] as String,
      name: json['name'] as String,
      artist: artists,
      uri: json['uri'] as String,
      albumArtUrl: images.isNotEmpty ? images.last['url'] as String : '',
    );
  }
}

class SpotifyPlaylist {
  const SpotifyPlaylist({
    required this.id,
    required this.name,
    required this.ownerId,
    this.isCollaborative = false,
  });

  final String id;
  final String name;
  final String ownerId;
  final bool isCollaborative;

  bool canModify(String userId) => ownerId == userId || isCollaborative;

  factory SpotifyPlaylist.fromJson(dynamic json) => SpotifyPlaylist(
    id: json['id'] as String,
    name: json['name'] as String,
    ownerId: (json['owner'] as Map<String, dynamic>?)?['id'] as String? ?? '',
    isCollaborative: json['collaborative'] as bool? ?? false,
  );
}

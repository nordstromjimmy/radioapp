import 'package:flutter_dotenv/flutter_dotenv.dart';

/// App-wide constants.
abstract class AppConstants {
  // Radio Browser — no API key required; we use a stable server alias.
  static const String radioBrowserBaseUrl =
      'https://de1.api.radio-browser.info/json';

  // Spotify Web API
  static const String spotifyAuthUrl = 'https://accounts.spotify.com/authorize';
  static const String spotifyTokenUrl =
      'https://accounts.spotify.com/api/token';
  static const String spotifyApiBaseUrl = 'https://api.spotify.com/v1';

  // ⚠️  Register your app at https://developer.spotify.com/dashboard
  // then paste your Client ID below.
  static String get spotifyClientId => dotenv.env['SPOTIFY_CLIENT_ID'] ?? '';
  static String get spotifyClientSecret =>
      dotenv.env['SPOTIFY_CLIENT_SECRET'] ?? '';

  // Must match the redirect URI registered in your Spotify app dashboard.
  static const String spotifyRedirectUri = 'worldradio://spotify-callback';

  // Scopes needed: read user's playlists + write to them.
  static const List<String> spotifyScopes = [
    'playlist-read-private',
    'playlist-modify-public',
    'playlist-modify-private',
  ];

  // Isar DB file name
  static const String isarDbName = 'world_radio';

  // Max stations returned per search request
  static const int stationPageSize = 30;
}

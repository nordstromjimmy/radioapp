import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/services/spotify_service.dart';

// ── Auth ──────────────────────────────────────────────────────────────────────

enum SpotifyAuthStatus { unknown, authenticated, unauthenticated }

class SpotifyAuthState {
  const SpotifyAuthState({
    this.status = SpotifyAuthStatus.unknown,
    this.displayName,
    this.userId,
    this.isLoading = false,
    this.error,
  });

  final SpotifyAuthStatus status;
  final String? displayName;
  final String? userId;
  final bool isLoading;
  final String? error;

  bool get isAuthenticated => status == SpotifyAuthStatus.authenticated;

  SpotifyAuthState copyWith({
    SpotifyAuthStatus? status,
    String? displayName,
    String? userId,
    bool? isLoading,
    String? error,
  }) => SpotifyAuthState(
    status: status ?? this.status,
    displayName: displayName ?? this.displayName,
    userId: userId ?? this.userId,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class SpotifyAuthNotifier extends StateNotifier<SpotifyAuthState> {
  SpotifyAuthNotifier(this._service) : super(const SpotifyAuthState()) {
    _checkAuth();
  }

  final SpotifyService _service;

  /// Checks on startup whether a token is already stored.
  Future<void> _checkAuth() async {
    final authenticated = await _service.isAuthenticated;
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;
    if (!authenticated) {
      state = state.copyWith(status: SpotifyAuthStatus.unauthenticated);
      return;
    }
    await _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await _service.getUserProfile();
      // Defer the state update to the next event loop iteration.
      // flutter_web_auth_2 on Android recreates MainActivity when the
      // CallbackActivity returns, which temporarily makes ConsumerStatefulElements
      // defunct. Updating state immediately would try to notify those defunct
      // elements → crash. Waiting one iteration lets Flutter finish rebuilding
      // the widget tree first.
      await Future<void>.delayed(Duration.zero);
      if (!mounted) return;
      state = state.copyWith(
        status: SpotifyAuthStatus.authenticated,
        displayName: profile['displayName'],
        userId: profile['id'],
        isLoading: false,
      );
    } catch (_) {
      await Future<void>.delayed(Duration.zero);
      if (!mounted) return;
      state = state.copyWith(status: SpotifyAuthStatus.unauthenticated);
    }
  }

  /// Opens the Spotify login flow and updates state on success.
  /// [onSuccess] is called after the profile loads — use it to navigate.
  Future<void> login({VoidCallback? onSuccess}) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _service.authenticate();
      await Future<void>.delayed(Duration.zero);
      if (!mounted) return;
      await _loadProfile();
      if (mounted) onSuccess?.call();
    } catch (e) {
      await Future<void>.delayed(Duration.zero);
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        status: SpotifyAuthStatus.unauthenticated,
        error: e.toString().replaceFirst('SpotifyException: ', ''),
      );
    }
  }

  Future<void> logout() async {
    await _service.logout();
    state = const SpotifyAuthState(status: SpotifyAuthStatus.unauthenticated);
  }
}

final spotifyAuthProvider =
    StateNotifierProvider<SpotifyAuthNotifier, SpotifyAuthState>((ref) {
      return SpotifyAuthNotifier(ref.watch(spotifyServiceProvider));
    });

// ── Playlists ─────────────────────────────────────────────────────────────────

/// Fetches the user's own playlists only.
/// /me/playlists returns followed playlists too — we filter those out
/// since Spotify returns 403 when trying to add tracks to them.
final spotifyPlaylistsProvider = FutureProvider<List<SpotifyPlaylist>>((
  ref,
) async {
  final auth = ref.watch(spotifyAuthProvider);
  if (!auth.isAuthenticated) return [];

  final playlists = await ref.watch(spotifyServiceProvider).getUserPlaylists();
  final userId = auth.userId ?? '';

  return playlists.where((p) => p.canModify(userId)).toList();
});

// ── Track search ──────────────────────────────────────────────────────────────

class TrackSearchState {
  const TrackSearchState({
    this.tracks = const [],
    this.isLoading = false,
    this.error,
    this.query = '',
  });

  final List<SpotifyTrack> tracks;
  final bool isLoading;
  final String? error;
  final String query;

  TrackSearchState copyWith({
    List<SpotifyTrack>? tracks,
    bool? isLoading,
    String? error,
    String? query,
  }) => TrackSearchState(
    tracks: tracks ?? this.tracks,
    isLoading: isLoading ?? this.isLoading,
    error: error,
    query: query ?? this.query,
  );
}

class TrackSearchNotifier extends StateNotifier<TrackSearchState> {
  TrackSearchNotifier(this._service) : super(const TrackSearchState());

  final SpotifyService _service;

  Future<void> search({required String title, String? artist}) async {
    if (title.isEmpty) {
      state = const TrackSearchState();
      return;
    }
    state = state.copyWith(
      isLoading: true,
      error: null,
      query: artist != null && artist.isNotEmpty ? '$artist - $title' : title,
    );
    try {
      final results = await _service.searchTracks(title: title, artist: artist);
      state = state.copyWith(tracks: results, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString().replaceFirst('SpotifyException: ', ''),
      );
    }
  }

  void clear() => state = const TrackSearchState();
}

final trackSearchProvider =
    StateNotifierProvider.autoDispose<TrackSearchNotifier, TrackSearchState>((
      ref,
    ) {
      return TrackSearchNotifier(ref.watch(spotifyServiceProvider));
    });

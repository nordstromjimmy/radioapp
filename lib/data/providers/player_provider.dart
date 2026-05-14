import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/station.dart';
import '../../data/services/audio_handler.dart';
import '../../data/services/radio_browser_service.dart';

// ── Playback providers ────────────────────────────────────────────────────────

/// The station the user has tapped to play. Null when nothing is loaded.
final currentStationProvider = StateProvider<Station?>((ref) => null);

/// Convenience cast — gives access to [RadioAudioHandler] methods.
final radioHandlerProvider = Provider<RadioAudioHandler>((ref) {
  return ref.watch(audioHandlerProvider) as RadioAudioHandler;
});

/// Emits true while audio is playing.
final isPlayingProvider = StreamProvider<bool>((ref) {
  return ref.watch(audioHandlerProvider).playbackState.map((s) => s.playing);
});

/// Emits the full [PlaybackState] — used by the mini player for
/// buffering / loading indicators.
final playbackStateProvider = StreamProvider<PlaybackState>((ref) {
  return ref.watch(audioHandlerProvider).playbackState;
});

// ── Stream error ──────────────────────────────────────────────────────────────

/// Manages stream error state and subscribes to background errors
/// from the audio handler using a StateNotifier to avoid circular
/// self-references that cause type inference errors.
class StreamErrorNotifier extends StateNotifier<String?> {
  StreamErrorNotifier(RadioAudioHandler handler) : super(null) {
    // Listen to errors thrown by just_audio's background platform channel
    // (e.g. 404/502 from _setPlatformActive) that don't surface through
    // the playUrl try-catch in playStation().
    _subscription = handler.errorStream.listen((error) {
      if (mounted) state = error;
    });
  }

  late final dynamic _subscription;

  void setError(String? error) {
    if (mounted) state = error;
  }

  void clearError() {
    if (mounted) state = null;
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

final streamErrorProvider = StateNotifierProvider<StreamErrorNotifier, String?>(
  (ref) {
    final handler = ref.watch(radioHandlerProvider);

    // Wire the lock screen / notification "next" button directly using the
    // provider ref — avoids the WidgetRef vs Ref type mismatch.
    handler.onSkipToNext = () async {
      try {
        final service = ref.read(radioBrowserServiceProvider);
        final results = await service.searchStations(
          limit: 10,
          offset: 0,
          randomise: true,
        );
        if (results.isEmpty) return;
        results.shuffle();
        final station = results.first;
        ref.read(currentStationProvider.notifier).state = station;
        await handler.playUrl(
          station.bestUrl,
          MediaItem(
            id: station.stationuuid,
            title: station.name,
            artist: station.country,
            artUri: station.favicon.isNotEmpty
                ? Uri.tryParse(station.favicon)
                : null,
          ),
        );
      } catch (_) {}
    };

    return StreamErrorNotifier(handler);
  },
);

// ── playStation ───────────────────────────────────────────────────────────────

/// Plays [station] from a widget context.
Future<void> playStation(Station station, WidgetRef ref) async {
  ref.read(streamErrorProvider.notifier).clearError();
  try {
    ref.read(currentStationProvider.notifier).state = station;
    await ref
        .read(radioHandlerProvider)
        .playUrl(
          station.bestUrl,
          MediaItem(
            id: station.stationuuid,
            title: station.name,
            artist: station.country,
            artUri: station.favicon.isNotEmpty
                ? Uri.tryParse(station.favicon)
                : null,
          ),
        );
  } catch (e) {
    ref.read(streamErrorProvider.notifier).setError(_reason(e.toString()));
  }
}

/// True while a random next station is being fetched.
final isLoadingNextProvider = StateProvider<bool>((ref) => false);

/// Fetches a random station and plays it from a widget context.
Future<void> playRandomStation(WidgetRef ref) async {
  ref.read(isLoadingNextProvider.notifier).state = true;
  try {
    final results = await ref
        .read(radioBrowserServiceProvider)
        .searchStations(limit: 10, offset: 0, randomise: true);
    if (results.isEmpty) return;
    results.shuffle();
    await playStation(results.first, ref);
  } catch (_) {
  } finally {
    ref.read(isLoadingNextProvider.notifier).state = false;
  }
}

/// Maps a raw exception string to a human-readable error message.
String _reason(String raw) {
  if (raw.contains('401')) return 'Station requires a subscription or login.';
  if (raw.contains('403')) return 'Access to this stream is restricted.';
  if (raw.contains('404'))
    return 'Stream URL not found — station may have moved.';
  if (raw.contains('502') || raw.contains('503')) {
    return 'Station server is temporarily down.';
  }
  if (raw.contains('SSL') || raw.contains('certificate')) {
    return 'Stream has an SSL certificate issue.';
  }
  return 'Stream unavailable. The station may be offline.';
}

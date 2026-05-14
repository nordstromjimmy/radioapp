import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

/// Provider that exposes the singleton [AudioHandler] initialised in main.dart.
/// Overridden at the ProviderScope level in main.dart.
final audioHandlerProvider = Provider<AudioHandler>((_) {
  throw UnimplementedError('audioHandlerProvider must be overridden in main()');
});

/// Bridges just_audio and audio_service so playback continues in the
/// background and appears on the lock screen / notification shade.
class RadioAudioHandler extends BaseAudioHandler {
  final _player = AudioPlayer();

  // Broadcasts player errors to any listener (e.g. player_provider).
  // Using a broadcast StreamController means multiple listeners are fine
  // and events are not buffered if no one is listening yet.
  final _errorController = StreamController<String>.broadcast();

  RadioAudioHandler() {
    _player.playbackEventStream.listen(
      _broadcastState,
      onError: (error, _) {
        // Forward the error to our own stream so player_provider
        // can show it in the UI without an unhandled exception.
        final raw = error.toString();
        final String reason;
        if (raw.contains('502') || raw.contains('503')) {
          reason = 'Station server is temporarily down (${_httpCode(raw)}).';
        } else if (raw.contains('401')) {
          reason = 'Station requires a subscription or login.';
        } else if (raw.contains('403')) {
          reason = 'Access to this stream is restricted.';
        } else if (raw.contains('404')) {
          reason = 'Stream URL not found — station may have moved.';
        } else if (raw.contains('SSL') || raw.contains('certificate')) {
          reason = 'Stream has an SSL certificate issue.';
        } else {
          reason = 'Stream unavailable. The station may be offline.';
        }
        _errorController.add(reason);
      },
    );
  }

  // ── Public API ────────────────────────────────────────────────────────

  Future<void> playUrl(String url, MediaItem item) async {
    mediaItem.add(item);
    // setAudioSource cancels any active stream before loading the new one.
    await _player.setAudioSource(AudioSource.uri(Uri.parse(url)));
    // Don't await play() — for live radio streams the Future never completes
    // since the stream has no end, which would block the caller indefinitely.
    unawaited(_player.play());
  }

  /// Emits a human-readable error string whenever the stream fails.
  Stream<String> get errorStream => _errorController.stream;

  Stream<IcyMetadata?> get icyMetadataStream => _player.icyMetadataStream;

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() async {
    await _player.stop();
    await super.stop();
  }

  AudioPlayer get player => _player;

  // ── Private helpers ───────────────────────────────────────────────────

  /// Extracts the HTTP status code from an error string, e.g. "502".
  String _httpCode(String raw) {
    final match = RegExp(r'\d{3}').firstMatch(raw);
    return match?.group(0) ?? '?';
  }

  // Callback set by player_provider once Riverpod is ready.
  // Called when the user taps "next" on the lock screen or notification.
  Future<void> Function()? onSkipToNext;

  @override
  Future<void> skipToNext() async {
    await onSkipToNext?.call();
  }

  void _broadcastState(PlaybackEvent event) {
    final playing = _player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {MediaAction.seek},
        // Show play/pause at index 0 and next at index 1 in the compact view.
        androidCompactActionIndices: const [0, 1],
        processingState: switch (_player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: playing,
      ),
    );
  }
}

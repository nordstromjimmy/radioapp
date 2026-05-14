import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:radioapp/data/providers/player_provider.dart';

/// Parsed track info from the ICY stream metadata.
class TrackInfo {
  const TrackInfo({this.artist, this.title});

  final String? artist;
  final String? title;

  /// True when we have at least a title to show.
  bool get hasInfo => title != null && title!.isNotEmpty;

  /// Display string used in the UI — "Artist · Title" or just "Title".
  String get display {
    if (artist != null && artist!.isNotEmpty) return '$artist · $title';
    return title ?? '';
  }
}

/// Streams [TrackInfo] parsed from ICY metadata as the station broadcasts it.
///
/// ICY metadata arrives as a raw string in one of these common formats:
///   "Artist - Song Title"
///   "Song Title"
///   "Artist - Song Title - Extra info"
///   "" (empty — station not broadcasting metadata)
///
/// We split on the first " - " to separate artist from title.
/// Resets to null whenever a new station starts loading.
final nowPlayingProvider = StreamProvider<TrackInfo?>((ref) {
  final handler = ref.watch(radioHandlerProvider);

  return handler.player.icyMetadataStream.map((metadata) {
    final raw = metadata?.info?.title?.trim() ?? '';

    if (raw.isEmpty) return null;

    // Some stations wrap the title in quotes — strip them.
    final cleaned = raw.replaceAll(RegExp(r"^'|'$"), '').trim();

    // Split on the first " - " separator.
    final separatorIndex = cleaned.indexOf(' - ');
    if (separatorIndex != -1) {
      final artist = cleaned.substring(0, separatorIndex).trim();
      final title = cleaned.substring(separatorIndex + 3).trim();
      // Ignore if either part is suspiciously long (some stations put
      // show descriptions here rather than track info).
      if (artist.length < 80 && title.length < 80) {
        return TrackInfo(artist: artist, title: title);
      }
    }

    // No separator found — treat the whole string as the title.
    if (cleaned.length < 100) {
      return TrackInfo(title: cleaned);
    }

    return null;
  });
});

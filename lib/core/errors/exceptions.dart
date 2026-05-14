/// Thrown when a Radio Browser API call fails.
class RadioApiException implements Exception {
  const RadioApiException(this.message);
  final String message;

  @override
  String toString() => 'RadioApiException: $message';
}

/// Thrown when a Spotify API call fails or auth is missing.
class SpotifyException implements Exception {
  const SpotifyException(this.message);
  final String message;

  @override
  String toString() => 'SpotifyException: $message';
}

/// Thrown when a radio stream URL is unreachable.
class StreamException implements Exception {
  const StreamException(this.message);
  final String message;

  @override
  String toString() => 'StreamException: $message';
}

/// A song heard on radio that wasn't found on Spotify.
/// Stored in Hive so the user can look it up later.
class SavedTrack {
  const SavedTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.stationName,
    required this.savedAt,
  });

  /// Unique ID — combination of artist + title so duplicates are avoided.
  final String id;
  final String title;
  final String? artist;
  final String stationName;
  final DateTime savedAt;

  factory SavedTrack.create({
    required String title,
    String? artist,
    required String stationName,
  }) {
    final id = '${artist ?? ''}-$title'.toLowerCase().replaceAll(' ', '_');
    return SavedTrack(
      id: id,
      title: title,
      artist: artist,
      stationName: stationName,
      savedAt: DateTime.now(),
    );
  }

  String get display =>
      (artist != null && artist!.isNotEmpty) ? '$artist · $title' : title;

  factory SavedTrack.fromJson(Map<String, dynamic> json) => SavedTrack(
    id: json['id'] as String,
    title: json['title'] as String,
    artist: json['artist'] as String?,
    stationName: json['stationName'] as String,
    savedAt: DateTime.parse(json['savedAt'] as String),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'artist': artist,
    'stationName': stationName,
    'savedAt': savedAt.toIso8601String(),
  };

  @override
  bool operator ==(Object other) => other is SavedTrack && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

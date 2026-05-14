/// Represents a single radio station from the Radio Browser API.
///
/// Plain Dart class with manual [fromJson] / [toJson].
/// Stored in Hive as a JSON map — no type adapters or code generation needed.
class Station {
  const Station({
    required this.stationuuid,
    required this.name,
    this.url = '',
    this.urlResolved = '',
    this.homepage = '',
    this.favicon = '',
    this.country = '',
    this.countrycode = '',
    this.language = '',
    this.tags = '',
    this.bitrate = 0,
    this.votes = 0,
    this.clickcount = 0,
    this.isFavourite = false,
  });

  // ── Fields from Radio Browser API ──────────────────────────────────────
  final String stationuuid; // Unique station identifier
  final String name;
  final String url; // Primary stream URL
  final String urlResolved; // Resolved/CDN URL — prefer this when available
  final String homepage;
  final String favicon; // Station logo URL
  final String country;
  final String countrycode; // ISO 3166-1 alpha-2, e.g. "SE"
  final String language;
  final String tags; // Comma-separated genre tags
  final int bitrate;
  final int votes;
  final int clickcount;

  // ── Local app state ────────────────────────────────────────────────────
  final bool isFavourite;

  // ── Convenience getters ────────────────────────────────────────────────

  /// Best available stream URL — resolved takes priority over raw.
  String get bestUrl => urlResolved.isNotEmpty ? urlResolved : url;

  /// Tags as a clean list, capped at 4 for display.
  List<String> get tagList => tags
      .split(',')
      .map((t) => t.trim())
      .where((t) => t.isNotEmpty)
      .take(4)
      .toList();

  // ── Serialisation ──────────────────────────────────────────────────────

  factory Station.fromJson(Map<String, dynamic> json) => Station(
    stationuuid: json['stationuuid'] as String? ?? '',
    name: json['name'] as String? ?? '',
    url: json['url'] as String? ?? '',
    urlResolved: json['url_resolved'] as String? ?? '',
    homepage: json['homepage'] as String? ?? '',
    favicon: json['favicon'] as String? ?? '',
    country: json['country'] as String? ?? '',
    countrycode: json['countrycode'] as String? ?? '',
    language: json['language'] as String? ?? '',
    tags: json['tags'] as String? ?? '',
    bitrate: (json['bitrate'] as num?)?.toInt() ?? 0,
    votes: (json['votes'] as num?)?.toInt() ?? 0,
    clickcount: (json['clickcount'] as num?)?.toInt() ?? 0,
    isFavourite: json['isFavourite'] as bool? ?? false,
  );

  Map<String, dynamic> toJson() => {
    'stationuuid': stationuuid,
    'name': name,
    'url': url,
    'url_resolved': urlResolved,
    'homepage': homepage,
    'favicon': favicon,
    'country': country,
    'countrycode': countrycode,
    'language': language,
    'tags': tags,
    'bitrate': bitrate,
    'votes': votes,
    'clickcount': clickcount,
    'isFavourite': isFavourite,
  };

  /// Returns a copy of this station with the given fields replaced.
  Station copyWith({
    String? stationuuid,
    String? name,
    String? url,
    String? urlResolved,
    String? homepage,
    String? favicon,
    String? country,
    String? countrycode,
    String? language,
    String? tags,
    int? bitrate,
    int? votes,
    int? clickcount,
    bool? isFavourite,
  }) => Station(
    stationuuid: stationuuid ?? this.stationuuid,
    name: name ?? this.name,
    url: url ?? this.url,
    urlResolved: urlResolved ?? this.urlResolved,
    homepage: homepage ?? this.homepage,
    favicon: favicon ?? this.favicon,
    country: country ?? this.country,
    countrycode: countrycode ?? this.countrycode,
    language: language ?? this.language,
    tags: tags ?? this.tags,
    bitrate: bitrate ?? this.bitrate,
    votes: votes ?? this.votes,
    clickcount: clickcount ?? this.clickcount,
    isFavourite: isFavourite ?? this.isFavourite,
  );

  @override
  bool operator ==(Object other) =>
      other is Station && other.stationuuid == stationuuid;

  @override
  int get hashCode => stationuuid.hashCode;

  @override
  String toString() => 'Station($stationuuid, $name)';
}

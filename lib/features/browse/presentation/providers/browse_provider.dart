import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/models/station.dart';
import '../../../../data/services/radio_browser_service.dart';
import '../../../../core/constants/app_constants.dart';

// ── Genre list ─────────────────────────────────────────────────────────────

const kGenres = [
  'pop',
  'rock',
  'jazz',
  'classical',
  'electronic',
  'news',
  'ambient',
  'hip-hop',
  'reggae',
  'latin',
  'country',
  'metal',
];

// ── Filter state ───────────────────────────────────────────────────────────

class BrowseFilter {
  const BrowseFilter({this.query = '', this.countryCode = '', this.genre = ''});

  final String query;
  final String countryCode;
  final String genre;

  BrowseFilter copyWith({String? query, String? countryCode, String? genre}) =>
      BrowseFilter(
        query: query ?? this.query,
        countryCode: countryCode ?? this.countryCode,
        genre: genre ?? this.genre,
      );

  bool get isEmpty => query.isEmpty && countryCode.isEmpty && genre.isEmpty;
}

final browseFilterProvider = StateProvider<BrowseFilter>(
  (ref) => const BrowseFilter(),
);

// ── Paginated stations state ───────────────────────────────────────────────

class StationsState {
  const StationsState({
    this.stations = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.error,
  });

  final List<Station> stations;
  final bool isLoading; // true during the first page load
  final bool isLoadingMore; // true while fetching page 2+
  final bool hasMore; // false when the API returns fewer than pageSize
  final String? error;

  StationsState copyWith({
    List<Station>? stations,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    String? error,
  }) => StationsState(
    stations: stations ?? this.stations,
    isLoading: isLoading ?? this.isLoading,
    isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    hasMore: hasMore ?? this.hasMore,
    error: error,
  );
}

class StationsNotifier extends StateNotifier<StationsState> {
  StationsNotifier(this._service, this._ref) : super(const StationsState()) {
    // Listen for filter changes and reset whenever they change.
    _ref.listen<BrowseFilter>(browseFilterProvider, (_, __) => _reset());
    _loadPage();
  }

  final RadioBrowserService _service;
  final Ref _ref;
  int _offset = 0;

  BrowseFilter get _filter => _ref.read(browseFilterProvider);

  // When no filters are active, randomise so the user sees different
  // stations every time they open the app.
  bool get _shouldRandomise => _filter.isEmpty;

  /// Reload from scratch — called when filters change.
  void _reset() {
    _offset = 0;
    state = const StationsState();
    _loadPage();
  }

  /// Call this from the UI to manually refresh.
  void refresh() => _reset();

  /// Loads the next page and appends to the existing list.
  Future<void> loadMore() async {
    // Guard against duplicate calls while already loading or at the end.
    if (state.isLoadingMore || state.isLoading || !state.hasMore) return;

    state = state.copyWith(isLoadingMore: true);
    await _loadPage();
  }

  Future<void> _loadPage() async {
    // Mark first load differently so the UI can show a full-screen spinner.
    if (_offset == 0) {
      state = state.copyWith(isLoading: true, error: null);
    }

    try {
      final results = await _service.searchStations(
        name: _filter.query.isEmpty ? null : _filter.query,
        countrycode: _filter.countryCode.isEmpty ? null : _filter.countryCode,
        tag: _filter.genre.isEmpty ? null : _filter.genre,
        limit: AppConstants.stationPageSize,
        offset: _offset,
        // Use random order on the default screen; clickcount for searches.
        randomise: _shouldRandomise,
      );

      _offset += results.length;

      state = state.copyWith(
        stations: [...state.stations, ...results],
        isLoading: false,
        isLoadingMore: false,
        // If we got fewer results than requested the API has no more.
        hasMore: results.length >= AppConstants.stationPageSize,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        error: e.toString(),
      );
    }
  }
}

final stationsProvider =
    StateNotifierProvider.autoDispose<StationsNotifier, StationsState>((ref) {
      return StationsNotifier(ref.watch(radioBrowserServiceProvider), ref);
    });

/// Fetches the country code list once and caches it for the session.
final countriesProvider = FutureProvider<List<String>>((ref) {
  return ref.watch(radioBrowserServiceProvider).fetchCountryCodes();
});

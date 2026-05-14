import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/exceptions.dart';
import '../models/station.dart';

final radioBrowserServiceProvider = Provider<RadioBrowserService>((ref) {
  return RadioBrowserService();
});

/// Handles all communication with https://api.radio-browser.info
/// No API key required — completely free.
class RadioBrowserService {
  RadioBrowserService()
    : _dio = Dio(
        BaseOptions(
          baseUrl: AppConstants.radioBrowserBaseUrl,
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 10),
          headers: {'User-Agent': 'WorldRadioApp/1.0'},
        ),
      );

  final Dio _dio;

  /// Search stations with optional filters and pagination.
  /// [name]        — partial station name match
  /// [countrycode] — ISO 3166-1 alpha-2 code, e.g. "SE"
  /// [tag]         — genre tag, e.g. "jazz"
  /// [limit]       — max results per page
  /// [offset]      — how many results to skip (used for pagination)
  /// [randomise]   — use random ordering instead of clickcount
  Future<List<Station>> searchStations({
    String? name,
    String? countrycode,
    String? tag,
    int limit = AppConstants.stationPageSize,
    int offset = 0,
    bool randomise = false,
  }) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        '/stations/search',
        queryParameters: {
          'limit': limit,
          'offset': offset,
          'hidebroken': true,
          'order': randomise ? 'random' : 'clickcount',
          'reverse': true,
          if (name != null && name.isNotEmpty) 'name': name,
          if (countrycode != null && countrycode.isNotEmpty)
            'countrycode': countrycode,
          if (tag != null && tag.isNotEmpty) 'tag': tag,
        },
      );

      return (response.data ?? [])
          .map((json) => Station.fromJson(json as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw RadioApiException(e.message ?? 'Unknown network error');
    }
  }

  /// Returns a deduplicated list of country codes that have stations,
  /// sorted by station count descending. Used to populate the country filter.
  Future<List<String>> fetchCountryCodes() async {
    try {
      final response = await _dio.get<List<dynamic>>(
        '/countrycodes',
        queryParameters: {
          'hidebroken': true,
          'order': 'stationcount',
          'reverse': true,
        },
      );

      return (response.data ?? [])
          .map((item) => (item as Map<String, dynamic>)['name'] as String)
          .where((code) => code.length == 2)
          .toList();
    } on DioException catch (e) {
      throw RadioApiException(e.message ?? 'Unknown network error');
    }
  }

  /// Reports a station click to Radio Browser (improves their stats).
  /// Best-effort — failures are silently ignored.
  Future<void> reportClick(String stationuuid) async {
    try {
      await _dio.get('/url/$stationuuid');
    } catch (_) {}
  }
}

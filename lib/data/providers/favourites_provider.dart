import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../data/models/station.dart';

/// All favourite stations, loaded from Hive on first access.
/// Rebuilt any time a station is added or removed.
final favouritesProvider =
    StateNotifierProvider<FavouritesNotifier, List<Station>>(
      (ref) => FavouritesNotifier(),
    );

class FavouritesNotifier extends StateNotifier<List<Station>> {
  FavouritesNotifier() : super([]) {
    _load();
  }

  // Hive box opened in main.dart before runApp().
  Box<Map> get _box => Hive.box<Map>('favourites');

  /// Loads all saved stations from Hive into state on startup.
  void _load() {
    final stations = _box.values
        .map((raw) => Station.fromJson(Map<String, dynamic>.from(raw)))
        .toList();
    state = stations;
  }

  /// Saves [station] to Hive and adds it to state.
  Future<void> add(Station station) async {
    await _box.put(station.stationuuid, station.toJson());
    state = [...state, station.copyWith(isFavourite: true)];
  }

  /// Removes [station] from Hive and drops it from state.
  Future<void> remove(Station station) async {
    await _box.delete(station.stationuuid);
    state = state.where((s) => s.stationuuid != station.stationuuid).toList();
  }

  /// Toggles favourite status, adding or removing as needed.
  Future<void> toggle(Station station) async {
    isFavourite(station) ? await remove(station) : await add(station);
  }

  /// Returns true if [station] is currently saved.
  bool isFavourite(Station station) =>
      state.any((s) => s.stationuuid == station.stationuuid);
}

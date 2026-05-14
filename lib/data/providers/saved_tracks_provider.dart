import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../models/saved_track.dart';

final savedTracksProvider =
    StateNotifierProvider<SavedTracksNotifier, List<SavedTrack>>(
      (ref) => SavedTracksNotifier(),
    );

class SavedTracksNotifier extends StateNotifier<List<SavedTrack>> {
  SavedTracksNotifier() : super([]) {
    _load();
  }

  Box<Map> get _box => Hive.box<Map>('saved_tracks');

  void _load() {
    final tracks =
        _box.values
            .map((raw) => SavedTrack.fromJson(Map<String, dynamic>.from(raw)))
            .toList()
          ..sort((a, b) => b.savedAt.compareTo(a.savedAt)); // newest first
    state = tracks;
  }

  Future<void> save(SavedTrack track) async {
    if (isSaved(track.id)) return; // avoid duplicates
    await _box.put(track.id, track.toJson());
    state = [track, ...state];
  }

  Future<void> remove(String id) async {
    await _box.delete(id);
    state = state.where((t) => t.id != id).toList();
  }

  bool isSaved(String id) => state.any((t) => t.id == id);
}

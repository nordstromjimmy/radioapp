import 'package:audio_service/audio_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/country_utils.dart';
import '../../data/providers/now_playing_provider.dart';
import '../../data/providers/player_provider.dart';
import '../../data/providers/saved_tracks_provider.dart';
import '../../data/models/saved_track.dart';
import '../../data/services/spotify_service.dart';
import '../../features/spotify/presentation/providers/spotify_provider.dart';
import 'marquee_text.dart';

class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final station = ref.watch(currentStationProvider);
    if (station == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final isPlaying = ref.watch(isPlayingProvider).valueOrNull ?? false;
    final pbState = ref.watch(playbackStateProvider).valueOrNull;
    final trackInfo = ref.watch(nowPlayingProvider).valueOrNull;
    final streamError = ref.watch(streamErrorProvider);
    final isLoadingNext = ref.watch(isLoadingNextProvider);

    final isBuffering =
        streamError == null &&
        pbState != null &&
        (pbState.processingState == AudioProcessingState.loading ||
            pbState.processingState == AudioProcessingState.buffering);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant, width: 0.5),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Row(
            children: [
              // ── Station logo ─────────────────────────────────────────
              _StationLogo(favicon: station.favicon, color: theme.colorScheme),
              const SizedBox(width: 12),

              // ── Station name + track info ────────────────────────────
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      station.name,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (streamError != null)
                      Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 11,
                            color: theme.colorScheme.error,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              streamError,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.error,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      )
                    else if (trackInfo != null && trackInfo.hasInfo)
                      _TrackInfoRow(trackInfo: trackInfo)
                    else if (station.countrycode.isNotEmpty)
                      Text(
                        '${countryFlag(station.countrycode)} '
                        '${countryName(station.countrycode)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),

              // ── Add to Spotify ───────────────────────────────────────
              _SpotifyAddButton(
                trackInfo: trackInfo,
                onTap: trackInfo != null && trackInfo.hasInfo
                    ? () => showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        useSafeArea: true,
                        builder: (_) => SpotifyAddSheet(
                          trackInfo: trackInfo,
                          stationName: station.name,
                        ),
                      )
                    : null,
              ),

              // ── Play / pause ─────────────────────────────────────────
              if (isBuffering)
                const SizedBox(
                  width: 44,
                  height: 44,
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                IconButton(
                  icon: Icon(
                    isPlaying ? Icons.pause_circle : Icons.play_circle,
                    size: 36,
                    color: theme.colorScheme.primary,
                  ),
                  onPressed: () {
                    final handler = ref.read(radioHandlerProvider);
                    isPlaying ? handler.pause() : handler.play();
                  },
                ),

              // ── Next random station ───────────────────────────────────
              isLoadingNext
                  ? const SizedBox(
                      width: 40,
                      height: 40,
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : IconButton(
                      icon: Icon(
                        Icons.skip_next,
                        size: 28,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      tooltip: 'Random next station',
                      onPressed: () => playRandomStation(ref),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _StationLogo extends StatelessWidget {
  const _StationLogo({required this.favicon, required this.color});
  final String favicon;
  final ColorScheme color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: color.primaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: favicon.isNotEmpty
          ? CachedNetworkImage(
              imageUrl: favicon,
              fit: BoxFit.cover,
              errorWidget: (_, __, ___) =>
                  Icon(Icons.radio, size: 22, color: color.onPrimaryContainer),
            )
          : Icon(Icons.radio, size: 22, color: color.onPrimaryContainer),
    );
  }
}

class _TrackInfoRow extends StatelessWidget {
  const _TrackInfoRow({required this.trackInfo});
  final TrackInfo trackInfo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.primary,
      fontWeight: FontWeight.w500,
    );
    return Row(
      children: [
        Icon(Icons.music_note, size: 11, color: theme.colorScheme.primary),
        const SizedBox(width: 3),
        Expanded(child: MarqueeText(trackInfo.display, style: style)),
      ],
    );
  }
}

class _SpotifyAddButton extends StatelessWidget {
  const _SpotifyAddButton({required this.trackInfo, this.onTap});
  final TrackInfo? trackInfo;
  final VoidCallback? onTap;

  bool get _enabled => trackInfo != null && trackInfo!.hasInfo;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: _enabled
          ? 'Add to Spotify playlist'
          : 'Station not broadcasting track info',
      child: IconButton(
        icon: Icon(
          Icons.add_circle_outline,
          color: _enabled
              ? const Color(0xFF1DB954)
              : Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.3),
        ),
        onPressed: onTap,
      ),
    );
  }
}

// ── Spotify add sheet ─────────────────────────────────────────────────────────

class SpotifyAddSheet extends ConsumerStatefulWidget {
  const SpotifyAddSheet({
    super.key,
    required this.trackInfo,
    required this.stationName,
  });
  final TrackInfo trackInfo;
  final String stationName;

  @override
  ConsumerState<SpotifyAddSheet> createState() => _SpotifyAddSheetState();
}

class _SpotifyAddSheetState extends ConsumerState<SpotifyAddSheet> {
  SpotifyTrack? _selectedTrack;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(trackSearchProvider.notifier)
          .search(
            title: widget.trackInfo.title ?? '',
            artist: widget.trackInfo.artist,
          );
    });
  }

  void _saveTrack(BuildContext context) {
    final track = SavedTrack.create(
      title: widget.trackInfo.title ?? '',
      artist: widget.trackInfo.artist,
      stationName: widget.stationName,
    );

    final alreadySaved = ref
        .read(savedTracksProvider.notifier)
        .isSaved(track.id);
    if (!alreadySaved) {
      ref.read(savedTracksProvider.notifier).save(track);
    }

    Navigator.pop(context);
    /*     ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          alreadySaved
              ? '${track.display} is already saved'
              : '${track.display} saved to Favourites',
        ),
        action: alreadySaved
            ? null
            : SnackBarAction(
                label: 'Undo',
                onPressed: () =>
                    ref.read(savedTracksProvider.notifier).remove(track.id),
              ),
      ),
    ); */
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = ref.watch(spotifyAuthProvider);
    final searchState = ref.watch(trackSearchProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      expand: false,
      builder: (_, scrollController) => Column(
        children: [
          // Handle
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                const Icon(Icons.music_note, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _selectedTrack == null
                        ? 'Select the right track'
                        : 'Add to playlist',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (_selectedTrack != null)
                  TextButton(
                    onPressed: () => setState(() => _selectedTrack = null),
                    child: const Text('← Back'),
                  ),
              ],
            ),
          ),

          // Detected track info
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer.withOpacity(0.5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(Icons.radio, size: 14, color: theme.colorScheme.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Now playing: ${widget.trackInfo.display}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const Divider(height: 1),

          if (!auth.isAuthenticated)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.link_off, size: 40),
                      const SizedBox(height: 12),
                      Text(
                        'Connect Spotify first',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Go to the Spotify tab to connect your account.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            )
          else if (_selectedTrack == null)
            Expanded(
              child: _TrackResults(
                searchState: searchState,
                onSelect: (track) => setState(() => _selectedTrack = track),
                onSave: () => _saveTrack(context),
              ),
            )
          else
            Expanded(
              child: _PlaylistPicker(
                track: _selectedTrack!,
                scrollController: scrollController,
                onAdded: () => Navigator.pop(context),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Step 1: Track results ─────────────────────────────────────────────────────

class _TrackResults extends StatelessWidget {
  const _TrackResults({
    required this.searchState,
    required this.onSelect,
    required this.onSave,
  });
  final TrackSearchState searchState;
  final ValueChanged<SpotifyTrack> onSelect;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    if (searchState.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (searchState.error != null) {
      return Center(
        child: Text(
          'Search failed: ${searchState.error}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    if (searchState.tracks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.music_off,
                size: 40,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                "This song doesn't appear to exist on Spotify",
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'It may not be available in your region, or the station '
                'is broadcasting incorrect track information.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton.tonal(
                onPressed: onSave,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bookmark_add_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('Save song info'),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: searchState.tracks.length,
      separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
      itemBuilder: (_, i) {
        final track = searchState.tracks[i];
        return ListTile(
          leading: _AlbumArt(url: track.albumArtUrl),
          title: Text(track.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            track.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => onSelect(track),
        );
      },
    );
  }
}

// ── Step 2: Playlist picker ───────────────────────────────────────────────────

class _PlaylistPicker extends ConsumerWidget {
  const _PlaylistPicker({
    required this.track,
    required this.scrollController,
    required this.onAdded,
  });
  final SpotifyTrack track;
  final ScrollController scrollController;
  final VoidCallback onAdded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final playlistsAsync = ref.watch(spotifyPlaylistsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          leading: _AlbumArt(url: track.albumArtUrl),
          title: Text(
            track.name,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            track.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            'Choose a playlist',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: playlistsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('$e')),
            data: (playlists) => playlists.isEmpty
                ? Center(
                    child: Text(
                      'No playlists found',
                      style: theme.textTheme.bodyMedium,
                    ),
                  )
                : ListView.separated(
                    controller: scrollController,
                    itemCount: playlists.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, indent: 16),
                    itemBuilder: (ctx, i) {
                      final pl = playlists[i];
                      return ListTile(
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: const Color(0xFF1DB954).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Icon(
                            Icons.queue_music,
                            color: Color(0xFF1DB954),
                            size: 20,
                          ),
                        ),
                        title: Text(
                          pl.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => _addToPlaylist(ctx, ref, pl),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Future<void> _addToPlaylist(
    BuildContext context,
    WidgetRef ref,
    SpotifyPlaylist playlist,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(spotifyServiceProvider);
    try {
      await service.addTrackToPlaylist(playlist.id, track.uri);
      onAdded();
      messenger.showSnackBar(
        SnackBar(
          content: Text('"${track.name}" added to ${playlist.name}'),
          backgroundColor: const Color(0xFF1DB954),
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('SpotifyException: ', '')),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 8),
        ),
      );
    }
  }
}

// ── Shared ────────────────────────────────────────────────────────────────────

class _AlbumArt extends StatelessWidget {
  const _AlbumArt({required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      clipBehavior: Clip.antiAlias,
      child: url.isNotEmpty
          ? CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              errorWidget: (_, __, ___) =>
                  const Icon(Icons.music_note, size: 20),
            )
          : const Icon(Icons.music_note, size: 20),
    );
  }
}

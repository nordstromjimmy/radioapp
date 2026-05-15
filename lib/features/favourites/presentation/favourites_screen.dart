import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/router/app_router.dart';
import '../../../data/models/saved_track.dart';
import '../../../data/providers/favourites_provider.dart';
import '../../../data/providers/saved_tracks_provider.dart';
import '../../../data/models/station.dart';
import '../../../shared/widgets/station_card.dart';

class FavouritesScreen extends ConsumerWidget {
  const FavouritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favourites = ref.watch(favouritesProvider);
    final savedTracks = ref.watch(savedTracksProvider);
    final hasContent = favourites.isNotEmpty || savedTracks.isNotEmpty;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          const SliverAppBar(
            floating: true,
            snap: true,
            title: Text('Favourites'),
          ),

          if (!hasContent)
            const SliverFillRemaining(child: _EmptyState())
          else ...[
            // ── Saved stations ─────────────────────────────────────────
            if (favourites.isNotEmpty) ...[
              _SectionHeader(
                icon: Icons.radio,
                label: 'Stations',
                count: favourites.length,
              ),
              SliverList(
                delegate: SliverChildBuilderDelegate((context, i) {
                  if (i == favourites.length) return const SizedBox(height: 8);
                  return _DismissibleStationCard(station: favourites[i]);
                }, childCount: favourites.length + 1),
              ),
            ],

            // ── Saved tracks ───────────────────────────────────────────
            if (savedTracks.isNotEmpty) ...[
              _SectionHeader(
                icon: Icons.bookmark,
                label: 'Songs to check out',
                count: savedTracks.length,
              ),
              SliverList(
                delegate: SliverChildBuilderDelegate((context, i) {
                  if (i == savedTracks.length) {
                    return const SizedBox(height: 8);
                  }
                  return _SavedTrackCard(track: savedTracks[i]);
                }, childCount: savedTracks.length + 1),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

// ── Section header ────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.label,
    required this.count,
  });
  final IconData icon;
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Row(
          children: [
            Icon(icon, size: 15, color: theme.colorScheme.primary),
            const SizedBox(width: 6),
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$count',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Saved track card ──────────────────────────────────────────────────────────

class _SavedTrackCard extends ConsumerWidget {
  const _SavedTrackCard({required this.track});
  final SavedTrack track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return Dismissible(
      key: ValueKey(track.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: BoxDecoration(
          color: theme.colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          Icons.delete_outline,
          color: theme.colorScheme.onErrorContainer,
        ),
      ),
      onDismissed: (_) {
        ref.read(savedTracksProvider.notifier).remove(track.id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${track.display} removed'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () =>
                  ref.read(savedTracksProvider.notifier).save(track),
            ),
          ),
        );
      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // Icon
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.music_note,
                  size: 22,
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
              const SizedBox(width: 12),

              // Title + artist + station
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (track.artist != null && track.artist!.isNotEmpty)
                      Text(
                        track.artist!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    Text(
                      'Heard on ${track.stationName}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.7,
                        ),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              IconButton(
                icon: Icon(
                  Icons.delete_outline,
                  size: 20,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                tooltip: 'Remove',
                onPressed: () {
                  ref.read(savedTracksProvider.notifier).remove(track.id);
                },
              ),

              // YouTube search shortcut
              // TODO
              /* IconButton(
                icon: const Icon(Icons.open_in_new, size: 18),
                tooltip: 'Search on YouTube',
                color: theme.colorScheme.onSurfaceVariant,
                onPressed: () => _searchYouTube(track),
              ), */
            ],
          ),
        ),
      ),
    );
  }

  // TODO
  /* void _searchYouTube(SavedTrack track) {
    // Opens YouTube search — requires url_launcher or just uses
    // the system browser. For now handled via a SnackBar prompt.
    // Full deep link added once url_launcher is in pubspec.
  } */
}

// ── Dismissible station card ──────────────────────────────────────────────────

class _DismissibleStationCard extends ConsumerWidget {
  const _DismissibleStationCard({required this.station});
  final Station station;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return Dismissible(
      key: ValueKey(station.stationuuid),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: BoxDecoration(
          color: theme.colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          Icons.delete_outline,
          color: theme.colorScheme.onErrorContainer,
        ),
      ),
      confirmDismiss: (_) async => _confirmRemove(context, station.name),
      onDismissed: (_) {
        ref.read(favouritesProvider.notifier).remove(station);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${station.name} removed'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () =>
                  ref.read(favouritesProvider.notifier).add(station),
            ),
          ),
        );
      },
      child: StationCard(station: station),
    );
  }

  Future<bool> _confirmRemove(BuildContext context, String name) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove station?'),
        content: Text('Remove "$name" from your favourites?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyState extends ConsumerWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.favorite_outline,
              size: 56,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 16),
            Text('Nothing saved yet', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              'Favourite a station from Browse to see it here. '
              'Songs not found on Spotify will also appear here.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.tonal(
              onPressed: () => ref.read(appRouterProvider).go('/browse'),
              child: const Text('Browse stations'),
            ),
          ],
        ),
      ),
    );
  }
}

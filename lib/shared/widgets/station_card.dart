import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/station.dart';
import '../../data/providers/favourites_provider.dart';
import '../../data/providers/player_provider.dart';
import '../../core/utils/country_utils.dart';

class StationCard extends ConsumerWidget {
  const StationCard({super.key, required this.station});

  final Station station;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final currentStation = ref.watch(currentStationProvider);
    final isPlaying = ref.watch(isPlayingProvider).valueOrNull ?? false;
    final isFavourite = ref
        .watch(favouritesProvider)
        .any((s) => s.stationuuid == station.stationuuid);

    final isActive = currentStation?.stationuuid == station.stationuuid;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      // Highlight the active station with a subtle colour
      color: isActive
          ? theme.colorScheme.primaryContainer.withOpacity(0.4)
          : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => playStation(station, ref),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // ── Station logo ───────────────────────────────────────────
              _StationLogo(favicon: station.favicon, isActive: isActive),
              const SizedBox(width: 12),

              // ── Name + country + tags ──────────────────────────────────
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      station.name,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: isActive ? theme.colorScheme.primary : null,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (station.countrycode.isNotEmpty) ...[
                          Text(
                            countryFlag(station.countrycode),
                            style: const TextStyle(fontSize: 13),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              countryName(station.countrycode),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        if (station.bitrate > 0) ...[
                          const SizedBox(width: 6),
                          _BitrateChip(bitrate: station.bitrate),
                        ],
                      ],
                    ),
                    if (station.tagList.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        station.tagList.join(' · '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant.withOpacity(
                            0.7,
                          ),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),

              // ── Trailing: playing indicator + favourite ─────────────────
              if (isActive && isPlaying)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: _PlayingIndicator(color: theme.colorScheme.primary),
                ),
              IconButton(
                icon: Icon(
                  isFavourite ? Icons.favorite : Icons.favorite_outline,
                  size: 20,
                  color: isFavourite
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                onPressed: () =>
                    ref.read(favouritesProvider.notifier).toggle(station),
                tooltip: isFavourite
                    ? 'Remove from favourites'
                    : 'Add to favourites',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Sub-widgets ──────────────────────────────────────────────────────────────

class _StationLogo extends StatelessWidget {
  const _StationLogo({required this.favicon, required this.isActive});

  final String favicon;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;

    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: isActive
            ? color.primaryContainer
            : color.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: favicon.isNotEmpty
          ? CachedNetworkImage(
              imageUrl: favicon,
              fit: BoxFit.cover,
              errorWidget: (_, __, ___) => _FallbackIcon(isActive: isActive),
              placeholder: (_, __) => _FallbackIcon(isActive: isActive),
            )
          : _FallbackIcon(isActive: isActive),
    );
  }
}

class _FallbackIcon extends StatelessWidget {
  const _FallbackIcon({required this.isActive});
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return Icon(
      Icons.wifi_channel,
      size: 22,
      color: isActive ? color.primary : color.onSurfaceVariant,
    );
  }
}

class _BitrateChip extends StatelessWidget {
  const _BitrateChip({required this.bitrate});
  final int bitrate;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: color.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        '${bitrate}k',
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: color.onSurfaceVariant),
      ),
    );
  }
}

/// Three animated bars shown on the currently playing card.
class _PlayingIndicator extends StatefulWidget {
  const _PlayingIndicator({required this.color});
  final Color color;

  @override
  State<_PlayingIndicator> createState() => _PlayingIndicatorState();
}

class _PlayingIndicatorState extends State<_PlayingIndicator>
    with TickerProviderStateMixin {
  late final List<AnimationController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(3, (i) {
      final c = AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 500 + i * 150),
      )..repeat(reverse: true);
      return c;
    });
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 16,
      height: 16,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(3, (i) {
          return AnimatedBuilder(
            animation: _controllers[i],
            builder: (_, __) => Container(
              width: 3,
              height: 4 + _controllers[i].value * 10,
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }),
      ),
    );
  }
}

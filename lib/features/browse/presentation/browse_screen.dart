import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/station_card.dart';
import 'providers/browse_provider.dart';
import '../../../core/utils/country_utils.dart';

class BrowseScreen extends ConsumerStatefulWidget {
  const BrowseScreen({super.key});

  @override
  ConsumerState<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends ConsumerState<BrowseScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  // Trigger loadMore when the user is within 300px of the bottom.
  void _onScroll() {
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 300) {
      ref.read(stationsProvider.notifier).loadMore();
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      ref
          .read(browseFilterProvider.notifier)
          .update((f) => f.copyWith(query: value.trim()));
    });
  }

  void _onCountryChanged(String? code) {
    ref
        .read(browseFilterProvider.notifier)
        .update((f) => f.copyWith(countryCode: code ?? ''));
  }

  void _onGenreTapped(String genre) {
    final current = ref.read(browseFilterProvider).genre;
    ref
        .read(browseFilterProvider.notifier)
        .update((f) => f.copyWith(genre: current == genre ? '' : genre));
  }

  void _clearFilters() {
    _searchController.clear();
    ref.read(browseFilterProvider.notifier).state = const BrowseFilter();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(browseFilterProvider);
    final stationsState = ref.watch(stationsProvider);
    final countriesAsync = ref.watch(countriesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          // ── App bar ─────────────────────────────────────────────────
          SliverAppBar(
            floating: true,
            snap: true,
            title: const Text('World Radio'),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(56),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: _onSearchChanged,
                  decoration: InputDecoration(
                    hintText: 'Search stations…',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              _onSearchChanged('');
                            },
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),

          // ── Filters ──────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: countriesAsync.when(
                    data: (codes) {
                      // Sort by full country name, not by ISO code.
                      final sorted = [...codes]
                        ..sort(
                          (a, b) => countryName(a).compareTo(countryName(b)),
                        );
                      return DropdownButtonFormField<String>(
                        initialValue: filter.countryCode.isEmpty
                            ? null
                            : filter.countryCode,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          hintText: 'All countries',
                          prefixIcon: Icon(Icons.public, size: 18),
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('All countries'),
                          ),
                          ...sorted.map(
                            (code) => DropdownMenuItem(
                              value: code,
                              child: Text(
                                '${countryFlag(code)} ${countryName(code)}',
                              ),
                            ),
                          ),
                        ],
                        onChanged: _onCountryChanged,
                      );
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                ),
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: kGenres.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, i) {
                      final genre = kGenres[i];
                      final selected = filter.genre == genre;
                      return FilterChip(
                        label: Text(genre),
                        selected: selected,
                        onSelected: (_) => _onGenreTapped(genre),
                        showCheckmark: false,
                      );
                    },
                  ),
                ),
                const SizedBox(height: 4),
                if (!filter.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.filter_alt,
                          size: 14,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Filters active',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: _clearFilters,
                          icon: const Icon(Icons.clear, size: 14),
                          label: const Text('Clear'),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          // ── Station list ─────────────────────────────────────────────
          if (stationsState.isLoading)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (stationsState.error != null &&
              stationsState.stations.isEmpty)
            SliverFillRemaining(
              child: _ErrorState(
                message: stationsState.error!,
                onRetry: () => ref.read(stationsProvider.notifier).refresh(),
              ),
            )
          else if (stationsState.stations.isEmpty)
            SliverFillRemaining(child: _EmptyState(hasFilters: !filter.isEmpty))
          else
            SliverList(
              delegate: SliverChildBuilderDelegate((context, i) {
                final stations = stationsState.stations;

                // Station cards
                if (i < stations.length) {
                  return StationCard(station: stations[i]);
                }

                // After the last card: loading spinner or end indicator
                if (stationsState.isLoadingMore) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                if (!stationsState.hasMore) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        'All stations loaded',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  );
                }

                return const SizedBox(height: 8);
              }, childCount: stationsState.stations.length + 1),
            ),
        ],
      ),
    );
  }
}

// ── Helper widgets ────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.hasFilters});
  final bool hasFilters;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off,
              size: 48,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              hasFilters
                  ? 'No stations match your filters'
                  : 'No stations found',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.wifi_off,
              size: 48,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              'Could not load stations',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

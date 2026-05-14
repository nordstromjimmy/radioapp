import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'mini_player.dart';

class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.child});
  final Widget child;

  static const _tabs = [
    (
      path: '/browse',
      label: 'Browse',
      icon: Icons.radio_outlined,
      activeIcon: Icons.radio,
    ),
    (
      path: '/favourites',
      label: 'Favourites',
      icon: Icons.favorite_outline,
      activeIcon: Icons.favorite,
    ),
    (
      path: '/spotify',
      label: 'Spotify',
      icon: Icons.queue_music_outlined,
      activeIcon: Icons.queue_music,
    ),
  ];

  int _currentIndex(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    final idx = _tabs.indexWhere((t) => location.startsWith(t.path));
    return idx < 0 ? 0 : idx;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: child,
      // MiniPlayer sits directly above the NavigationBar.
      // It renders nothing (SizedBox.shrink) when no station is loaded,
      // so there's no wasted space on first launch.
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(),
          NavigationBar(
            selectedIndex: _currentIndex(context),
            onDestinationSelected: (i) => context.go(_tabs[i].path),
            destinations: _tabs
                .map(
                  (t) => NavigationDestination(
                    icon: Icon(t.icon),
                    selectedIcon: Icon(t.activeIcon),
                    label: t.label,
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

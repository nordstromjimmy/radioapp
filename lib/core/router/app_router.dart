import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/browse/presentation/browse_screen.dart';
import '../../features/favourites/presentation/favourites_screen.dart';
import '../../features/spotify/presentation/spotify_screen.dart';
import '../../shared/widgets/main_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/browse',
    routes: [
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(
            path: '/',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: BrowseScreen()),
          ),
          GoRoute(
            path: '/browse',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: BrowseScreen()),
          ),
          GoRoute(
            path: '/favourites',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: FavouritesScreen()),
          ),
          GoRoute(
            path: '/spotify',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: SpotifyScreen()),
          ),
        ],
      ),
    ],
  );
});

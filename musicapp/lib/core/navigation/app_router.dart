import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/signup_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/library/library_screen.dart';
import '../../features/library/liked_songs_screen.dart';
import '../../features/library/history_screen.dart';
import '../../features/playlist/playlist_detail_screen.dart';
import '../../features/playlist/create_playlist_screen.dart';
import '../../features/player/player_screen.dart';
import '../../features/social/social_screen.dart';
import '../../features/social/user_profile_screen.dart';
import '../../features/podcasts/podcasts_screen.dart';
import '../../features/podcasts/podcast_detail_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/settings/equalizer_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/artist/artist_screen.dart';
import '../../features/album/album_screen.dart';
import '../../shared/models/album.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/player_provider.dart';
import '../../shared/widgets/custom_image.dart';
import '../../shared/widgets/mini_player.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'package:just_audio/just_audio.dart' show ProcessingState;

// Notifies GoRouter to re-evaluate redirects whenever auth state or onboarding status changes.
class _RouterNotifier extends ChangeNotifier {
  _RouterNotifier(Ref ref) {
    ref.listen(authStateProvider, (_, __) => notifyListeners());
    ref.listen(onboardingDoneProvider, (_, __) => notifyListeners());
  }
}

final _routerNotifierProvider = ChangeNotifierProvider<_RouterNotifier>(
  (ref) => _RouterNotifier(ref),
);

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ref.read(_routerNotifierProvider);
  return GoRouter(
    initialLocation: '/',
    refreshListenable: notifier,
    redirect: (context, state) {
      final user = ref.read(currentUserProvider);
      final isAuthRoute = state.matchedLocation.startsWith('/auth');
      if (user == null && !isAuthRoute) {
        return '/auth';
      }
      if (user != null && isAuthRoute) {
        return '/';
      }
      if (user != null && !isAuthRoute && state.matchedLocation != '/onboarding') {
        final onboardingAsync = ref.read(onboardingDoneProvider);
        if (onboardingAsync.hasValue && onboardingAsync.value == false) {
          return '/onboarding';
        }
      }
      return null;
    },
    routes: [
      // Auth routes (no shell)
      GoRoute(
        path: '/auth',
        builder: (context, state) => const LoginScreen(),
        routes: [
          GoRoute(
            path: 'signup',
            builder: (context, state) => const SignupScreen(),
          ),
        ],
      ),

      // Onboarding (full-screen, fade transition)
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: const OnboardingScreen(),
          transitionsBuilder: (context, animation, secondary, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
      ),

      // Full-screen player (above shell, slide-up)
      GoRoute(
        path: '/player',
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: const PlayerScreen(),
          transitionsBuilder: (context, animation, secondary, child) {
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 1),
                end: Offset.zero,
              ).animate(CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
              )),
              child: child,
            );
          },
        ),
      ),

      // Shell with bottom nav
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _ShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          // Home
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const HomeScreen(),
            ),
          ]),

          // Search
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/search',
              builder: (context, state) => const SearchScreen(),
            ),
          ]),

          // Library
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/library',
              builder: (context, state) => const LibraryScreen(),
              routes: [
                GoRoute(
                  path: 'liked',
                  builder: (context, state) => const LikedSongsScreen(),
                ),
                GoRoute(
                  path: 'history',
                  builder: (context, state) => const HistoryScreen(),
                ),
                GoRoute(
                  path: 'playlists',
                  builder: (context, state) => const LibraryScreen(),
                ),
              ],
            ),
            GoRoute(
              path: '/playlist/create',
              builder: (context, state) => const CreatePlaylistScreen(),
            ),
            GoRoute(
              path: '/playlist/:id',
              builder: (context, state) {
                final id = state.pathParameters['id']!;
                return PlaylistDetailScreen(playlistId: id);
              },
            ),
            GoRoute(
              path: '/artist/:name',
              builder: (context, state) {
                final name = state.pathParameters['name']!;
                return ArtistScreen(artistName: Uri.decodeComponent(name));
              },
            ),
            GoRoute(
              path: '/album/:id',
              builder: (context, state) {
                // Pass album via extra
                final album = state.extra as Album?;
                if (album == null) {
                  return Scaffold(
                    appBar: AppBar(),
                    body: const Center(child: Text('Album not found')),
                  );
                }
                return AlbumScreen(albumName: album.title, artistName: album.artist);
              },
            ),
          ]),

          // Social
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/social',
              builder: (context, state) => const SocialScreen(),
              routes: [
                GoRoute(
                  path: 'user/:id',
                  builder: (context, state) {
                    final id = state.pathParameters['id']!;
                    return UserProfileScreen(userId: id);
                  },
                ),
              ],
            ),
          ]),

          // Podcasts + Profile (profile tab)
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/profile',
              builder: (context, state) => const _ProfileTab(),
              routes: [
                GoRoute(
                  path: 'podcasts',
                  builder: (context, state) => const PodcastsScreen(),
                  routes: [
                    GoRoute(
                      path: ':rssUrl',
                      builder: (context, state) {
                        final url = state.pathParameters['rssUrl']!;
                        return PodcastDetailScreen(rssUrl: url);
                      },
                    ),
                  ],
                ),
                GoRoute(
                  path: 'settings',
                  builder: (context, state) => const SettingsScreen(),
                  routes: [
                    GoRoute(
                      path: 'equalizer',
                      builder: (context, state) => const EqualizerScreen(),
                    ),
                  ],
                ),
              ],
            ),
          ]),
        ],
      ),

      // Standalone podcast routes
      GoRoute(
        path: '/podcasts',
        builder: (context, state) => const PodcastsScreen(),
        routes: [
          GoRoute(
            path: ':rssUrl',
            builder: (context, state) {
              final url = state.pathParameters['rssUrl']!;
              return PodcastDetailScreen(rssUrl: url);
            },
          ),
        ],
      ),

      // Standalone settings routes
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
        routes: [
          GoRoute(
            path: 'equalizer',
            builder: (context, state) => const EqualizerScreen(),
          ),
        ],
      ),
    ],
  );
});

/// Shell scaffold — desktop sidebar on wide screens, bottom nav on narrow
class _ShellScaffold extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const _ShellScaffold({required this.navigationShell});

  void _goTo(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1000;

    if (isDesktop) {
      return _DesktopShell(
        body: navigationShell,
        currentIndex: navigationShell.currentIndex,
        onDestination: _goTo,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.kBackground,
      body: Stack(
        children: [
          _FadeTabBody(
            tabIndex: navigationShell.currentIndex,
            child: navigationShell,
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MiniPlayer(onTap: () => context.go('/player')),
                _GlassNavBar(
                  currentIndex: navigationShell.currentIndex,
                  onTap: _goTo,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Tab fade transition ───────────────────────────────────────────────────────

class _FadeTabBody extends StatefulWidget {
  final Widget child;
  final int tabIndex;

  const _FadeTabBody({required this.child, required this.tabIndex});

  @override
  State<_FadeTabBody> createState() => _FadeTabBodyState();
}

class _FadeTabBodyState extends State<_FadeTabBody>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _opacity = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(_FadeTabBody old) {
    super.didUpdateWidget(old);
    if (old.tabIndex != widget.tabIndex) {
      _ctrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _opacity, child: widget.child);
}

// ── Desktop layout ────────────────────────────────────────────────────────────

class _DesktopShell extends ConsumerWidget {
  final Widget body;
  final int currentIndex;
  final ValueChanged<int> onDestination;

  const _DesktopShell({
    required this.body,
    required this.currentIndex,
    required this.onDestination,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.kBackground,
      body: Row(
        children: [
          _DesktopSidebar(
              currentIndex: currentIndex, onDestination: onDestination),
          Container(width: 0.5, color: AppColors.kDivider),
          Expanded(
            child: _FadeTabBody(tabIndex: currentIndex, child: body),
          ),
        ],
      ),
      bottomNavigationBar: _DesktopPlayerBar(),
    );
  }
}

class _DesktopSidebar extends ConsumerWidget {
  final int currentIndex;
  final ValueChanged<int> onDestination;

  static const _navItems = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.search_rounded, Icons.search_rounded, 'Search'),
    (Icons.library_music_outlined, Icons.library_music_rounded, 'Library'),
    (Icons.people_outline, Icons.people_rounded, 'Social'),
    (Icons.person_outline, Icons.person_rounded, 'Profile'),
  ];

  const _DesktopSidebar({
    required this.currentIndex,
    required this.onDestination,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      width: 220,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF141420),
            Color(0xFF0D0D15),
          ],
        ),
        border: Border(
          right: BorderSide(
            color: Colors.white.withValues(alpha: 0.10),
            width: 0.5,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 20,
            offset: const Offset(4, 0),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // App name / logo
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 36, 20, 28),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.kAccent,
                  ),
                  child: const Icon(Icons.music_note_rounded,
                      color: Colors.white, size: 18),
                ),
                const SizedBox(width: 10),
                Text('Resonance',
                    style: AppTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    )),
              ],
            ),
          ),
          // Nav items
          for (int i = 0; i < _navItems.length; i++)
            _SidebarNavItem(
              icon: currentIndex == i
                  ? _navItems[i].$2
                  : _navItems[i].$1,
              label: _navItems[i].$3,
              selected: currentIndex == i,
              onTap: () => onDestination(i),
            ),
          const Spacer(),
          // Settings shortcut at bottom
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
            child: _SidebarNavItem(
              icon: Icons.settings_outlined,
              label: 'Settings',
              selected: false,
              onTap: () => context.push('/settings'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SidebarNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: selected
                ? AppColors.kAccent.withValues(alpha: 0.15)
                : Colors.transparent,
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: selected
                    ? AppColors.kAccent
                    : AppColors.kTextSecondary,
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: selected
                      ? AppColors.kTextPrimary
                      : AppColors.kTextSecondary,
                  fontWeight:
                      selected ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DesktopPlayerBar extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentSong = ref.watch(currentSongProvider).valueOrNull;
    if (currentSong == null) return const SizedBox.shrink();

    final playerState = ref.watch(playerStateProvider).valueOrNull;
    final position =
        ref.watch(positionProvider).valueOrNull ?? Duration.zero;
    final duration = ref.watch(durationProvider).valueOrNull;
    final isPlaying = playerState?.playing ?? false;
    final isLoading =
        playerState?.processingState == ProcessingState.loading ||
            playerState?.processingState == ProcessingState.buffering;
    final audio = ref.read(audioServiceProvider);

    final progress = duration != null && duration.inMilliseconds > 0
        ? (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    String fmt(Duration d) {
      final m = d.inMinutes;
      final s = (d.inSeconds % 60).toString().padLeft(2, '0');
      return '$m:$s';
    }

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 32, sigmaY: 32),
        child: Container(
      height: 80,
      decoration: BoxDecoration(
        color: const Color(0xFF0D0D15).withValues(alpha: 0.85),
        border: Border(
          top: BorderSide(
            color: Colors.white.withValues(alpha: 0.09),
            width: 0.5,
          ),
        ),
      ),
      child: Row(
        children: [
          // LEFT — art + title + artist
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: CustomImage(
                      url: currentSong.thumbnailUrl,
                      width: 44,
                      height: 44,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          currentSong.title,
                          style: AppTextStyles.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          currentSong.artist,
                          style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.kTextSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // CENTER — controls + seek bar
          Expanded(
            flex: 4,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.skip_previous_rounded,
                          color: AppColors.kTextPrimary, size: 24),
                      onPressed: () =>
                          audio.skipPrevious(apiService: null),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                          minWidth: 36, minHeight: 36),
                    ),
                    const SizedBox(width: 4),
                    // Play / Pause
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                      ),
                      child: isLoading
                          ? const Padding(
                              padding: EdgeInsets.all(8),
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.kBackground),
                            )
                          : IconButton(
                              icon: Icon(
                                isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: AppColors.kBackground,
                                size: 20,
                              ),
                              onPressed: () {
                                if (isPlaying) {
                                  audio.pause();
                                } else {
                                  audio.resume();
                                }
                              },
                              padding: EdgeInsets.zero,
                            ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      icon: const Icon(Icons.skip_next_rounded,
                          color: AppColors.kTextPrimary, size: 24),
                      onPressed: () => audio.skipNext(apiService: null),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                          minWidth: 36, minHeight: 36),
                    ),
                  ],
                ),
                // Seek bar
                Row(
                  children: [
                    Text(fmt(position),
                        style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.kTextTertiary)),
                    Expanded(
                      child: SliderTheme(
                        data: SliderThemeData(
                          trackHeight: 3,
                          thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 5),
                          overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 12),
                          activeTrackColor: AppColors.kTextPrimary,
                          inactiveTrackColor: AppColors.kSurface3,
                          thumbColor: AppColors.kTextPrimary,
                          overlayColor:
                              Colors.white.withValues(alpha: 0.1),
                        ),
                        child: Slider(
                          value: progress,
                          onChanged: duration == null
                              ? null
                              : (v) => audio.seek(Duration(
                                  milliseconds:
                                      (v * duration.inMilliseconds)
                                          .round())),
                        ),
                      ),
                    ),
                    Text(
                        duration != null ? fmt(duration) : '--:--',
                        style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.kTextTertiary)),
                  ],
                ),
              ],
            ),
          ),
          // RIGHT — open full player link
          Expanded(
            flex: 3,
            child: Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 20),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => context.go('/player'),
                    child: const Icon(Icons.open_in_full_rounded,
                        color: AppColors.kTextSecondary, size: 18),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ))); // close Container + BackdropFilter + ClipRect
  }
}

// ── Glass Bottom Navigation Bar ───────────────────────────────────────────────

class _GlassNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const _GlassNavBar({required this.currentIndex, required this.onTap});

  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.search_rounded, Icons.search_rounded, 'Search'),
    (Icons.library_music_outlined, Icons.library_music_rounded, 'Library'),
    (Icons.people_outline, Icons.people_rounded, 'Social'),
    (Icons.person_outline, Icons.person_rounded, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.kBackground.withValues(alpha: 0.72),
            border: Border(
              top: BorderSide(
                color: Colors.white.withValues(alpha: 0.1),
                width: 0.5,
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 54,
              child: Row(
                children: [
                  for (int i = 0; i < _items.length; i++)
                    Expanded(
                      child: _GlassNavItem(
                        icon: _items[i].$1,
                        activeIcon: _items[i].$2,
                        label: _items[i].$3,
                        isActive: i == currentIndex,
                        onTap: () => onTap(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassNavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _GlassNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (child, anim) => ScaleTransition(
              scale: Tween<double>(begin: 0.75, end: 1.0).animate(
                CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
              ),
              child: FadeTransition(opacity: anim, child: child),
            ),
            child: Icon(
              isActive ? activeIcon : icon,
              key: ValueKey(isActive),
              color: isActive ? AppColors.kAccent : AppColors.kTextTertiary,
              size: 22,
            ),
          ),
          const SizedBox(height: 3),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 180),
            style: TextStyle(
              fontSize: 10,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
              color: isActive ? AppColors.kAccent : AppColors.kTextTertiary,
            ),
            child: Text(label),
          ),
        ],
      ),
    );
  }
}

/// Profile tab screen
class _ProfileTab extends ConsumerWidget {
  const _ProfileTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userProfile = ref.watch(userProfileProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile', style: AppTextStyles.titleLarge),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: ListView(
        children: [
          // Avatar + name
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 48,
                  backgroundColor: AppColors.kSurface2,
                  backgroundImage: userProfile?.avatarUrl != null
                      ? NetworkImage(userProfile!.avatarUrl!)
                      : null,
                  child: userProfile?.avatarUrl == null
                      ? const Icon(Icons.person,
                          size: 48, color: AppColors.kTextSecondary)
                      : null,
                ),
                const SizedBox(height: 16),
                Text(
                  userProfile?.effectiveName ?? 'Guest',
                  style: AppTextStyles.titleLarge,
                ),
                if (userProfile?.username != null)
                  Text(
                    '@${userProfile!.username}',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.kTextSecondary,
                    ),
                  ),
              ],
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.podcasts),
            title: const Text('Podcasts'),
            trailing: const Icon(Icons.chevron_right,
                color: AppColors.kTextSecondary),
            onTap: () => context.go('/podcasts'),
          ),
          ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: const Text('Settings'),
            trailing: const Icon(Icons.chevron_right,
                color: AppColors.kTextSecondary),
            onTap: () => context.push('/settings'),
          ),
          ListTile(
            leading: const Icon(Icons.logout, color: AppColors.kAccent),
            title: const Text('Sign Out',
                style: TextStyle(color: AppColors.kAccent)),
            onTap: () async {
              await ref.read(supabaseServiceProvider).signOut();
              if (context.mounted) context.go('/auth');
            },
          ),
        ],
      ),
    );
  }
}

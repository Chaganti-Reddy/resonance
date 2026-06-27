import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/app_layout.dart';
import '../../shared/models/user_preferences.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/library_provider.dart';
import '../../shared/services/debug_logger.dart';
import '../../shared/widgets/custom_image.dart'; // for artworkCacheManager

// ─── Genre data ───────────────────────────────────────────────────────────────

const _kGenres = <(String, IconData, Color)>[
  ('Pop', Icons.auto_awesome_rounded, Color(0xFFE91E63)),
  ('Rock', Icons.electric_bolt_rounded, Color(0xFF546E7A)),
  ('Hip-Hop', Icons.headphones_rounded, Color(0xFF2E7D32)),
  ('Electronic', Icons.graphic_eq_rounded, Color(0xFFF57C00)),
  ('R&B / Soul', Icons.favorite_rounded, Color(0xFF6D4C41)),
  ('Jazz', Icons.music_note_rounded, Color(0xFF0288D1)),
  ('Classical', Icons.library_music_rounded, Color(0xFF7B1FA2)),
  ('Country', Icons.terrain_rounded, Color(0xFF5D4037)),
  ('Indie', Icons.spa_rounded, Color(0xFF2E7D32)),
  ('Metal', Icons.whatshot_rounded, Color(0xFF37474F)),
  ('Latin', Icons.celebration_rounded, Color(0xFFD32F2F)),
  ('K-Pop', Icons.stars_rounded, Color(0xFF9C27B0)),
  ('Reggae', Icons.water_drop_rounded, Color(0xFF1B5E20)),
  ('Dance', Icons.album_rounded, Color(0xFFAD1457)),
  ('Folk', Icons.eco_rounded, Color(0xFF4E342E)),
];

// ─── Country data ─────────────────────────────────────────────────────────────

const _kGenreImages = <String, String>{
  'Pop':       'https://images.unsplash.com/photo-1493225457124-a3eb161ffa5f?w=300&fit=crop&auto=format&q=75',
  'Rock':      'https://images.unsplash.com/photo-1510915361894-db8b60106cb1?w=300&fit=crop&auto=format&q=75',
  'Hip-Hop':   'https://images.unsplash.com/photo-1505740420928-5e560c06d30e?w=300&fit=crop&auto=format&q=75',
  'Electronic':'https://images.unsplash.com/photo-1470225620780-dba8ba36b745?w=300&fit=crop&auto=format&q=75',
  'R&B / Soul':'https://images.unsplash.com/photo-1516280440614-37939bbacd81?w=300&fit=crop&auto=format&q=75',
  'Jazz':      'https://images.unsplash.com/photo-1415201364774-f6f0bb35f28f?w=300&fit=crop&auto=format&q=75',
  'Classical': 'https://images.unsplash.com/photo-1520523839897-bd0b52f945a0?w=300&fit=crop&auto=format&q=75',
  'Country':   'https://images.unsplash.com/photo-1544785349-c4a5301826fd?w=300&fit=crop&auto=format&q=75',
  'Indie':     'https://images.unsplash.com/photo-1614680376573-df3480f0c6ff?w=300&fit=crop&auto=format&q=75',
  'Metal':     'https://images.unsplash.com/photo-1598387181032-a3103a2db5b3?w=300&fit=crop&auto=format&q=75',
  'Latin':     'https://images.unsplash.com/photo-1588979355313-6711a095465f?w=300&fit=crop&auto=format&q=75',
  'K-Pop':     'https://images.unsplash.com/photo-1619983081563-430220aa0be9?w=300&fit=crop&auto=format&q=75',
  'Reggae':    'https://images.unsplash.com/photo-1540039155733-5bb30b53aa14?w=300&fit=crop&auto=format&q=75',
  'Dance':     'https://images.unsplash.com/photo-1571266028243-e4733b0f0bb0?w=300&fit=crop&auto=format&q=75',
  'Folk':      'https://images.unsplash.com/photo-1484876065684-b1cf18b4b50c?w=300&fit=crop&auto=format&q=75',
};

const _kCountries = [
  ('', 'Global (no preference)'),
  ('US', 'United States'),
  ('GB', 'United Kingdom'),
  ('IN', 'India'),
  ('BR', 'Brazil'),
  ('CA', 'Canada'),
  ('AU', 'Australia'),
  ('DE', 'Germany'),
  ('FR', 'France'),
  ('JP', 'Japan'),
  ('KR', 'South Korea'),
  ('MX', 'Mexico'),
  ('ES', 'Spain'),
  ('IT', 'Italy'),
  ('NG', 'Nigeria'),
  ('ZA', 'South Africa'),
  ('AR', 'Argentina'),
  ('CO', 'Colombia'),
  ('ID', 'Indonesia'),
  ('TR', 'Turkey'),
  ('PL', 'Poland'),
  ('PK', 'Pakistan'),
  ('EG', 'Egypt'),
  ('SA', 'Saudi Arabia'),
  ('SE', 'Sweden'),
  ('NL', 'Netherlands'),
  ('PT', 'Portugal'),
];

// ─────────────────────────────────────────────────────────────────────────────

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pageCtrl = PageController();
  int _page = 0;

  final Set<String> _genres = {};
  final Set<String> _artists = {};
  final _artistCtrl = TextEditingController();

  List<(String, String)> _suggestedArtists = []; // (name, thumbnailUrl)
  List<String> _searchSuggestions = [];
  bool _loadingSuggestions = false;
  bool _canLoadMore = true;
  Timer? _suggestionDebounce;

  String? _country;

  bool _saving = false;

  // ── Navigation ─────────────────────────────────────────────────────────────

  void _next() {
    AppLogger.onboarding('page_advance: $_page → ${_page + 1}');
    if (_page == 1) {
      AppLogger.onboarding(
          'genres_confirmed: [${_genres.join(", ")}] (${_genres.length})');
      _fetchArtistSuggestions();
    }
    if (_page < 3) {
      _pageCtrl.nextPage(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic);
    }
  }

  void _prev() {
    if (_page > 0) {
      _pageCtrl.previousPage(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic);
    }
  }

  void _toggleGenre(String g) {
    final adding = !_genres.contains(g);
    setState(() => adding ? _genres.add(g) : _genres.remove(g));
    AppLogger.onboarding(
        'genre_${adding ? "add" : "remove"}: "$g"  selected=[${_genres.join(",")}]');
  }

  // ── Artist suggestions via iTunes Search API (mainstream + country-aware) ───

  List<String> _genreSeeds() {
    final base = _genres.isEmpty
        ? ['pop', 'rock', 'hip-hop', 'r&b', 'electronic']
        : _genres.take(5).map((g) => g.toLowerCase()).toList();
    return base;
  }

  Future<void> _fetchArtistSuggestions() async {
    setState(() {
      _loadingSuggestions = true;
      _suggestedArtists = [];
      _canLoadMore = true;
    });
    try {
      final api = ref.read(apiServiceProvider);
      final country = (_country == null || _country!.isEmpty) ? null : _country;
      final suggestions = await api
          .getArtistSuggestions(
            genres: _genreSeeds(),
            countryCode: country,
            limit: 50,
          )
          .timeout(const Duration(seconds: 15), onTimeout: () => []);

      final filtered = suggestions
          .where((a) => !_artists.contains(a.name))
          .toList()
        ..shuffle();

      AppLogger.onboarding(
          'artists_fetched: ${filtered.length} from iTunes'
          '  genres=[${_genreSeeds().join(",")}]'
          '  country=${(_country?.isEmpty ?? true) ? "global" : _country}'
          '  showing=${filtered.take(36).length}  canLoadMore=${filtered.length > 36}');

      if (mounted) {
        setState(() {
          _suggestedArtists = filtered.take(36).map((a) => (a.name, a.imageUrl)).toList();
          _loadingSuggestions = false;
          _canLoadMore = filtered.length > 36;
        });
      }
    } catch (e) {
      AppLogger.error('ONBD', 'artists_fetch failed', e);
      if (mounted) setState(() => _loadingSuggestions = false);
    }
  }

  Future<void> _fetchMoreArtistSuggestions() async {
    if (_loadingSuggestions || !_canLoadMore) return;
    setState(() => _loadingSuggestions = true);
    try {
      final api = ref.read(apiServiceProvider);
      final country = (_country == null || _country!.isEmpty) ? null : _country;
      final suggestions = await api
          .getArtistSuggestions(
            genres: _genreSeeds(),
            countryCode: country,
            limit: 30,
            offset: _suggestedArtists.length,
          )
          .timeout(const Duration(seconds: 15), onTimeout: () => []);

      final existing = _suggestedArtists.map((a) => a.$1).toSet()..addAll(_artists);
      final fresh = suggestions
          .where((a) => existing.add(a.name))
          .toList()
        ..shuffle();

      AppLogger.onboarding(
          'artists_load_more: +${fresh.length} new  total=${_suggestedArtists.length + fresh.length}');

      if (mounted) {
        setState(() {
          _suggestedArtists = [
            ..._suggestedArtists,
            ...fresh.take(16).map((a) => (a.name, a.imageUrl)),
          ];
          _loadingSuggestions = false;
          _canLoadMore = fresh.isNotEmpty;
        });
      }
    } catch (e) {
      AppLogger.error('ONBD', 'artists_load_more failed', e);
      if (mounted) setState(() => _loadingSuggestions = false);
    }
  }

  // ── Live search suggestions ────────────────────────────────────────────────

  void _onArtistTyped(String v) {
    _suggestionDebounce?.cancel();
    // Immediately clear so stale results don't linger
    setState(() => _searchSuggestions = []);
    if (v.trim().isEmpty) return;
    _suggestionDebounce = Timer(const Duration(milliseconds: 260), () async {
      try {
        final api = ref.read(apiServiceProvider);
        // Invidious autocomplete is ~50ms and returns actual artist/song names
        final raw = await api
            .getSearchSuggestions(v.trim())
            .timeout(const Duration(seconds: 4), onTimeout: () => []);
        if (mounted) {
          setState(() => _searchSuggestions = raw
              .where((s) => s.trim().isNotEmpty && !_artists.contains(s))
              .take(8)
              .toList());
        }
      } catch (_) {}
    });
  }

  // ── Artist management ─────────────────────────────────────────────────────

  void _addArtist(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    setState(() {
      _artists.add(trimmed);
      _searchSuggestions.clear();
      _artistCtrl.clear();
    });
    AppLogger.onboarding('artist_add (typed): "$trimmed"  total=${_artists.length}');
  }

  void _toggleArtist(String name) {
    final adding = !_artists.contains(name);
    setState(() => adding ? _artists.add(name) : _artists.remove(name));
    AppLogger.onboarding(
        'artist_${adding ? "add" : "remove"} (suggested): "$name"  total=${_artists.length}');
  }

  void _removeArtist(String name) {
    setState(() => _artists.remove(name));
    AppLogger.onboarding('artist_remove: "$name"  total=${_artists.length}');
  }

  // ── Country change ────────────────────────────────────────────────────────

  void _onCountryChanged(String? code) {
    final prev = _country;
    setState(() => _country = code?.isEmpty ?? true ? null : code);
    AppLogger.onboarding('country_changed: ${prev ?? "none"} → ${_country ?? "none"}');
    // Re-fetch artist suggestions to mix in country-specific artists
    _fetchArtistSuggestions();
  }

  // ── Finish ────────────────────────────────────────────────────────────────

  Future<void> _finish() async {
    AppLogger.onboarding(
        'COMPLETE  genres=[${_genres.join(",")}] (${_genres.length})'
        '  artists=[${_artists.take(5).join(",")}${_artists.length > 5 ? "…" : ""}] (${_artists.length})'
        '  country=${_country ?? "none"}');
    setState(() => _saving = true);
    // Write local flag first → fast, unblocks navigation
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.prefHasCompletedOnboarding, true);
    // Set country BEFORE invalidating router so homeFeedProvider builds with correct country.
    if (_country != null && _country!.isNotEmpty) {
      ref.read(userCountryProvider.notifier).set(_country);
    }
    ref.invalidate(onboardingDoneProvider); // router will see loading → skip onboarding redirect
    if (!mounted) return;
    context.go('/');
    // Save to backend in background (don't block navigation)
    try {
      final api = ref.read(apiServiceProvider);
      api.savePreferences(UserPreferences(
        likedGenres: _genres.toList(),
        likedArtists: _artists.toList(),
        onboardingDone: true,
        country: _country?.isEmpty ?? true ? null : _country,
      )).then((_) {
        // Invalidate so home/search pick up the new preferences
        ref.invalidate(preferencesProvider);
        ref.invalidate(recommendationsProvider);
      }).catchError((_) {});
    } catch (_) {}
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    _artistCtrl.dispose();
    _suggestionDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.kBackground,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.4),
                  radius: 1.2,
                  colors: [
                    AppColors.kAccent.withValues(alpha: 0.10),
                    AppColors.kBackground,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: AppLayout.onboardingMaxWidth(context),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                      child: Row(
                        children: [
                          _ProgressDots(current: _page, total: 4),
                          const Spacer(),
                          if (_page < 3)
                            TextButton(
                              onPressed: _finish,
                              child: Text('Skip',
                                  style: AppTextStyles.labelLarge
                                      .copyWith(color: AppColors.kTextTertiary)),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: PageView(
                        controller: _pageCtrl,
                        physics: const NeverScrollableScrollPhysics(),
                        onPageChanged: (i) => setState(() => _page = i),
                        children: [
                          _WelcomePage(onNext: _next),
                          _GenrePage(
                            selected: _genres,
                            onToggle: _toggleGenre,
                            onNext: _next,
                            onBack: _prev,
                          ),
                          _ArtistsPage(
                            artists: _artists,
                            suggestedWithThumbs: _suggestedArtists,
                            searchSuggestions: _searchSuggestions,
                            loadingSuggestions: _loadingSuggestions,
                            canLoadMore: _canLoadMore,
                            ctrl: _artistCtrl,
                            onTyped: _onArtistTyped,
                            onAdd: _addArtist,
                            onToggle: _toggleArtist,
                            onRemove: _removeArtist,
                            onLoadMore: _fetchMoreArtistSuggestions,
                            onNext: _next,
                            onBack: _prev,
                            country: _country,
                            onCountryChanged: _onCountryChanged,
                          ),
                          _DonePage(saving: _saving, onFinish: _finish),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Progress dots ────────────────────────────────────────────────────────────

class _ProgressDots extends StatelessWidget {
  final int current;
  final int total;
  const _ProgressDots({required this.current, required this.total});

  @override
  Widget build(BuildContext context) => Row(
        children: List.generate(
          total,
          (i) => AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.only(right: 6),
            width: i == current ? 20 : 8,
            height: 8,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              color: i == current ? AppColors.kAccent : AppColors.kSurface3,
            ),
          ),
        ),
      );
}

// ─── Page 0: Welcome ──────────────────────────────────────────────────────────

class _WelcomePage extends StatelessWidget {
  final VoidCallback onNext;
  const _WelcomePage({required this.onNext});

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(
            horizontal: AppLayout.isDesktop(context) ? 64 : 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: AppLayout.isDesktop(context) ? 120 : 96,
              height: AppLayout.isDesktop(context) ? 120 : 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.kAccent,
                boxShadow: [
                  BoxShadow(
                      color: AppColors.kAccent.withValues(alpha: 0.4),
                      blurRadius: 40,
                      offset: const Offset(0, 10)),
                ],
              ),
              child: Icon(Icons.music_note_rounded,
                  color: Colors.white,
                  size: AppLayout.isDesktop(context) ? 60 : 48),
            ),
            const SizedBox(height: 36),
            Text('Welcome to Resonance',
                style: AppTextStyles.displayLarge.copyWith(letterSpacing: -0.5),
                textAlign: TextAlign.center),
            const SizedBox(height: 14),
            Text(
              'Tell us what you love and we\'ll\nbuild your perfect soundtrack.',
              style: AppTextStyles.bodyLarge
                  .copyWith(color: AppColors.kTextSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 52),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: _PrimaryButton(label: 'Get Started', onTap: onNext),
            ),
          ],
        ),
      );
}

// ─── Page 1: Genres ───────────────────────────────────────────────────────────

class _GenrePage extends StatelessWidget {
  final Set<String> selected;
  final ValueChanged<String> onToggle;
  final VoidCallback onNext;
  final VoidCallback onBack;
  const _GenrePage({
    required this.selected,
    required this.onToggle,
    required this.onNext,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 28),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('What genres do you love?',
                    style: AppTextStyles.displayLarge
                        .copyWith(fontSize: 26, letterSpacing: -0.4)),
                const SizedBox(height: 6),
                Text('Pick as many as you like',
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: AppColors.kTextSecondary)),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: AppLayout.onboardingGenreCols(context),
                childAspectRatio: AppLayout.isDesktop(context) ? 1.0 : 0.85,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: _kGenres.length,
              itemBuilder: (_, i) {
                final (name, icon, color) = _kGenres[i];
                final sel = selected.contains(name);
                return _GenreCard(
                    name: name, icon: icon, color: color, selected: sel,
                    onTap: () => onToggle(name));
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
            child: Row(
              children: [
                _OutlineButton(label: 'Back', onTap: onBack),
                const SizedBox(width: 12),
                Expanded(
                    child: _PrimaryButton(
                        label: selected.isEmpty
                            ? 'Skip'
                            : 'Continue (${selected.length})',
                        onTap: onNext)),
              ],
            ),
          ),
        ],
      );
}

class _GenreCard extends ConsumerWidget {
  final String name;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  const _GenreCard({
    required this.name,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final providerThumb =
        ref.watch(genreThumbnailProvider('$name music')).valueOrNull ?? '';
    final thumbUrl =
        providerThumb.isNotEmpty ? providerThumb : (_kGenreImages[name] ?? '');

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? color : Colors.transparent,
            width: 2,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Fallback color background
              ColoredBox(color: color.withValues(alpha: 0.25)),
              // Album art background
              if (thumbUrl.isNotEmpty)
                CachedNetworkImage(
                  imageUrl: thumbUrl,
                  fit: BoxFit.cover,
                  cacheManager: artworkCacheManager,
                  errorWidget: (_, __, ___) => const SizedBox.shrink(),
                ),
              // Dark gradient overlay
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.82),
                    ],
                  ),
                ),
              ),
              // Genre name + icon at bottom
              Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Row(
                      children: [
                        Icon(icon, color: color, size: 13),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            name,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (selected)
                          Icon(Icons.check_circle_rounded,
                              color: color, size: 13),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Page 2: Artists ──────────────────────────────────────────────────────────

class _ArtistsPage extends StatefulWidget {
  final Set<String> artists;
  final List<(String, String)> suggestedWithThumbs;
  final List<String> searchSuggestions;
  final bool loadingSuggestions;
  final bool canLoadMore;
  final TextEditingController ctrl;
  final ValueChanged<String> onTyped;
  final ValueChanged<String> onAdd;
  final ValueChanged<String> onToggle;
  final ValueChanged<String> onRemove;
  final VoidCallback onLoadMore;
  final VoidCallback onNext;
  final VoidCallback onBack;
  final String? country;
  final ValueChanged<String?> onCountryChanged;

  const _ArtistsPage({
    required this.artists,
    required this.suggestedWithThumbs,
    required this.searchSuggestions,
    required this.loadingSuggestions,
    required this.canLoadMore,
    required this.ctrl,
    required this.onTyped,
    required this.onAdd,
    required this.onToggle,
    required this.onRemove,
    required this.onLoadMore,
    required this.onNext,
    required this.onBack,
    required this.country,
    required this.onCountryChanged,
  });

  @override
  State<_ArtistsPage> createState() => _ArtistsPageState();
}

class _ArtistsPageState extends State<_ArtistsPage> {
  final _focusNode = FocusNode();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    // Rebuild grid when search text changes (for real-time filtering)
    widget.ctrl.addListener(_onCtrlChange);
  }

  void _onCtrlChange() => setState(() {});

  @override
  void didUpdateWidget(_ArtistsPage old) {
    super.didUpdateWidget(old);
    if (old.ctrl != widget.ctrl) {
      old.ctrl.removeListener(_onCtrlChange);
      widget.ctrl.addListener(_onCtrlChange);
    }
  }

  void _onScroll() {
    final max = _scrollCtrl.position.maxScrollExtent;
    if (max <= 0) return;
    if (_scrollCtrl.position.pixels >= max * 0.75) {
      widget.onLoadMore();
    }
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _focusNode.dispose();
    widget.ctrl.removeListener(_onCtrlChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 28),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Your favourite artists',
                    style: AppTextStyles.displayLarge
                        .copyWith(fontSize: 26, letterSpacing: -0.4)),
                const SizedBox(height: 6),
                Text('Search or pick from suggestions below',
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: AppColors.kTextSecondary)),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // ── Region (optional) ─────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(
              children: [
                const Icon(Icons.language_rounded,
                    size: 16, color: AppColors.kTextTertiary),
                const SizedBox(width: 8),
                Text('Region',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: AppColors.kTextSecondary)),
                const SizedBox(width: 12),
                Expanded(
                  child: _CountrySelector(
                    selected: widget.country,
                    onChanged: widget.onCountryChanged,
                  ),
                ),
              ],
            ),
          ),

          // ── Search input + live suggestions ───────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C1C1E),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.kDivider),
                  ),
                  child: Row(
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Icon(Icons.search_rounded,
                            color: AppColors.kTextTertiary, size: 20),
                      ),
                      Expanded(
                        child: TextField(
                          controller: widget.ctrl,
                          focusNode: _focusNode,
                          onChanged: widget.onTyped,
                          onSubmitted: (v) {
                            if (v.trim().isNotEmpty) widget.onAdd(v);
                          },
                          style: AppTextStyles.bodyMedium,
                          cursorColor: AppColors.kAccent,
                          decoration: InputDecoration(
                            hintText: 'Search artist name...',
                            hintStyle: AppTextStyles.bodyMedium
                                .copyWith(color: AppColors.kTextTertiary),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                      if (widget.ctrl.text.trim().isNotEmpty)
                        GestureDetector(
                          onTap: () => widget.onAdd(widget.ctrl.text),
                          child: Container(
                            margin: const EdgeInsets.only(right: 8),
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: AppColors.kAccent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.add_rounded,
                                color: Colors.white, size: 18),
                          ),
                        ),
                    ],
                  ),
                ),
                if (widget.searchSuggestions.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    decoration: BoxDecoration(
                      color: AppColors.kSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.kDivider),
                    ),
                    child: Column(
                      children: widget.searchSuggestions
                          .map((a) => InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () {
                                  widget.onAdd(a);
                                  _focusNode.unfocus();
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 10),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.person_outline_rounded,
                                          color: AppColors.kTextTertiary,
                                          size: 16),
                                      const SizedBox(width: 10),
                                      Expanded(
                                          child: Text(a,
                                              style: AppTextStyles.bodyMedium)),
                                      const Icon(Icons.north_west_rounded,
                                          color: AppColors.kTextTertiary,
                                          size: 14),
                                    ],
                                  ),
                                ),
                              ))
                          .toList(),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          Expanded(
            child: SingleChildScrollView(
              controller: _scrollCtrl,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Selected artists
                  if (widget.artists.isNotEmpty) ...[
                    Text('YOUR PICKS',
                        style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.kTextTertiary,
                            letterSpacing: 1.0,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: widget.artists
                          .map((a) => Chip(
                                label: Text(a,
                                    style: AppTextStyles.labelSmall
                                        .copyWith(color: Colors.white)),
                                backgroundColor:
                                    AppColors.kAccent.withValues(alpha: 0.25),
                                side: BorderSide(
                                    color: AppColors.kAccent.withValues(alpha: 0.5)),
                                deleteIconColor: AppColors.kTextTertiary,
                                onDeleted: () => widget.onRemove(a),
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // Genre-based suggestions
                  Builder(builder: (ctx) {
                    final query = widget.ctrl.text.trim().toLowerCase();
                    final all = widget.suggestedWithThumbs;
                    // Filter grid in real-time when user is typing
                    final shown = query.isEmpty
                        ? all
                        : all
                            .where((a) =>
                                a.$1.toLowerCase().contains(query))
                            .toList();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              query.isNotEmpty
                                  ? 'MATCHING (${shown.length})'
                                  : widget.loadingSuggestions
                                      ? 'FINDING ARTISTS...'
                                      : 'SUGGESTED FOR YOU',
                              style: AppTextStyles.labelSmall.copyWith(
                                  color: AppColors.kTextTertiary,
                                  letterSpacing: 1.0,
                                  fontWeight: FontWeight.w600),
                            ),
                            if (widget.loadingSuggestions && query.isEmpty) ...[
                              const SizedBox(width: 8),
                              const SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 1.5,
                                      color: AppColors.kTextTertiary)),
                            ],
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (shown.isEmpty && !widget.loadingSuggestions)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              query.isNotEmpty
                                  ? 'No matches — press + to add "${ widget.ctrl.text.trim()}"'
                                  : 'Pick genres first to see suggestions',
                              style: AppTextStyles.bodySmall
                                  .copyWith(color: AppColors.kTextTertiary),
                            ),
                          )
                        else ...[
                          Wrap(
                            spacing: 14,
                            runSpacing: 18,
                            children: shown.map((item) {
                              final (name, thumb) = item;
                              final selected = widget.artists.contains(name);
                              final cardW =
                                  AppLayout.onboardingArtistCardWidth(ctx);
                              return SizedBox(
                                width: cardW,
                                child: _ArtistCard(
                                  name: name,
                                  thumb: thumb,
                                  selected: selected,
                                  size: cardW,
                                  onTap: () => widget.onToggle(name),
                                ),
                              );
                            }).toList(),
                          ),
                          if (widget.loadingSuggestions)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 20),
                              child: Center(
                                child: SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.kAccent,
                                  ),
                                ),
                              ),
                            )
                          else if (widget.canLoadMore && query.isEmpty)
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 16),
                              child: Center(
                                child: GestureDetector(
                                  onTap: widget.onLoadMore,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 20, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: AppColors.kSurface2,
                                      borderRadius:
                                          BorderRadius.circular(20),
                                      border: Border.all(
                                          color: AppColors.kDivider),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                            Icons.refresh_rounded,
                                            color:
                                                AppColors.kTextSecondary,
                                            size: 16),
                                        const SizedBox(width: 6),
                                        Text('Load more artists',
                                            style:
                                                AppTextStyles.labelLarge
                                                    .copyWith(
                                                        color: AppColors
                                                            .kTextSecondary)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else
                            const SizedBox(height: 24),
                        ],
                      ],
                    );
                  }),
                ],
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            child: Row(
              children: [
                _OutlineButton(label: 'Back', onTap: widget.onBack),
                const SizedBox(width: 12),
                Expanded(
                    child: _PrimaryButton(
                        label: widget.artists.isEmpty
                            ? 'Skip'
                            : 'Continue (${widget.artists.length})',
                        onTap: widget.onNext)),
              ],
            ),
          ),
        ],
      );
}

// ─── Artist card (suggestion) ────────────────────────────────────────────────

class _ArtistCard extends StatelessWidget {
  final String name;
  final String thumb;
  final bool selected;
  final double size;
  final VoidCallback onTap;

  const _ArtistCard({
    required this.name,
    required this.thumb,
    required this.selected,
    required this.onTap,
    this.size = 90,
  });

  @override
  Widget build(BuildContext context) {
    final circleSize = size * 0.87; // circle is 87% of card width
    final badgeSize = (circleSize * 0.28).clamp(20.0, 28.0);
    final iconSize = circleSize * 0.44;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            children: [
              Container(
                width: circleSize,
                height: circleSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.kSurface2,
                  border: selected
                      ? Border.all(color: AppColors.kAccent, width: 2.5)
                      : null,
                  image: thumb.isNotEmpty
                      ? DecorationImage(
                          image: CachedNetworkImageProvider(
                            thumb,
                            cacheManager: artworkCacheManager,
                          ),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: thumb.isEmpty
                    ? Icon(Icons.person_rounded,
                        color: AppColors.kTextTertiary, size: iconSize)
                    : null,
              ),
              if (selected)
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withValues(alpha: 0.35),
                    ),
                  ),
                ),
              Positioned(
                right: 0,
                bottom: 0,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: badgeSize,
                  height: badgeSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected
                        ? AppColors.kAccent
                        : const Color(0xFF2C2C2E),
                    border: selected
                        ? null
                        : Border.all(color: AppColors.kDivider),
                  ),
                  child: Icon(
                    selected ? Icons.check_rounded : Icons.add_rounded,
                    size: badgeSize * 0.55,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            name,
            style: AppTextStyles.labelSmall.copyWith(
              color: selected
                  ? AppColors.kTextPrimary
                  : AppColors.kTextSecondary,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ─── Page 3: Done ─────────────────────────────────────────────────────────────

class _DonePage extends StatelessWidget {
  final bool saving;
  final VoidCallback onFinish;
  const _DonePage({required this.saving, required this.onFinish});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF30D158).withValues(alpha: 0.15),
                border:
                    Border.all(color: const Color(0xFF30D158), width: 2),
              ),
              child: const Icon(Icons.check_rounded,
                  color: Color(0xFF30D158), size: 52),
            ),
            const SizedBox(height: 36),
            Text("You're all set!",
                style: AppTextStyles.displayLarge.copyWith(letterSpacing: -0.5),
                textAlign: TextAlign.center),
            const SizedBox(height: 14),
            Text(
              'Resonance will learn your taste and\nget smarter with every listen.',
              style: AppTextStyles.bodyLarge
                  .copyWith(color: AppColors.kTextSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 52),
            if (saving)
              const CircularProgressIndicator(color: AppColors.kAccent)
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: _PrimaryButton(label: 'Start Listening', onTap: onFinish),
              ),
          ],
        ),
      );
}

// ─── Shared buttons ───────────────────────────────────────────────────────────

class _PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _PrimaryButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            color: AppColors.kAccent,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                  color: AppColors.kAccent.withValues(alpha: 0.32),
                  blurRadius: 18,
                  offset: const Offset(0, 4)),
            ],
          ),
          child: Center(
            child: Text(label,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white)),
          ),
        ),
      );
}

class _OutlineButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _OutlineButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 52,
          width: 80,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.kDivider),
          ),
          child: Center(
            child: Text(label,
                style: AppTextStyles.titleSmall
                    .copyWith(color: AppColors.kTextSecondary)),
          ),
        ),
      );
}

// ─── Country selector (replaces dropdown) ────────────────────────────────────

class _CountrySelector extends StatelessWidget {
  final String? selected;
  final ValueChanged<String?> onChanged;
  const _CountrySelector({required this.selected, required this.onChanged});

  String get _label {
    if (selected == null || selected!.isEmpty) return 'Global';
    return _kCountries
        .firstWhere((c) => c.$1 == selected,
            orElse: () => const ('', 'Global'))
        .$2;
  }

  String _flag(String code) {
    if (code.isEmpty) return '🌍';
    final units = code.toUpperCase().codeUnits;
    if (units.length != 2) return '🌍';
    return String.fromCharCode(0x1F1E6 - 65 + units[0]) +
        String.fromCharCode(0x1F1E6 - 65 + units[1]);
  }

  void _showPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        expand: false,
        builder: (_, ctrl) => Container(
          decoration: const BoxDecoration(
            color: AppColors.kSurface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 36, height: 4,
                decoration: BoxDecoration(
                  color: AppColors.kSurface3,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              const Text('Your region',
                  style: AppTextStyles.titleMedium),
              const SizedBox(height: 6),
              const Divider(color: AppColors.kDivider, height: 1),
              Expanded(
                child: ListView.builder(
                  controller: ctrl,
                  itemCount: _kCountries.length,
                  itemBuilder: (_, i) {
                    final (code, name) = _kCountries[i];
                    final sel = (selected ?? '') == code;
                    return ListTile(
                      dense: true,
                      leading: Text(
                        _flag(code),
                        style: const TextStyle(fontSize: 22),
                      ),
                      title: Text(
                        name,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: sel
                              ? AppColors.kAccent
                              : AppColors.kTextPrimary,
                          fontWeight: sel
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                      trailing: sel
                          ? const Icon(Icons.check_rounded,
                              color: AppColors.kAccent, size: 18)
                          : null,
                      onTap: () {
                        onChanged(code.isEmpty ? null : code);
                        Navigator.pop(context);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _showPicker(context),
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.kSurface2,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Text(
              _flag(selected ?? ''),
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _label,
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.kTextPrimary),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.expand_more_rounded,
                color: AppColors.kTextTertiary, size: 16),
          ],
        ),
      ),
    );
  }
}

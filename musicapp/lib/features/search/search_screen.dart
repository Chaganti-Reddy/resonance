import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/app_layout.dart';
import '../../shared/models/song.dart';
import '../../shared/providers/library_provider.dart';
import '../../shared/providers/paginated_feed.dart';
import '../../shared/providers/player_provider.dart';
import '../../shared/widgets/custom_image.dart';
import '../../shared/widgets/horiz_arrow_scroll.dart';
import '../../shared/widgets/scroll_loading_footer.dart';

// ── Providers ─────────────────────────────────────────────────────────────────

final _rawQueryProvider = StateProvider<String>((ref) => '');
final _searchQueryProvider = StateProvider<String>((ref) => '');

final _recentSearchesProvider =
    StateNotifierProvider<_RecentSearchesNotifier, List<String>>(
        (ref) => _RecentSearchesNotifier());

class _RecentSearchesNotifier extends StateNotifier<List<String>> {
  static const _prefKey = 'recent_searches';
  static const _maxCount = 12;

  _RecentSearchesNotifier() : super([]) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getStringList(_prefKey) ?? [];
  }

  Future<void> add(String q) async {
    if (q.trim().isEmpty) return;
    final updated = [q, ...state.where((s) => s != q)].take(_maxCount).toList();
    state = updated;
    final prefs = await SharedPreferences.getInstance();
    prefs.setStringList(_prefKey, updated);
  }

  Future<void> remove(String q) async {
    state = state.where((s) => s != q).toList();
    final prefs = await SharedPreferences.getInstance();
    prefs.setStringList(_prefKey, state);
  }

  Future<void> clear() async {
    state = [];
    final prefs = await SharedPreferences.getInstance();
    prefs.remove(_prefKey);
  }
}

// ── Screen ────────────────────────────────────────────────────────────────────

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _ctrl = TextEditingController();
  final _focusNode = FocusNode();
  bool _focused = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() => setState(() => _focused = _focusNode.hasFocus);

  void _onTyped(String v) {
    ref.read(_rawQueryProvider.notifier).state = v;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      ref.read(_searchQueryProvider.notifier).state = v;
      ref.read(searchResultsProvider.notifier).search(v);
    });
  }

  void _submitQuery(String q) {
    final trimmed = q.trim();
    if (trimmed.isEmpty) return;
    _ctrl.text = trimmed;
    _ctrl.selection =
        TextSelection.fromPosition(TextPosition(offset: trimmed.length));
    ref.read(_rawQueryProvider.notifier).state = trimmed;
    ref.read(_searchQueryProvider.notifier).state = trimmed;
    ref.read(searchResultsProvider.notifier).search(trimmed);
    _debounce?.cancel();
    ref.read(_recentSearchesProvider.notifier).add(trimmed);
    _focusNode.unfocus();
  }

  void _clearSearch() {
    _ctrl.clear();
    ref.read(_rawQueryProvider.notifier).state = '';
    ref.read(_searchQueryProvider.notifier).state = '';
    ref.read(searchResultsProvider.notifier).search('');
    _debounce?.cancel();
    _focusNode.unfocus();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rawQuery = ref.watch(_rawQueryProvider);
    final debouncedQuery = ref.watch(_searchQueryProvider);
    final paginated = ref.watch(searchResultsProvider);
    final hp = AppLayout.hPad(context);

    final bool isPending =
        rawQuery.trim().isNotEmpty && rawQuery.trim() != debouncedQuery.trim();

    Widget body;
    if (rawQuery.trim().isEmpty) {
      body = _BrowseSection(
        key: const ValueKey('browse'),
        onCategorySelected: _submitQuery,
      );
    } else if (isPending || paginated.isLoading) {
      body = const _LoadingList(key: ValueKey('loading'));
    } else if (paginated.error != null) {
      body = Center(
        key: const ValueKey('error'),
        child: Text('Search failed',
            style: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.kTextSecondary)),
      );
    } else if (paginated.songs.isEmpty) {
      body = _EmptyState(key: const ValueKey('empty'), query: rawQuery);
    } else {
      body = _ResultsList(
          key: const ValueKey('results'), paginated: paginated);
    }

    return Scaffold(
      backgroundColor: AppColors.kBackground,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ──────────────────────────────────────────────────────
            Padding(
              padding: EdgeInsets.fromLTRB(hp, 20, hp, 0),
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: _focused
                    ? AppTextStyles.titleLarge.copyWith(
                        fontSize: 18,
                        letterSpacing: -0.3,
                        color: AppColors.kTextSecondary)
                    : AppTextStyles.displayMedium.copyWith(
                        fontSize: 30, letterSpacing: -0.5),
                child: const Text('Search'),
              ),
            ),
            const SizedBox(height: 12),
            // ── Search bar + cancel ──────────────────────────────────────────
            Padding(
              padding: EdgeInsets.symmetric(horizontal: hp),
              child: Row(
                children: [
                  Expanded(
                    child: _SearchBar(
                      ctrl: _ctrl,
                      focusNode: _focusNode,
                      onChanged: _onTyped,
                      onClear: _clearSearch,
                      onSubmitted: _submitQuery,
                      focused: _focused,
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    child: _focused
                        ? Padding(
                            padding: const EdgeInsets.only(left: 10),
                            child: GestureDetector(
                              onTap: _clearSearch,
                              child: Text(
                                'Cancel',
                                style: AppTextStyles.bodyMedium.copyWith(
                                    color: AppColors.kAccent,
                                    fontWeight: FontWeight.w500),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            // ── Body ────────────────────────────────────────────────────────
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.02),
                      end: Offset.zero,
                    ).animate(anim),
                    child: child,
                  ),
                ),
                child: body,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Search bar ────────────────────────────────────────────────────────────────

class _SearchBar extends StatefulWidget {
  final TextEditingController ctrl;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final ValueChanged<String> onSubmitted;
  final bool focused;

  const _SearchBar({
    required this.ctrl,
    required this.focusNode,
    required this.onChanged,
    required this.onClear,
    required this.onSubmitted,
    required this.focused,
  });

  @override
  State<_SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends State<_SearchBar> {
  @override
  void initState() {
    super.initState();
    widget.ctrl.addListener(() => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    final focused = widget.focused;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: 54,
      decoration: BoxDecoration(
        color: AppColors.kSurface,
        borderRadius: BorderRadius.circular(27),
        border: Border.all(
          color: focused
              ? AppColors.kAccent.withValues(alpha: 0.65)
              : AppColors.kDivider,
          width: focused ? 1.5 : 1.0,
        ),
        boxShadow: focused
            ? [
                BoxShadow(
                  color: AppColors.kAccent.withValues(alpha: 0.10),
                  blurRadius: 14,
                  spreadRadius: 0,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Icon(
              Icons.search_rounded,
              color: focused ? AppColors.kAccent : AppColors.kTextTertiary,
              size: 22,
            ),
          ),
          Expanded(
            child: TextField(
              controller: widget.ctrl,
              focusNode: widget.focusNode,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              style: AppTextStyles.bodyMedium,
              cursorColor: AppColors.kAccent,
              decoration: InputDecoration(
                hintText: 'Songs, artists, albums...',
                hintStyle: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.kTextTertiary),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
              textInputAction: TextInputAction.search,
            ),
          ),
          if (widget.ctrl.text.isNotEmpty)
            GestureDetector(
              onTap: widget.onClear,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.kTextTertiary.withValues(alpha: 0.8),
                  ),
                  child: const Icon(Icons.close_rounded,
                      size: 13, color: AppColors.kBackground),
                ),
              ),
            )
          else
            const SizedBox(width: 14),
        ],
      ),
    );
  }
}

// ── Browse + Recent (shown when query is empty) ───────────────────────────────

class _BrowseSection extends ConsumerStatefulWidget {
  final ValueChanged<String> onCategorySelected;
  const _BrowseSection({super.key, required this.onCategorySelected});

  @override
  ConsumerState<_BrowseSection> createState() => _BrowseSectionState();
}

class _BrowseSectionState extends ConsumerState<_BrowseSection> {
  late ScrollController _horizCtrl;

  @override
  void initState() {
    super.initState();
    _horizCtrl = ScrollController()..addListener(_onHorizScroll);
  }

  void _onHorizScroll() {
    final pos = _horizCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent * 0.65) {
      ref.read(homeFeedProvider.notifier).fetchMore();
    }
  }

  @override
  void dispose() {
    _horizCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hp = AppLayout.hPad(context);
    final cols = AppLayout.categoryCols(context);
    final aspect = AppLayout.categoryAspect(context);
    final feed = ref.watch(homeFeedProvider);
    final recents = ref.watch(_recentSearchesProvider);
    final cw = AppLayout.cardWidth(context) - 16;

    return CustomScrollView(
      slivers: [
        // ── Recent searches (always visible when query empty) ──────────────
        if (recents.isNotEmpty)
          SliverToBoxAdapter(
            child: _RecentSearchesList(
              recents: recents,
              hp: hp,
              onSelected: widget.onCategorySelected,
              onRemove: (q) =>
                  ref.read(_recentSearchesProvider.notifier).remove(q),
              onClear: () =>
                  ref.read(_recentSearchesProvider.notifier).clear(),
            ),
          ),

        // ── For You ────────────────────────────────────────────────────────
        SliverPadding(
          padding: EdgeInsets.fromLTRB(hp, recents.isNotEmpty ? 8 : 16, hp, 0),
          sliver: SliverToBoxAdapter(
            child: Text('For You',
                style: AppTextStyles.titleMedium
                    .copyWith(color: AppColors.kTextSecondary)),
          ),
        ),
        SliverToBoxAdapter(
          child: HorizArrowScroll(
            height: cw + 56,
            controller: _horizCtrl,
            builder: (ctrl) => Builder(
              builder: (context) {
                if (feed.isLoading) {
                  return ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.fromLTRB(hp, 12, hp, 0),
                    itemCount: 5,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (_, __) => _Skel(w: cw, h: cw, r: 12),
                  );
                }
                final songs = feed.songs;
                if (songs.isEmpty) return const SizedBox.shrink();
                return ListView.separated(
                  controller: ctrl,
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.fromLTRB(hp, 12, hp, 0),
                  itemCount: songs.length + (feed.isFetchingMore ? 1 : 0),
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (ctx, i) {
                    if (i == songs.length) {
                      return const SizedBox(
                        width: 44,
                        child: Center(
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              color: AppColors.kAccent,
                              strokeWidth: 2,
                            ),
                          ),
                        ),
                      );
                    }
                    final song = songs[i];
                    return GestureDetector(
                      onTap: () => ref.read(audioServiceProvider).playQueue(
                            songs,
                            startIndex: i,
                            apiService: ref.read(apiServiceProvider),
                          ),
                      child: _SearchSongCard(song: song, size: cw),
                    );
                  },
                );
              },
            ),
          ),
        ),

        // ── Browse categories ──────────────────────────────────────────────
        SliverPadding(
          padding: EdgeInsets.fromLTRB(hp, 20, hp, 0),
          sliver: SliverToBoxAdapter(
            child: Text('Browse categories',
                style: AppTextStyles.titleMedium
                    .copyWith(color: AppColors.kTextSecondary)),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(hp, 12, hp, 100),
          sliver: SliverGrid(
            delegate: SliverChildBuilderDelegate(
              (context, i) => _CategoryCard(
                cat: _kCats[i],
                onSelected: widget.onCategorySelected,
              ),
              childCount: _kCats.length,
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              childAspectRatio: aspect,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
          ),
        ),
      ],
    );
  }
}

// ── Recent searches list ──────────────────────────────────────────────────────

class _RecentSearchesList extends StatelessWidget {
  final List<String> recents;
  final double hp;
  final ValueChanged<String> onSelected;
  final ValueChanged<String> onRemove;
  final VoidCallback onClear;

  const _RecentSearchesList({
    required this.recents,
    required this.hp,
    required this.onSelected,
    required this.onRemove,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(hp, 4, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Recent searches',
                  style: AppTextStyles.titleSmall
                      .copyWith(color: AppColors.kTextSecondary)),
              GestureDetector(
                onTap: onClear,
                child: Text('Clear all',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: AppColors.kTextTertiary)),
              ),
            ],
          ),
        ),
        ...recents.map((q) => _RecentRow(
              query: q,
              hp: hp,
              onTap: () => onSelected(q),
              onRemove: () => onRemove(q),
            )),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: hp),
          child: const Divider(
              height: 1, color: AppColors.kDivider, thickness: 0.5),
        ),
        const SizedBox(height: 4),
      ],
    );
  }
}

class _RecentRow extends StatelessWidget {
  final String query;
  final double hp;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _RecentRow({
    required this.query,
    required this.hp,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: hp, vertical: 11),
        child: Row(
          children: [
            const Icon(Icons.history_rounded,
                size: 18, color: AppColors.kTextTertiary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(query,
                  style: AppTextStyles.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ),
            GestureDetector(
              onTap: onRemove,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Icon(Icons.north_west_rounded,
                    size: 16,
                    color: AppColors.kTextTertiary.withValues(alpha: 0.6)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Browse categories data ────────────────────────────────────────────────────

class _BrowseCategory {
  final String label;
  final String query;
  final Color color;
  final String imageUrl;
  const _BrowseCategory(this.label, this.query, this.color, this.imageUrl);
}

const _kCats = [
  _BrowseCategory('New Music', 'new music 2025', Color(0xFF7B1FA2),
      'https://images.unsplash.com/photo-1493225457124-a3eb161ffa5f?w=400&h=220&fit=crop&auto=format&q=75'),
  _BrowseCategory('Hot Right Now', 'trending hits', Color(0xFFD32F2F),
      'https://images.unsplash.com/photo-1516280440614-37939bbacd81?w=400&h=220&fit=crop&auto=format&q=75'),
  _BrowseCategory('Chill Vibes', 'chill relaxing music', Color(0xFF0288D1),
      'https://images.unsplash.com/photo-1505740420928-5e560c06d30e?w=400&h=220&fit=crop&auto=format&q=75'),
  _BrowseCategory('Hip-Hop', 'hip hop rap hits', Color(0xFF388E3C),
      'https://images.unsplash.com/photo-1470225620780-dba8ba36b745?w=400&h=220&fit=crop&auto=format&q=75'),
  _BrowseCategory('Electronic', 'electronic edm music', Color(0xFFF57C00),
      'https://images.unsplash.com/photo-1415201364774-f6f0bb35f28f?w=400&h=220&fit=crop&auto=format&q=75'),
  _BrowseCategory('Rock', 'rock classic hits', Color(0xFF455A64),
      'https://images.unsplash.com/photo-1510915361894-db8b60106cb1?w=400&h=220&fit=crop&auto=format&q=75'),
  _BrowseCategory('Pop', 'pop music hits', Color(0xFFE91E63),
      'https://images.unsplash.com/photo-1520523839897-bd0b52f945a0?w=400&h=220&fit=crop&auto=format&q=75'),
  _BrowseCategory('R&B', 'rnb soul music', Color(0xFF5D4037),
      'https://images.unsplash.com/photo-1614680376573-df3480f0c6ff?w=400&h=220&fit=crop&auto=format&q=75'),
];

class _CategoryCard extends ConsumerWidget {
  final _BrowseCategory cat;
  final ValueChanged<String> onSelected;
  const _CategoryCard({required this.cat, required this.onSelected});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dynamicThumb = ref.watch(genreThumbnailProvider(cat.query));
    final imageUrl = dynamicThumb
            .whenData((u) => u.isNotEmpty ? u : cat.imageUrl)
            .valueOrNull ??
        cat.imageUrl;

    return GestureDetector(
      onTap: () => onSelected(cat.query),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: cat.color.withValues(alpha: 0.4),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomImage(url: imageUrl, fit: BoxFit.cover),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      Colors.black.withValues(alpha: 0.1),
                      Colors.black.withValues(alpha: 0.6),
                    ],
                  ),
                ),
              ),
              Container(color: cat.color.withValues(alpha: 0.3)),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                    child: Container(
                      decoration: BoxDecoration(
                        color: cat.color.withValues(alpha: 0.35),
                        border: Border(
                          top: BorderSide(
                              color: Colors.white.withValues(alpha: 0.12),
                              width: 0.5),
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      child: Text(
                        cat.label,
                        style: AppTextStyles.titleSmall.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          shadows: [
                            Shadow(
                              color: Colors.black.withValues(alpha: 0.4),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Results list ──────────────────────────────────────────────────────────────

class _ResultsList extends ConsumerStatefulWidget {
  final PaginatedSongs paginated;
  const _ResultsList({super.key, required this.paginated});

  @override
  ConsumerState<_ResultsList> createState() => _ResultsListState();
}

class _ResultsListState extends ConsumerState<_ResultsList> {
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    final max = _scrollCtrl.position.maxScrollExtent;
    if (max <= 0) return;
    if (_scrollCtrl.position.pixels >= max * 0.65) {
      ref.read(searchResultsProvider.notifier).fetchMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final songs = widget.paginated.songs;
    final isFetchingMore = widget.paginated.isFetchingMore;

    return ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.only(bottom: 100),
      itemCount: songs.length + (isFetchingMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == songs.length) {
          return ScrollLoadingFooter(
            isFetchingMore: isFetchingMore,
            hasMore: widget.paginated.hasMore,
          );
        }
        final song = songs[i];
        return _ResultTile(
          song: song,
          onTap: () {
            ref.read(_recentSearchesProvider.notifier).add(song.title);
            ref.read(audioServiceProvider).playQueue(
                  songs,
                  startIndex: i,
                  apiService: ref.read(apiServiceProvider),
                );
          },
        );
      },
    );
  }
}

class _ResultTile extends StatelessWidget {
  final Song song;
  final VoidCallback onTap;
  const _ResultTile({required this.song, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: CustomImage(
          url: song.thumbnailUrl.isNotEmpty ? song.thumbnailUrl : null,
          width: 52,
          height: 52,
        ),
      ),
      title: Text(song.title,
          style: AppTextStyles.titleSmall,
          maxLines: 1,
          overflow: TextOverflow.ellipsis),
      subtitle: Text(song.artist,
          style: AppTextStyles.labelSmall
              .copyWith(color: AppColors.kTextSecondary),
          maxLines: 1,
          overflow: TextOverflow.ellipsis),
      trailing: const Icon(Icons.more_vert_rounded,
          color: AppColors.kTextTertiary, size: 20),
      onTap: onTap,
    );
  }
}

// ── Empty / loading states ────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final String query;
  const _EmptyState({super.key, required this.query});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.search_off_rounded,
              size: 64, color: AppColors.kTextTertiary),
          const SizedBox(height: 16),
          Text('No results for "$query"',
              style: AppTextStyles.titleMedium
                  .copyWith(color: AppColors.kTextSecondary)),
          const SizedBox(height: 8),
          Text('Try different keywords',
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.kTextTertiary)),
        ],
      ),
    );
  }
}

class _LoadingList extends StatelessWidget {
  const _LoadingList({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: 8,
      itemBuilder: (_, __) => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            _Skel(w: 52, h: 52, r: 8),
            SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Skel(w: 180, h: 13),
                SizedBox(height: 6),
                _Skel(w: 120, h: 11),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Skel extends StatelessWidget {
  final double w, h;
  final double r;
  const _Skel({required this.w, required this.h, this.r = 6});

  @override
  Widget build(BuildContext context) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: AppColors.kSurface2,
          borderRadius: BorderRadius.circular(r),
        ),
      );
}

// ── Search song card (For You horizontal list) ────────────────────────────────

class _SearchSongCard extends StatelessWidget {
  final Song song;
  final double size;
  const _SearchSongCard({required this.song, this.size = 120});

  @override
  Widget build(BuildContext context) {
    final thumb = song.thumbnailUrl.isNotEmpty ? song.thumbnailUrl : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: AppColors.kSurface2,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          clipBehavior: Clip.hardEdge,
          child: thumb != null
              ? CustomImage(url: thumb, width: size, height: size)
              : const Icon(Icons.music_note_rounded,
                  color: AppColors.kTextTertiary, size: 36),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: size,
          child: Text(song.title,
              style:
                  AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ),
        SizedBox(
          width: size,
          child: Text(song.artist,
              style: AppTextStyles.labelSmall
                  .copyWith(color: AppColors.kTextSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}

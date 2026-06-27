import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/models/podcast.dart';
import '../../shared/providers/library_provider.dart';
import '../../core/utils/app_layout.dart';
import '../../shared/widgets/glass_widgets.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../shared/widgets/custom_image.dart';

final _podcastSubscriptionsProvider =
    FutureProvider.autoDispose<List<Podcast>>((ref) async {
  final api = ref.watch(apiServiceProvider);
  return api.getPodcastSubscriptions();
});

final _podcastSearchQueryProvider = StateProvider<String>((ref) => '');

final _podcastSearchProvider =
    FutureProvider.autoDispose<List<Podcast>>((ref) async {
  final query = ref.watch(_podcastSearchQueryProvider);
  if (query.trim().isEmpty) return [];
  final api = ref.watch(apiServiceProvider);
  return api.searchPodcasts(query.trim());
});

class PodcastsScreen extends ConsumerStatefulWidget {
  const PodcastsScreen({super.key});

  @override
  ConsumerState<PodcastsScreen> createState() => _PodcastsScreenState();
}

class _PodcastsScreenState extends ConsumerState<PodcastsScreen> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final subscriptions = ref.watch(_podcastSubscriptionsProvider);
    final searchQuery = ref.watch(_podcastSearchQueryProvider);
    final searchResults = ref.watch(_podcastSearchProvider);

    return Scaffold(
      backgroundColor: AppColors.kBackground,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(AppLayout.hPad(context), AppLayout.topPad(context), AppLayout.hPad(context), 16),
              child: Text('Podcasts',
                  style: AppTextStyles.displayMedium
                      .copyWith(fontSize: 30, letterSpacing: -0.5)),
            ),
          ),
          // Search bar
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: AppLayout.hPad(context)),
              child: Container(
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.kSurface,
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
                        controller: _ctrl,
                        style: AppTextStyles.bodyMedium,
                        cursorColor: AppColors.kAccent,
                        decoration: InputDecoration(
                          hintText: 'Search podcasts...',
                          hintStyle: AppTextStyles.bodyMedium
                              .copyWith(color: AppColors.kTextTertiary),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                        onChanged: (v) => ref
                            .read(_podcastSearchQueryProvider.notifier)
                            .state = v,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
          // Search results or subscriptions
          if (searchQuery.trim().isNotEmpty)
            _buildSearchResults(searchResults)
          else
            _buildSubscriptions(subscriptions),
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }

  Widget _buildSearchResults(AsyncValue<List<Podcast>> results) {
    return results.when(
      loading: () => const SliverToBoxAdapter(
        child: Center(
            child: Padding(
          padding: EdgeInsets.all(40),
          child: CircularProgressIndicator(color: AppColors.kAccent),
        )),
      ),
      error: (_, __) => SliverToBoxAdapter(
        child: Center(
          child: Text('Search failed',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.kTextSecondary)),
        ),
      ),
      data: (podcasts) {
        if (podcasts.isEmpty) {
          return SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.search_off_rounded,
                        size: 56, color: AppColors.kTextTertiary),
                    const SizedBox(height: 12),
                    Text('No podcasts found',
                        style: AppTextStyles.titleMedium
                            .copyWith(color: AppColors.kTextSecondary)),
                  ],
                ),
              ),
            ),
          );
        }
        return SliverList.builder(
          itemCount: podcasts.length,
          itemBuilder: (context, i) => _PodcastTile(podcast: podcasts[i]),
        );
      },
    );
  }

  Widget _buildSubscriptions(AsyncValue<List<Podcast>> subs) {
    return subs.when(
      loading: () => SliverList.builder(
        itemCount: 5,
        itemBuilder: (_, __) => _PodcastSkeleton(),
      ),
      error: (_, __) => SliverToBoxAdapter(
        child: Center(
          child: Text('Could not load subscriptions',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.kTextSecondary)),
        ),
      ),
      data: (podcasts) {
        if (podcasts.isEmpty) {
          return SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.podcasts_rounded,
                        size: 72, color: AppColors.kTextTertiary),
                    const SizedBox(height: 16),
                    Text('No subscriptions',
                        style: AppTextStyles.titleMedium
                            .copyWith(color: AppColors.kTextSecondary)),
                    const SizedBox(height: 8),
                    Text(
                        'Search for podcasts above to subscribe',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.kTextTertiary)),
                  ],
                ),
              ),
            ),
          );
        }
        return SliverList.builder(
          itemCount: podcasts.length,
          itemBuilder: (context, i) => _PodcastTile(podcast: podcasts[i]),
        );
      },
    );
  }
}

class _PodcastTile extends ConsumerWidget {
  final Podcast podcast;
  const _PodcastTile({required this.podcast});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final thumb = podcast.thumbnailUrl?.isNotEmpty == true
        ? podcast.thumbnailUrl
        : null;
    final encodedUrl = Uri.encodeComponent(podcast.rssUrl);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: AppColors.kSurface2),
        clipBehavior: Clip.hardEdge,
        child: thumb != null
            ? CachedNetworkImage(
                imageUrl: thumb,
                fit: BoxFit.cover,
                cacheManager: artworkCacheManager,
                errorWidget: (_, __, ___) => const Icon(
                    Icons.podcasts_rounded,
                    color: AppColors.kTextTertiary))
            : const Icon(Icons.podcasts_rounded,
                color: AppColors.kTextTertiary, size: 30),
      ),
      title: Text(podcast.title,
          style: AppTextStyles.titleSmall,
          maxLines: 1,
          overflow: TextOverflow.ellipsis),
      subtitle: Text(podcast.author,
          style: AppTextStyles.labelSmall
              .copyWith(color: AppColors.kTextSecondary),
          maxLines: 1,
          overflow: TextOverflow.ellipsis),
      trailing: IconButton(
        icon: const Icon(Icons.more_vert_rounded,
            color: AppColors.kTextTertiary, size: 20),
        onPressed: () => _showMenu(context, ref, podcast),
      ),
      onTap: () => context.push('/podcasts/$encodedUrl'),
    );
  }

  void _showMenu(BuildContext context, WidgetRef ref, Podcast podcast) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => GlassSheet(child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                  color: AppColors.kDivider,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.unsubscribe_rounded,
                  color: Colors.redAccent),
              title: Text('Unsubscribe',
                  style: AppTextStyles.titleSmall
                      .copyWith(color: Colors.redAccent)),
              onTap: () async {
                Navigator.pop(context);
                await ref
                    .read(apiServiceProvider)
                    .unsubscribePodcast(podcast.rssUrl);
                ref.invalidate(_podcastSubscriptionsProvider);
              },
            ),
          ],
        ),
      ),
    ),
    );
  }
}

class _PodcastSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: AppColors.kSurface2),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                  width: 160,
                  height: 13,
                  decoration: BoxDecoration(
                      color: AppColors.kSurface2,
                      borderRadius: BorderRadius.circular(6))),
              const SizedBox(height: 6),
              Container(
                  width: 100,
                  height: 11,
                  decoration: BoxDecoration(
                      color: AppColors.kSurface2,
                      borderRadius: BorderRadius.circular(6))),
            ],
          ),
        ],
      ),
    );
  }
}

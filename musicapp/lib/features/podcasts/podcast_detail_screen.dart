import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/podcast_episode.dart';
import '../../shared/providers/library_provider.dart';
import '../../shared/widgets/loading_skeleton.dart';
import '../../core/utils/app_layout.dart';

final _podcastEpisodesProvider =
    FutureProvider.family<List<PodcastEpisode>, String>((ref, rssUrl) async {
  final api = ref.watch(apiServiceProvider);
  return api.getPodcastEpisodes(rssUrl);
});

class PodcastDetailScreen extends ConsumerWidget {
  final String rssUrl;

  const PodcastDetailScreen({super.key, required this.rssUrl});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final decodedUrl = Uri.decodeComponent(rssUrl);
    final episodesAsync = ref.watch(_podcastEpisodesProvider(decodedUrl));

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 200,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(decodedUrl, style: AppTextStyles.bodySmall,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              background: Container(color: AppColors.kSurface2),
            ),
          ),
          episodesAsync.when(
            loading: () => SliverToBoxAdapter(
              child: LoadingSkeleton.songList(6),
            ),
            error: (e, _) => SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppLayout.hPad(context), vertical: 24),
                  child: Text('Could not load episodes.',
                      style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.kTextSecondary)),
                ),
              ),
            ),
            data: (episodes) {
              if (episodes.isEmpty) {
                return SliverToBoxAdapter(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: AppLayout.hPad(context), vertical: 32),
                      child: Text('No episodes found.',
                          style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.kTextSecondary)),
                    ),
                  ),
                );
              }
              return SliverList.builder(
                itemCount: episodes.length,
                itemBuilder: (_, i) =>
                    _EpisodeTile(episode: episodes[i]),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _EpisodeTile extends StatelessWidget {
  final PodcastEpisode episode;
  const _EpisodeTile({required this.episode});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(episode.title,
          style: AppTextStyles.titleSmall,
          maxLines: 2,
          overflow: TextOverflow.ellipsis),
      subtitle: Row(
        children: [
          Text(formatDate(episode.pubDate),
              style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.kTextSecondary)),
          const SizedBox(width: 8),
          Text('·',
              style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.kTextTertiary)),
          const SizedBox(width: 8),
          Text(formatDuration(episode.duration),
              style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.kTextSecondary)),
          if (episode.completed)
            const Padding(
              padding: EdgeInsets.only(left: 8),
              child: Icon(Icons.check_circle,
                  size: 14, color: AppColors.kSuccess),
            ),
        ],
      ),
      trailing: episode.progressFraction > 0 && !episode.completed
          ? SizedBox(
              width: 36,
              height: 36,
              child: CircularProgressIndicator(
                value: episode.progressFraction,
                backgroundColor: AppColors.kSurface3,
                color: AppColors.kAccent,
                strokeWidth: 3,
              ),
            )
          : IconButton(
              icon: const Icon(Icons.play_circle_outline,
                  color: AppColors.kAccent, size: 32),
              onPressed: () {},
            ),
    );
  }
}

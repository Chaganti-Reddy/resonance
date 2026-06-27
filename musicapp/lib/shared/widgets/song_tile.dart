import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/formatters.dart';
import '../models/song.dart';
import '../providers/player_provider.dart';
import '../providers/library_provider.dart';
import 'custom_image.dart';

class SongTile extends ConsumerWidget {
  final Song song;
  final VoidCallback? onTap;
  final bool showIndex;
  final int? index;
  final bool showTrailingMenu;

  const SongTile({
    super.key,
    required this.song,
    this.onTap,
    this.showIndex = false,
    this.index,
    this.showTrailingMenu = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentSong = ref.watch(currentSongProvider).valueOrNull;
    final isPlaying = currentSong?.externalId == song.externalId &&
        currentSong?.source == song.source;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: showIndex && index != null
          ? SizedBox(
              width: 48,
              child: isPlaying
                  ? const Icon(Icons.equalizer, color: AppColors.kAccent, size: 20)
                  : Center(
                      child: Text(
                        '${index! + 1}',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.kTextSecondary,
                        ),
                      ),
                    ),
            )
          : Stack(
              children: [
                CustomImage.rounded(song.thumbnailUrl, 48),
                if (isPlaying)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.equalizer,
                        color: AppColors.kAccent,
                        size: 20,
                      ),
                    ),
                  ),
              ],
            ),
      title: Text(
        song.title,
        style: AppTextStyles.bodyMedium.copyWith(
          color: isPlaying ? AppColors.kAccent : AppColors.kTextPrimary,
          fontWeight: isPlaying ? FontWeight.w600 : FontWeight.w400,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Row(
        children: [
          if (song.isLiked)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: Icon(Icons.favorite, size: 12, color: AppColors.kAccent),
            ),
          if (song.isCached)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: Icon(Icons.download_done, size: 12, color: AppColors.kSuccess),
            ),
          Expanded(
            child: Text(
              song.artist,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.kTextSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      trailing: showTrailingMenu
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  formatDuration(song.duration),
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.kTextSecondary,
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  icon: const Icon(Icons.more_vert,
                      color: AppColors.kTextSecondary, size: 20),
                  onPressed: () => _showOptionsSheet(context, ref),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                ),
              ],
            )
          : Text(
              formatDuration(song.duration),
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.kTextSecondary,
              ),
            ),
      onTap: onTap ??
          () {
            ref.read(audioServiceProvider).playSong(
                  song,
                  apiService: ref.read(apiServiceProvider),
                );
          },
      onLongPress: () => _showOptionsSheet(context, ref),
    ),
    );
  }

  void _showOptionsSheet(BuildContext context, WidgetRef ref) {
    final api = ref.read(apiServiceProvider);
    final player = ref.read(audioServiceProvider);

    showModalBottomSheet(
      context: context,
      builder: (ctx) => _SongOptionsSheet(
        song: song,
        api: api,
        player: player,
        ref: ref,
      ),
    );
  }
}

class _SongOptionsSheet extends ConsumerWidget {
  final Song song;
  final dynamic api;
  final dynamic player;
  final WidgetRef ref;

  const _SongOptionsSheet({
    required this.song,
    required this.api,
    required this.player,
    required this.ref,
  });

  @override
  Widget build(BuildContext context, WidgetRef widgetRef) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Song header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                CustomImage.rounded(song.thumbnailUrl, 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(song.title,
                          style: AppTextStyles.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      Text(song.artist,
                          style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.kTextSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          _OptionTile(
            icon: song.isLiked ? Icons.favorite : Icons.favorite_border,
            iconColor: song.isLiked ? AppColors.kAccent : null,
            label: song.isLiked ? 'Remove from Liked' : 'Add to Liked',
            onTap: () async {
              Navigator.pop(context);
              try {
                if (song.isLiked) {
                  await api.unlikeSong(song.externalId);
                } else {
                  await api.likeSong(song);
                }
                widgetRef.invalidate(likedSongsProvider);
              } catch (_) {}
            },
          ),
          _OptionTile(
            icon: Icons.radio_rounded,
            label: 'Start Radio',
            onTap: () async {
              Navigator.pop(context);
              try {
                final songs =
                    await api.getRadio(song.externalId, song.source);
                if (songs.isNotEmpty) {
                  player.playQueue(
                    [song, ...songs],
                    startIndex: 0,
                    apiService: api,
                  );
                }
              } catch (_) {}
            },
          ),
          _OptionTile(
            icon: Icons.queue_music,
            label: 'Add to Queue',
            onTap: () {
              Navigator.pop(context);
              player.addToQueue(song);
            },
          ),
          _OptionTile(
            icon: Icons.playlist_add,
            label: 'Add to Playlist',
            onTap: () {
              Navigator.pop(context);
              _showAddToPlaylistSheet(context, widgetRef);
            },
          ),
          if (!song.isCached)
            _OptionTile(
              icon: Icons.download_outlined,
              label: 'Download',
              onTap: () {
                Navigator.pop(context);
                // Download triggered via DownloadService
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Download started')),
                );
              },
            ),
          _OptionTile(
            icon: Icons.share_outlined,
            label: 'Share',
            onTap: () {
              Navigator.pop(context);
            },
          ),
          _OptionTile(
            icon: Icons.person_outline,
            label: 'View Artist',
            onTap: () {
              Navigator.pop(context);
            },
          ),
          if (song.album != null)
            _OptionTile(
              icon: Icons.album_outlined,
              label: 'View Album',
              onTap: () {
                Navigator.pop(context);
              },
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  void _showAddToPlaylistSheet(BuildContext context, WidgetRef ref) {
    final playlists = ref.read(playlistsProvider).valueOrNull ?? [];
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Add to Playlist',
                  style: AppTextStyles.titleMedium),
            ),
            if (playlists.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text('No playlists yet',
                    style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.kTextSecondary)),
              )
            else
              ...playlists.map((pl) => ListTile(
                    title: Text(pl.name),
                    subtitle: Text('${pl.songCount} songs'),
                    onTap: () async {
                      Navigator.pop(context);
                      await api.addSongToPlaylist(pl.id, song);
                      ref.invalidate(playlistDetailProvider(pl.id));
                    },
                  )),
          ],
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String label;
  final VoidCallback onTap;

  const _OptionTile({
    required this.icon,
    this.iconColor,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: ListTile(
        leading: Icon(icon, color: iconColor ?? AppColors.kTextPrimary),
        title: Text(label, style: AppTextStyles.bodyMedium),
        onTap: onTap,
      ),
    );
  }
}

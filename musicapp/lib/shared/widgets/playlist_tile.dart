import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../models/playlist.dart';
import 'custom_image.dart';

class PlaylistTile extends StatelessWidget {
  final Playlist playlist;
  final VoidCallback? onTap;

  const PlaylistTile({
    super.key,
    required this.playlist,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: playlist.thumbnailUrl != null
          ? CustomImage.rounded(playlist.thumbnailUrl, 52, radius: 8)
          : Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.kSurface2,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.queue_music, color: AppColors.kAccent),
            ),
      title: Text(
        playlist.name,
        style: AppTextStyles.titleSmall,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Row(
        children: [
          if (playlist.isCollaborative)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: Icon(Icons.people_outline, size: 13, color: AppColors.kTextSecondary),
            ),
          if (playlist.isPublic)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: Icon(Icons.public, size: 13, color: AppColors.kTextSecondary),
            ),
          Text(
            '${playlist.songCount} songs',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.kTextSecondary,
            ),
          ),
        ],
      ),
      trailing: const Icon(Icons.chevron_right, color: AppColors.kTextSecondary),
      onTap: onTap,
    );
  }
}

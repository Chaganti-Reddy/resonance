import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../models/artist.dart';
import 'custom_image.dart';

class ArtistTile extends StatelessWidget {
  final Artist artist;
  final VoidCallback? onTap;

  const ArtistTile({
    super.key,
    required this.artist,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: CustomImage.circle(artist.thumbnailUrl, 52),
      title: Text(
        artist.name,
        style: AppTextStyles.titleSmall,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${artist.topSongs.length} songs',
        style: AppTextStyles.bodySmall.copyWith(
          color: AppColors.kTextSecondary,
        ),
      ),
      trailing: const Icon(Icons.chevron_right, color: AppColors.kTextSecondary),
      onTap: onTap,
    );
  }
}

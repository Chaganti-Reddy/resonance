import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:shimmer/shimmer.dart';
import '../../core/theme/app_colors.dart';

/// Artwork cache: 2 000 images, 30-day TTL — album art never changes.
/// Exposed so the settings screen can call [artworkCacheManager.emptyCache()].
final artworkCacheManager = CacheManager(
  Config(
    'resonance_artwork',
    stalePeriod: const Duration(days: 30),
    maxNrOfCacheObjects: 2000,
    repo: JsonCacheInfoRepository(databaseName: 'resonance_artwork'),
    fileService: HttpFileService(),
  ),
);

class CustomImage extends StatelessWidget {
  final String? url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const CustomImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  /// Convenience factory: square with uniform border radius
  factory CustomImage.rounded(String? url, double size, {double radius = 8}) {
    return CustomImage(
      url: url,
      width: size,
      height: size,
      borderRadius: BorderRadius.circular(radius),
    );
  }

  /// Circular avatar variant
  factory CustomImage.circle(String? url, double size) {
    return CustomImage(
      url: url,
      width: size,
      height: size,
      borderRadius: BorderRadius.circular(size / 2),
    );
  }

  @override
  Widget build(BuildContext context) {
    final child = _buildImage();
    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: child);
    }
    return child;
  }

  Widget _buildImage() {
    if (url == null || url!.isEmpty) {
      return _placeholder();
    }
    return CachedNetworkImage(
      imageUrl: url!,
      cacheManager: artworkCacheManager,
      width: width,
      height: height,
      fit: fit,
      memCacheWidth: width?.toInt(),
      memCacheHeight: height?.toInt(),
      placeholder: (context, url) => _shimmerPlaceholder(),
      errorWidget: (context, url, error) => _errorWidget(),
    );
  }

  Widget _shimmerPlaceholder() {
    return Shimmer.fromColors(
      baseColor: AppColors.kSurface2,
      highlightColor: AppColors.kSurface3,
      child: Container(
        width: width,
        height: height,
        color: AppColors.kSurface2,
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      width: width,
      height: height,
      color: AppColors.kSurface2,
      child: const Icon(
        Icons.music_note,
        color: AppColors.kTextTertiary,
      ),
    );
  }

  Widget _errorWidget() {
    return Container(
      width: width,
      height: height,
      color: AppColors.kSurface2,
      child: const Icon(
        Icons.music_note,
        color: AppColors.kTextTertiary,
      ),
    );
  }
}

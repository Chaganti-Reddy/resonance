import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../../core/theme/app_colors.dart';

class LoadingSkeleton extends StatelessWidget {
  final Widget child;

  const LoadingSkeleton({super.key, required this.child});

  /// A list of fake song tiles
  factory LoadingSkeleton.songList(int count) {
    return LoadingSkeleton(
      child: Column(
        children: List.generate(
          count,
          (_) => const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                _SkeletonBox(width: 48, height: 48, borderRadius: 8),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SkeletonBox(width: double.infinity, height: 14),
                      SizedBox(height: 6),
                      _SkeletonBox(width: 120, height: 12),
                    ],
                  ),
                ),
                SizedBox(width: 12),
                _SkeletonBox(width: 36, height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A grid of fake cards
  factory LoadingSkeleton.grid(int count, {int crossAxisCount = 2}) {
    return LoadingSkeleton(
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.85,
        ),
        itemCount: count,
        itemBuilder: (_, __) => const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _SkeletonBox(width: double.infinity, height: double.infinity, borderRadius: 12)),
            SizedBox(height: 8),
            _SkeletonBox(width: double.infinity, height: 14),
            SizedBox(height: 4),
            _SkeletonBox(width: 80, height: 12),
          ],
        ),
      ),
    );
  }

  /// Generic text/line placeholder
  factory LoadingSkeleton.text(double width, double height) {
    return LoadingSkeleton(
      child: _SkeletonBox(width: width, height: height),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.kSurface2,
      highlightColor: AppColors.kSurface3,
      child: child,
    );
  }
}

class _SkeletonBox extends StatelessWidget {
  final double width;
  final double height;
  final double borderRadius;

  const _SkeletonBox({
    required this.width,
    required this.height,
    this.borderRadius = 4,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width == double.infinity ? null : width,
      height: height == double.infinity ? null : height,
      decoration: BoxDecoration(
        color: AppColors.kSurface2,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}

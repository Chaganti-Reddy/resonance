import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// Bottom-of-list indicator. Shows spinner while fetching more, divider+label
/// when list is fully loaded, nothing otherwise.
class ScrollLoadingFooter extends StatelessWidget {
  final bool isFetchingMore;
  final bool hasMore;
  final EdgeInsetsGeometry padding;

  const ScrollLoadingFooter({
    super.key,
    required this.isFetchingMore,
    required this.hasMore,
    this.padding = const EdgeInsets.symmetric(vertical: 20),
  });

  @override
  Widget build(BuildContext context) {
    if (isFetchingMore) {
      return Padding(
        padding: padding,
        child: const Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              color: AppColors.kAccent,
              strokeWidth: 2,
            ),
          ),
        ),
      );
    }
    if (!hasMore) {
      return Padding(
        padding: padding,
        child: Row(
          children: [
            const Expanded(
              child: Divider(color: AppColors.kDivider, thickness: 0.5),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'All caught up',
                style: AppTextStyles.labelSmall
                    .copyWith(color: AppColors.kTextTertiary),
              ),
            ),
            const Expanded(
              child: Divider(color: AppColors.kDivider, thickness: 0.5),
            ),
          ],
        ),
      );
    }
    return const SizedBox(height: 8);
  }
}

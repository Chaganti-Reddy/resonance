import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/models/user_profile.dart';
import '../../shared/providers/library_provider.dart';
import '../../core/utils/app_layout.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../shared/widgets/custom_image.dart';

final _userProfileProvider =
    FutureProvider.autoDispose.family<UserProfile, String>((ref, userId) async {
  // Search for user by ID via friends list
  final friends = await ref.watch(apiServiceProvider).getFriends();
  return friends.firstWhere(
    (u) => u.id == userId,
    orElse: () => UserProfile(
      id: userId,
      username: null,
      displayName: 'Unknown User',
      avatarUrl: null,
    ),
  );
});

class UserProfileScreen extends ConsumerWidget {
  final String userId;
  const UserProfileScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(_userProfileProvider(userId));

    return Scaffold(
      backgroundColor: AppColors.kBackground,
      body: profileAsync.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.kAccent)),
        error: (_, __) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.person_off_rounded,
                  size: 64, color: AppColors.kTextTertiary),
              const SizedBox(height: 16),
              Text('Profile not found',
                  style: AppTextStyles.titleMedium
                      .copyWith(color: AppColors.kTextSecondary)),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('Go back',
                    style: AppTextStyles.labelLarge
                        .copyWith(color: AppColors.kAccent)),
              ),
            ],
          ),
        ),
        data: (user) => CustomScrollView(
          slivers: [
            _ProfileHeader(user: user),
            _ProfileStats(user: user),
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final UserProfile user;
  const _ProfileHeader({required this.user});

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 240,
      pinned: true,
      backgroundColor: AppColors.kBackground,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        onPressed: () => Navigator.of(context).pop(),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.more_vert_rounded),
          onPressed: () {},
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF1A1A2E), AppColors.kBackground],
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 60),
              // Avatar
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.kSurface2,
                  border: Border.all(color: AppColors.kDivider, width: 2),
                ),
                clipBehavior: Clip.hardEdge,
                child: user.avatarUrl?.isNotEmpty == true
                    ? CachedNetworkImage(
                        imageUrl: user.avatarUrl!,
                        fit: BoxFit.cover,
                        cacheManager: artworkCacheManager,
                        errorWidget: (_, __, ___) => _avatarFallback(user))
                    : _avatarFallback(user),
              ),
              const SizedBox(height: 12),
              Text(user.effectiveName,
                  style: AppTextStyles.titleLarge.copyWith(
                      fontSize: 22, letterSpacing: -0.3)),
              if (user.username != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('@${user.username}',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.kTextSecondary)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _avatarFallback(UserProfile user) {
    final letter = user.effectiveName.isNotEmpty
        ? user.effectiveName[0].toUpperCase()
        : '?';
    return Center(
        child: Text(letter,
            style: AppTextStyles.displayMedium.copyWith(fontSize: 36)));
  }
}

class _ProfileStats extends ConsumerWidget {
  final UserProfile user;
  const _ProfileStats({required this.user});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(AppLayout.hPad(context), 24, AppLayout.hPad(context), 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Stat row
            const Row(
              children: [
                _StatTile(value: '--', label: 'Songs'),
                SizedBox(width: 20),
                _StatTile(value: '--', label: 'Playlists'),
                SizedBox(width: 20),
                _StatTile(value: '--', label: 'Friends'),
              ],
            ),
            const SizedBox(height: 28),
            // Follow button
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () {},
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.kTextPrimary,
                  side: const BorderSide(color: AppColors.kDivider),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Follow', style: AppTextStyles.labelLarge),
              ),
            ),
            const SizedBox(height: 28),
            Text('Recent Activity',
                style: AppTextStyles.titleMedium.copyWith(letterSpacing: -0.3)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.kSurface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.music_note_rounded,
                      color: AppColors.kTextTertiary, size: 28),
                  const SizedBox(width: 12),
                  Text('No recent activity',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.kTextSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String value;
  final String label;
  const _StatTile({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value,
            style: AppTextStyles.titleLarge
                .copyWith(fontSize: 22, letterSpacing: -0.5)),
        const SizedBox(height: 2),
        Text(label,
            style: AppTextStyles.labelSmall
                .copyWith(color: AppColors.kTextSecondary)),
      ],
    );
  }
}

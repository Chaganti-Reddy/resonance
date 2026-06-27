import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/models/user_profile.dart';
import '../../shared/providers/library_provider.dart';
import '../../shared/providers/player_provider.dart';
import '../../core/utils/app_layout.dart';
import '../../shared/widgets/glass_widgets.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../shared/widgets/custom_image.dart';

final _socialFeedProvider =
    FutureProvider.autoDispose<List<NowPlayingActivity>>((ref) async {
  final api = ref.watch(apiServiceProvider);
  return api.getSocialFeed();
});

final _friendsProvider =
    FutureProvider.autoDispose<List<UserProfile>>((ref) async {
  final api = ref.watch(apiServiceProvider);
  return api.getFriends();
});

final _userSearchProvider = StateProvider<String>((ref) => '');
final _userSearchResultsProvider =
    FutureProvider.autoDispose<List<UserProfile>>((ref) async {
  final q = ref.watch(_userSearchProvider);
  if (q.trim().isEmpty) return [];
  final api = ref.watch(apiServiceProvider);
  return api.searchUsers(q.trim());
});

class SocialScreen extends ConsumerStatefulWidget {
  const SocialScreen({super.key});

  @override
  ConsumerState<SocialScreen> createState() => _SocialScreenState();
}

class _SocialScreenState extends ConsumerState<SocialScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.kBackground,
      body: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(AppLayout.hPad(context), AppLayout.topPad(context), AppLayout.hPad(context), 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Social',
                      style: AppTextStyles.displayMedium.copyWith(
                          fontSize: 30, letterSpacing: -0.5)),
                  IconButton(
                    icon: const Icon(Icons.person_add_outlined,
                        color: AppColors.kAccent),
                    onPressed: () => _showAddFriend(context),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: TabBar(
              controller: _tabs,
              labelColor: AppColors.kAccent,
              unselectedLabelColor: AppColors.kTextSecondary,
              indicatorColor: AppColors.kAccent,
              indicatorSize: TabBarIndicatorSize.label,
              labelStyle: AppTextStyles.titleSmall,
              tabs: const [
                Tab(text: 'Activity'),
                Tab(text: 'Friends'),
              ],
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabs,
          children: [
            _ActivityTab(),
            _FriendsTab(),
          ],
        ),
      ),
    );
  }

  void _showAddFriend(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => GlassSheet(child: _AddFriendSheet()),
    );
  }
}

class _ActivityTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(_socialFeedProvider);

    return RefreshIndicator(
      color: AppColors.kAccent,
      backgroundColor: AppColors.kSurface,
      onRefresh: () async => ref.invalidate(_socialFeedProvider),
      child: feed.when(
        loading: () => _ActivitySkeleton(),
        error: (_, __) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded,
                  size: 64, color: AppColors.kTextTertiary),
              const SizedBox(height: 16),
              Text('Could not load activity',
                  style: AppTextStyles.titleMedium
                      .copyWith(color: AppColors.kTextSecondary)),
            ],
          ),
        ),
        data: (activities) {
          if (activities.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.people_outline_rounded,
                      size: 72, color: AppColors.kTextTertiary),
                  const SizedBox(height: 16),
                  Text('No activity yet',
                      style: AppTextStyles.titleMedium
                          .copyWith(color: AppColors.kTextSecondary)),
                  const SizedBox(height: 8),
                  Text('Add friends to see what they\'re listening to',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.kTextTertiary)),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.only(top: 8, bottom: 100),
            itemCount: activities.length + 1,
            itemBuilder: (context, i) {
              if (i == activities.length) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(child: Divider(color: Color(0xFF3A3A3C), thickness: 0.5)),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'All caught up',
                          style: TextStyle(fontSize: 12, color: Color(0xFF8E8E93)),
                        ),
                      ),
                      Expanded(child: Divider(color: Color(0xFF3A3A3C), thickness: 0.5)),
                    ],
                  ),
                );
              }
              return _ActivityCard(activity: activities[i]);
            },
          );
        },
      ),
    );
  }
}

class _ActivityCard extends ConsumerWidget {
  final NowPlayingActivity activity;
  const _ActivityCard({required this.activity});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = activity.user;
    final song = activity.song;
    final avatar = user.avatarUrl;
    final thumb = song?.thumbnailUrl;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: GlassCard(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
            if (song != null) {
              ref.read(audioServiceProvider).playQueue(
                    [song],
                    startIndex: 0,
                    apiService: ref.read(apiServiceProvider),
                  );
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                // Avatar
                GestureDetector(
                  onTap: () =>
                      context.push('/profile/${user.id}'),
                  child: _Avatar(url: avatar, name: user.effectiveName),
                ),
                const SizedBox(width: 12),
                // Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.effectiveName,
                          style: AppTextStyles.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      if (song != null) ...[
                        Row(
                          children: [
                            const Icon(Icons.music_note_rounded,
                                size: 12, color: AppColors.kAccent),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                '${song.title} · ${song.artist}',
                                style: AppTextStyles.labelSmall.copyWith(
                                    color: AppColors.kTextSecondary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ] else
                        Text('Not listening',
                            style: AppTextStyles.labelSmall.copyWith(
                                color: AppColors.kTextTertiary)),
                    ],
                  ),
                ),
                // Song thumbnail
                if (song != null && thumb != null && thumb.isNotEmpty)
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: AppColors.kSurface2),
                    clipBehavior: Clip.hardEdge,
                    child: CachedNetworkImage(
                        imageUrl: thumb,
                        fit: BoxFit.cover,
                        cacheManager: artworkCacheManager,
                        errorWidget: (_, __, ___) => const Icon(
                            Icons.music_note_rounded,
                            color: AppColors.kTextTertiary)),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final String? url;
  final String name;
  const _Avatar({this.url, required this.name});

  @override
  Widget build(BuildContext context) {
    final letter = name.isNotEmpty ? name[0].toUpperCase() : '?';
    return Container(
      width: 44,
      height: 44,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.kSurface2,
      ),
      clipBehavior: Clip.hardEdge,
      child: url?.isNotEmpty == true
          ? CachedNetworkImage(
              imageUrl: url!,
              fit: BoxFit.cover,
              cacheManager: artworkCacheManager,
              errorWidget: (_, __, ___) =>
                  Center(child: Text(letter, style: AppTextStyles.titleSmall)))
          : Center(
              child: Text(letter, style: AppTextStyles.titleSmall)),
    );
  }
}

class _FriendsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friends = ref.watch(_friendsProvider);
    return friends.when(
      data: (list) => ListView.builder(
        padding: const EdgeInsets.only(bottom: 100),
        itemCount: list.length,
        itemBuilder: (_, i) => _UserTile(user: list[i]),
      ),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => const Center(child: Text('Failed to load friends')),
    );
  }
}

class _ActivitySkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: 6,
      padding: const EdgeInsets.only(top: 8),
      itemBuilder: (_, __) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Container(
          height: 72,
          decoration: BoxDecoration(
              color: AppColors.kSurface,
              borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
  }
}

class _AddFriendSheet extends ConsumerStatefulWidget {
  @override
  ConsumerState<_AddFriendSheet> createState() => _AddFriendSheetState();
}

class _AddFriendSheetState extends ConsumerState<_AddFriendSheet> {
  final _ctrl = TextEditingController();
  Timer? _debounce;

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      ref.read(_userSearchProvider.notifier).state = v;
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(_userSearchProvider);
    final searchResults = ref.watch(_userSearchResultsProvider);
    final suggestions = ref.watch(friendSuggestionsProvider);

    return Padding(
      padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                    color: AppColors.kDivider,
                    borderRadius: BorderRadius.circular(2))),
          ),
          const SizedBox(height: 20),
          const Text('Add Friend', style: AppTextStyles.titleLarge),
          const SizedBox(height: 16),
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.kSurface2,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.kDivider),
            ),
            child: Row(
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Icon(Icons.search_rounded, color: AppColors.kTextTertiary, size: 20),
                ),
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    onChanged: _onChanged,
                    style: AppTextStyles.bodyMedium,
                    cursorColor: AppColors.kAccent,
                    decoration: InputDecoration(
                      hintText: 'Search by username...',
                      hintStyle: AppTextStyles.bodyMedium.copyWith(color: AppColors.kTextTertiary),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (query.trim().isEmpty) ...[
            Text('Suggested for you',
                style: AppTextStyles.titleSmall.copyWith(color: AppColors.kTextSecondary)),
            const SizedBox(height: 10),
            suggestions.when(
              data: (users) => users.isEmpty
                  ? Text('No suggestions yet',
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.kTextTertiary))
                  : Column(
                      children: users.take(5).map((u) => _UserTile(
                            user: u,
                            trailing: _FollowButton(user: u),
                          )).toList(),
                    ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ] else ...[
            searchResults.when(
              data: (users) => users.isEmpty
                  ? Center(
                      child: Text('No users found',
                          style: AppTextStyles.bodyMedium
                              .copyWith(color: AppColors.kTextSecondary)))
                  : Column(
                      children: users
                          .map((u) => _UserTile(
                                user: u,
                                trailing: _FollowButton(user: u),
                              ))
                          .toList(),
                    ),
              loading: () => const Center(
                  child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(strokeWidth: 2))),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ],
        ],
      ),
    );
  }
}

class _FollowButton extends ConsumerWidget {
  final UserProfile user;
  const _FollowButton({required this.user});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FilledButton(
      onPressed: () async {
        final api = ref.read(apiServiceProvider);
        try {
          await api.followUser(user.id);
          ref.invalidate(_friendsProvider);
          ref.invalidate(friendSuggestionsProvider);
        } catch (_) {}
      },
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.kAccent,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        minimumSize: const Size(0, 32),
      ),
      child: const Text('Follow', style: TextStyle(fontSize: 13)),
    );
  }
}

class _UserTile extends StatelessWidget {
  final UserProfile user;
  final Widget? trailing;
  const _UserTile({required this.user, this.trailing});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 2),
      leading: CircleAvatar(
        radius: 20,
        backgroundColor: AppColors.kSurface2,
        backgroundImage:
            user.avatarUrl != null ? NetworkImage(user.avatarUrl!) : null,
        child: user.avatarUrl == null
            ? const Icon(Icons.person, color: AppColors.kTextTertiary, size: 20)
            : null,
      ),
      title: Text(user.effectiveName,
          style: AppTextStyles.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: user.username != null
          ? Text('@${user.username}',
              style: AppTextStyles.labelSmall.copyWith(color: AppColors.kTextTertiary))
          : null,
      trailing: trailing,
      onTap: () => context.go('/social/user/${user.id}'),
    );
  }
}

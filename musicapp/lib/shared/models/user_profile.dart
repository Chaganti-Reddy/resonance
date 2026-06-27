import 'song.dart';

class UserProfile {
  final String id;
  final String? username;
  final String? displayName;
  final String? avatarUrl;

  const UserProfile({
    required this.id,
    this.username,
    this.displayName,
    this.avatarUrl,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String? ?? '',
      username: json['username'] as String?,
      displayName: json['display_name'] as String? ?? json['displayName'] as String?,
      avatarUrl: json['avatar_url'] as String? ?? json['avatarUrl'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      if (username != null) 'username': username,
      if (displayName != null) 'display_name': displayName,
      if (avatarUrl != null) 'avatar_url': avatarUrl,
    };
  }

  UserProfile copyWith({
    String? id,
    String? username,
    String? displayName,
    String? avatarUrl,
  }) {
    return UserProfile(
      id: id ?? this.id,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }

  /// Best display name: displayName > username > id truncated
  String get effectiveName {
    if (displayName != null && displayName!.isNotEmpty) return displayName!;
    if (username != null && username!.isNotEmpty) return username!;
    return id.length > 8 ? id.substring(0, 8) : id;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserProfile && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'UserProfile(id: $id, username: $username)';
}

class NowPlayingActivity {
  final UserProfile user;
  final Song? song;
  final DateTime playedAt;

  const NowPlayingActivity({
    required this.user,
    this.song,
    required this.playedAt,
  });

  factory NowPlayingActivity.fromJson(Map<String, dynamic> json) {
    return NowPlayingActivity(
      user: UserProfile.fromJson(json['user'] as Map<String, dynamic>),
      song: json['song'] != null
          ? Song.fromJson(json['song'] as Map<String, dynamic>)
          : null,
      playedAt: json['played_at'] != null
          ? DateTime.parse(json['played_at'] as String)
          : json['playedAt'] != null
              ? DateTime.parse(json['playedAt'] as String)
              : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user': user.toJson(),
      if (song != null) 'song': song!.toJson(),
      'played_at': playedAt.toIso8601String(),
    };
  }
}

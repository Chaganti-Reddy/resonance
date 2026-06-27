import 'song.dart';

class Playlist {
  final String id;
  final String userId;
  final String name;
  final String? description;
  final String? thumbnailUrl;
  final bool isPublic;
  final bool isCollaborative;
  final List<Song> songs;
  final DateTime createdAt;

  const Playlist({
    required this.id,
    required this.userId,
    required this.name,
    this.description,
    this.thumbnailUrl,
    this.isPublic = false,
    this.isCollaborative = false,
    this.songs = const [],
    required this.createdAt,
  });

  factory Playlist.fromJson(Map<String, dynamic> json) {
    return Playlist(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String? ?? json['userId'] as String? ?? '',
      name: json['name'] as String? ?? '',
      description: json['description'] as String?,
      thumbnailUrl: json['thumbnail_url'] as String? ?? json['thumbnailUrl'] as String?,
      isPublic: json['is_public'] as bool? ?? json['isPublic'] as bool? ?? false,
      isCollaborative: json['is_collaborative'] as bool? ?? json['isCollaborative'] as bool? ?? false,
      songs: (json['songs'] as List<dynamic>?)
              ?.map((e) => Song.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : json['createdAt'] != null
              ? DateTime.parse(json['createdAt'] as String)
              : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'name': name,
      if (description != null) 'description': description,
      if (thumbnailUrl != null) 'thumbnail_url': thumbnailUrl,
      'is_public': isPublic,
      'is_collaborative': isCollaborative,
      'songs': songs.map((s) => s.toJson()).toList(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  Playlist copyWith({
    String? id,
    String? userId,
    String? name,
    String? description,
    String? thumbnailUrl,
    bool? isPublic,
    bool? isCollaborative,
    List<Song>? songs,
    DateTime? createdAt,
  }) {
    return Playlist(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      description: description ?? this.description,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      isPublic: isPublic ?? this.isPublic,
      isCollaborative: isCollaborative ?? this.isCollaborative,
      songs: songs ?? this.songs,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  int get songCount => songs.length;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Playlist && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Playlist(id: $id, name: $name, songs: ${songs.length})';
}

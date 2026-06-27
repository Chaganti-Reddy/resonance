class Song {
  final String id;
  final String externalId;
  final String source;
  final String title;
  final String artist;
  final String? album;
  final int duration; // seconds
  final String thumbnailUrl;
  final String? streamUrl;
  final bool isLiked;
  final bool isCached;

  const Song({
    required this.id,
    required this.externalId,
    required this.source,
    required this.title,
    required this.artist,
    this.album,
    required this.duration,
    required this.thumbnailUrl,
    this.streamUrl,
    this.isLiked = false,
    this.isCached = false,
  });

  factory Song.fromJson(Map<String, dynamic> json) {
    return Song(
      id: json['id'] as String? ?? '',
      externalId: json['external_id'] as String? ?? json['externalId'] as String? ?? '',
      source: json['source'] as String? ?? '',
      title: json['title'] as String? ?? '',
      artist: json['artist'] as String? ?? '',
      album: json['album'] as String?,
      duration: (json['duration'] as num?)?.toInt() ?? 0,
      thumbnailUrl: json['thumbnail_url'] as String? ?? json['thumbnailUrl'] as String? ?? '',
      streamUrl: json['stream_url'] as String? ?? json['streamUrl'] as String?,
      isLiked: json['is_liked'] as bool? ?? json['isLiked'] as bool? ?? false,
      isCached: json['is_cached'] as bool? ?? json['isCached'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'external_id': externalId,
      'source': source,
      'title': title,
      'artist': artist,
      if (album != null) 'album': album,
      'duration': duration,
      'thumbnail_url': thumbnailUrl,
      if (streamUrl != null) 'stream_url': streamUrl,
      'is_liked': isLiked,
      'is_cached': isCached,
    };
  }

  Song copyWith({
    String? id,
    String? externalId,
    String? source,
    String? title,
    String? artist,
    String? album,
    int? duration,
    String? thumbnailUrl,
    String? streamUrl,
    bool? isLiked,
    bool? isCached,
  }) {
    return Song(
      id: id ?? this.id,
      externalId: externalId ?? this.externalId,
      source: source ?? this.source,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      duration: duration ?? this.duration,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      streamUrl: streamUrl ?? this.streamUrl,
      isLiked: isLiked ?? this.isLiked,
      isCached: isCached ?? this.isCached,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Song &&
        other.externalId == externalId &&
        other.source == source;
  }

  @override
  int get hashCode => Object.hash(externalId, source);

  @override
  String toString() => 'Song(id: $id, title: $title, artist: $artist)';
}

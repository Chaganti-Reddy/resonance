import 'song.dart';

class Album {
  final String title;
  final String artist;
  final String? thumbnailUrl;
  final int? year;
  final List<Song> songs;

  const Album({
    required this.title,
    required this.artist,
    this.thumbnailUrl,
    this.year,
    this.songs = const [],
  });

  factory Album.fromJson(Map<String, dynamic> json) {
    return Album(
      title: json['title'] as String? ?? '',
      artist: json['artist'] as String? ?? '',
      thumbnailUrl: json['thumbnail_url'] as String? ?? json['thumbnailUrl'] as String?,
      year: (json['year'] as num?)?.toInt(),
      songs: (json['songs'] as List<dynamic>?)
              ?.map((e) => Song.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'artist': artist,
      if (thumbnailUrl != null) 'thumbnail_url': thumbnailUrl,
      if (year != null) 'year': year,
      'songs': songs.map((s) => s.toJson()).toList(),
    };
  }

  Album copyWith({
    String? title,
    String? artist,
    String? thumbnailUrl,
    int? year,
    List<Song>? songs,
  }) {
    return Album(
      title: title ?? this.title,
      artist: artist ?? this.artist,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      year: year ?? this.year,
      songs: songs ?? this.songs,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Album &&
        other.title == title &&
        other.artist == artist;
  }

  @override
  int get hashCode => Object.hash(title, artist);

  @override
  String toString() => 'Album(title: $title, artist: $artist, year: $year)';
}

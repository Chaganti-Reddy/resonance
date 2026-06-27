import 'album.dart';
import 'song.dart';

class Artist {
  final String name;
  final String? thumbnailUrl;
  final List<Song> topSongs;
  final List<Album> albums;

  const Artist({
    required this.name,
    this.thumbnailUrl,
    this.topSongs = const [],
    this.albums = const [],
  });

  factory Artist.fromJson(Map<String, dynamic> json) {
    return Artist(
      name: json['name'] as String? ?? '',
      thumbnailUrl: json['thumbnail_url'] as String? ?? json['thumbnailUrl'] as String?,
      topSongs: (json['top_songs'] as List<dynamic>? ?? json['topSongs'] as List<dynamic>?)
              ?.map((e) => Song.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      albums: (json['albums'] as List<dynamic>?)
              ?.map((e) => Album.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      if (thumbnailUrl != null) 'thumbnail_url': thumbnailUrl,
      'top_songs': topSongs.map((s) => s.toJson()).toList(),
      'albums': albums.map((a) => a.toJson()).toList(),
    };
  }

  Artist copyWith({
    String? name,
    String? thumbnailUrl,
    List<Song>? topSongs,
    List<Album>? albums,
  }) {
    return Artist(
      name: name ?? this.name,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      topSongs: topSongs ?? this.topSongs,
      albums: albums ?? this.albums,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Artist && other.name == name;
  }

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'Artist(name: $name, songs: ${topSongs.length}, albums: ${albums.length})';
}

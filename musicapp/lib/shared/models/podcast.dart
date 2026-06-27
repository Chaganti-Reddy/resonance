class Podcast {
  final String rssUrl;
  final String title;
  final String author;
  final String? thumbnailUrl;
  final String? description;

  const Podcast({
    required this.rssUrl,
    required this.title,
    required this.author,
    this.thumbnailUrl,
    this.description,
  });

  factory Podcast.fromJson(Map<String, dynamic> json) {
    return Podcast(
      rssUrl: json['rss_url'] as String? ?? json['rssUrl'] as String? ?? '',
      title: json['title'] as String? ?? '',
      author: json['author'] as String? ?? '',
      thumbnailUrl: json['thumbnail_url'] as String? ?? json['thumbnailUrl'] as String?,
      description: json['description'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'rss_url': rssUrl,
      'title': title,
      'author': author,
      if (thumbnailUrl != null) 'thumbnail_url': thumbnailUrl,
      if (description != null) 'description': description,
    };
  }

  Podcast copyWith({
    String? rssUrl,
    String? title,
    String? author,
    String? thumbnailUrl,
    String? description,
  }) {
    return Podcast(
      rssUrl: rssUrl ?? this.rssUrl,
      title: title ?? this.title,
      author: author ?? this.author,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      description: description ?? this.description,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Podcast && other.rssUrl == rssUrl;
  }

  @override
  int get hashCode => rssUrl.hashCode;

  @override
  String toString() => 'Podcast(title: $title, author: $author)';
}

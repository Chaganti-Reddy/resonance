class PodcastEpisode {
  final String guid;
  final String podcastRssUrl;
  final String title;
  final String? description;
  final String audioUrl;
  final int duration; // seconds
  final DateTime pubDate;
  final int position; // playback position in seconds
  final bool completed;

  const PodcastEpisode({
    required this.guid,
    required this.podcastRssUrl,
    required this.title,
    this.description,
    required this.audioUrl,
    required this.duration,
    required this.pubDate,
    this.position = 0,
    this.completed = false,
  });

  factory PodcastEpisode.fromJson(Map<String, dynamic> json) {
    return PodcastEpisode(
      guid: json['guid'] as String? ?? '',
      podcastRssUrl: json['podcast_rss_url'] as String? ?? json['podcastRssUrl'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      audioUrl: json['audio_url'] as String? ?? json['audioUrl'] as String? ?? '',
      duration: (json['duration'] as num?)?.toInt() ?? 0,
      pubDate: json['pub_date'] != null
          ? DateTime.parse(json['pub_date'] as String)
          : json['pubDate'] != null
              ? DateTime.parse(json['pubDate'] as String)
              : DateTime.now(),
      position: (json['position'] as num?)?.toInt() ?? 0,
      completed: json['completed'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'guid': guid,
      'podcast_rss_url': podcastRssUrl,
      'title': title,
      if (description != null) 'description': description,
      'audio_url': audioUrl,
      'duration': duration,
      'pub_date': pubDate.toIso8601String(),
      'position': position,
      'completed': completed,
    };
  }

  PodcastEpisode copyWith({
    String? guid,
    String? podcastRssUrl,
    String? title,
    String? description,
    String? audioUrl,
    int? duration,
    DateTime? pubDate,
    int? position,
    bool? completed,
  }) {
    return PodcastEpisode(
      guid: guid ?? this.guid,
      podcastRssUrl: podcastRssUrl ?? this.podcastRssUrl,
      title: title ?? this.title,
      description: description ?? this.description,
      audioUrl: audioUrl ?? this.audioUrl,
      duration: duration ?? this.duration,
      pubDate: pubDate ?? this.pubDate,
      position: position ?? this.position,
      completed: completed ?? this.completed,
    );
  }

  double get progressFraction {
    if (duration <= 0) return 0.0;
    return (position / duration).clamp(0.0, 1.0);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PodcastEpisode && other.guid == guid;
  }

  @override
  int get hashCode => guid.hashCode;

  @override
  String toString() => 'PodcastEpisode(guid: $guid, title: $title)';
}

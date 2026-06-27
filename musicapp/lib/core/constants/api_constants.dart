class ApiConstants {
  ApiConstants._();

  static const String baseUrl = 'http://localhost:8000';

  // Search & Stream
  static const String searchEndpoint = '/api/search';
  static const String streamEndpoint = '/api/stream';
  static const String lyricsEndpoint = '/api/lyrics';
  static const String radioEndpoint = '/api/radio';
  static const String recommendationsEndpoint = '/api/recommendations';
  static const String trendingEndpoint = '/api/recommendations/trending';
  static const String newReleasesEndpoint = '/api/recommendations/new-releases';
  static const String topPlayedEndpoint = '/api/library/top-played';

  // Library
  static const String likedSongsEndpoint = '/api/library/liked';
  static const String playlistsEndpoint = '/api/library/playlists';
  static const String historyEndpoint = '/api/library/history';

  // Social
  static const String socialFriendsEndpoint = '/api/social/friends';
  static const String socialFeedEndpoint = '/api/social/feed';
  static const String socialFollowEndpoint = '/api/social/follow';
  static const String socialNowPlayingEndpoint = '/api/social/nowplaying';
  static const String socialUsersEndpoint = '/api/social/users';

  // Podcasts
  static const String podcastSearchEndpoint = '/api/podcasts/search';
  static const String podcastEpisodesEndpoint = '/api/podcasts/episodes';
  static const String podcastSubscribeEndpoint = '/api/podcasts/subscribe';
  static const String podcastSubscriptionsEndpoint = '/api/podcasts/subscriptions';
  static const String podcastProgressEndpoint = '/api/podcasts/progress';
}

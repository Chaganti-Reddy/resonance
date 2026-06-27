class UserPreferences {
  final List<String> likedGenres;
  final List<String> likedArtists;
  final bool onboardingDone;
  final String? country;

  const UserPreferences({
    this.likedGenres = const [],
    this.likedArtists = const [],
    this.onboardingDone = false,
    this.country,
  });

  factory UserPreferences.fromJson(Map<String, dynamic> json) => UserPreferences(
        likedGenres: (json['liked_genres'] as List<dynamic>?)?.cast<String>() ?? [],
        likedArtists: (json['liked_artists'] as List<dynamic>?)?.cast<String>() ?? [],
        onboardingDone: json['onboarding_done'] as bool? ?? false,
        country: json['country'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'liked_genres': likedGenres,
        'liked_artists': likedArtists,
        'onboarding_done': onboardingDone,
        if (country != null) 'country': country,
      };
}

import '../../shared/models/song.dart';

extension StringExtensions on String {
  /// Capitalize the first letter of the string
  String capitalize() {
    if (isEmpty) return this;
    return '${this[0].toUpperCase()}${substring(1)}';
  }

  /// Capitalize each word
  String titleCase() {
    return split(' ').map((word) => word.capitalize()).join(' ');
  }

  /// Return null if the string is empty
  String? get nullIfEmpty => isEmpty ? null : this;
}

extension DurationExtensions on Duration {
  /// Format as "M:SS" or "H:MM:SS"
  String toMMSS() {
    final h = inHours;
    final m = inMinutes.remainder(60);
    final s = inSeconds.remainder(60);
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

extension IntExtensions on int {
  /// Convert seconds to "M:SS" format
  String secondsToMMSS() {
    final total = this < 0 ? 0 : this;
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

extension SongListExtensions on List<Song> {
  /// Return a deduplicated list of artist names from the song list
  List<String> uniqueArtists() {
    final seen = <String>{};
    final result = <String>[];
    for (final song in this) {
      if (seen.add(song.artist)) {
        result.add(song.artist);
      }
    }
    return result;
  }

  /// Return songs by a specific artist
  List<Song> byArtist(String artist) {
    return where((s) => s.artist.toLowerCase() == artist.toLowerCase()).toList();
  }

  /// Return songs from a specific album
  List<Song> fromAlbum(String album) {
    return where((s) => s.album?.toLowerCase() == album.toLowerCase()).toList();
  }
}

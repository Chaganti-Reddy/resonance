class LyricsLine {
  final double time; // seconds
  final String text;

  const LyricsLine({
    required this.time,
    required this.text,
  });

  factory LyricsLine.fromJson(Map<String, dynamic> json) {
    return LyricsLine(
      time: (json['time'] as num?)?.toDouble() ?? 0.0,
      text: json['text'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'time': time,
      'text': text,
    };
  }

  @override
  String toString() => 'LyricsLine(time: $time, text: $text)';
}

class LyricsResult {
  final bool synced;
  final List<LyricsLine> lines;
  final String? plainText;

  const LyricsResult({
    required this.synced,
    required this.lines,
    this.plainText,
  });

  factory LyricsResult.fromJson(Map<String, dynamic> json) {
    return LyricsResult(
      synced: json['synced'] as bool? ?? false,
      lines: (json['lines'] as List<dynamic>?)
              ?.map((e) => LyricsLine.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      plainText: json['plain_text'] as String? ?? json['plainText'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'synced': synced,
      'lines': lines.map((l) => l.toJson()).toList(),
      if (plainText != null) 'plain_text': plainText,
    };
  }

  /// Find the active line index for the given playback position
  int activeLineIndex(double positionSeconds) {
    if (lines.isEmpty) return -1;
    int active = 0;
    for (int i = 0; i < lines.length; i++) {
      if (lines[i].time <= positionSeconds) {
        active = i;
      } else {
        break;
      }
    }
    return active;
  }

  @override
  String toString() => 'LyricsResult(synced: $synced, lines: ${lines.length})';
}

class StreamResponse {
  final String streamUrl;
  final String externalId;
  final String source;
  final String quality;
  final DateTime expiresAt;

  const StreamResponse({
    required this.streamUrl,
    required this.externalId,
    required this.source,
    required this.quality,
    required this.expiresAt,
  });

  factory StreamResponse.fromJson(Map<String, dynamic> json) {
    return StreamResponse(
      streamUrl: json['stream_url'] as String? ?? json['streamUrl'] as String? ?? '',
      externalId: json['external_id'] as String? ?? json['externalId'] as String? ?? '',
      source: json['source'] as String? ?? '',
      quality: json['quality'] as String? ?? 'high',
      expiresAt: json['expires_at'] != null
          ? DateTime.parse(json['expires_at'] as String)
          : json['expiresAt'] != null
              ? DateTime.parse(json['expiresAt'] as String)
              : DateTime.now().add(const Duration(hours: 1)),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'stream_url': streamUrl,
      'external_id': externalId,
      'source': source,
      'quality': quality,
      'expires_at': expiresAt.toIso8601String(),
    };
  }

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

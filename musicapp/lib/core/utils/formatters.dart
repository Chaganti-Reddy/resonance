import 'package:intl/intl.dart';

/// Format duration in seconds to "M:SS" or "H:MM:SS"
String formatDuration(int seconds) {
  if (seconds < 0) seconds = 0;
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = seconds % 60;
  if (h > 0) {
    return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
  return '$m:${s.toString().padLeft(2, '0')}';
}

/// Format a DateTime for display, e.g. "Jun 22, 2026"
String formatDate(DateTime dt) {
  return DateFormat('MMM d, y').format(dt);
}

/// Format a DateTime as relative time, e.g. "2 hours ago", "Yesterday"
String formatRelativeDate(DateTime dt) {
  final now = DateTime.now();
  final diff = now.difference(dt);

  if (diff.inSeconds < 60) {
    return 'Just now';
  } else if (diff.inMinutes < 60) {
    final mins = diff.inMinutes;
    return '$mins ${mins == 1 ? 'minute' : 'minutes'} ago';
  } else if (diff.inHours < 24) {
    final hrs = diff.inHours;
    return '$hrs ${hrs == 1 ? 'hour' : 'hours'} ago';
  } else if (diff.inDays == 1) {
    return 'Yesterday';
  } else if (diff.inDays < 7) {
    return '${diff.inDays} days ago';
  } else {
    return formatDate(dt);
  }
}

/// Format bytes to human-readable, e.g. "4.2 MB"
String formatBytes(int bytes) {
  if (bytes < 0) return '0 B';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

/// Truncate string with ellipsis if longer than maxLength
String truncate(String s, int maxLength) {
  if (s.length <= maxLength) return s;
  return '${s.substring(0, maxLength - 1)}…';
}

/// Format a number with thousands separator, e.g. 1234567 → "1,234,567"
String formatCount(int count) {
  return NumberFormat('#,###').format(count);
}

/// Format a number compactly, e.g. 1234 → "1.2K", 1234567 → "1.2M"
String formatCountCompact(int count) {
  if (count < 1000) return count.toString();
  if (count < 1000000) {
    return '${(count / 1000).toStringAsFixed(1)}K';
  }
  return '${(count / 1000000).toStringAsFixed(1)}M';
}

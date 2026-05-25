import 'package:intl/intl.dart';

/// Utility functions for formatting
class FormatUtils {
  FormatUtils._();

  static final DateFormat _dateFormatter = DateFormat('MMM d, y');
  static final DateFormat _timeFormatter = DateFormat('h:mm a');
  static final DateFormat _fullFormatter = DateFormat('MMM d, y \u2022 h:mm a');

  /// Format a DateTime to a human-readable date string
  static String formatDate(DateTime? date) {
    if (date == null) return '--';
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return _dateFormatter.format(date);
  }

  /// Format a DateTime to time string
  static String formatTime(DateTime? date) {
    if (date == null) return '--';
    return _timeFormatter.format(date);
  }

  /// Format a DateTime to full string
  static String formatFull(DateTime? date) {
    if (date == null) return '--';
    return _fullFormatter.format(date);
  }

  /// Calculate download percentage (0.0 to 1.0)
  static double calcProgress(int downloaded, int total) {
    if (total <= 0) return 0.0;
    return (downloaded / total).clamp(0.0, 1.0);
  }

  /// Calculate ETA in seconds
  static int calcEta(int bytesRemaining, int speedBps) {
    if (speedBps <= 0) return -1;
    return bytesRemaining ~/ speedBps;
  }
}

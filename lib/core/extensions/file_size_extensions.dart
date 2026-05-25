/// Extension methods for file size formatting
extension FileSizeExtension on int {
  /// Format bytes to human-readable string (e.g., 1.5 GB)
  String get toFileSize {
    if (this < 0) return '0 B';
    if (this < 1024) return '$this B';
    if (this < 1024 * 1024) return '${(this / 1024).toStringAsFixed(1)} KB';
    if (this < 1024 * 1024 * 1024) {
      return '${(this / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (this < 1024 * 1024 * 1024 * 1024) {
      return '${(this / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
    }
    return '${(this / (1024 * 1024 * 1024 * 1024)).toStringAsFixed(2)} TB';
  }

  /// Format bytes/sec to speed string (e.g., 5.2 MB/s)
  String get toSpeed => '$toFileSize/s';

  /// Format seconds to duration string (e.g., 1:23:45)
  String get toEta {
    if (this <= 0) return '--:--';
    final hours = this ~/ 3600;
    final minutes = (this % 3600) ~/ 60;
    final seconds = this % 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    if (minutes > 0) {
      return '${minutes}m ${seconds}s';
    }
    return '${seconds}s';
  }
}

extension DoubleFileSizeExtension on double {
  String get toFileSize => toInt().toFileSize;
  String get toSpeed => toInt().toSpeed;
}

/// Extension methods for String operations
extension StringExtensions on String {
  /// Get file extension from filename or URL
  String get fileExtension {
    final lastDot = lastIndexOf('.');
    if (lastDot == -1) return '';
    return substring(lastDot + 1).toLowerCase();
  }

  /// Get filename from URL path
  String get fileNameFromUrl {
    try {
      final uri = Uri.parse(this);
      final segments = uri.pathSegments;
      if (segments.isEmpty) return 'download';
      return Uri.decodeComponent(segments.last);
    } catch (_) {
      return 'download';
    }
  }

  /// Truncate string to max length with ellipsis
  String truncate(int maxLength) {
    if (length <= maxLength) return this;
    return '${substring(0, maxLength - 3)}...';
  }

  /// Check if string is a valid URL
  bool get isValidUrl {
    try {
      final uri = Uri.parse(this);
      return uri.hasScheme &&
          (uri.scheme == 'http' ||
              uri.scheme == 'https' ||
              uri.scheme == 'ftp' ||
              uri.scheme == 'magnet');
    } catch (_) {
      return false;
    }
  }

  /// Check if this is a magnet link
  bool get isMagnetLink => startsWith('magnet:?');

  /// Check if this URL points to a torrent file
  bool get isTorrentUrl => fileExtension == 'torrent';
}

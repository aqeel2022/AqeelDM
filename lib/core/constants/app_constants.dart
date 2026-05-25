/// Application-wide constants
class AppConstants {
  AppConstants._();

  // App info
  static const String appName = 'Aqeel Download Manager';
  static const String appVersion = '2.0.0';
  static const String appDescription = 'Professional Open-Source Download Manager';
  static const String repositoryUrl = 'https://github.com/aeroget/aeroget';
  static late String defaultDownloadPath;

  // Download defaults
  static const int defaultConnections = 8;
  static const int maxConnections = 32;
  static const int minConnections = 1;
  static const int defaultRetries = 3;
  static const int maxRetries = 10;
  static const int defaultChunkSizeMB = 4;
  static const int defaultSpeedLimit = 0; // 0 = unlimited

  // UI
  static const double sidebarWidth = 240.0;
  static const double titlebarHeight = 42.0;
  static const double cardBorderRadius = 12.0;
  static const Duration animationDuration = Duration(milliseconds: 300);
  static const Duration fastAnimation = Duration(milliseconds: 150);

  // Network
  static const int connectionTimeoutSeconds = 30;
  static const int receiveTimeoutSeconds = 60;
  static const int maxRedirects = 5;

  // Speed graph
  static const int speedHistoryPoints = 60; // 60 seconds of history
  static const int speedUpdateIntervalMs = 1000;

  // File categories (default)
  static const Map<String, List<String>> defaultCategories = {
    'Videos': ['mp4', 'mkv', 'avi', 'mov', 'wmv', 'flv', 'webm', 'm4v', 'ts'],
    'Audio': ['mp3', 'flac', 'aac', 'wav', 'ogg', 'm4a', 'opus', 'wma'],
    'Images': ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp', 'svg', 'tiff'],
    'Documents': ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt', 'epub'],
    'Archives': ['zip', 'rar', '7z', 'tar', 'gz', 'bz2', 'xz'],
    'Software': ['exe', 'msi', 'dmg', 'deb', 'rpm', 'appimage', 'apk'],
    'Torrents': ['torrent'],
  };
}

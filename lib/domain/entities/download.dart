import 'package:equatable/equatable.dart';

/// Download status enum
enum DownloadStatus {
  pending,
  queued,
  downloading,
  paused,
  completed,
  failed,
  canceled,
  verifying,
}

/// Download type enum
enum DownloadType {
  http,
  ftp,
  torrent,
  hls,
  dash,
  video, // via yt-dlp
}

/// Core Download domain entity
class Download extends Equatable {
  final String id;
  final String url;
  final String filename;
  final String savePath;
  final int totalSize;
  final int downloadedSize;
  final DownloadStatus status;
  final DownloadType type;
  final int priority;
  final String? categoryId;
  final List<String> tags;
  final int connections;
  final int speedLimit; // bytes/sec, 0 = unlimited
  final String? checksumSha256;
  final String? errorMessage;
  final int retryCount;
  final int maxRetries;
  final String? referrer;
  final Map<String, String> headers;
  final DateTime createdAt;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final int speedBps; // real-time speed in bytes/sec
  final int etaSecs; // real-time ETA in seconds
  final Map<String, dynamic> metadata; // video info, torrent info, etc.

  const Download({
    required this.id,
    required this.url,
    required this.filename,
    required this.savePath,
    this.totalSize = 0,
    this.downloadedSize = 0,
    this.status = DownloadStatus.pending,
    this.type = DownloadType.http,
    this.priority = 5,
    this.categoryId,
    this.tags = const [],
    this.connections = 8,
    this.speedLimit = 0,
    this.checksumSha256,
    this.errorMessage,
    this.retryCount = 0,
    this.maxRetries = 3,
    this.referrer,
    this.headers = const {},
    required this.createdAt,
    this.startedAt,
    this.completedAt,
    this.speedBps = 0,
    this.etaSecs = 0,
    this.metadata = const {},
  });

  /// Calculate download progress (0.0 to 1.0)
  double get progress {
    if (totalSize <= 0) return 0.0;
    return (downloadedSize / totalSize).clamp(0.0, 1.0);
  }

  /// Check if download can be resumed
  bool get isResumable =>
      status == DownloadStatus.paused ||
      status == DownloadStatus.failed;

  /// Check if download is active
  bool get isActive => status == DownloadStatus.downloading;

  /// Get remaining bytes
  int get remainingBytes => (totalSize - downloadedSize).clamp(0, totalSize);

  /// Full save path including filename
  String get fullPath {
    if (savePath.endsWith('\\') || savePath.endsWith('/')) {
      return '$savePath$filename';
    }
    final separator = savePath.contains('\\') ? '\\' : '/';
    return '$savePath$separator$filename';
  }

  Download copyWith({
    String? id,
    String? url,
    String? filename,
    String? savePath,
    int? totalSize,
    int? downloadedSize,
    DownloadStatus? status,
    DownloadType? type,
    int? priority,
    String? categoryId,
    List<String>? tags,
    int? connections,
    int? speedLimit,
    String? checksumSha256,
    String? errorMessage,
    int? retryCount,
    int? maxRetries,
    String? referrer,
    Map<String, String>? headers,
    DateTime? createdAt,
    DateTime? startedAt,
    DateTime? completedAt,
    int? speedBps,
    int? etaSecs,
    Map<String, dynamic>? metadata,
  }) {
    return Download(
      id: id ?? this.id,
      url: url ?? this.url,
      filename: filename ?? this.filename,
      savePath: savePath ?? this.savePath,
      totalSize: totalSize ?? this.totalSize,
      downloadedSize: downloadedSize ?? this.downloadedSize,
      status: status ?? this.status,
      type: type ?? this.type,
      priority: priority ?? this.priority,
      categoryId: categoryId ?? this.categoryId,
      tags: tags ?? this.tags,
      connections: connections ?? this.connections,
      speedLimit: speedLimit ?? this.speedLimit,
      checksumSha256: checksumSha256 ?? this.checksumSha256,
      errorMessage: errorMessage ?? this.errorMessage,
      retryCount: retryCount ?? this.retryCount,
      maxRetries: maxRetries ?? this.maxRetries,
      referrer: referrer ?? this.referrer,
      headers: headers ?? this.headers,
      createdAt: createdAt ?? this.createdAt,
      startedAt: startedAt ?? this.startedAt,
      completedAt: completedAt ?? this.completedAt,
      speedBps: speedBps ?? this.speedBps,
      etaSecs: etaSecs ?? this.etaSecs,
      metadata: metadata ?? this.metadata,
    );
  }

  @override
  List<Object?> get props => [
        id, url, filename, savePath, totalSize, downloadedSize,
        status, type, priority, categoryId, tags, connections,
        speedLimit, checksumSha256, errorMessage, retryCount,
        createdAt, startedAt, completedAt, speedBps, etaSecs,
      ];

  @override
  String toString() => 'Download($id, $filename, $status)';
}

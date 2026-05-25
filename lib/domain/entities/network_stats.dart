/// Real-time network statistics
class NetworkStats {
  final int globalSpeedBps; // global download speed in bytes/sec
  final int uploadSpeedBps;
  final int activeConnections;
  final int activeDownloads;
  final int queuedDownloads;
  final int totalDownloaded; // session total in bytes
  final List<int> speedHistory; // last N seconds of speed data

  const NetworkStats({
    this.globalSpeedBps = 0,
    this.uploadSpeedBps = 0,
    this.activeConnections = 0,
    this.activeDownloads = 0,
    this.queuedDownloads = 0,
    this.totalDownloaded = 0,
    this.speedHistory = const [],
  });

  NetworkStats copyWith({
    int? globalSpeedBps,
    int? uploadSpeedBps,
    int? activeConnections,
    int? activeDownloads,
    int? queuedDownloads,
    int? totalDownloaded,
    List<int>? speedHistory,
  }) =>
      NetworkStats(
        globalSpeedBps: globalSpeedBps ?? this.globalSpeedBps,
        uploadSpeedBps: uploadSpeedBps ?? this.uploadSpeedBps,
        activeConnections: activeConnections ?? this.activeConnections,
        activeDownloads: activeDownloads ?? this.activeDownloads,
        queuedDownloads: queuedDownloads ?? this.queuedDownloads,
        totalDownloaded: totalDownloaded ?? this.totalDownloaded,
        speedHistory: speedHistory ?? this.speedHistory,
      );
}

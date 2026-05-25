import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import '../../data/database/app_database.dart';
import '../../domain/entities/download.dart';
import '../../domain/entities/network_stats.dart';
import '../../main.dart';
import '../../src/rust/api/download_api.dart';

/// Active provider for downloads list connecting SQLite and Rust FFI
final downloadsProvider = StateNotifierProvider<DownloadsNotifier, DownloadsState>(
  (ref) {
    final db = ref.watch(databaseProvider);
    return DownloadsNotifier(db);
  },
);

/// Filter/view state for downloads
enum DownloadFilter { all, downloading, completed, paused, failed, queued }

/// Downloads screen state
class DownloadsState {
  final List<Download> downloads;
  final DownloadFilter filter;
  final String searchQuery;
  final bool isLoading;
  final String? error;

  const DownloadsState({
    this.downloads = const [],
    this.filter = DownloadFilter.all,
    this.searchQuery = '',
    this.isLoading = false,
    this.error,
  });

  List<Download> get filteredDownloads {
    var result = downloads;

    // Apply status filter
    if (filter != DownloadFilter.all) {
      final status = switch (filter) {
        DownloadFilter.downloading => DownloadStatus.downloading,
        DownloadFilter.completed => DownloadStatus.completed,
        DownloadFilter.paused => DownloadStatus.paused,
        DownloadFilter.failed => DownloadStatus.failed,
        DownloadFilter.queued => DownloadStatus.queued,
        _ => null,
      };
      if (status != null) {
        result = result.where((d) => d.status == status).toList();
      }
    }

    // Apply search
    if (searchQuery.isNotEmpty) {
      result = result
          .where((d) =>
              d.filename.toLowerCase().contains(searchQuery.toLowerCase()) ||
              d.url.toLowerCase().contains(searchQuery.toLowerCase()))
          .toList();
    }

    return result;
  }

  DownloadsState copyWith({
    List<Download>? downloads,
    DownloadFilter? filter,
    String? searchQuery,
    bool? isLoading,
    String? error,
  }) =>
      DownloadsState(
        downloads: downloads ?? this.downloads,
        filter: filter ?? this.filter,
        searchQuery: searchQuery ?? this.searchQuery,
        isLoading: isLoading ?? this.isLoading,
        error: error ?? this.error,
      );
}

class DownloadsNotifier extends StateNotifier<DownloadsState> {
  final AppDatabase _db;
  StreamSubscription? _subscription;
  Timer? _progressTimer;

  DownloadsNotifier(this._db) : super(const DownloadsState()) {
    _init();
  }

  void _init() {
    // 1. Subscribe to SQLite database updates
    _subscription = _db.downloadsDao.watchAllDownloads().listen((list) {
      final domainList = list.map((d) {
        final domain = _mapToDomain(d);
        // Preserve transient speed and ETA from current state
        final existing = state.downloads.firstWhereOrNull((ext) => ext.id == domain.id);
        if (existing != null) {
          return domain.copyWith(
            speedBps: existing.speedBps,
            etaSecs: existing.etaSecs,
          );
        }
        return domain;
      }).toList();
      // Keep sorted by creation date (newest first)
      domainList.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      state = state.copyWith(downloads: domainList);
    });

    // 2. Poll Rust core FFI for active download progress in real-time
    _progressTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      _pollActiveDownloads();
    });
  }

  Download _mapToDomain(DownloadTableData data) {
    Map<String, dynamic> meta = {};
    if (data.metadata != null && data.metadata!.isNotEmpty) {
      try {
        meta = jsonDecode(data.metadata!) as Map<String, dynamic>;
      } catch (_) {}
    }

    final typeStr = meta['type'] as String? ?? 'http';
    final type = DownloadType.values.firstWhere(
      (e) => e.name == typeStr,
      orElse: () => DownloadType.http,
    );

    return Download(
      id: data.id,
      url: data.url,
      filename: data.filename,
      savePath: data.savePath,
      totalSize: data.totalSize,
      downloadedSize: data.downloadedSize,
      status: DownloadStatus.values.firstWhere(
        (e) => e.name == data.status,
        orElse: () => DownloadStatus.pending,
      ),
      type: type,
      priority: data.priority,
      categoryId: data.categoryId,
      connections: data.connections,
      speedLimit: data.speedLimit,
      checksumSha256: data.checksumSha256,
      errorMessage: data.errorMessage,
      retryCount: data.retryCount,
      createdAt: data.createdAt,
      completedAt: data.completedAt,
      metadata: meta,
    );
  }

  DownloadTableData _mapToData(Download d) {
    return DownloadTableData(
      id: d.id,
      url: d.url,
      filename: d.filename,
      savePath: d.savePath,
      totalSize: d.totalSize,
      downloadedSize: d.downloadedSize,
      status: d.status.name,
      priority: d.priority,
      categoryId: d.categoryId,
      connections: d.connections,
      speedLimit: d.speedLimit,
      checksumSha256: d.checksumSha256,
      errorMessage: d.errorMessage,
      retryCount: d.retryCount,
      createdAt: d.createdAt,
      completedAt: d.completedAt,
      metadata: jsonEncode(d.metadata),
    );
  }

  Future<void> _pollActiveDownloads() async {
    // 1. Poll finished downloads first to mark them completed or failed in DB
    try {
      final finished = await getFinishedDownloads();
      if (finished.isNotEmpty) {
        for (final f in finished) {
          final existing = await _db.downloadsDao.getDownloadById(f.id);
          if (existing != null) {
            final newStatus = f.isSuccess ? 'completed' : 'failed';
            await _db.downloadsDao.updateDownload(
              existing.copyWith(
                status: newStatus,
                errorMessage: Value(f.errorMessage),
                completedAt: Value(f.isSuccess ? DateTime.now() : null),
              ),
            );
          }
        }
      }
    } catch (e) {
      print('Error polling finished downloads: $e');
    }

    // 2. Poll active downloads progress
    var active = [];
    try {
      active = await getAllActiveDownloads();
    } catch (e) {
      print('Error polling active downloads: $e');
    }
    
    // We map over all downloads to update active ones with real-time speed and ETA
    final updatedDownloads = state.downloads.map((d) {
      final activeProgress = active.firstWhereOrNull((a) => a.id == d.id);
      if (activeProgress != null) {
        final downloaded = activeProgress.downloaded.toInt();
        final total = activeProgress.totalSize.toInt();
        final speed = activeProgress.speedBps.toInt();
        final eta = activeProgress.etaSecs?.toInt() ?? 0;
        final isPaused = activeProgress.isPaused;
        final isCancelled = activeProgress.isCancelled;

        DownloadStatus status = DownloadStatus.downloading;
        if (isPaused) {
          status = DownloadStatus.paused;
        } else if (isCancelled) {
          status = DownloadStatus.canceled;
        } else if (downloaded >= total && total > 0) {
          status = DownloadStatus.completed;
        }

        final updated = d.copyWith(
          downloadedSize: downloaded,
          totalSize: total,
          status: status,
          speedBps: speed,
          etaSecs: eta,
          completedAt: status == DownloadStatus.completed ? DateTime.now() : null,
        );

        // Save progress update to SQLite in background
        _db.downloadsDao.updateDownload(_mapToData(updated));

        return updated;
      } else {
        // If it is not in the active FFI progress list anymore but still has speed or downloading status, reset transient stats
        if (d.speedBps > 0 || d.etaSecs > 0 || d.status == DownloadStatus.downloading) {
          // If the task was downloading in the UI, check if it completed or paused in sqlite in the background
          return d.copyWith(speedBps: 0, etaSecs: 0);
        }
      }
      return d;
    }).toList();

    state = state.copyWith(downloads: updatedDownloads);
  }

  void setFilter(DownloadFilter filter) {
    state = state.copyWith(filter: filter);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  /// Add a new download task
  Future<void> addDownload(Download d, {required bool startImmediately}) async {
    final initialStatus = startImmediately ? DownloadStatus.downloading : DownloadStatus.queued;
    final updated = d.copyWith(status: initialStatus);
    
    // 1. Persist to DB
    await _db.downloadsDao.insertDownload(_mapToData(updated));

    // 2. Trigger FFI start if requested
    if (startImmediately) {
      final formatId = d.metadata['format_id'] as String?;
      await startDownload(
        config: DownloadConfigBridge(
          id: d.id,
          url: d.url,
          savePath: d.savePath,
          filename: d.filename,
          connections: d.connections,
          headers: const [],
          downloadType: d.type.name,
          videoFormatId: formatId,
        ),
      );
    }
  }

  /// Pause an active download
  Future<void> pauseDownloadItem(String id) async {
    try {
      await pauseDownload(id: id);
    } catch (_) {}

    final existing = await _db.downloadsDao.getDownloadById(id);
    if (existing != null) {
      await _db.downloadsDao.updateDownload(
        existing.copyWith(status: 'paused'),
      );
    }
  }

  /// Resume a paused download
  Future<void> resumeDownloadItem(String id) async {
    final existing = await _db.downloadsDao.getDownloadById(id);
    if (existing != null) {
      await _db.downloadsDao.updateDownload(
        existing.copyWith(status: 'downloading'),
      );

      try {
        await resumeDownload(id: id);
      } catch (_) {
        // Fallback: If it wasn't running in FFI session, start it again
        final domainItem = _mapToDomain(existing);
        final formatId = domainItem.metadata['format_id'] as String?;
        await startDownload(
          config: DownloadConfigBridge(
            id: existing.id,
            url: existing.url,
            savePath: existing.savePath,
            filename: existing.filename,
            connections: existing.connections,
            headers: const [],
            downloadType: domainItem.type.name,
            videoFormatId: formatId,
          ),
        );
      }
    }
  }

  /// Cancel/abort a download
  Future<void> cancelDownloadItem(String id) async {
    try {
      await cancelDownload(id: id);
    } catch (_) {}

    final existing = await _db.downloadsDao.getDownloadById(id);
    if (existing != null) {
      await _db.downloadsDao.updateDownload(
        existing.copyWith(status: 'canceled'),
      );
    }
  }

  /// Delete download task
  Future<void> deleteDownloadItem(String id) async {
    try {
      await cancelDownload(id: id);
    } catch (_) {}
    await _db.downloadsDao.deleteDownload(id);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _progressTimer?.cancel();
    super.dispose();
  }
}

/// Network stats provider connecting Flutter to Rust in real-time
final networkStatsProvider = StateNotifierProvider<NetworkStatsNotifier, NetworkStats>(
  (ref) => NetworkStatsNotifier(),
);

class NetworkStatsNotifier extends StateNotifier<NetworkStats> {
  Timer? _timer;
  final List<int> _history = List.filled(60, 0, growable: true);

  NetworkStatsNotifier() : super(const NetworkStats()) {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _updateStats();
    });
  }

  Future<void> _updateStats() async {
    final active = await getAllActiveDownloads();
    int totalSpeed = 0;
    int activeCount = 0;
    int queuedCount = 0;

    for (final a in active) {
      if (!a.isPaused && !a.isCancelled) {
        totalSpeed += a.speedBps.toInt();
        activeCount++;
      } else if (a.isPaused) {
        queuedCount++;
      }
    }

    _history.removeAt(0);
    _history.add(totalSpeed);

    state = NetworkStats(
      globalSpeedBps: totalSpeed,
      activeConnections: activeCount * 8, // Estimate connections based on active download count
      activeDownloads: activeCount,
      queuedDownloads: queuedCount,
      speedHistory: List.from(_history),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

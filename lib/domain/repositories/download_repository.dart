import '../entities/download.dart';
import '../entities/download_segment.dart';

/// Abstract interface for download data operations
/// Following Dependency Inversion Principle
abstract interface class DownloadRepository {
  /// Get all downloads (optionally filtered by status)
  Future<List<Download>> getDownloads({DownloadStatus? status});

  /// Get a single download by ID
  Future<Download?> getDownloadById(String id);

  /// Watch downloads as a reactive stream (real-time updates)
  Stream<List<Download>> watchDownloads({DownloadStatus? status});

  /// Watch a single download
  Stream<Download?> watchDownloadById(String id);

  /// Add a new download
  Future<void> addDownload(Download download);

  /// Update an existing download
  Future<void> updateDownload(Download download);

  /// Delete a download (and its segments)
  Future<void> deleteDownload(String id);

  /// Get segments for a download
  Future<List<DownloadSegment>> getSegments(String downloadId);

  /// Save/update segments for a download
  Future<void> saveSegments(List<DownloadSegment> segments);

  /// Get download history
  Future<List<Download>> getHistory({int limit = 100, int offset = 0});

  /// Search downloads by filename or URL
  Future<List<Download>> searchDownloads(String query);

  /// Get downloads by category
  Future<List<Download>> getDownloadsByCategory(String categoryId);

  /// Clear completed downloads
  Future<void> clearCompleted();
}

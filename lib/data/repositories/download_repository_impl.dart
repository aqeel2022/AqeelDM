import 'dart:convert';
import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../../domain/entities/download.dart';
import '../../domain/entities/download_segment.dart';
import '../../domain/repositories/download_repository.dart';

class DownloadRepositoryImpl implements DownloadRepository {
  final AppDatabase _db;

  DownloadRepositoryImpl(this._db);

  // --- MAPPING HELPERS ---

  Download _toDomain(DownloadTableData data) {
    Map<String, dynamic> metaJson = {};
    if (data.metadata != null && data.metadata!.isNotEmpty) {
      try {
        metaJson = jsonDecode(data.metadata!) as Map<String, dynamic>;
      } catch (_) {}
    }

    final typeStr = metaJson['type'] as String? ?? 'http';
    final type = DownloadType.values.firstWhere(
      (e) => e.name == typeStr,
      orElse: () => DownloadType.http,
    );

    final tagsList = (metaJson['tags'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final headersMap = (metaJson['headers'] as Map?)?.map((k, v) => MapEntry(k.toString(), v.toString())) ?? {};
    
    DateTime? startedAt;
    if (metaJson['startedAt'] != null) {
      startedAt = DateTime.tryParse(metaJson['startedAt'].toString());
    }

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
      tags: tagsList,
      connections: data.connections,
      speedLimit: data.speedLimit,
      checksumSha256: data.checksumSha256,
      errorMessage: data.errorMessage,
      retryCount: data.retryCount,
      maxRetries: metaJson['maxRetries'] as int? ?? 3,
      referrer: metaJson['referrer'] as String?,
      headers: headersMap,
      createdAt: data.createdAt,
      startedAt: startedAt,
      completedAt: data.completedAt,
      metadata: metaJson['extra_metadata'] as Map<String, dynamic>? ?? {},
    );
  }

  DownloadTableData _toTableData(Download d) {
    final metaJson = {
      'type': d.type.name,
      'tags': d.tags,
      'headers': d.headers,
      'maxRetries': d.maxRetries,
      'referrer': d.referrer,
      'startedAt': d.startedAt?.toIso8601String(),
      'extra_metadata': d.metadata,
    };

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
      createdAt: d.createdAt,
      completedAt: d.completedAt,
      errorMessage: d.errorMessage,
      retryCount: d.retryCount,
      metadata: jsonEncode(metaJson),
    );
  }

  DownloadSegment _toSegmentDomain(DownloadSegmentTableData data) {
    return DownloadSegment(
      id: data.id,
      downloadId: data.downloadId,
      indexNum: data.indexNum,
      startByte: data.startByte,
      endByte: data.endByte,
      downloaded: data.downloaded,
      status: SegmentStatus.values.firstWhere(
        (e) => e.name == data.status,
        orElse: () => SegmentStatus.pending,
      ),
      tempFile: data.tempFile,
    );
  }

  DownloadSegmentTableData _toSegmentTableData(DownloadSegment s) {
    return DownloadSegmentTableData(
      id: s.id,
      downloadId: s.downloadId,
      indexNum: s.indexNum,
      startByte: s.startByte,
      endByte: s.endByte,
      downloaded: s.downloaded,
      status: s.status.name,
      tempFile: s.tempFile,
    );
  }

  // --- REPOSITORY IMPLEMENTATION ---

  @override
  Future<List<Download>> getDownloads({DownloadStatus? status}) async {
    final query = _db.select(_db.downloads);
    if (status != null) {
      query.where((t) => t.status.equals(status.name));
    }
    final records = await query.get();
    return records.map(_toDomain).toList();
  }

  @override
  Future<Download?> getDownloadById(String id) async {
    final record = await _db.downloadsDao.getDownloadById(id);
    return record != null ? _toDomain(record) : null;
  }

  @override
  Stream<List<Download>> watchDownloads({DownloadStatus? status}) {
    final query = _db.select(_db.downloads);
    if (status != null) {
      query.where((t) => t.status.equals(status.name));
    }
    return query.watch().map((records) => records.map(_toDomain).toList());
  }

  @override
  Stream<Download?> watchDownloadById(String id) {
    return (_db.select(_db.downloads)..where((t) => t.id.equals(id)))
        .watchSingleOrNull()
        .map((record) => record != null ? _toDomain(record) : null);
  }

  @override
  Future<void> addDownload(Download download) async {
    await _db.downloadsDao.insertDownload(_toTableData(download));
  }

  @override
  Future<void> updateDownload(Download download) async {
    await _db.downloadsDao.updateDownload(_toTableData(download));
  }

  @override
  Future<void> deleteDownload(String id) async {
    await _db.downloadsDao.deleteDownload(id);
  }

  @override
  Future<List<DownloadSegment>> getSegments(String downloadId) async {
    final records = await (_db.select(_db.downloadSegments)
          ..where((t) => t.downloadId.equals(downloadId))
          ..orderBy([(t) => OrderingTerm(expression: t.indexNum)]))
        .get();
    return records.map(_toSegmentDomain).toList();
  }

  @override
  Future<void> saveSegments(List<DownloadSegment> segments) async {
    await _db.batch((b) {
      for (final s in segments) {
        b.insert(
          _db.downloadSegments,
          _toSegmentTableData(s),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  @override
  Future<List<Download>> getHistory({int limit = 100, int offset = 0}) async {
    final query = _db.select(_db.downloads)
      ..orderBy([(t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc)])
      ..limit(limit, offset: offset);
    final records = await query.get();
    return records.map(_toDomain).toList();
  }

  @override
  Future<List<Download>> searchDownloads(String query) async {
    final records = await (_db.select(_db.downloads)
          ..where((t) => t.filename.like('%$query%') | t.url.like('%$query%')))
        .get();
    return records.map(_toDomain).toList();
  }

  @override
  Future<List<Download>> getDownloadsByCategory(String categoryId) async {
    final records = await (_db.select(_db.downloads)
          ..where((t) => t.categoryId.equals(categoryId)))
        .get();
    return records.map(_toDomain).toList();
  }

  @override
  Future<void> clearCompleted() async {
    await (_db.delete(_db.downloads)..where((t) => t.status.equals(DownloadStatus.completed.name))).go();
  }
}

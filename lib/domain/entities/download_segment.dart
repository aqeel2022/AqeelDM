import 'package:equatable/equatable.dart';

/// Status of a download segment/chunk
enum SegmentStatus { pending, downloading, completed, failed }

/// Represents a single download segment for multi-threaded downloading
class DownloadSegment extends Equatable {
  final String id;
  final String downloadId;
  final int indexNum;
  final int startByte;
  final int endByte;
  final int downloaded;
  final SegmentStatus status;
  final String? tempFile;

  const DownloadSegment({
    required this.id,
    required this.downloadId,
    required this.indexNum,
    required this.startByte,
    required this.endByte,
    this.downloaded = 0,
    this.status = SegmentStatus.pending,
    this.tempFile,
  });

  int get totalBytes => endByte - startByte + 1;
  double get progress => totalBytes > 0 ? downloaded / totalBytes : 0.0;
  bool get isComplete => status == SegmentStatus.completed;

  DownloadSegment copyWith({
    int? downloaded,
    SegmentStatus? status,
    String? tempFile,
  }) =>
      DownloadSegment(
        id: id,
        downloadId: downloadId,
        indexNum: indexNum,
        startByte: startByte,
        endByte: endByte,
        downloaded: downloaded ?? this.downloaded,
        status: status ?? this.status,
        tempFile: tempFile ?? this.tempFile,
      );

  @override
  List<Object?> get props => [id, downloadId, indexNum, startByte, endByte, downloaded, status];
}

import '../entities/download.dart';
import '../repositories/download_repository.dart';

/// Use case: Get list of downloads with optional filtering
class GetDownloadsUseCase {
  final DownloadRepository _repository;

  GetDownloadsUseCase(this._repository);

  /// Watch downloads as a reactive stream
  Stream<List<Download>> watch({DownloadStatus? status}) {
    return _repository.watchDownloads(status: status);
  }

  /// Get downloads once
  Future<List<Download>> call({DownloadStatus? status}) {
    return _repository.getDownloads(status: status);
  }

  /// Watch a single download
  Stream<Download?> watchById(String id) {
    return _repository.watchDownloadById(id);
  }

  /// Search downloads
  Future<List<Download>> search(String query) {
    return _repository.searchDownloads(query);
  }
}

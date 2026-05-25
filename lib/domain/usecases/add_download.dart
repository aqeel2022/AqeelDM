import 'package:uuid/uuid.dart';

import '../entities/download.dart';
import '../repositories/download_repository.dart';
import '../repositories/settings_repository.dart';

/// Use case: Add a new download to the queue
class AddDownloadUseCase {
  final DownloadRepository _downloadRepository;
  final SettingsRepository _settingsRepository;
  final _uuid = const Uuid();

  AddDownloadUseCase({
    required DownloadRepository downloadRepository,
    required SettingsRepository settingsRepository,
  })  : _downloadRepository = downloadRepository,
        _settingsRepository = settingsRepository;

  Future<Download> call(AddDownloadParams params) async {
    // Validate URL
    if (params.url.isEmpty) {
      throw ArgumentError('URL cannot be empty');
    }

    // Get default settings
    final defaultPath = await _settingsRepository.getOrDefault(
      'default_download_path',
      _getDefaultDownloadPath(),
    );
    final defaultConnections = int.parse(
      await _settingsRepository.getOrDefault('default_connections', '8'),
    );

    // Build the download entity
    final download = Download(
      id: _uuid.v4(),
      url: params.url,
      filename: params.filename ?? _extractFilename(params.url),
      savePath: params.savePath ?? defaultPath,
      status: DownloadStatus.pending,
      type: _detectType(params.url),
      priority: params.priority ?? 5,
      categoryId: params.categoryId,
      connections: params.connections ?? defaultConnections,
      speedLimit: params.speedLimit ?? 0,
      referrer: params.referrer,
      headers: params.headers ?? {},
      createdAt: DateTime.now(),
    );

    await _downloadRepository.addDownload(download);
    return download;
  }

  String _extractFilename(String url) {
    try {
      final uri = Uri.parse(url);
      final segments = uri.pathSegments;
      if (segments.isNotEmpty && segments.last.isNotEmpty) {
        return Uri.decodeComponent(segments.last);
      }
    } catch (_) {}
    return 'download_${DateTime.now().millisecondsSinceEpoch}';
  }

  DownloadType _detectType(String url) {
    if (url.startsWith('magnet:')) return DownloadType.torrent;
    if (url.endsWith('.torrent')) return DownloadType.torrent;
    if (url.contains('.m3u8')) return DownloadType.hls;
    if (url.contains('.mpd')) return DownloadType.dash;
    if (url.startsWith('ftp://') || url.startsWith('sftp://')) {
      return DownloadType.ftp;
    }
    return DownloadType.http;
  }

  String _getDefaultDownloadPath() {
    // Platform-specific default download folder
    return '${_getHomeDir()}/Downloads';
  }

  String _getHomeDir() {
    // Simplified; actual implementation uses path_provider
    return '~';
  }
}

/// Parameters for AddDownloadUseCase
class AddDownloadParams {
  final String url;
  final String? filename;
  final String? savePath;
  final int? priority;
  final String? categoryId;
  final int? connections;
  final int? speedLimit;
  final String? referrer;
  final Map<String, String>? headers;

  const AddDownloadParams({
    required this.url,
    this.filename,
    this.savePath,
    this.priority,
    this.categoryId,
    this.connections,
    this.speedLimit,
    this.referrer,
    this.headers,
  });
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:collection/collection.dart';


import '../../domain/entities/download.dart';
import '../../presentation/providers/download_provider.dart';
import '../../src/rust/api/download_api.dart';
import '../constants/app_constants.dart';
import '../extensions/string_extensions.dart';
import '../../main.dart';

/// Active overlay state provider for displaying the NeatDM-style progress popup
final activeProgressDownloadIdProvider = StateProvider<String?>((ref) => null);

/// Background WebSocket server to capture browser extension links
class AeroGetWebSocketServer {
  final Ref ref;
  HttpServer? _server;
  final List<WebSocket> _clients = [];
  Timer? _broadcastTimer;

  AeroGetWebSocketServer(this.ref);

  Future<void> start() async {
    try {
      _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 45678);
      print('AeroGet WebSocket server running on ws://127.0.0.1:45678');

      _server!.listen((HttpRequest request) async {
        if (WebSocketTransformer.isUpgradeRequest(request)) {
          final socket = await WebSocketTransformer.upgrade(request);
          _handleConnection(socket);
        } else {
          request.response
            ..statusCode = HttpStatus.notFound
            ..close();
        }
      });

      // Start periodic progress broadcasting to all connected extension clients
      _broadcastTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        _broadcastProgress();
      });
    } catch (e) {
      print('Failed to start WebSocket server: $e');
    }
  }

  void _handleConnection(WebSocket socket) {
    _clients.add(socket);
    print('Extension client connected to AeroGet WebSocket server.');

    socket.listen(
      (message) async {
        print('WebSocket message received: $message');
        try {
          final data = jsonDecode(message as String) as Map<String, dynamic>;
          final type = data['type'] as String?;

          if (type == 'GET_FORMATS') {
            final url = data['url'] as String;
            _extractAndSendFormats(socket, url);
          } else if (type == 'ADD_DOWNLOAD') {
            final url = data['url'] as String;
            final filename = data['filename'] as String? ?? 'download';
            final formatId = data['format_id'] as String?;
            final resolution = data['resolution'] as String?;
            final ext = data['ext'] as String?;
            final id = data['id'] as String?;

            _startDownloadFromBrowser(url, filename, formatId, resolution, ext: ext, id: id);
          } else if (type == 'REDOWNLOAD') {
            final url = data['url']?.toString();
            final filename = data['filename']?.toString();
            final formatId = data['format_id']?.toString();
            final resolution = data['resolution']?.toString();
            final ext = data['ext']?.toString();
            final id = data['id']?.toString();

            if (url == null || filename == null || id == null) {
              print('REDOWNLOAD request missing required fields: url=$url, filename=$filename, id=$id');
              return;
            }

            // 1. Delete file on disk to allow fresh download
            try {
              final file = File('${AppConstants.defaultDownloadPath}\\$filename');
              if (await file.exists()) {
                await file.delete();
              }
            } catch (_) {}

            // 2. Clear old database entry
            try {
              await ref.read(databaseProvider).downloadsDao.deleteDownload(id);
            } catch (_) {}

            // 3. Start download WITHOUT launching a new popup window
            //    (the existing popup process is already open and listening for progress updates)
            _startDownloadDirectly(url, filename, formatId, resolution, ext: ext, id: id);
          } else if (type == 'PAUSE_DOWNLOAD') {
            final id = data['id'] as String;
            ref.read(downloadsProvider.notifier).pauseDownloadItem(id);
          } else if (type == 'RESUME_DOWNLOAD') {
            final id = data['id'] as String;
            ref.read(downloadsProvider.notifier).resumeDownloadItem(id);
          } else if (type == 'CANCEL_DOWNLOAD') {
            final id = data['id'] as String;
            ref.read(downloadsProvider.notifier).cancelDownloadItem(id);
          } else if (type == 'OPEN_FILE') {
            final id = data['id'] as String;
            final download = ref.read(downloadsProvider).downloads.firstWhereOrNull((d) => d.id == id);
            if (download != null) {
              OpenFilex.open(download.fullPath);
            }
          } else if (type == 'OPEN_FOLDER') {
            final id = data['id'] as String;
            final download = ref.read(downloadsProvider).downloads.firstWhereOrNull((d) => d.id == id);
            if (download != null) {
              OpenFilex.open(download.savePath);
            }
          }
        } catch (e) {
          print('Error handling socket message: $e');
        }
      },
      onDone: () {
        print('Extension client disconnected.');
        _clients.remove(socket);
      },
      onError: (err) {
        print('Extension socket error: $err');
        _clients.remove(socket);
      },
    );
  }

  Future<void> _broadcastProgress() async {
    if (_clients.isEmpty) return;

    try {
      final downloads = ref.read(downloadsProvider).downloads;
      
      final progressData = <Map<String, dynamic>>[];
      final finishedData = <Map<String, dynamic>>[];
      final now = DateTime.now();

      for (final d in downloads) {
        if (d.status == DownloadStatus.downloading || d.status == DownloadStatus.paused) {
          progressData.add({
            'id': d.id,
            'downloaded': d.downloadedSize.toString(),
            'totalSize': d.totalSize.toString(),
            'speedBps': d.speedBps.toString(),
            'etaSecs': d.etaSecs.toString(),
            'isPaused': d.status == DownloadStatus.paused,
            'isCancelled': false,
          });
        } else if (d.status == DownloadStatus.completed || d.status == DownloadStatus.failed || d.status == DownloadStatus.canceled) {
          // Send finished events for recently completed items (last 5 minutes)
          if (d.completedAt != null && now.difference(d.completedAt!).inMinutes < 5) {
            finishedData.add({
              'id': d.id,
              'isSuccess': d.status == DownloadStatus.completed,
              'errorMessage': d.status == DownloadStatus.failed ? d.errorMessage : (d.status == DownloadStatus.canceled ? 'Canceled' : null),
            });
          }
        }
      }

      if (progressData.isEmpty && finishedData.isEmpty) return;

      final message = jsonEncode({
        'type': 'PROGRESS_UPDATE',
        'active': progressData,
        'finished': finishedData,
      });

      for (final client in List.from(_clients)) {
        if (client.readyState == WebSocket.open) {
          client.add(message);
        }
      }
    } catch (e) {
      print('Error broadcasting progress: $e');
    }
  }

  Future<void> _extractAndSendFormats(WebSocket socket, String url) async {
    print('Starting format extraction for URL: $url');
    try {
      final meta = await extractUrlMetadata(url: url);
      final formats = meta.videoFormats.map((f) => {
        'formatId': f.formatId,
        'ext': f.ext,
        'resolution': f.resolution,
        'filesize': f.filesize?.toString(),
        'formatNote': f.formatNote
      }).toList();

      print('Successfully extracted ${formats.length} formats for $url.');

      if (socket.readyState == WebSocket.open) {
        socket.add(jsonEncode({
          'type': 'FORMATS_RESPONSE',
          'url': url,
          'title': meta.title,
          'formats': formats
        }));
      }
    } catch (e) {
      print('Error extracting formats: $e');
      if (socket.readyState == WebSocket.open) {
        socket.add(jsonEncode({
          'type': 'FORMATS_RESPONSE',
          'url': url,
          'formats': [],
          'error': e.toString().replaceAll('StringException: ', '')
        }));
      }
    }
  }

  Future<void> _startDownloadFromBrowser(String url, String filename, String? formatId, String? resolution, {String? ext, String? id}) async {
    // 1. Resolve filename if it's generic
    var resolvedFilename = filename;
    if (resolvedFilename == 'download' || resolvedFilename.isEmpty) {
      resolvedFilename = url.fileNameFromUrl;
    }

    // Clean special characters
    resolvedFilename = resolvedFilename.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');

    // 2. Auto-detect the extension
    var extension = '';
    if (ext != null && ext.isNotEmpty) {
      extension = ext.toLowerCase();
    } else {
      // Try to extract from resolved filename
      if (resolvedFilename.contains('.')) {
        extension = resolvedFilename.split('.').last.toLowerCase();
      } else {
        // Try from URL
        try {
          final uri = Uri.parse(url);
          final pathSegments = uri.pathSegments;
          if (pathSegments.isNotEmpty) {
            final lastSegment = pathSegments.last;
            if (lastSegment.contains('.')) {
              extension = lastSegment.split('.').last.toLowerCase();
            }
          }
        } catch (_) {}
      }
    }

    if (extension.isEmpty && formatId != null) {
      extension = 'mp4'; // Default to mp4 for video downloads
    }

    // Append extension if the resolved filename doesn't already end with it
    if (extension.isNotEmpty) {
      final extWithDot = '.$extension';
      if (!resolvedFilename.toLowerCase().endsWith(extWithDot)) {
        resolvedFilename = '$resolvedFilename$extWithDot';
      }
    }

    // 3. Resolve the category ID based on the file extension
    String? categoryId;
    if (extension.isNotEmpty) {
      for (final entry in AppConstants.defaultCategories.entries) {
        if (entry.value.contains(extension.toLowerCase())) {
          categoryId = entry.key;
          break;
        }
      }
    }

    final finalId = id ?? DateTime.now().millisecondsSinceEpoch.toString();

    // Check if file already exists in Downloads folder
    final finalPath = '${AppConstants.defaultDownloadPath}\\$resolvedFilename';
    final file = File(finalPath);
    if (await file.exists()) {
      try {
        await Process.start(
          Platform.resolvedExecutable,
          [
            '--popup', finalId,
            '--url', url,
            '--filename', resolvedFilename,
            '--savepath', AppConstants.defaultDownloadPath,
            '--exists',
          ],
          mode: ProcessStartMode.detached,
        );
        print('Launched standalone popup in exists mode for download $finalId.');
      } catch (e) {
        print('Error launching exists popup process: $e');
      }
      return;
    }

    final newDownload = Download(
      id: finalId,
      url: url,
      filename: resolvedFilename,
      savePath: AppConstants.defaultDownloadPath, // Default folder path
      status: DownloadStatus.downloading,
      type: formatId != null ? DownloadType.video : DownloadType.http,
      connections: 8,
      categoryId: categoryId,
      createdAt: DateTime.now(),
      metadata: {
        if (formatId != null) 'type': 'video',
        if (formatId != null) 'format_id': formatId,
        if (resolution != null) 'resolution': resolution,
      },
    );

    // 2. Add download and start immediately
    await ref.read(downloadsProvider.notifier).addDownload(newDownload, startImmediately: true);

    // 3. Launch standalone popup process
    try {
      await Process.start(
        Platform.resolvedExecutable,
        [
          '--popup', finalId,
          '--url', url,
          '--filename', resolvedFilename,
          '--savepath', AppConstants.defaultDownloadPath,
        ],
        mode: ProcessStartMode.detached,
      );
      print('Launched standalone popup process for download $finalId.');
    } catch (e) {
      print('Error launching standalone popup process: $e');
    }
  }

  /// Starts a download directly without launching a new popup window.
  /// Used for redownload scenarios where the existing popup is already open.
  Future<void> _startDownloadDirectly(String url, String filename, String? formatId, String? resolution, {String? ext, String? id}) async {
    // 1. Resolve extension from filename (it should already be set)
    var resolvedFilename = filename.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    var extension = '';

    if (ext != null && ext.isNotEmpty) {
      extension = ext.toLowerCase();
    } else if (resolvedFilename.contains('.')) {
      extension = resolvedFilename.split('.').last.toLowerCase();
    }

    // 2. If no format_id passed, try to infer from extension (mp4/webm = likely video)
    final videoExtensions = {'mp4', 'webm', 'mkv', 'avi', 'mov', 'flv', 'm4v'};
    final isVideoFile = videoExtensions.contains(extension);

    // Try to infer format_id: if it looks like a video platform URL and we have a video extension,
    // treat it as video type (yt-dlp will handle it)
    String? resolvedFormatId = formatId;
    if (resolvedFormatId == null && isVideoFile) {
      final lowerUrl = url.toLowerCase();
      if (lowerUrl.contains('youtube.com') || lowerUrl.contains('youtu.be') ||
          lowerUrl.contains('vimeo.com') || lowerUrl.contains('tiktok.com') ||
          lowerUrl.contains('dailymotion.com') || lowerUrl.contains('twitch.tv')) {
        resolvedFormatId = 'best[ext=mp4]/best';
      }
    }

    // 3. Resolve category
    String? categoryId;
    if (extension.isNotEmpty) {
      for (final entry in AppConstants.defaultCategories.entries) {
        if (entry.value.contains(extension)) {
          categoryId = entry.key;
          break;
        }
      }
    }

    final finalId = id ?? DateTime.now().millisecondsSinceEpoch.toString();

    final newDownload = Download(
      id: finalId,
      url: url,
      filename: resolvedFilename,
      savePath: AppConstants.defaultDownloadPath,
      status: DownloadStatus.downloading,
      type: resolvedFormatId != null ? DownloadType.video : DownloadType.http,
      connections: 8,
      categoryId: categoryId,
      createdAt: DateTime.now(),
      metadata: {
        if (resolvedFormatId != null) 'type': 'video',
        if (resolvedFormatId != null) 'format_id': resolvedFormatId,
        if (resolution != null) 'resolution': resolution,
      },
    );

    print('Starting direct download (no new popup): id=$finalId, file=$resolvedFilename, type=${newDownload.type}');
    await ref.read(downloadsProvider.notifier).addDownload(newDownload, startImmediately: true);
  }

  void stop() {
    _broadcastTimer?.cancel();
    _server?.close();
  }
}

/// Riverpod provider for the WebSocket server
final webSocketServerProvider = Provider<AeroGetWebSocketServer>((ref) {
  return AeroGetWebSocketServer(ref);
});

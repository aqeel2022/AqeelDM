import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:open_filex/open_filex.dart';
import 'package:window_manager/window_manager.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../../core/constants/theme_constants.dart';
import '../../../core/extensions/file_size_extensions.dart';

class StandaloneDownloadPopup extends StatefulWidget {
  final String downloadId;
  final String url;
  final String filename;
  final String savePath;
  final bool isExists;

  const StandaloneDownloadPopup({
    super.key,
    required this.downloadId,
    required this.url,
    required this.filename,
    required this.savePath,
    this.isExists = false,
  });

  @override
  State<StandaloneDownloadPopup> createState() => _StandaloneDownloadPopupState();
}

class _StandaloneDownloadPopupState extends State<StandaloneDownloadPopup> {
  WebSocketChannel? _channel;
  bool _connected = false;
  bool _isRedownloading = false; // shows spinner on redownload button

  // Real-time progress metrics received from main process WebSocket
  int _downloadedSize = 0;
  int _totalSize = 0;
  int _speedBps = 0;
  int _etaSecs = 0;
  String _status = 'downloading'; // 'downloading', 'paused', 'completed', 'failed', 'canceled', 'exists'
  String? _errorMessage;

  int _activeTab = 0; // 0 = Download, 1 = Options, 2 = Connections

  void _logToFile(String text) {
    print(text);
  }

  @override
  void initState() {
    super.initState();
    if (widget.isExists) {
      _status = 'exists';
    }
    _logToFile('Popup launched for ID: ${widget.downloadId}, isExists: ${widget.isExists}');
    _connectWebSocket();
  }

  void _connectWebSocket() {
    _logToFile('Connecting to ws://127.0.0.1:45678 ...');
    try {
      _channel = WebSocketChannel.connect(Uri.parse('ws://127.0.0.1:45678'));

      // Mark connected as soon as the WebSocket handshake succeeds,
      // NOT waiting for the first message (which could take 500ms+).
      _channel!.ready.then((_) {
        _logToFile('WebSocket handshake complete — connected!');
        if (mounted) {
          setState(() => _connected = true);
        }
      }).catchError((err) {
        _logToFile('WebSocket ready error: $err');
        if (mounted) setState(() => _connected = false);
        Future.delayed(const Duration(seconds: 2), _connectWebSocket);
      });

      _channel!.stream.listen(
        (message) {
          _handleWebSocketMessage(message as String);
        },
        onError: (err) {
          _logToFile('WebSocket stream error: $err');
          if (mounted) setState(() => _connected = false);
          Future.delayed(const Duration(seconds: 2), _connectWebSocket);
        },
        onDone: () {
          _logToFile('WebSocket stream closed.');
          if (mounted) setState(() => _connected = false);
          Future.delayed(const Duration(seconds: 2), _connectWebSocket);
        },
      );
    } catch (e) {
      _logToFile('WebSocket connection exception: $e');
      if (mounted) setState(() => _connected = false);
      Future.delayed(const Duration(seconds: 2), _connectWebSocket);
    }
  }

  void _handleWebSocketMessage(String message) {
    try {
      final data = jsonDecode(message) as Map<String, dynamic>;
      final type = data['type'] as String?;

      if (type == 'PROGRESS_UPDATE') {
        final activeList = data['active'] as List?;
        final finishedList = data['finished'] as List?;

        _logToFile('PROGRESS_UPDATE received. Active count: ${activeList?.length}, Finished count: ${finishedList?.length}');

        if (activeList != null) {
          final activeItem = activeList.firstWhere(
            (item) => item['id'] == widget.downloadId,
            orElse: () => null,
          );
          if (activeItem != null) {
            _logToFile('Found matched active item: ${jsonEncode(activeItem)}');
            setState(() {
              _downloadedSize = int.tryParse(activeItem['downloaded'].toString()) ?? _downloadedSize;
              _totalSize = int.tryParse(activeItem['totalSize'].toString()) ?? _totalSize;
              _speedBps = int.tryParse(activeItem['speedBps'].toString()) ?? _speedBps;
              _etaSecs = int.tryParse(activeItem['etaSecs'].toString()) ?? _etaSecs;
              
              final isPaused = activeItem['isPaused'] as bool? ?? false;
              final isCancelled = activeItem['isCancelled'] as bool? ?? false;
              if (isPaused) {
                _status = 'paused';
              } else if (isCancelled) {
                _status = 'canceled';
              } else {
                _status = 'downloading';
              }
            });
          } else {
            _logToFile('Target downloadId ${widget.downloadId} not found in active list. Items are: ${activeList.map((x) => x['id']).toList()}');
          }
        }

        if (finishedList != null) {
          final finishedItem = finishedList.firstWhere(
            (item) => item['id'] == widget.downloadId,
            orElse: () => null,
          );
          if (finishedItem != null) {
            _logToFile('Found matched finished item: ${jsonEncode(finishedItem)}');
            setState(() {
              final isSuccess = finishedItem['isSuccess'] as bool? ?? false;
              _status = isSuccess ? 'completed' : 'failed';
              _errorMessage = finishedItem['errorMessage'] as String?;
            });
          }
        }
      }
    } catch (e) {
      _logToFile('Error parsing WS message: $e');
    }
  }

  void _sendAction(String type) {
    if (_channel != null && _connected) {
      _channel!.sink.add(jsonEncode({
        'type': type,
        'id': widget.downloadId,
      }));
    }
  }

  Future<void> _sendRedownload() async {
    if (_isRedownloading) return;
    setState(() => _isRedownloading = true);

    // Wait up to 6 seconds for the WebSocket to connect
    int attempts = 0;
    while (!_connected && attempts < 30) {
      await Future.delayed(const Duration(milliseconds: 200));
      attempts++;
    }

    if (!_connected || _channel == null) {
      _logToFile('REDOWNLOAD aborted: could not connect to WebSocket after waiting.');
      if (mounted) {
        setState(() {
          _isRedownloading = false;
          _errorMessage = 'فشل الاتصال بالتطبيق الرئيسي. تأكد من أن AeroGet مفتوح وأعد المحاولة.';
          _status = 'failed';
        });
      }
      return;
    }

    _logToFile('Sending REDOWNLOAD message for ID: ${widget.downloadId}');
    try {
      _channel!.sink.add(jsonEncode({
        'type': 'REDOWNLOAD',
        'id': widget.downloadId,
        'url': widget.url,
        'filename': widget.filename,
        'savepath': widget.savePath,
      }));
      if (mounted) {
        setState(() {
          _status = 'downloading';
          _activeTab = 0;
          _downloadedSize = 0;
          _totalSize = 0;
          _speedBps = 0;
          _etaSecs = 0;
          _isRedownloading = false;
          _errorMessage = null;
        });
      }
    } catch (e) {
      _logToFile('Error sending REDOWNLOAD: $e');
      if (mounted) {
        setState(() {
          _isRedownloading = false;
          _errorMessage = 'خطأ في الاتصال: $e';
        });
      }
    }
  }


  @override
  void dispose() {
    _channel?.sink.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);

    final progressPercent = _totalSize > 0 
        ? (_downloadedSize / _totalSize).clamp(0.0, 1.0)
        : 0.0;
    final isCompleted = _status == 'completed';
    final isExists = _status == 'exists';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          color: isDark ? ThemeConstants.darkSurfaceElevated : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? ThemeConstants.darkBorder : ThemeConstants.lightBorder,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.5),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Standalone Draggable Window Header with native Window controls
            _buildHeader(context, progressPercent, isCompleted, isDark),

            // 2. Tabs: Download | Options | Connections
            if (!isCompleted && !isExists) _buildTabs(isDark),

            const Divider(height: 1),

            // 3. Main Content Scrollable
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: isExists
                    ? _buildExistsContent(context, theme, isDark)
                    : (isCompleted
                        ? _buildCompletedContent(context, theme, isDark)
                        : _buildDownloadingContent(context, progressPercent, theme, isDark)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, double progressPercent, bool isCompleted, bool isDark) {
    final isExists = _status == 'exists';
    final pctStr = isCompleted ? '100%' : '${(progressPercent * 100).toStringAsFixed(1)}%';
    final titleText = isExists
        ? 'الملف موجود مسبقاً • ${widget.filename}'
        : (isCompleted ? 'اكتمل التنزيل بنجاح' : '$pctStr ${widget.filename}');

    return GestureDetector(
      onPanStart: (_) async {
        await windowManager.startDragging();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? ThemeConstants.darkSurface : Colors.grey[100],
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(10),
            topRight: Radius.circular(10),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isExists
                    ? ThemeConstants.warningOrange
                    : (isCompleted ? ThemeConstants.accentGreen : ThemeConstants.primaryBlue),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isExists
                    ? Icons.warning_amber_rounded
                    : (isCompleted ? Icons.check_rounded : Icons.download_rounded),
                color: Colors.white,
                size: 14,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                titleText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
            ),
            // Standalone Window control buttons: Minimize, Maximize, Close
            const SizedBox(width: 8),
            _WindowControlBtn(
              icon: Icons.minimize_rounded,
              tooltip: 'Minimize',
              isDark: isDark,
              onTap: () async => await windowManager.minimize(),
            ),
            const SizedBox(width: 4),
            _WindowControlBtn(
              icon: Icons.crop_square_rounded,
              tooltip: 'Maximize',
              isDark: isDark,
              onTap: () async {
                final isMax = await windowManager.isMaximized();
                if (isMax) {
                  await windowManager.unmaximize();
                } else {
                  await windowManager.maximize();
                }
              },
            ),
            const SizedBox(width: 4),
            _WindowControlBtn(
              icon: Icons.close_rounded,
              tooltip: 'Close',
              isDark: isDark,
              isClose: true,
              onTap: () async {
                await windowManager.close();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabs(bool isDark) {
    return Container(
      color: isDark ? ThemeConstants.darkSurface : Colors.grey[50],
      height: 34,
      child: Row(
        children: [
          _TabItem(label: 'Download', isActive: _activeTab == 0, isDark: isDark, onTap: () => setState(() => _activeTab = 0)),
          _TabItem(label: 'Options', isActive: _activeTab == 1, isDark: isDark, onTap: () => setState(() => _activeTab = 1)),
          _TabItem(label: 'Connections', isActive: _activeTab == 2, isDark: isDark, onTap: () => setState(() => _activeTab = 2)),
        ],
      ),
    );
  }

  Widget _buildDownloadingContent(BuildContext context, double progressPercent, ThemeData theme, bool isDark) {
    if (_activeTab == 1) {
      return _buildOptionsTab(theme, isDark);
    }
    if (_activeTab == 2) {
      return _buildConnectionsTab(theme, isDark);
    }

    final sizeStr = _totalSize > 0 ? _totalSize.toFileSize : 'Unknown';
    final pctStr = _totalSize > 0 ? '${(progressPercent * 100).toStringAsFixed(1)}%' : '--%';
    final speedStr = _speedBps > 0 ? _speedBps.toSpeed : '0 B/s';
    final etaStr = _etaSecs > 0 ? _etaSecs.toEta : 'Calculating...';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Clickable URL Link
        SelectableText(
          widget.url,
          maxLines: 1,
          style: const TextStyle(
            color: ThemeConstants.primaryBlue,
            fontSize: 12,
            decoration: TextDecoration.underline,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 16),

        // Information Grid
        _buildInfoRow('Status', _status == 'downloading' ? 'Downloading...' : _status, isDark),
        _buildInfoRow('File Size', sizeStr, isDark),
        _buildInfoRow('Downloaded', '${_downloadedSize.toFileSize} ( $pctStr )', isDark),
        _buildInfoRow('Bandwidth', speedStr, isDark, valueColor: ThemeConstants.accentGreen),
        _buildInfoRow('Remaining Time', etaStr, isDark),
        _buildInfoRow('Resumable', _status == 'paused' || _status == 'downloading' ? 'Yes' : 'No', isDark, 
            valueColor: _status == 'paused' || _status == 'downloading' ? ThemeConstants.accentGreen : ThemeConstants.dangerRed),
        
        if (_status == 'failed' && _errorMessage != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: ThemeConstants.dangerRed.withOpacity(0.1),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: ThemeConstants.dangerRed.withOpacity(0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.error_outline_rounded, size: 16, color: ThemeConstants.dangerRed),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(color: ThemeConstants.dangerRed, fontSize: 11, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        ],
        
        const SizedBox(height: 20),

        // Green Progress Bar
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: _totalSize > 0 ? progressPercent : null,
            backgroundColor: isDark ? Colors.grey[900] : Colors.grey[200],
            valueColor: const AlwaysStoppedAnimation<Color>(ThemeConstants.accentGreen),
            minHeight: 14,
          ),
        ),

        const SizedBox(height: 14),

        // Connection Segments Block
        const Text(
          'Segments : 8', 
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey),
        ),
        const SizedBox(height: 6),
        _buildSegmentsBar(progressPercent, isDark),

        const SizedBox(height: 20),

        // Control Buttons
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (_status == 'downloading')
              ElevatedButton(
                onPressed: () {
                  _sendAction('PAUSE_DOWNLOAD');
                  setState(() {
                    _status = 'paused';
                    _speedBps = 0;
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDark ? ThemeConstants.darkCard : Colors.grey[200],
                  foregroundColor: isDark ? Colors.white : Colors.black87,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
                child: const Text('Pause'),
              ),
            if (_status == 'paused' || _status == 'failed')
              ElevatedButton(
                onPressed: () {
                  _sendAction('RESUME_DOWNLOAD');
                  setState(() {
                    _status = 'downloading';
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: ThemeConstants.primaryBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
                child: const Text('Resume'),
              ),
            const SizedBox(width: 10),
            OutlinedButton(
              onPressed: () {
                _sendAction('CANCEL_DOWNLOAD');
                windowManager.close();
              },
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: ThemeConstants.dangerRed.withOpacity(0.5)),
                foregroundColor: ThemeConstants.dangerRed,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCompletedContent(BuildContext context, ThemeData theme, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: ThemeConstants.accentGreen.withOpacity(0.15),
                  shape: BoxShape.circle,
                  border: Border.all(color: ThemeConstants.accentGreen.withOpacity(0.3), width: 2),
                ),
                child: const Icon(Icons.check_circle_rounded, color: ThemeConstants.accentGreen, size: 36),
              ).animate().scale(duration: 300.ms, curve: Curves.bounceOut),
              const SizedBox(height: 14),
              Text(
                'Download Finished Successfully!',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? ThemeConstants.darkSurface : Colors.grey[50],
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: isDark ? ThemeConstants.darkBorder : Colors.grey[200]!),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildInfoRow('File Name', widget.filename, isDark),
              _buildInfoRow('Saved Path', widget.savePath, isDark),
              _buildInfoRow('File Size', _totalSize > 0 ? _totalSize.toFileSize : _downloadedSize.toFileSize, isDark),
            ],
          ),
        ),

        const SizedBox(height: 24),

        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            ElevatedButton.icon(
              onPressed: () {
                _sendAction('OPEN_FILE');
              },
              icon: const Icon(Icons.play_arrow_rounded, size: 16),
              label: const Text('Play File / Open'),
              style: ElevatedButton.styleFrom(
                backgroundColor: ThemeConstants.accentGreen,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () {
                _sendAction('OPEN_FOLDER');
              },
              icon: const Icon(Icons.folder_open_rounded, size: 16),
              label: const Text('Open Folder'),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: ThemeConstants.primaryBlue.withOpacity(0.5)),
                foregroundColor: ThemeConstants.primaryBlue,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: () {
                windowManager.close();
              },
              style: TextButton.styleFrom(
                foregroundColor: isDark ? Colors.grey[400] : Colors.grey[600],
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              child: const Text('Close'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOptionsTab(ThemeData theme, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Download Configuration', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        _buildInfoRow('Speed Limit', 'Unlimited', isDark),
        _buildInfoRow('Priority', 'Medium (5)', isDark),
        _buildInfoRow('Connections limit', '8 threads', isDark),
        const SizedBox(height: 40),
        const Text(
          'Options can be managed from the main app interface.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: Colors.grey, fontStyle: FontStyle.italic),
        ),
      ],
    );
  }

  Widget _buildConnectionsTab(ThemeData theme, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Active Connections Status', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        SizedBox(
          height: 160,
          child: ListView.builder(
            itemCount: 8,
            itemBuilder: (context, index) {
              final connStatus = _status == 'downloading' 
                  ? 'Connected & Downloading...' 
                  : 'Idle';
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Text('Thread #${index + 1}: ', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    const Spacer(),
                    Icon(Icons.circle, size: 8, color: _status == 'downloading' ? ThemeConstants.primaryBlue : Colors.grey),
                    const SizedBox(width: 6),
                    Text(connStatus, style: TextStyle(fontSize: 12, color: _status == 'downloading' ? ThemeConstants.primaryBlue : Colors.grey)),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSegmentsBar(double progress, bool isDark) {
    return Container(
      height: 20,
      decoration: BoxDecoration(
        color: isDark ? Colors.black26 : Colors.grey[200],
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: isDark ? ThemeConstants.darkBorder : Colors.grey[300]!),
      ),
      child: Row(
        children: List.generate(8, (index) {
          final segmentThreshold = index / 8.0;
          final segmentFilled = progress >= segmentThreshold + 0.125;
          final segmentActive = _status == 'downloading' && progress >= segmentThreshold && progress < segmentThreshold + 0.125;

          Color segmentColor = Colors.transparent;
          if (segmentFilled) {
            segmentColor = ThemeConstants.primaryBlue;
          } else if (segmentActive) {
            segmentColor = ThemeConstants.primaryBlue.withOpacity(0.5);
          }

          Widget cell = Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: segmentColor,
                border: Border(
                  right: index < 7 
                      ? BorderSide(color: isDark ? ThemeConstants.darkBorder : Colors.grey[300]!) 
                      : BorderSide.none,
                ),
              ),
            ),
          );

          if (segmentActive) {
            cell = cell.animate(onPlay: (controller) => controller.repeat(reverse: true))
                .tint(color: ThemeConstants.primaryBlue, duration: 500.ms);
          }

          return cell;
        }),
      ),
    );
  }

  Widget _buildExistsContent(BuildContext context, ThemeData theme, bool isDark) {
    // 1. Get file size on disk if possible
    String diskSizeStr = 'غير معروف';
    try {
      final file = File('${widget.savePath}/${widget.filename}');
      if (file.existsSync()) {
        diskSizeStr = file.lengthSync().toFileSize;
      }
    } catch (_) {}

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Column(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: ThemeConstants.warningOrange.withOpacity(0.15),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: ThemeConstants.warningOrange.withOpacity(0.3),
                    width: 2.5,
                  ),
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: ThemeConstants.warningOrange,
                  size: 42,
                ),
              ).animate().shake(duration: 400.ms, hz: 4),
              const SizedBox(height: 16),
              Text(
                'تنبيــه: الملف موجود مسبقاً!',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: ThemeConstants.warningOrange,
                ),
              ),
              const SizedBox(height: 8),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'لقد تم العثور على ملف يحمل نفس الاسم في مجلد التنزيلات الخاص بك. يرجى اختيار أحد الإجراءات التالية:',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.5,
                    color: Colors.grey,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // File Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? ThemeConstants.darkSurface : Colors.grey[50],
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isDark ? ThemeConstants.darkBorder : Colors.grey[200]!,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildInfoRow('اسم الملف', widget.filename, isDark),
              _buildInfoRow('مسار الحفظ', widget.savePath, isDark),
              _buildInfoRow('الحجم على القرص', diskSizeStr, isDark, valueColor: ThemeConstants.accentAmber),
            ],
          ),
        ),

        const SizedBox(height: 28),

        // Action Buttons Row (Premium Arabic)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 1. Play / Open (تشغيل وفتح)
            ElevatedButton.icon(
              onPressed: () async {
                try {
                  await OpenFilex.open('${widget.savePath}/${widget.filename}');
                  await windowManager.close();
                } catch (e) {
                  _logToFile('Error opening file: $e');
                }
              },
              icon: const Icon(Icons.play_arrow_rounded, size: 16),
              label: const Text(
                'فتح وتشغيل الملف',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: ThemeConstants.accentGreen,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
            ),
            const SizedBox(width: 10),

            // 2. Redownload (إعادة التنزيل)
            ElevatedButton.icon(
              onPressed: _isRedownloading ? null : () => _sendRedownload(),
              icon: _isRedownloading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.refresh_rounded, size: 16),
              label: Text(
                _isRedownloading ? 'جارٍ الاتصال...' : 'إعادة تحميل من جديد',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _isRedownloading
                    ? ThemeConstants.primaryBlue.withOpacity(0.6)
                    : ThemeConstants.primaryBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
            ),
            const SizedBox(width: 10),

            // 3. Cancel / Close (إلغاء الأمر)
            TextButton(
              onPressed: () async {
                await windowManager.close();
              },
              style: TextButton.styleFrom(
                foregroundColor: isDark ? Colors.grey[400] : Colors.grey[600],
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              ),
              child: const Text(
                'إلغاء الأمر',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value, bool isDark, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: TextStyle(
                color: isDark ? Colors.grey[400] : Colors.grey[600],
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: valueColor ?? (isDark ? Colors.white : Colors.black87),
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WindowControlBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool isDark;
  final bool isClose;
  final VoidCallback onTap;

  const _WindowControlBtn({
    required this.icon,
    required this.tooltip,
    required this.isDark,
    this.isClose = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
          ),
          child: Icon(
            icon,
            size: 16,
            color: isClose
                ? ThemeConstants.dangerRed
                : (isDark ? Colors.grey[400] : Colors.grey[600]),
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  final String label;
  final bool isActive;
  final bool isDark;
  final VoidCallback onTap;

  const _TabItem({
    required this.label,
    required this.isActive,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isActive ? ThemeConstants.primaryBlue : Colors.transparent,
              width: 2.5,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
            color: isActive 
                ? ThemeConstants.primaryBlue 
                : (isDark ? Colors.grey[400] : Colors.grey[600]),
          ),
        ),
      ),
    );
  }
}

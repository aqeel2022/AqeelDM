import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:open_filex/open_filex.dart';

import '../../../core/constants/theme_constants.dart';
import '../../../core/extensions/file_size_extensions.dart';
import '../../../domain/entities/download.dart';
import '../../providers/download_provider.dart';
import '../../theme/app_theme.dart';
import '../../../core/services/websocket_server.dart';

class DownloadProgressPopup extends ConsumerStatefulWidget {
  const DownloadProgressPopup({super.key, this.isStandalone = false});
  final bool isStandalone;

  @override
  ConsumerState<DownloadProgressPopup> createState() => _DownloadProgressPopupState();
}

class _DownloadProgressPopupState extends ConsumerState<DownloadProgressPopup> {
  int _activeTab = 0; // 0 = Download, 1 = Options, 2 = Connections

  @override
  Widget build(BuildContext context) {
    final downloadId = ref.watch(activeProgressDownloadIdProvider);
    if (downloadId == null) return const SizedBox.shrink();

    final downloads = ref.watch(downloadsProvider).downloads;
    final download = downloads.firstWhere(
      (d) => d.id == downloadId,
      orElse: () => Download(
        id: downloadId,
        url: '',
        filename: 'Loading...',
        savePath: '',
        createdAt: DateTime.now(),
      ),
    );

    if (download.url.isEmpty) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);
    final ext = theme.extension<AeroGetThemeExtension>() ?? AeroGetThemeExtension.dark;

    final progressPercent = download.totalSize > 0 
        ? (download.downloadedSize / download.totalSize).clamp(0.0, 1.0)
        : 0.0;
    final isCompleted = download.status == DownloadStatus.completed;

    final mainContent = Container(
      decoration: BoxDecoration(
        color: isDark ? ThemeConstants.darkSurfaceElevated : Colors.white,
        borderRadius: widget.isStandalone ? BorderRadius.zero : BorderRadius.circular(16),
        border: widget.isStandalone
            ? null
            : Border.all(
                color: isDark ? ThemeConstants.darkBorder : ThemeConstants.lightBorder,
                width: 1.5,
              ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. NeatDM Window Header Style
          _buildHeader(context, download, progressPercent, isCompleted, isDark),

          // 2. NeatDM Tabs: Download | Options | Connections
          if (!isCompleted) _buildTabs(isDark),

          const Divider(height: 1),

          // 3. Main Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: isCompleted
                  ? _buildCompletedContent(context, download, theme, isDark)
                  : _buildDownloadingContent(context, download, progressPercent, theme, ext, isDark),
            ),
          ),
        ],
      ),
    );

    if (widget.isStandalone) {
      return mainContent;
    }

    return Container(
      color: Colors.black.withValues(alpha: 0.65), // Semi-transparent modal overlay
      child: Center(
        child: Container(
          width: 580,
          height: 380,
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: mainContent,
        ).animate().scale(
              begin: const Offset(0.9, 0.9),
              end: const Offset(1.0, 1.0),
              curve: Curves.easeOutBack,
              duration: 250.ms,
            ).fadeIn(duration: 150.ms),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, Download d, double progressPercent, bool isCompleted, bool isDark) {
    final pctStr = isCompleted ? '100%' : '${(progressPercent * 100).toStringAsFixed(1)}%';
    final title = isCompleted ? 'Download Completed' : '$pctStr ${d.filename}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? ThemeConstants.darkSurface : Colors.grey[100],
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(14),
          topRight: Radius.circular(14),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isCompleted ? ThemeConstants.accentGreen : ThemeConstants.primaryBlue,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.download_rounded, color: Colors.white, size: 14),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
          ),
          // Minimize / Close buttons (NeatDM Window Style)
          const SizedBox(width: 8),
          InkWell(
            onTap: () {
              ref.read(activeProgressDownloadIdProvider.notifier).state = null;
            },
            borderRadius: BorderRadius.circular(4),
            child: Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              child: Icon(Icons.close_rounded, size: 16, color: isDark ? Colors.grey[400] : Colors.grey[600]),
            ),
          ),
        ],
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

  Widget _buildDownloadingContent(
      BuildContext context, Download d, double progressPercent, ThemeData theme, AeroGetThemeExtension ext, bool isDark) {
    
    if (_activeTab == 1) {
      return _buildOptionsTab(theme, isDark);
    }
    if (_activeTab == 2) {
      return _buildConnectionsTab(d, theme, isDark);
    }

    final sizeStr = d.totalSize > 0 ? d.totalSize.toFileSize : 'Unknown';
    final pctStr = d.totalSize > 0 ? '${(progressPercent * 100).toStringAsFixed(1)}%' : '--%';
    final speedStr = d.speedBps > 0 ? d.speedBps.toSpeed : '0 B/s';
    final etaStr = d.etaSecs > 0 ? d.etaSecs.toEta : 'Calculating...';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Clickable URL Link
        SelectableText(
          d.url,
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
        _buildInfoRow('Status', d.status == DownloadStatus.downloading ? 'Downloading...' : d.status.name, isDark),
        _buildInfoRow('File Size', sizeStr, isDark),
        _buildInfoRow('Downloaded', '${d.downloadedSize.toFileSize} ( $pctStr )', isDark),
        _buildInfoRow('Bandwidth', speedStr, isDark, valueColor: ThemeConstants.accentGreen),
        _buildInfoRow('Remaining Time', etaStr, isDark),
        _buildInfoRow('Resumable', d.isResumable || d.status == DownloadStatus.downloading ? 'Yes' : 'No', isDark, 
            valueColor: d.isResumable || d.status == DownloadStatus.downloading ? ThemeConstants.accentGreen : ThemeConstants.dangerRed),
        
        const SizedBox(height: 20),

        // Green Progress Bar
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: d.totalSize > 0 ? progressPercent : null,
            backgroundColor: ext.progressTrackColor,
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
        _buildSegmentsBar(d, isDark),

        const SizedBox(height: 20),

        // Control Buttons
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (d.status == DownloadStatus.downloading)
              ElevatedButton(
                onPressed: () => ref.read(downloadsProvider.notifier).pauseDownloadItem(d.id),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDark ? ThemeConstants.darkCard : Colors.grey[200],
                  foregroundColor: isDark ? Colors.white : Colors.black87,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
                child: const Text('Pause'),
              ),
            if (d.status == DownloadStatus.paused || d.status == DownloadStatus.failed)
              ElevatedButton(
                onPressed: () => ref.read(downloadsProvider.notifier).resumeDownloadItem(d.id),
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
                ref.read(downloadsProvider.notifier).cancelDownloadItem(d.id);
                ref.read(activeProgressDownloadIdProvider.notifier).state = null;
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

  Widget _buildCompletedContent(BuildContext context, Download d, ThemeData theme, bool isDark) {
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
              _buildInfoRow('File Name', d.filename, isDark),
              _buildInfoRow('Saved Path', d.savePath, isDark),
              _buildInfoRow('File Size', d.totalSize.toFileSize, isDark),
            ],
          ),
        ),

        const SizedBox(height: 24),

        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            ElevatedButton.icon(
              onPressed: () async {
                try {
                  await OpenFilex.open(d.fullPath);
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Failed to play file: $e')),
                    );
                  }
                }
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
              onPressed: () async {
                try {
                  await OpenFilex.open(d.savePath);
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Failed to open folder: $e')),
                    );
                  }
                }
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
                ref.read(activeProgressDownloadIdProvider.notifier).state = null;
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

  Widget _buildConnectionsTab(Download d, ThemeData theme, bool isDark) {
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
              final connStatus = d.status == DownloadStatus.downloading 
                  ? 'Connected & Downloading...' 
                  : 'Idle';
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Text('Thread #${index + 1}: ', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    const Spacer(),
                    Icon(Icons.circle, size: 8, color: d.status == DownloadStatus.downloading ? ThemeConstants.primaryBlue : Colors.grey),
                    const SizedBox(width: 6),
                    Text(connStatus, style: TextStyle(fontSize: 12, color: d.status == DownloadStatus.downloading ? ThemeConstants.primaryBlue : Colors.grey)),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSegmentsBar(Download d, bool isDark) {
    final progress = d.totalSize > 0 ? (d.downloadedSize / d.totalSize) : 0.0;
    
    return Container(
      height: 20,
      decoration: BoxDecoration(
        color: isDark ? Colors.black26 : Colors.grey[200],
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: isDark ? ThemeConstants.darkBorder : Colors.grey[300]!),
      ),
      child: Row(
        children: List.generate(8, (index) {
          // Determine how much this segment is filled. We can distribute progress across segments
          final segmentThreshold = index / 8.0;
          final segmentFilled = progress >= segmentThreshold + 0.125;
          final segmentActive = d.status == DownloadStatus.downloading && progress >= segmentThreshold && progress < segmentThreshold + 0.125;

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

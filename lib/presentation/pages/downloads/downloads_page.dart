import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/theme_constants.dart';
import '../../../core/extensions/file_size_extensions.dart';
import '../../../domain/entities/download.dart';
import '../../providers/download_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/downloads/add_download_dialog.dart';
import '../main_shell.dart';

/// Downloads list page
class DownloadsPage extends ConsumerWidget {
  const DownloadsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(downloadsProvider);
    final selectedPage = ref.watch(selectedPageProvider);
    final theme = Theme.of(context);

    final category = switch (selectedPage) {
      3 => 'Videos',
      4 => 'Audio',
      5 => 'Images',
      6 => 'Documents',
      7 => 'Archives',
      8 => 'Software',
      _ => null,
    };

    var filtered = state.filteredDownloads;
    if (category != null) {
      final extensions = AppConstants.defaultCategories[category];
      if (extensions != null) {
        filtered = filtered.where((d) {
          final ext = d.filename.split('.').last.toLowerCase();
          return extensions.contains(ext);
        }).toList();
      }
    }

    return Container(
      color: theme.scaffoldBackgroundColor,
      child: Column(
        children: [
          _DownloadsToolbar(state: state, category: category, filteredCount: filtered.length),
          const Divider(height: 1),
          _FilterTabs(currentFilter: state.filter),
          const Divider(height: 1),
          Expanded(
            child: filtered.isEmpty
                ? _EmptyState(filter: state.filter)
                : _DownloadsList(downloads: filtered),
          ),
        ],
      ),
    );
  }
}

class _DownloadsToolbar extends ConsumerWidget {
  final DownloadsState state;
  final String? category;
  final int filteredCount;
  const _DownloadsToolbar({required this.state, this.category, required this.filteredCount});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Text(category ?? 'Downloads', style: theme.textTheme.headlineMedium),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: ThemeConstants.primaryBlue.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text('$filteredCount',
                style: const TextStyle(
                    color: ThemeConstants.primaryBlue,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
          ),
          const Spacer(),
          SizedBox(
            width: 220,
            height: 32,
            child: TextField(
              onChanged: (q) => ref.read(downloadsProvider.notifier).setSearchQuery(q),
              decoration: InputDecoration(
                hintText: 'Search...',
                prefixIcon: const Icon(Icons.search_rounded, size: 15),
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.pause_circle_outline_rounded, size: 14),
            label: const Text('Pause All', style: TextStyle(fontSize: 12)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              side: BorderSide(color: theme.dividerTheme.color ?? Colors.grey),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          const SizedBox(width: 6),
          OutlinedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.play_circle_outline_rounded, size: 14),
            label: const Text('Resume All', style: TextStyle(fontSize: 12)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              side: BorderSide(color: theme.dividerTheme.color ?? Colors.grey),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () => AddDownloadDialog.show(context),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                gradient: ThemeConstants.primaryGradient,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_rounded, color: Colors.white, size: 15),
                  SizedBox(width: 5),
                  Text('Add', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterTabs extends ConsumerWidget {
  final DownloadFilter currentFilter;
  const _FilterTabs({required this.currentFilter});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        children: DownloadFilter.values.map((filter) {
          final isSelected = currentFilter == filter;
          final label = switch (filter) {
            DownloadFilter.all => 'All',
            DownloadFilter.downloading => 'Downloading',
            DownloadFilter.completed => 'Completed',
            DownloadFilter.paused => 'Paused',
            DownloadFilter.failed => 'Failed',
            DownloadFilter.queued => 'Queued',
          };
          final color = switch (filter) {
            DownloadFilter.downloading => ThemeConstants.primaryBlue,
            DownloadFilter.completed => ThemeConstants.accentGreen,
            DownloadFilter.paused => ThemeConstants.accentAmber,
            DownloadFilter.failed => ThemeConstants.dangerRed,
            DownloadFilter.queued => ThemeConstants.accentCyan,
            _ => theme.textTheme.bodyMedium?.color ?? Colors.white,
          };
          return Container(
            margin: const EdgeInsets.only(right: 4),
            child: InkWell(
              onTap: () => ref.read(downloadsProvider.notifier).setFilter(filter),
              borderRadius: BorderRadius.circular(6),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: isSelected ? color.withValues(alpha: 0.15) : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: isSelected ? color.withValues(alpha: 0.4) : Colors.transparent),
                ),
                child: Text(label,
                    style: TextStyle(
                      color: isSelected ? color : theme.textTheme.bodySmall?.color,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                      fontSize: 12,
                    )),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _DownloadsList extends StatelessWidget {
  final List<Download> downloads;
  const _DownloadsList({required this.downloads});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: downloads.length,
      itemBuilder: (context, index) => DownloadItemCard(download: downloads[index]),
    );
  }
}

class DownloadItemCard extends ConsumerStatefulWidget {
  final Download download;
  const DownloadItemCard({super.key, required this.download});

  @override
  ConsumerState<DownloadItemCard> createState() => _DownloadItemCardState();
}

class _DownloadItemCardState extends ConsumerState<DownloadItemCard> {
  bool _hovered = false;

  Color get _statusColor => switch (widget.download.status) {
    DownloadStatus.downloading => ThemeConstants.statusDownloading,
    DownloadStatus.completed => ThemeConstants.statusCompleted,
    DownloadStatus.paused => ThemeConstants.statusPaused,
    DownloadStatus.failed => ThemeConstants.statusFailed,
    DownloadStatus.canceled => ThemeConstants.statusCanceled,
    DownloadStatus.queued => ThemeConstants.accentCyan,
    DownloadStatus.pending => ThemeConstants.statusPending,
    DownloadStatus.verifying => ThemeConstants.accentPurple,
  };

  String get _statusLabel => switch (widget.download.status) {
    DownloadStatus.downloading => 'Downloading',
    DownloadStatus.completed => 'Completed',
    DownloadStatus.paused => 'Paused',
    DownloadStatus.failed => 'Failed',
    DownloadStatus.canceled => 'Canceled',
    DownloadStatus.queued => 'Queued',
    DownloadStatus.pending => 'Pending',
    DownloadStatus.verifying => 'Verifying',
  };

  IconData get _fileIcon {
    final ext = widget.download.filename.split('.').last.toLowerCase();
    if (['mp4','mkv','avi','mov','webm'].contains(ext)) return Icons.movie_rounded;
    if (['mp3','flac','aac','wav','ogg'].contains(ext)) return Icons.music_note_rounded;
    if (['pdf','doc','docx','txt','epub'].contains(ext)) return Icons.description_rounded;
    if (['zip','rar','7z','tar','gz'].contains(ext)) return Icons.folder_zip_rounded;
    if (['exe','msi','dmg','deb'].contains(ext)) return Icons.apps_rounded;
    if (['jpg','jpeg','png','gif','webp'].contains(ext)) return Icons.image_rounded;
    return Icons.insert_drive_file_rounded;
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  String _getDisplaySize(Download d) {
    if (d.status == DownloadStatus.completed) {
      try {
        final file = File(d.fullPath);
        if (file.existsSync()) {
          return _formatSize(file.lengthSync());
        }
      } catch (_) {}
      if (d.totalSize > 0) return _formatSize(d.totalSize);
      if (d.downloadedSize > 0) return _formatSize(d.downloadedSize);
      return 'Completed';
    }
    
    return d.totalSize > 0 
        ? '${_formatSize(d.downloadedSize)} / ${_formatSize(d.totalSize)}' 
        : _formatSize(d.downloadedSize);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = theme.extension<AeroGetThemeExtension>() ?? AeroGetThemeExtension.dark;
    final d = widget.download;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _hovered ? ext.cardHoverColor : theme.cardTheme.color,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: _hovered ? _statusColor.withValues(alpha: 0.2) : (theme.dividerTheme.color ?? Colors.transparent),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(
                    color: _statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(_fileIcon, size: 18, color: _statusColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d.filename,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                      const SizedBox(height: 2),
                      Text(d.url,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(fontSize: 11)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(_statusLabel,
                      style: TextStyle(color: _statusColor, fontSize: 11, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: 8),
                AnimatedOpacity(
                  opacity: _hovered ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 150),
                  child: Row(
                    children: [
                      if (d.status == DownloadStatus.downloading)
                        _ActionBtn(icon: Icons.pause_rounded, tooltip: 'Pause',
                            onTap: () => ref.read(downloadsProvider.notifier).pauseDownloadItem(d.id)),
                      if (d.isResumable)
                        _ActionBtn(icon: Icons.play_arrow_rounded, tooltip: 'Resume',
                            color: ThemeConstants.accentGreen,
                            onTap: () => ref.read(downloadsProvider.notifier).resumeDownloadItem(d.id)),
                      if (d.status == DownloadStatus.completed) ...[
                        _ActionBtn(
                          icon: Icons.play_arrow_rounded,
                          tooltip: 'Play Video / Open File',
                          color: ThemeConstants.accentGreen,
                          onTap: () async {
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
                        ),
                        _ActionBtn(
                          icon: Icons.folder_open_rounded,
                          tooltip: 'Open Folder',
                          onTap: () async {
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
                        ),
                      ],
                      _ActionBtn(icon: Icons.delete_outline_rounded, tooltip: 'Delete',
                          color: ThemeConstants.dangerRed,
                          onTap: () => ref.read(downloadsProvider.notifier).deleteDownloadItem(d.id)),
                    ],
                  ),
                ),
              ],
            ),
            if (d.status != DownloadStatus.queued && d.status != DownloadStatus.pending) ...
              [
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: d.status == DownloadStatus.completed ? 1.0 : (d.totalSize > 0 ? d.progress : null),
                          backgroundColor: ext.progressTrackColor,
                          valueColor: AlwaysStoppedAnimation<Color>(_statusColor),
                          minHeight: 3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      d.status == DownloadStatus.completed 
                          ? '100%' 
                          : (d.totalSize > 0 ? '${(d.progress * 100).toStringAsFixed(1)}%' : '--'),
                      style: TextStyle(color: _statusColor, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    // Size info: "12.5 MB / 100 MB"
                    Text(
                      _getDisplaySize(d),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (d.status == DownloadStatus.downloading) ...[
                      const SizedBox(width: 8),
                      Container(
                        width: 3, 
                        height: 3, 
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF64748B)),
                      ),
                      const SizedBox(width: 8),
                      // Speed: "5.4 MB/s"
                      Icon(Icons.downloading_rounded, size: 12, color: theme.colorScheme.primary),
                      const SizedBox(width: 4),
                      Text(
                        d.speedBps.toSpeed,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 3, 
                        height: 3, 
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF64748B)),
                      ),
                      const SizedBox(width: 8),
                      // ETA: "2m 14s"
                      const Icon(Icons.access_time_rounded, size: 12, color: Color(0xFF64748B)),
                      const SizedBox(width: 4),
                      Text(
                        d.etaSecs.toEta,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    const Spacer(),
                    if (d.status == DownloadStatus.failed && d.errorMessage != null) ...
                      [
                        const Icon(Icons.error_outline_rounded, size: 12, color: ThemeConstants.dangerRed),
                        const SizedBox(width: 4),
                        Text(d.errorMessage!, style: const TextStyle(color: ThemeConstants.dangerRed, fontSize: 11)),
                      ],
                    if (d.status == DownloadStatus.completed) ...
                      [
                        const Icon(Icons.check_circle_rounded, size: 12, color: ThemeConstants.accentGreen),
                        const SizedBox(width: 4),
                        const Text('Completed', style: TextStyle(color: ThemeConstants.accentGreen, fontSize: 11, fontWeight: FontWeight.w600)),
                      ],
                    if (d.status == DownloadStatus.downloading) ...
                      [
                        Icon(Icons.cable_rounded, size: 11, color: theme.textTheme.bodySmall?.color),
                        const SizedBox(width: 3),
                        Text('${d.connections} conn.', style: theme.textTheme.bodySmall?.copyWith(fontSize: 11)),
                      ],
                  ],
                ),
              ],
          ],
        ),
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? color;
  const _ActionBtn({required this.icon, required this.tooltip, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: 28, height: 28,
          margin: const EdgeInsets.only(left: 3),
          child: Icon(icon, size: 16, color: color ?? Theme.of(context).iconTheme.color),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final DownloadFilter filter;
  const _EmptyState({required this.filter});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 80, height: 80,
            decoration: BoxDecoration(
              gradient: ThemeConstants.primaryGradient,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: ThemeConstants.primaryBlue.withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 8))],
            ),
            child: const Icon(Icons.download_rounded, color: Colors.white, size: 40),
          ),
          const SizedBox(height: 20),
          Text(filter == DownloadFilter.all ? 'No Downloads Yet' : 'Nothing here', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(
            filter == DownloadFilter.all ? 'Add your first download by clicking "+ Add" above' : 'No ${filter.name} downloads found',
            style: theme.textTheme.bodySmall, textAlign: TextAlign.center,
          ),
          if (filter == DownloadFilter.all) ...
            [const SizedBox(height: 24), ElevatedButton.icon(onPressed: () => AddDownloadDialog.show(context), icon: const Icon(Icons.add_rounded, size: 16), label: const Text('Add Download'))],
        ],
      ),
    );
  }
}

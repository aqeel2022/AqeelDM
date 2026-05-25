import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/theme_constants.dart';
import '../../../domain/entities/download.dart';
import '../../../domain/entities/network_stats.dart';
import '../../providers/download_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/downloads/add_download_dialog.dart';

/// Dashboard page — shows speed graph, stats, and active downloads
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(networkStatsProvider);
    final downloadsState = ref.watch(downloadsProvider);
    final activeDownloads = downloadsState.downloads
        .where((d) => d.status == DownloadStatus.downloading)
        .toList();

    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            _DashboardHeader(stats: stats),
            const SizedBox(height: 20),
            // Stats row
            _StatsRow(stats: stats),
            const SizedBox(height: 20),
            // Speed graph
            _SpeedGraphCard(stats: stats),
            const SizedBox(height: 20),
            // Active downloads
            if (activeDownloads.isNotEmpty) ...
              [
                _ActiveDownloadsSection(downloads: activeDownloads),
                const SizedBox(height: 20),
              ],
            // Quick actions
            _QuickActionsCard(),
          ],
        ),
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  final NetworkStats stats;
  const _DashboardHeader({required this.stats});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Dashboard', style: theme.textTheme.displayMedium),
            Text(
              '${stats.activeDownloads} active • ${stats.queuedDownloads} queued',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        const Spacer(),
        // Add download FAB
        _GradientButton(
          label: 'New Download',
          icon: Icons.add_rounded,
          onTap: () => AddDownloadDialog.show(context),
        ),
        const SizedBox(width: 8),
        _OutlineButton(
          label: 'Add Torrent',
          icon: Icons.electrical_services_rounded,
          onTap: () {},
        ),
      ],
    );
  }
}

class _GradientButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  const _GradientButton({required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          gradient: ThemeConstants.primaryGradient,
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: ThemeConstants.primaryBlue.withValues(alpha: 0.3),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 16),
            const SizedBox(width: 6),
            Text(label,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _OutlineButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  const _OutlineButton({required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 15),
      label: Text(label, style: const TextStyle(fontSize: 13)),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        side: BorderSide(color: theme.dividerTheme.color ?? Colors.grey),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  final NetworkStats stats;
  const _StatsRow({required this.stats});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatCard(
            label: 'Download Speed',
            value: _formatSpeed(stats.globalSpeedBps),
            icon: Icons.arrow_downward_rounded,
            color: ThemeConstants.accentGreen,
            sublabel: 'Current',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            label: 'Active Downloads',
            value: '${stats.activeDownloads}',
            icon: Icons.download_rounded,
            color: ThemeConstants.primaryBlue,
            sublabel: '${stats.queuedDownloads} in queue',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            label: 'Connections',
            value: '${stats.activeConnections}',
            icon: Icons.cable_rounded,
            color: ThemeConstants.accentCyan,
            sublabel: 'TCP connections',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            label: 'Session Total',
            value: _formatSize(stats.totalDownloaded),
            icon: Icons.storage_rounded,
            color: ThemeConstants.accentPurple,
            sublabel: 'Downloaded today',
          ),
        ),
      ],
    );
  }

  String _formatSpeed(int bps) {
    if (bps < 1024) return '$bps B/s';
    if (bps < 1024 * 1024) return '${(bps / 1024).toStringAsFixed(1)} KB/s';
    return '${(bps / (1024 * 1024)).toStringAsFixed(1)} MB/s';
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}

class _StatCard extends StatefulWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String sublabel;
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.sublabel,
  });

  @override
  State<_StatCard> createState() => _StatCardState();
}

class _StatCardState extends State<_StatCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = theme.extension<AeroGetThemeExtension>() ?? AeroGetThemeExtension.dark;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _hovered ? ext.cardHoverColor : theme.cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _hovered
                ? widget.color.withValues(alpha: 0.3)
                : (theme.dividerTheme.color ?? Colors.transparent),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: widget.color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(widget.icon, color: widget.color, size: 16),
                ),
                const Spacer(),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: widget.color,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(widget.value,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                )),
            const SizedBox(height: 2),
            Text(widget.label,
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 12)),
            const SizedBox(height: 4),
            Text(widget.sublabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: widget.color.withValues(alpha: 0.8),
                  fontWeight: FontWeight.w500,
                )),
          ],
        ),
      ),
    );
  }
}

class _SpeedGraphCard extends StatelessWidget {
  final NetworkStats stats;
  const _SpeedGraphCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = theme.extension<AeroGetThemeExtension>() ?? AeroGetThemeExtension.dark;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerTheme.color ?? Colors.transparent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Network Speed', style: theme.textTheme.titleMedium),
                  Text('Last 60 seconds', style: theme.textTheme.bodySmall),
                ],
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: ThemeConstants.accentGreen.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                            color: ThemeConstants.accentGreen,
                            shape: BoxShape.circle)),
                    const SizedBox(width: 5),
                    const Text('Live',
                        style: TextStyle(
                            color: ThemeConstants.accentGreen,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 160,
            child: stats.speedHistory.isEmpty
                ? const Center(child: Text('No data yet...'))
                : LineChart(
                    LineChartData(
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => FlLine(
                          color: ext.progressTrackColor,
                          strokeWidth: 1,
                        ),
                      ),
                      titlesData: FlTitlesData(
                        show: true,
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            interval: 10,
                            getTitlesWidget: (value, _) => Text(
                              '${value.toInt()}s',
                              style: TextStyle(
                                color: theme.textTheme.bodySmall?.color,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 50,
                            getTitlesWidget: (value, _) {
                              final mb = value / (1024 * 1024);
                              return Text(
                                '${mb.toStringAsFixed(0)} MB',
                                style: TextStyle(
                                  color: theme.textTheme.bodySmall?.color,
                                  fontSize: 10,
                                ),
                              );
                            },
                          ),
                        ),
                        rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                      ),
                      borderData: FlBorderData(show: false),
                      lineTouchData: LineTouchData(
                        touchTooltipData: LineTouchTooltipData(
                          getTooltipItems: (spots) => spots
                              .map((s) => LineTooltipItem(
                                    _formatSpeed(s.y.toInt()),
                                    const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600),
                                  ))
                              .toList(),
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: stats.speedHistory
                              .asMap()
                              .entries
                              .map((e) => FlSpot(e.key.toDouble(), e.value.toDouble()))
                              .toList(),
                          isCurved: true,
                          curveSmoothness: 0.35,
                          color: ThemeConstants.primaryBlue,
                          barWidth: 2.5,
                          dotData: const FlDotData(show: false),
                          belowBarData: BarAreaData(
                            show: true,
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                ThemeConstants.primaryBlue.withValues(alpha: 0.3),
                                ThemeConstants.primaryBlue.withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  String _formatSpeed(int bps) {
    if (bps < 1024) return '$bps B/s';
    if (bps < 1024 * 1024) return '${(bps / 1024).toStringAsFixed(1)} KB/s';
    return '${(bps / (1024 * 1024)).toStringAsFixed(1)} MB/s';
  }
}

class _ActiveDownloadsSection extends StatelessWidget {
  final List<Download> downloads;
  const _ActiveDownloadsSection({required this.downloads});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Active Downloads', style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        ...downloads.map((d) => _ActiveDownloadRow(download: d)),
      ],
    );
  }
}

class _ActiveDownloadRow extends StatelessWidget {
  final Download download;
  const _ActiveDownloadRow({required this.download});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.dividerTheme.color ?? Colors.transparent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(download.filename,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    )),
              ),
              const SizedBox(width: 12),
              Text(
                '${(download.progress * 100).toStringAsFixed(1)}%',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: ThemeConstants.primaryBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: download.progress,
              backgroundColor:
                  Theme.of(context).extension<AeroGetThemeExtension>()?.progressTrackColor,
              valueColor: const AlwaysStoppedAnimation<Color>(ThemeConstants.primaryBlue),
              minHeight: 4,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                _formatSize(download.downloadedSize),
                style: theme.textTheme.bodySmall,
              ),
              Text(' / ', style: theme.textTheme.bodySmall),
              Text(
                _formatSize(download.totalSize),
                style: theme.textTheme.bodySmall,
              ),
              const Spacer(),
              Icon(Icons.cable_rounded, size: 12, color: theme.textTheme.bodySmall?.color),
              const SizedBox(width: 3),
              Text('${download.connections} connections', style: theme.textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }

  String _formatSize(int bytes) {
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}

class _QuickActionsCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerTheme.color ?? Colors.transparent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Quick Actions', style: theme.textTheme.titleMedium),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _QuickAction(
                icon: Icons.link_rounded,
                label: 'Paste URL',
                onTap: () => AddDownloadDialog.show(context),
              ),
              _QuickAction(
                icon: Icons.electrical_services_rounded,
                label: 'Add Torrent',
                onTap: () => AddDownloadDialog.show(context),
              ),
              _QuickAction(
                icon: Icons.ondemand_video_rounded,
                label: 'YouTube DL',
                onTap: () => AddDownloadDialog.show(context),
              ),
              _QuickAction(icon: Icons.pause_circle_rounded, label: 'Pause All'),
              _QuickAction(icon: Icons.play_circle_rounded, label: 'Resume All'),
              _QuickAction(icon: Icons.schedule_rounded, label: 'Scheduler'),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const _QuickAction({required this.icon, required this.label, this.onTap});

  @override
  State<_QuickAction> createState() => _QuickActionState();
}

class _QuickActionState extends State<_QuickAction> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = theme.extension<AeroGetThemeExtension>() ?? AeroGetThemeExtension.dark;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: _hovered ? ext.sidebarSelected : ext.progressTrackColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _hovered ? ThemeConstants.primaryBlue.withValues(alpha: 0.4) : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, size: 15,
                  color: _hovered ? ThemeConstants.primaryBlue : theme.iconTheme.color),
              const SizedBox(width: 7),
              Text(widget.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: _hovered ? ThemeConstants.primaryBlue : theme.textTheme.bodyMedium?.color,
                  )),
            ],
          ),
        ),
      ),
    );
  }
}

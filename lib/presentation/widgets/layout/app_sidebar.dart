import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/theme_constants.dart';
import '../../../domain/entities/network_stats.dart';
import '../../pages/main_shell.dart';
import '../../providers/download_provider.dart';
import '../../theme/app_theme.dart';

/// Navigation sidebar
class AppSidebar extends ConsumerWidget {
  final int selectedIndex;

  const AppSidebar({super.key, required this.selectedIndex});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = theme.extension<AeroGetThemeExtension>() ?? AeroGetThemeExtension.dark;
    final stats = ref.watch(networkStatsProvider);

    return Container(
      width: AppConstants.sidebarWidth,
      color: ext.sidebarBackground,
      child: Column(
        children: [
          const SizedBox(height: 8),
          _SidebarSection(
            title: 'NAVIGATION',
            items: [
              _SidebarItem(icon: Icons.dashboard_rounded, label: 'Dashboard', index: 0, selectedIndex: selectedIndex),
              _SidebarItem(
                icon: Icons.download_rounded,
                label: 'Downloads',
                index: 1,
                selectedIndex: selectedIndex,
                badge: stats.activeDownloads > 0 ? '${stats.activeDownloads}' : null,
              ),
            ],
          ),
          const _SidebarDivider(),
          _SidebarSection(
            title: 'CATEGORIES',
            items: [
              _SidebarItem(icon: Icons.movie_rounded, label: 'Videos', index: 3, selectedIndex: selectedIndex, color: const Color(0xFFEF4444)),
              _SidebarItem(icon: Icons.music_note_rounded, label: 'Audio', index: 4, selectedIndex: selectedIndex, color: const Color(0xFF8B5CF6)),
              _SidebarItem(icon: Icons.image_rounded, label: 'Images', index: 5, selectedIndex: selectedIndex, color: const Color(0xFF10B981)),
              _SidebarItem(icon: Icons.description_rounded, label: 'Documents', index: 6, selectedIndex: selectedIndex, color: const Color(0xFF2563EB)),
              _SidebarItem(icon: Icons.folder_zip_rounded, label: 'Archives', index: 7, selectedIndex: selectedIndex, color: const Color(0xFFF59E0B)),
              _SidebarItem(icon: Icons.apps_rounded, label: 'Software', index: 8, selectedIndex: selectedIndex, color: const Color(0xFF06B6D4)),
            ],
          ),
          const _SidebarDivider(),
          _SidebarSection(
            title: 'TOOLS',
            items: [
              _SidebarItem(icon: Icons.schedule_rounded, label: 'Scheduler', index: 9, selectedIndex: selectedIndex),
              _SidebarItem(icon: Icons.extension_rounded, label: 'Plugins', index: 10, selectedIndex: selectedIndex),
              _SidebarItem(icon: Icons.settings_rounded, label: 'Settings', index: 2, selectedIndex: selectedIndex),
            ],
          ),
          const Spacer(),
          _SidebarStatusBar(stats: stats),
        ],
      ),
    );
  }
}

class _SidebarSection extends ConsumerWidget {
  final String title;
  final List<_SidebarItem> items;
  const _SidebarSection({required this.title, required this.items});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = theme.extension<AeroGetThemeExtension>() ?? AeroGetThemeExtension.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(title,
              style: theme.textTheme.labelSmall?.copyWith(
                color: ext.sidebarText.withValues(alpha: 0.5),
                letterSpacing: 1.0,
                fontSize: 10,
              )),
        ),
        ...items,
      ],
    );
  }
}

class _SidebarItem extends ConsumerWidget {
  final IconData icon;
  final String label;
  final int index;
  final int selectedIndex;
  final String? badge;
  final Color? color;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.index,
    required this.selectedIndex,
    this.badge,
    this.color,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = theme.extension<AeroGetThemeExtension>() ?? AeroGetThemeExtension.dark;
    final isSelected = selectedIndex == index && index >= 0;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          hoverColor: ext.sidebarHover,
          onTap: index >= 0 ? () => ref.read(selectedPageProvider.notifier).state = index : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: isSelected ? ext.sidebarSelected : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(icon, size: 17,
                    color: isSelected ? ext.sidebarSelectedText : color ?? ext.sidebarText),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: isSelected ? ext.sidebarSelectedText : ext.sidebarText,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                        fontSize: 13,
                      )),
                ),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: ThemeConstants.primaryBlue,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(badge!,
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarDivider extends StatelessWidget {
  const _SidebarDivider();
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
        height: 1,
        color: Theme.of(context).dividerTheme.color,
      );
}

class _SidebarStatusBar extends StatelessWidget {
  final NetworkStats stats;
  const _SidebarStatusBar({required this.stats});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).dividerTheme.color ?? Colors.transparent),
      ),
      child: Row(
        children: [
          const Icon(Icons.arrow_downward_rounded, size: 13, color: ThemeConstants.accentGreen),
          const SizedBox(width: 4),
          Text(_formatSpeed(stats.globalSpeedBps),
              style: const TextStyle(color: ThemeConstants.accentGreen, fontSize: 11, fontWeight: FontWeight.w600)),
          const Spacer(),
          Container(
            width: 6, height: 6,
            decoration: BoxDecoration(
              color: stats.activeDownloads > 0 ? ThemeConstants.accentGreen : const Color(0xFF4B5563),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            stats.activeDownloads > 0 ? 'Active' : 'Idle',
            style: TextStyle(
              color: stats.activeDownloads > 0 ? ThemeConstants.accentGreen : const Color(0xFF6B7280),
              fontSize: 11,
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

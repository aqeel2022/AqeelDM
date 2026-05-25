import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/theme_constants.dart';
import '../../providers/download_provider.dart';
import '../../pages/main_shell.dart';
import '../../providers/settings_provider.dart';
import '../../theme/app_theme.dart';
import '../downloads/add_download_dialog.dart';

/// Custom window titlebar — draggable with window controls
class AppTitlebar extends ConsumerWidget {
  const AppTitlebar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = theme.extension<AeroGetThemeExtension>() ?? AeroGetThemeExtension.dark;

    return GestureDetector(
      onPanStart: (_) => windowManager.startDragging(),
      child: Container(
        height: AppConstants.titlebarHeight,
        color: ext.titlebarBackground,
        child: Row(
          children: [
            const SizedBox(width: 16),
            // App logo + name
            _buildLogo(theme),
            const SizedBox(width: 12),
            // Search bar (center)
            Expanded(child: _buildSearchBar(context, theme)),
            const SizedBox(width: 12),
            // Action buttons
            _buildActions(context, ref, theme, ext),
            // Window controls
            _buildWindowControls(context),
          ],
        ),
      ),
    );
  }

  Widget _buildLogo(ThemeData theme) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            gradient: ThemeConstants.primaryGradient,
            borderRadius: BorderRadius.circular(6),
          ),
          child: const Icon(Icons.download_rounded, color: Colors.white, size: 14),
        ),
        const SizedBox(width: 8),
        Text(
          'AqeelDM',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }

  Widget _buildSearchBar(BuildContext context, ThemeData theme) {
    return Container(
      height: 28,
      constraints: const BoxConstraints(maxWidth: 360),
      child: Consumer(
        builder: (context, ref, _) {
          final query = ref.watch(downloadsProvider.select((s) => s.searchQuery));

          return TextField(
            style: theme.textTheme.bodySmall,
            controller: TextEditingController.fromValue(
              TextEditingValue(
                text: query,
                selection: TextSelection.collapsed(offset: query.length),
              ),
            ),
            onChanged: (q) {
              ref.read(downloadsProvider.notifier).setSearchQuery(q);
              final page = ref.read(selectedPageProvider);
              if (q.isNotEmpty && page != 1 && (page < 3 || page > 8)) {
                ref.read(selectedPageProvider.notifier).state = 1;
              }
            },
            decoration: InputDecoration(
              hintText: 'Search downloads...',
              prefixIcon: const Icon(Icons.search_rounded, size: 15),
              suffixIcon: query.isNotEmpty
                  ? InkWell(
                      onTap: () => ref.read(downloadsProvider.notifier).setSearchQuery(''),
                      child: const Icon(Icons.close_rounded, size: 14),
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide.none,
              ),
              filled: true,
              fillColor: theme.colorScheme.surface.withValues(alpha: 0.5),
              contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
              isDense: true,
            ),
          );
        },
      ),
    );
  }

  Widget _buildActions(BuildContext context, WidgetRef ref, ThemeData theme,
      AeroGetThemeExtension ext) {
    final themeMode = ref.watch(themeModeProvider);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _TitlebarIconButton(
          icon: Icons.add_rounded,
          tooltip: 'New Download',
          onTap: () => _showAddDownloadDialog(context),
          isAccent: true,
        ),
        const SizedBox(width: 4),
        _TitlebarIconButton(
          icon: themeMode == ThemeMode.dark
              ? Icons.light_mode_rounded
              : Icons.dark_mode_rounded,
          tooltip: 'Toggle Theme',
          onTap: () => ref.read(themeModeProvider.notifier).toggle(),
        ),
        const SizedBox(width: 4),
        _TitlebarIconButton(
          icon: Icons.settings_rounded,
          tooltip: 'Settings',
          onTap: () {
            ref.read(selectedPageProvider.notifier).state = 2; // Route to settings
          },
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildWindowControls(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _WindowButton(
          color: const Color(0xFFFFBD2E),
          icon: Icons.remove_rounded,
          onTap: () => windowManager.minimize(),
        ),
        _WindowButton(
          color: const Color(0xFF28CA42),
          icon: Icons.crop_square_rounded,
          onTap: () async {
            final isMaximized = await windowManager.isMaximized();
            if (isMaximized) {
              await windowManager.unmaximize();
            } else {
              await windowManager.maximize();
            }
          },
        ),
        _WindowButton(
          color: const Color(0xFFFF5F57),
          icon: Icons.close_rounded,
          onTap: () => windowManager.hide(),
        ),
        const SizedBox(width: 12),
      ],
    );
  }

  void _showAddDownloadDialog(BuildContext context) {
    AddDownloadDialog.show(context);
  }
}

class _TitlebarIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool isAccent;

  const _TitlebarIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.isAccent = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: 28,
          height: 28,
          decoration: isAccent
              ? BoxDecoration(
                  gradient: ThemeConstants.primaryGradient,
                  borderRadius: BorderRadius.circular(6),
                )
              : null,
          child: Icon(
            icon,
            size: 15,
            color: isAccent
                ? Colors.white
                : theme.iconTheme.color,
          ),
        ),
      ),
    );
  }
}

class _WindowButton extends StatefulWidget {
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  const _WindowButton({
    required this.color,
    required this.icon,
    required this.onTap,
  });

  @override
  State<_WindowButton> createState() => _WindowButtonState();
}

class _WindowButtonState extends State<_WindowButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          width: 14,
          height: 14,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
          ),
          child: _hovered
              ? Icon(widget.icon,
                  size: 9, color: Colors.black.withValues(alpha: 0.7))
              : null,
        ),
      ),
    );
  }
}

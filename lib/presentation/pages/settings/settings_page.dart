import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/theme_constants.dart';
import '../../providers/settings_provider.dart';
import '../../theme/app_theme.dart';
import '../../../core/services/extension_installer.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final theme = Theme.of(context);

    return Container(
      color: theme.scaffoldBackgroundColor,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Settings categories sidebar
          _SettingsSidebar(),
          // Settings content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('General Settings', style: theme.textTheme.headlineLarge),
                  Text('Configure AeroGet to your preference',
                      style: theme.textTheme.bodySmall),
                  const SizedBox(height: 24),
                  _SettingsSection(
                    title: 'Downloads',
                    children: [
                      _SettingsTile(
                        icon: Icons.folder_rounded,
                        title: 'Default Download Path',
                        subtitle: settings.defaultDownloadPath.isEmpty
                            ? 'Not set (uses system Downloads folder)'
                            : settings.defaultDownloadPath,
                        trailing: ElevatedButton.icon(
                          onPressed: () {},
                          icon: const Icon(Icons.folder_open_rounded, size: 14),
                          label: const Text('Browse'),
                        ),
                      ),
                      _SettingsTile(
                        icon: Icons.cable_rounded,
                        title: 'Default Connections',
                        subtitle: 'Parallel connections per download',
                        trailing: _NumberStepper(
                          value: settings.defaultConnections,
                          min: 1,
                          max: 32,
                          onChanged: (v) => ref
                              .read(appSettingsProvider.notifier)
                              .update((s) => s.copyWith(defaultConnections: v)),
                        ),
                      ),
                      _SettingsTile(
                        icon: Icons.download_for_offline_rounded,
                        title: 'Max Concurrent Downloads',
                        subtitle: 'How many files download simultaneously',
                        trailing: _NumberStepper(
                          value: settings.maxConcurrentDownloads,
                          min: 1,
                          max: 20,
                          onChanged: (v) => ref
                              .read(appSettingsProvider.notifier)
                              .setMaxConcurrentDownloads(v),
                        ),
                      ),
                      _SettingsTile(
                        icon: Icons.play_arrow_rounded,
                        title: 'Auto-start Downloads',
                        subtitle: 'Start downloads immediately when added',
                        trailing: Switch(
                          value: settings.autoStartDownloads,
                          onChanged: (_) => ref
                              .read(appSettingsProvider.notifier)
                              .toggleAutoStart(),
                          activeColor: ThemeConstants.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _SettingsSection(
                    title: 'Appearance',
                    children: [
                      _SettingsTile(
                        icon: Icons.dark_mode_rounded,
                        title: 'Theme',
                        subtitle: 'Choose between dark and light mode',
                        trailing: _ThemeSelector(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _SettingsSection(
                    title: 'Notifications',
                    children: [
                      _SettingsTile(
                        icon: Icons.notifications_rounded,
                        title: 'Show Notifications',
                        subtitle: 'Desktop notifications when downloads complete',
                        trailing: Switch(
                          value: settings.showNotifications,
                          onChanged: (_) => ref
                              .read(appSettingsProvider.notifier)
                              .toggleNotifications(),
                          activeColor: ThemeConstants.primaryBlue,
                        ),
                      ),
                      _SettingsTile(
                        icon: Icons.minimize_rounded,
                        title: 'Minimize to System Tray',
                        subtitle: 'Keep running in background when closed',
                        trailing: Switch(
                          value: settings.minimizeToTray,
                          onChanged: (v) => ref
                              .read(appSettingsProvider.notifier)
                              .update((s) => s.copyWith(minimizeToTray: v)),
                          activeColor: ThemeConstants.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _SettingsSection(
                    title: 'Privacy & Security',
                    children: [
                      _SettingsTile(
                        icon: Icons.verified_user_rounded,
                        title: 'No Telemetry',
                        subtitle: 'AeroGet never collects usage data',
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: ThemeConstants.accentGreen.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text('Always On',
                              style: TextStyle(
                                  color: ThemeConstants.accentGreen,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                      _SettingsTile(
                        icon: Icons.security_rounded,
                        title: 'SHA256 Verification',
                        subtitle: 'Verify file integrity after download',
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: ThemeConstants.accentGreen.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text('Always On',
                              style: TextStyle(
                                  color: ThemeConstants.accentGreen,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _SettingsSection(
                    title: 'Browser Extension',
                    children: [
                      _SettingsTile(
                        icon: Icons.extension_rounded,
                        title: 'Aqeel DM Browser Extension',
                        subtitle: 'Install the extension to capture downloads automatically',
                        trailing: OutlinedButton.icon(
                          onPressed: () => ExtensionInstaller.installExtension(),
                          icon: const Icon(Icons.install_desktop_rounded, size: 14),
                          label: const Text('Install Now'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
                  // Version info
                  _VersionInfoCard(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsSidebar extends StatefulWidget {
  @override
  State<_SettingsSidebar> createState() => _SettingsSidebarState();
}

class _SettingsSidebarState extends State<_SettingsSidebar> {
  int _selected = 0;
  final _items = const [
    (Icons.tune_rounded, 'General'),
    (Icons.download_rounded, 'Downloads'),
    (Icons.palette_rounded, 'Appearance'),
    (Icons.notifications_rounded, 'Notifications'),
    (Icons.lan_rounded, 'Network & Proxy'),
    (Icons.security_rounded, 'Security'),
    (Icons.extension_rounded, 'Plugins'),
    (Icons.update_rounded, 'Updates'),
    (Icons.info_outline_rounded, 'About'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = theme.extension<AeroGetThemeExtension>() ?? AeroGetThemeExtension.dark;
    return Container(
      width: 200,
      color: ext.sidebarBackground,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: _items.asMap().entries.map((entry) {
          final isSelected = entry.key == _selected;
          return Container(
            margin: const EdgeInsets.only(bottom: 2),
            child: InkWell(
              borderRadius: BorderRadius.circular(7),
              onTap: () => setState(() => _selected = entry.key),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? ext.sidebarSelected : Colors.transparent,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Row(
                  children: [
                    Icon(entry.value.$1, size: 16,
                        color: isSelected ? ext.sidebarSelectedText : ext.sidebarText),
                    const SizedBox(width: 9),
                    Text(entry.value.$2,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: isSelected ? ext.sidebarSelectedText : ext.sidebarText,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                          fontSize: 13,
                        )),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _SettingsSection({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.titleLarge),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: theme.cardTheme.color,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.dividerTheme.color ?? Colors.transparent),
          ),
          child: Column(
            children: children.asMap().entries.map((entry) {
              return Column(
                children: [
                  entry.value,
                  if (entry.key < children.length - 1)
                    Divider(height: 1, color: theme.dividerTheme.color),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 20, color: ThemeConstants.primaryBlue),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 16), trailing!],
        ],
      ),
    );
  }
}

class _NumberStepper extends StatelessWidget {
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  const _NumberStepper({required this.value, required this.min, required this.max, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StepButton(icon: Icons.remove_rounded, onTap: value > min ? () => onChanged(value - 1) : null),
        Container(
          width: 40,
          alignment: Alignment.center,
          child: Text('$value', style: theme.textTheme.titleMedium),
        ),
        _StepButton(icon: Icons.add_rounded, onTap: value < max ? () => onChanged(value + 1) : null),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const _StepButton({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: Theme.of(context).dividerTheme.color,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 14),
      ),
    );
  }
}

class _ThemeSelector extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return SegmentedButton<ThemeMode>(
      segments: const [
        ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_rounded, size: 14), label: Text('Dark')),
        ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_rounded, size: 14), label: Text('Light')),
        ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_rounded, size: 14), label: Text('System')),
      ],
      selected: {themeMode},
      onSelectionChanged: (modes) {
        final mode = modes.first;
        switch (mode) {
          case ThemeMode.dark: ref.read(themeModeProvider.notifier).setDark();
          case ThemeMode.light: ref.read(themeModeProvider.notifier).setLight();
          case ThemeMode.system: ref.read(themeModeProvider.notifier).setSystem();
        }
      },
    );
  }
}

class _VersionInfoCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            ThemeConstants.primaryBlue.withValues(alpha: 0.15),
            ThemeConstants.accentPurple.withValues(alpha: 0.15),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ThemeConstants.primaryBlue.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: ThemeConstants.primaryGradient,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.download_rounded, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('AeroGet', style: theme.textTheme.titleLarge),
              Text('Version 1.0.0 • Open Source • MIT License',
                  style: theme.textTheme.bodySmall),
            ],
          ),
          const Spacer(),
          OutlinedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.update_rounded, size: 14),
            label: const Text('Check for Updates'),
          ),
        ],
      ),
    );
  }
}

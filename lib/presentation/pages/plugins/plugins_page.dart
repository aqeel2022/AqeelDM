import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/constants/theme_constants.dart';
import '../../theme/app_theme.dart';

class PluginsPage extends StatefulWidget {
  const PluginsPage({super.key});

  @override
  State<PluginsPage> createState() => _PluginsPageState();
}

class _PluginsPageState extends State<PluginsPage> {
  final List<Map<String, dynamic>> _installedPlugins = [
    {
      'name': 'YouTube High-Speed Extractor',
      'version': 'v1.4.2',
      'desc': 'Optimizes multi-threaded sniffing for 4K video streams on YouTube.',
      'enabled': true,
      'author': 'AeroGet Core',
    },
    {
      'name': 'Torrent Magnet Link Sniffer',
      'version': 'v2.0.1',
      'desc': 'Enables immediate indexing and metadata pre-fetching for .torrent files.',
      'enabled': true,
      'author': 'librqbit community',
    },
    {
      'name': 'HLS / M3U8 Stream Fetcher',
      'version': 'v1.1.0',
      'desc': 'Automatically detects dynamic HLS streaming fragments and merges them seamlessly.',
      'enabled': false,
      'author': 'AeroGet Developers',
    }
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = theme.extension<AeroGetThemeExtension>() ?? AeroGetThemeExtension.dark;

    return Container(
      color: theme.scaffoldBackgroundColor,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                ShaderMask(
                  shaderCallback: (bounds) => ThemeConstants.primaryGradient.createShader(bounds),
                  child: const Icon(Icons.extension_rounded, size: 36, color: Colors.white),
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Plugins & Extensions', style: theme.textTheme.headlineLarge),
                    Text('Extend AeroGet capabilities with browser integration and plugins',
                        style: theme.textTheme.bodySmall),
                  ],
                ),
              ],
            ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.1, end: 0),
            const SizedBox(height: 24),

            // Browser Extensions Integration Card
            _buildBrowserIntegrationCard(context),
            const SizedBox(height: 28),

            // Installed Plugins Header
            Text('Installed Plugins', style: theme.textTheme.titleLarge)
                .animate()
                .fadeIn(delay: 200.ms, duration: 300.ms),
            const SizedBox(height: 12),

            // Plugins List
            ..._installedPlugins.asMap().entries.map((entry) {
              final index = entry.key;
              final p = entry.value;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.cardTheme.color,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.dividerTheme.color ?? Colors.transparent),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: ThemeConstants.primaryBlue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.settings_input_component_rounded,
                          color: p['enabled'] ? ThemeConstants.primaryBlue : Colors.grey, size: 20),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(p['name'],
                                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: theme.dividerTheme.color,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(p['version'], style: const TextStyle(fontSize: 10, color: Colors.grey)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(p['desc'], style: theme.textTheme.bodySmall?.copyWith(fontSize: 12)),
                          const SizedBox(height: 6),
                          Text('Author: ${p['author']}',
                              style: theme.textTheme.labelSmall?.copyWith(fontSize: 10, color: Colors.grey)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Switch(
                      value: p['enabled'],
                      onChanged: (val) {
                        setState(() {
                          _installedPlugins[index]['enabled'] = val;
                        });
                      },
                      activeColor: ThemeConstants.primaryBlue,
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: (250 + index * 50).ms, duration: 300.ms).slideY(begin: 0.05, end: 0);
            }),

            const SizedBox(height: 24),
            // Plugin SDK Callout
            _buildSdkCallout(context),
          ],
        ),
      ),
    );
  }

  Widget _buildBrowserIntegrationCard(BuildContext context) {
    final theme = Theme.of(context);
    final ext = theme.extension<AeroGetThemeExtension>() ?? AeroGetThemeExtension.dark;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            ThemeConstants.primaryBlue.withValues(alpha: 0.08),
            ThemeConstants.accentCyan.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ThemeConstants.primaryBlue.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: ThemeConstants.primaryGradient,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.open_in_browser_rounded, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Browser Extensions Integration',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    Text('Automatically capture download links directly from Google Chrome, Firefox, or Edge',
                        style: theme.textTheme.bodySmall?.copyWith(fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildBrowserItem(context, 'Google Chrome', Icons.chrome_reader_mode_rounded, 'Active'),
              _buildBrowserItem(context, 'Mozilla Firefox', Icons.web_rounded, 'Ready to Install'),
              _buildBrowserItem(context, 'Microsoft Edge', Icons.explore_rounded, 'Ready to Install'),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(delay: 150.ms, duration: 300.ms).slideY(begin: 0.05, end: 0);
  }

  Widget _buildBrowserItem(BuildContext context, String name, IconData icon, String status) {
    final theme = Theme.of(context);
    final isActive = status == 'Active';

    return Column(
      children: [
        Icon(icon, size: 32, color: isActive ? ThemeConstants.primaryBlue : Colors.grey),
        const SizedBox(height: 8),
        Text(name, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 13)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: isActive
                ? ThemeConstants.accentGreen.withValues(alpha: 0.15)
                : theme.dividerTheme.color,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            status,
            style: TextStyle(
              color: isActive ? ThemeConstants.accentGreen : Colors.grey,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSdkCallout(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.dividerTheme.color?.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerTheme.color ?? Colors.transparent),
      ),
      child: Row(
        children: [
          const Icon(Icons.code_rounded, color: ThemeConstants.primaryBlue, size: 24),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Developer SDK available',
                    style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
                Text('Build custom extensions and download parsers using our modular Rust/Dart FFI API.',
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 16),
          OutlinedButton(
            onPressed: () {},
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Read SDK Docs', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 400.ms, duration: 300.ms);
  }
}

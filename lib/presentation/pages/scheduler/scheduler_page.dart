import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/constants/theme_constants.dart';
import '../../theme/app_theme.dart';

class SchedulerPage extends StatefulWidget {
  const SchedulerPage({super.key});

  @override
  State<SchedulerPage> createState() => _SchedulerPageState();
}

class _SchedulerPageState extends State<SchedulerPage> {
  bool _schedulerEnabled = false;
  TimeOfDay _startTime = const TimeOfDay(hour: 2, minute: 0);
  TimeOfDay _stopTime = const TimeOfDay(hour: 6, minute: 0);
  bool _speedLimitEnabled = false;
  int _speedLimitMbps = 10;
  String _completionAction = 'None';
  final List<String> _actions = ['None', 'Shutdown Computer', 'Sleep', 'Hibernate', 'Exit AeroGet'];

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
            Row(
              children: [
                ShaderMask(
                  shaderCallback: (bounds) => ThemeConstants.primaryGradient.createShader(bounds),
                  child: const Icon(Icons.schedule_rounded, size: 36, color: Colors.white),
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Smart Scheduler', style: theme.textTheme.headlineLarge),
                    Text('Automate your downloads during off-peak hours', style: theme.textTheme.bodySmall),
                  ],
                ),
                const Spacer(),
                Switch(
                  value: _schedulerEnabled,
                  onChanged: (val) {
                    setState(() {
                      _schedulerEnabled = val;
                    });
                  },
                  activeColor: ThemeConstants.primaryBlue,
                ),
              ],
            ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.1, end: 0),
            const SizedBox(height: 24),

            // Scheduler Details
            AnimatedOpacity(
              opacity: _schedulerEnabled ? 1.0 : 0.6,
              duration: const Duration(milliseconds: 200),
              child: IgnorePointer(
                ignoring: !_schedulerEnabled,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSection(
                      title: 'Download Window',
                      children: [
                        _buildTile(
                          icon: Icons.play_circle_outline_rounded,
                          title: 'Start Queue At',
                          subtitle: 'Automatically resume all queued downloads',
                          trailing: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showTimePicker(
                                context: context,
                                initialTime: _startTime,
                              );
                              if (picked != null) {
                                setState(() => _startTime = picked);
                              }
                            },
                            icon: const Icon(Icons.access_time_rounded, size: 14),
                            label: Text(_startTime.format(context)),
                          ),
                        ),
                        _buildTile(
                          icon: Icons.pause_circle_outline_rounded,
                          title: 'Pause Queue At',
                          subtitle: 'Automatically pause running downloads to save bandwidth',
                          trailing: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showTimePicker(
                                context: context,
                                initialTime: _stopTime,
                              );
                              if (picked != null) {
                                setState(() => _stopTime = picked);
                              }
                            },
                            icon: const Icon(Icons.access_time_rounded, size: 14),
                            label: Text(_stopTime.format(context)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    _buildSection(
                      title: 'Smart Speed Limits',
                      children: [
                        _buildTile(
                          icon: Icons.speed_rounded,
                          title: 'Scheduled Bandwidth Throttling',
                          subtitle: 'Limit download speed during the schedule window',
                          trailing: Switch(
                            value: _speedLimitEnabled,
                            onChanged: (val) {
                              setState(() => _speedLimitEnabled = val);
                            },
                            activeColor: ThemeConstants.primaryBlue,
                          ),
                        ),
                        if (_speedLimitEnabled)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                            child: Row(
                              children: [
                                const Icon(Icons.arrow_right_rounded, size: 20, color: ThemeConstants.primaryBlue),
                                const SizedBox(width: 8),
                                Text('Maximum Speed:', style: theme.textTheme.bodyMedium),
                                const Spacer(),
                                SizedBox(
                                  width: 150,
                                  child: Slider(
                                    value: _speedLimitMbps.toDouble(),
                                    min: 1,
                                    max: 100,
                                    divisions: 99,
                                    label: '$_speedLimitMbps Mbps',
                                    activeColor: ThemeConstants.primaryBlue,
                                    onChanged: (v) {
                                      setState(() => _speedLimitMbps = v.round());
                                    },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text('$_speedLimitMbps Mbps',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              ],
                            ),
                          ).animate().fadeIn(duration: 150.ms),
                      ],
                    ),
                    const SizedBox(height: 20),

                    _buildSection(
                      title: 'Post-Completion Actions',
                      children: [
                        _buildTile(
                          icon: Icons.power_settings_new_rounded,
                          title: 'Upon Queue Completion',
                          subtitle: 'Perform action when all downloads finish',
                          trailing: DropdownButton<String>(
                            value: _completionAction,
                            underline: const SizedBox(),
                            dropdownColor: ext.sidebarBackground,
                            items: _actions.map((act) {
                              return DropdownMenuItem<String>(
                                value: act,
                                child: Text(act, style: const TextStyle(fontSize: 13)),
                              );
                            }).toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _completionAction = v);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection({required String title, required List<Widget> children}) {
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
    ).animate().fadeIn(delay: 100.ms, duration: 300.ms).slideY(begin: 0.05, end: 0);
  }

  Widget _buildTile({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailing,
  }) {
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
          if (trailing != null) ...[const SizedBox(width: 16), trailing],
        ],
      ),
    );
  }
}

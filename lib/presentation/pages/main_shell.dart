import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import '../widgets/layout/app_sidebar.dart';
import '../widgets/layout/app_titlebar.dart';
import 'dashboard/dashboard_page.dart';
import 'downloads/downloads_page.dart';
import 'settings/settings_page.dart';
import 'scheduler/scheduler_page.dart';
import 'plugins/plugins_page.dart';
import '../../core/services/websocket_server.dart';
import '../../core/services/extension_installer.dart';
import '../../core/services/update_service.dart';
import '../widgets/downloads/download_progress_popup.dart';

/// Main shell page index provider
final selectedPageProvider = StateProvider<int>((ref) => 0);

/// The main application shell — wraps Titlebar + Sidebar + Content
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> with WindowListener {
  bool _wasVisibleBefore = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    // Check and prompt extension installation once
    ExtensionInstaller.checkAndInstall();

    // Check for application updates from GitHub
    WidgetsBinding.instance.addPostFrameCallback((_) {
      UpdateService.checkAndPromptUpdate(context);
    });

    // Start WebSocket server
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(webSocketServerProvider).start();
    });
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  static const _pages = [
    DashboardPage(), // 0
    DownloadsPage(), // 1
    SettingsPage(), // 2
    DownloadsPage(), // 3 (Videos)
    DownloadsPage(), // 4 (Audio)
    DownloadsPage(), // 5 (Images)
    DownloadsPage(), // 6 (Documents)
    DownloadsPage(), // 7 (Archives)
    DownloadsPage(), // 8 (Software)
    SchedulerPage(), // 9
    PluginsPage(), // 10
  ];

  @override
  Widget build(BuildContext context) {
    final selectedPage = ref.watch(selectedPageProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          const AppTitlebar(),
          Expanded(
            child: Row(
              children: [
                AppSidebar(selectedIndex: selectedPage),
                Expanded(
                  child: ClipRect(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (child, animation) {
                        return FadeTransition(
                          opacity: animation,
                          child: child,
                        );
                      },
                      child: KeyedSubtree(
                        key: ValueKey(selectedPage),
                        child: _pages[selectedPage],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

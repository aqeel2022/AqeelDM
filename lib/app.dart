import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'presentation/theme/app_theme.dart';
import 'presentation/pages/main_shell.dart';
import 'presentation/providers/settings_provider.dart';
import 'presentation/pages/downloads/standalone_download_popup.dart';

import 'package:window_manager/window_manager.dart';
import 'package:system_tray/system_tray.dart';
import 'dart:io';

class AeroGetApp extends ConsumerStatefulWidget {
  const AeroGetApp({super.key});

  @override
  ConsumerState<AeroGetApp> createState() => _AeroGetAppState();
}

class _AeroGetAppState extends ConsumerState<AeroGetApp> with WindowListener {
  final SystemTray _systemTray = SystemTray();
  final AppWindow _appWindow = AppWindow();

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    _initSystemTray();
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  Future<void> _initSystemTray() async {
    // We need an absolute or relative path for system_tray. It uses the bundled asset if specified in pubspec.
    // Or we can use a built-in default if available. We'll use the generated icon.
    // In production, the executable directory is the base.
    String iconPath = Platform.isWindows ? 'windows/runner/resources/app_icon.ico' : '';
    // if compiled, it's inside data/flutter_assets or similar.
    // Actually system_tray recommends providing an asset path. We should add assets/icons/app_icon.png to pubspec.
    // Wait, system_tray on windows uses 'app_icon.ico' from the root if not packed properly.
    
    await _systemTray.initSystemTray(
      title: "AqeelDM",
      iconPath: iconPath,
    );

    final Menu menu = Menu();
    await menu.buildFrom([
      MenuItemLabel(label: 'Show AqeelDM', onClicked: (menuItem) async {
        _appWindow.show();
        await windowManager.restore();
        windowManager.focus();
      }),
      MenuSeparator(),
      MenuItemLabel(label: 'Exit', onClicked: (menuItem) {
        windowManager.destroy();
        exit(0);
      }),
    ]);

    await _systemTray.setContextMenu(menu);

    _systemTray.registerSystemTrayEventHandler((eventName) async {
      if (eventName == kSystemTrayEventClick) {
        _appWindow.show();
        await windowManager.restore();
        windowManager.focus();
      } else if (eventName == kSystemTrayEventRightClick) {
        _systemTray.popUpContextMenu();
      }
    });
  }

  @override
  void onWindowClose() async {
    // Instead of exiting, hide to system tray!
    bool isPreventClose = await windowManager.isPreventClose();
    if (isPreventClose) {
      await windowManager.hide();
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'AqeelDM',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      home: const MainShell(),
    );
  }
}

class AeroGetPopupApp extends StatelessWidget {
  final String downloadId;
  final String url;
  final String filename;
  final String savePath;
  final bool isExists;

  const AeroGetPopupApp({
    super.key,
    required this.downloadId,
    required this.url,
    required this.filename,
    required this.savePath,
    this.isExists = false,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AeroGet Download Progress',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark, // Default dark for sleek premium look
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      home: StandaloneDownloadPopup(
        downloadId: downloadId,
        url: url,
        filename: filename,
        savePath: savePath,
        isExists: isExists,
      ),
    );
  }
}

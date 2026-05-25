import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Theme mode provider
final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>(
  (ref) => ThemeModeNotifier(),
);

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(ThemeMode.dark);

  void setDark() => state = ThemeMode.dark;
  void setLight() => state = ThemeMode.light;
  void setSystem() => state = ThemeMode.system;
  void toggle() => state = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
}

/// App settings provider
final appSettingsProvider = StateNotifierProvider<AppSettingsNotifier, AppSettings>(
  (ref) => AppSettingsNotifier(),
);

/// App settings model
class AppSettings {
  final String defaultDownloadPath;
  final int defaultConnections;
  final int maxConcurrentDownloads;
  final int globalSpeedLimit; // bytes/sec, 0 = unlimited
  final bool autoStartDownloads;
  final bool showNotifications;
  final bool minimizeToTray;
  final bool startWithSystem;
  final bool checkForUpdates;
  final String proxyType; // none, http, socks5
  final String proxyHost;
  final int proxyPort;
  final bool enableBrowserExtension;
  final bool monitorClipboard;

  const AppSettings({
    this.defaultDownloadPath = '',
    this.defaultConnections = 8,
    this.maxConcurrentDownloads = 3,
    this.globalSpeedLimit = 0,
    this.autoStartDownloads = true,
    this.showNotifications = true,
    this.minimizeToTray = true,
    this.startWithSystem = false,
    this.checkForUpdates = true,
    this.proxyType = 'none',
    this.proxyHost = '',
    this.proxyPort = 0,
    this.enableBrowserExtension = true,
    this.monitorClipboard = false,
  });

  AppSettings copyWith({
    String? defaultDownloadPath,
    int? defaultConnections,
    int? maxConcurrentDownloads,
    int? globalSpeedLimit,
    bool? autoStartDownloads,
    bool? showNotifications,
    bool? minimizeToTray,
    bool? startWithSystem,
    bool? checkForUpdates,
    String? proxyType,
    String? proxyHost,
    int? proxyPort,
    bool? enableBrowserExtension,
    bool? monitorClipboard,
  }) =>
      AppSettings(
        defaultDownloadPath: defaultDownloadPath ?? this.defaultDownloadPath,
        defaultConnections: defaultConnections ?? this.defaultConnections,
        maxConcurrentDownloads: maxConcurrentDownloads ?? this.maxConcurrentDownloads,
        globalSpeedLimit: globalSpeedLimit ?? this.globalSpeedLimit,
        autoStartDownloads: autoStartDownloads ?? this.autoStartDownloads,
        showNotifications: showNotifications ?? this.showNotifications,
        minimizeToTray: minimizeToTray ?? this.minimizeToTray,
        startWithSystem: startWithSystem ?? this.startWithSystem,
        checkForUpdates: checkForUpdates ?? this.checkForUpdates,
        proxyType: proxyType ?? this.proxyType,
        proxyHost: proxyHost ?? this.proxyHost,
        proxyPort: proxyPort ?? this.proxyPort,
        enableBrowserExtension: enableBrowserExtension ?? this.enableBrowserExtension,
        monitorClipboard: monitorClipboard ?? this.monitorClipboard,
      );
}

class AppSettingsNotifier extends StateNotifier<AppSettings> {
  AppSettingsNotifier() : super(const AppSettings());

  void update(AppSettings Function(AppSettings) updater) {
    state = updater(state);
  }

  void setDefaultDownloadPath(String path) =>
      state = state.copyWith(defaultDownloadPath: path);

  void setMaxConcurrentDownloads(int count) =>
      state = state.copyWith(maxConcurrentDownloads: count);

  void setGlobalSpeedLimit(int limit) =>
      state = state.copyWith(globalSpeedLimit: limit);

  void toggleAutoStart() =>
      state = state.copyWith(autoStartDownloads: !state.autoStartDownloads);

  void toggleNotifications() =>
      state = state.copyWith(showNotifications: !state.showNotifications);
}

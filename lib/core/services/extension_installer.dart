import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Service to handle automatic installation of the browser extension
class ExtensionInstaller {
  static const String _prefKey = 'extension_installed_v2';

  /// Checks if the extension setup has been triggered before, and runs it if not.
  static Future<void> checkAndInstall() async {
    if (!Platform.isWindows) return;
    
    try {
      final prefs = await SharedPreferences.getInstance();
      final isInstalled = prefs.getBool(_prefKey) ?? false;
      
      if (!isInstalled) {
        await installExtension();
        await prefs.setBool(_prefKey, true);
      }
    } catch (e) {
      debugPrint('Error in extension check: $e');
    }
  }

  /// Attempts to open the browser extensions page
  static Future<void> installExtension() async {
    if (!Platform.isWindows) return;
    try {
      // Opening chrome://extensions/ requires running chrome directly via cmd on Windows
      await Process.start(
        'cmd',
        ['/c', 'start', 'chrome', 'chrome://extensions/'],
        runInShell: true,
      );
      
      // Also try Edge
      await Process.start(
        'cmd',
        ['/c', 'start', 'msedge', 'edge://extensions/'],
        runInShell: true,
      );
      
      debugPrint('Launched extension installation prompts.');
    } catch (e) {
      debugPrint('Failed to launch browser extension pages: $e');
    }
  }
}

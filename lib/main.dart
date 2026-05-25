import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import 'app.dart';
import 'core/constants/app_constants.dart';
import 'data/database/app_database.dart';
import 'src/rust/frb_generated.dart';

void main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize FFI Bridge
  await RustLib.init();

  // Initialize window manager
  await windowManager.ensureInitialized();

  // Initialize default download path
  try {
    final downloadsDir = await getDownloadsDirectory();
    AppConstants.defaultDownloadPath = downloadsDir != null 
        ? p.join(downloadsDir.path, 'Aqeel DM Downloads')
        : p.join(Platform.environment['USERPROFILE'] ?? 'C:', 'Downloads', 'Aqeel DM Downloads');
  } catch (e) {
    AppConstants.defaultDownloadPath = 'C:\\Downloads\\Aqeel DM Downloads';
  }

  final isPopup = args.contains('--popup');
  String? popupDownloadId;
  String? popupUrl;
  String? popupFilename;
  String? popupSavePath;

  if (isPopup) {
    final popupIndex = args.indexOf('--popup');
    if (popupIndex != -1 && popupIndex + 1 < args.length) {
      popupDownloadId = args[popupIndex + 1];
    }
    final urlIndex = args.indexOf('--url');
    if (urlIndex != -1 && urlIndex + 1 < args.length) {
      popupUrl = args[urlIndex + 1];
    }
    final filenameIndex = args.indexOf('--filename');
    if (filenameIndex != -1 && filenameIndex + 1 < args.length) {
      popupFilename = args[filenameIndex + 1];
    }
    final savePathIndex = args.indexOf('--savepath');
    if (savePathIndex != -1 && savePathIndex + 1 < args.length) {
      popupSavePath = args[savePathIndex + 1];
    }
  }

  final isExists = args.contains('--exists');
  final isBackground = args.contains('--background');

  if (isPopup) {
    const windowOptions = WindowOptions(
      size: Size(600, 440),
      minimumSize: Size(500, 350),
      center: true,
      backgroundColor: Colors.transparent,
      skipTaskbar: false,
      titleBarStyle: TitleBarStyle.hidden,
      title: 'Aqeel Download Manager Progress',
    );

    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });

    runApp(
      ProviderScope(
        child: AeroGetPopupApp(
          downloadId: popupDownloadId ?? '',
          url: popupUrl ?? '',
          filename: popupFilename ?? 'download',
          savePath: popupSavePath ?? '',
          isExists: isExists,
        ),
      ),
    );
  } else {
    const windowOptions = WindowOptions(
      size: Size(1024, 720),
      minimumSize: Size(900, 600),
      center: true,
      skipTaskbar: false,
      titleBarStyle: TitleBarStyle.hidden,
      title: 'Aqeel Download Manager',
    );

    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      if (isBackground) {
        await windowManager.hide();
      } else {
        await windowManager.show();
        await windowManager.focus();
      }
      await windowManager.setPreventClose(true);
    });

    // Initialize database
    final db = AppDatabase(driftDatabase(name: 'aeroget'));

    runApp(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
        ],
        child: const AeroGetApp(),
      ),
    );
  }
}

final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('Database not initialized');
});

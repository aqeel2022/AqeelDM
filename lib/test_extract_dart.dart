import 'dart:ffi';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';
import 'package:aeroget/src/rust/frb_generated.dart';
import 'package:aeroget/src/rust/api/download_api.dart';

void main() async {
  print('Initializing RustLib...');
  await RustLib.init(externalLibrary: ExternalLibrary.open('rust/target/debug/aeroget_core.dll'));
  print('RustLib initialized.');

  final url = 'https://www.youtube.com/watch?v=dQw4w9WgXcQ';
  print('Extracting metadata for: $url');
  
  try {
    final meta = await extractUrlMetadata(url: url);
    print('Title: ${meta.title}');
    print('Is Video: ${meta.isVideo}');
    print('Formats count: ${meta.videoFormats.length}');
    for (var f in meta.videoFormats) {
      print('- ${f.resolution} - ${f.ext} (ID: ${f.formatId})');
    }
  } catch (e) {
    print('Error: $e');
  }
}

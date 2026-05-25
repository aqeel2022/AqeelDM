import 'dart:ffi';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';
import 'package:aeroget/src/rust/frb_generated.dart';
import 'package:aeroget/src/rust/api/download_api.dart';

void main() async {
  await RustLib.init(externalLibrary: ExternalLibrary.open('rust/target/debug/aeroget_core.dll'));
  try {
    final meta = await extractUrlMetadata(url: 'https://www.youtube.com/watch?v=CbTNNGmdwE8');
    print('Formats count: ${meta.videoFormats.length}');
  } catch (e) {
    print('Error: $e');
  }
}

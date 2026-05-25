import 'dart:convert';
import 'dart:io';

void main() async {
  try {
    print('Connecting to websocket...');
    final socket = await WebSocket.connect('ws://127.0.0.1:45678');
    print('Connected!');
    
    socket.listen((message) {
      final data = jsonDecode(message);
      if (data['type'] == 'FORMATS_RESPONSE') {
        print('Formats Response received:');
        final formats = data['formats'] as List;
        print('Number of formats: ${formats.length}');
        for (var f in formats) {
          print('- ${f['resolution']} - ${f['ext']} (ID: ${f['formatId']})');
        }
        exit(0);
      }
    });

    final request = jsonEncode({
      'type': 'GET_FORMATS',
      'url': 'https://www.youtube.com/watch?v=dQw4w9WgXcQ'
    });
    socket.add(request);
    
  } catch (e) {
    print('Error: $e');
  }
}

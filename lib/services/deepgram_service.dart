import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

class DeepgramService {
  final String? apiKey;

  DeepgramService() : apiKey = dotenv.env['DEEPGRAM_API_KEY'];

  bool get isConfigured => apiKey != null && apiKey!.isNotEmpty;

  Stream<String> transcribeStream(Stream<Uint8List> audioStream) {
    final controller = StreamController<String>();

    if (!isConfigured) {
      controller.addError(Exception('Clé Deepgram manquante. Ajoute DEEPGRAM_API_KEY dans .env'));
      return controller.stream;
    }

    _startTranscription(controller, audioStream);
    return controller.stream;
  }

  Future<void> _startTranscription(StreamController<String> controller, Stream<Uint8List> audioStream) async {
    WebSocketChannel? channel;
    StreamSubscription<dynamic>? wsSub;
    StreamSubscription<Uint8List>? audioSub;

    try {
      final uri = Uri.parse(
        'wss://api.deepgram.com/v1/listen'
        '?model=nova-2'
        '&language=fr'
        '&interim_results=true'
        '&encoding=linear16'
        '&sample_rate=16000'
        '&channels=1'
        '&punctuate=true',
      );

      channel = WebSocketChannel.connect(uri, protocols: ['token', apiKey!]);
      final connected = Completer<void>();

      wsSub = channel.stream.listen(
        (raw) {
          final data = jsonDecode(raw as String) as Map<String, dynamic>;
          final type = data['type'] as String?;

          if (type == 'Connected') {
            if (!connected.isCompleted) connected.complete();
            return;
          }

          if (type != 'Results') return;

          final isFinal = data['is_final'] == true;
          final channelData = data['channel'] as Map<String, dynamic>?;
          if (channelData == null) return;

          final alternatives = channelData['alternatives'] as List<dynamic>?;
          if (alternatives == null || alternatives.isEmpty) return;

          final transcript = (alternatives[0] as Map<String, dynamic>)['transcript'] as String?;
          if (transcript == null || transcript.trim().isEmpty) return;

          if (isFinal) {
            controller.add(transcript.trim());
          }
        },
        onError: (e) {
          if (!connected.isCompleted) connected.completeError(e);
          if (!controller.isClosed) controller.addError(e);
        },
        onDone: () {
          if (!connected.isCompleted) connected.complete();
          if (!controller.isClosed) controller.close();
        },
      );

      await connected.future.timeout(Duration(seconds: 10));

      channel.sink.add(jsonEncode({
        'type': 'Settings',
        'encoding': 'linear16',
        'sample_rate': 16000,
        'channels': 1,
      }));

      audioSub = audioStream.listen(
        (chunk) => channel!.sink.add(chunk),
        onError: (e) {
          if (!controller.isClosed) controller.addError(e);
        },
        onDone: () {
          channel?.sink.add(jsonEncode({'type': 'CloseStream'}));
        },
      );
    } catch (e) {
      wsSub?.cancel();
      audioSub?.cancel();
      channel?.sink.close();
      if (!controller.isClosed) controller.addError(e);
    }
  }

  Future<Uint8List> synthesize(String text, {String voice = 'aura-asteria-en'}) async {
    if (!isConfigured) throw Exception('Deepgram API key not configured');

    final response = await http.post(
      Uri.parse('https://api.deepgram.com/v1/speak'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Token $apiKey',
      },
      body: jsonEncode({
        'text': text,
        'voice': voice,
        'encoding': 'mp3',
        'sample_rate': 24000,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Deepgram TTS failed: ${response.statusCode}');
    }

    return response.bodyBytes;
  }
}

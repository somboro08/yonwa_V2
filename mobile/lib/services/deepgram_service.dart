import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class DeepgramService {
  final SupabaseClient? _client;

  DeepgramService(this._client);

  bool get isConfigured => _client?.auth.currentSession != null;

  Future<String> _getToken() async {
    final client = _client;
    if (client == null || client.auth.currentSession == null) {
      throw Exception('Connecte-toi pour utiliser les fonctions vocales.');
    }
    final response = await client.functions.invoke('deepgram_token');
    if (response.status < 200 || response.status >= 300 || response.data is! Map) {
      throw Exception('Service vocal indisponible.');
    }
    final token = (response.data as Map)['access_token'];
    if (token is! String || token.isEmpty) throw Exception('Jeton vocal invalide.');
    return token;
  }

  Stream<String> transcribeStream(Stream<Uint8List> audioStream) {
    final controller = StreamController<String>();

    if (!isConfigured) {
      controller.addError(Exception('Connecte-toi pour utiliser la transcription vocale.'));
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
      final token = await _getToken();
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

      channel = WebSocketChannel.connect(uri, protocols: ['bearer', token]);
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
    final token = await _getToken();

    final response = await http.post(
      Uri.parse('https://api.deepgram.com/v1/speak'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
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

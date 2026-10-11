import 'dart:async';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../models/chat_message.dart';
import '../models/experience.dart';
import '../services/ai_assistant_service.dart';
import '../services/deepgram_service.dart';
import '../services/supabase_client_provider.dart';

enum VoiceChatStatus { idle, recording, transcribing, responding, speaking }

class VoiceChatState {
  final VoiceChatStatus status;
  final List<ChatMessage> messages;
  final String interimTranscript;
  final String? error;
  final bool deepgramReady;

  const VoiceChatState({
    this.status = VoiceChatStatus.idle,
    this.messages = const [],
    this.interimTranscript = '',
    this.error,
    this.deepgramReady = false,
  });

  VoiceChatState copyWith({
    VoiceChatStatus? status,
    List<ChatMessage>? messages,
    String? interimTranscript,
    String? error,
    bool? deepgramReady,
  }) {
    return VoiceChatState(
      status: status ?? this.status,
      messages: messages ?? this.messages,
      interimTranscript: interimTranscript ?? this.interimTranscript,
      error: error,
      deepgramReady: deepgramReady ?? this.deepgramReady,
    );
  }
}

class VoiceChatNotifier extends StateNotifier<VoiceChatState> {
  final DeepgramService _deepgram;
  final AiAssistantService _ai;
  final AudioRecorder _recorder = AudioRecorder();
  final _uuid = const Uuid();

  StreamSubscription<String>? _transcriptSub;
  Experience? _context;

  VoiceChatNotifier(SupabaseClient? client)
      : _deepgram = DeepgramService(client),
        _ai = AiAssistantService(client),
        super(VoiceChatState(deepgramReady: client?.auth.currentSession != null));

  void setContext(Experience? exp) => _context = exp;

  Future<void> startRecording() async {
    if (state.status != VoiceChatStatus.idle) return;

    state = state.copyWith(status: VoiceChatStatus.recording, interimTranscript: '', error: null);

    try {
      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) throw Exception('Permission microphone refusée.');

      final audioStream = await _recorder.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ));

      final byteStream = audioStream.cast<Uint8List>();

      _transcriptSub = _deepgram.transcribeStream(byteStream).listen(
        (transcript) {
          state = state.copyWith(interimTranscript: transcript);
        },
        onError: (e) {
          state = state.copyWith(status: VoiceChatStatus.idle, error: 'Erreur de transcription : $e');
        },
      );

      state = state.copyWith(status: VoiceChatStatus.recording);
    } catch (e) {
      state = state.copyWith(status: VoiceChatStatus.idle, error: 'Erreur d\'enregistrement : $e');
    }
  }

  Future<void> stopRecordingAndRespond() async {
    if (state.status != VoiceChatStatus.recording) return;

    state = state.copyWith(status: VoiceChatStatus.transcribing);

    await _transcriptSub?.cancel();
    _transcriptSub = null;

    try {
      await _recorder.stop();
    } catch (_) {}

    final transcript = state.interimTranscript.trim();
    if (transcript.isEmpty) {
      state = state.copyWith(status: VoiceChatStatus.idle, error: 'Aucune parole détectée.');
      return;
    }

    final userMsg = ChatMessage(
      id: _uuid.v4(),
      role: ChatRole.user,
      content: transcript,
      timestamp: DateTime.now(),
      experienceId: _context?.id,
    );

    state = state.copyWith(
      status: VoiceChatStatus.responding,
      messages: [...state.messages, userMsg],
    );

    try {
      final reply = await _ai.ask(transcript, context: _context);

      final aiMsg = ChatMessage(
        id: _uuid.v4(),
        role: ChatRole.assistant,
        content: reply,
        timestamp: DateTime.now(),
        experienceId: _context?.id,
      );

      state = state.copyWith(
        status: VoiceChatStatus.idle,
        messages: [...state.messages, aiMsg],
        interimTranscript: '',
      );
    } catch (e) {
      state = state.copyWith(
        status: VoiceChatStatus.idle,
        error: 'Erreur de réponse : $e',
        interimTranscript: '',
      );
    }
  }

  Future<void> speakLastResponse() async {
    if (state.messages.isEmpty) return;
    final last = state.messages.last;
    if (last.role != ChatRole.assistant) return;

    _speakText(last.content);
  }

  Future<void> _speakText(String text) async {
    if (!_deepgram.isConfigured) return;

    state = state.copyWith(status: VoiceChatStatus.speaking);

    try {
      final audioBytes = await _deepgram.synthesize(text);
      final player = AudioPlayer();
      await player.play(BytesSource(audioBytes));
      await player.onPlayerComplete.first;
      player.dispose();
    } catch (_) {}

    if (state.status == VoiceChatStatus.speaking) {
      state = state.copyWith(status: VoiceChatStatus.idle);
    }
  }

  void cancelRecording() {
    _transcriptSub?.cancel();
    _transcriptSub = null;
    _recorder.stop();
    state = state.copyWith(status: VoiceChatStatus.idle, interimTranscript: '', error: null);
  }

  void clearError() {
    state = state.copyWith(error: null);
  }

  @override
  void dispose() {
    _transcriptSub?.cancel();
    _recorder.dispose();
    super.dispose();
  }
}

final voiceChatProvider = StateNotifierProvider<VoiceChatNotifier, VoiceChatState>((ref) {
  return VoiceChatNotifier(ref.watch(supabaseClientProvider));
});

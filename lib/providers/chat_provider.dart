import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../models/chat_message.dart';
import '../models/experience.dart';
import '../services/ai_assistant_service.dart';
import 'auth_provider.dart';
import 'experiences_provider.dart';

const _kLocalHistoryKey = 'ai_chat_history_v1';

class ChatState {
  final List<ChatMessage> messages;
  final bool isResponding;
  const ChatState({this.messages = const [], this.isResponding = false});

  ChatState copyWith({List<ChatMessage>? messages, bool? isResponding}) {
    return ChatState(messages: messages ?? this.messages, isResponding: isResponding ?? this.isResponding);
  }
}

/// Historique persisté dans Supabase si connecté, sinon en local —
/// effacé à la déconnexion (pas de traces d'une session anonyme).
class ChatNotifier extends StateNotifier<ChatState> {
  final Ref ref;
  final AiAssistantService _service = AiAssistantService();
  final _uuid = const Uuid();

  ChatNotifier(this.ref) : super(const ChatState()) {
    _loadHistory();
  }

  bool get _isAuthenticated => ref.read(authProvider).isAuthenticated;

  Future<void> _loadHistory() async {
    if (_isAuthenticated) {
      await _loadFromSupabase();
    } else {
      await _loadFromLocal();
    }
  }

  Future<void> _loadFromLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kLocalHistoryKey);
    if (raw == null) return;
    final list = (jsonDecode(raw) as List<dynamic>).map((e) => ChatMessage.fromJson(e as Map<String, dynamic>)).toList();
    state = state.copyWith(messages: list);
  }

  Future<void> _saveToLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = jsonEncode(state.messages.map((m) => m.toJson()).toList());
    await prefs.setString(_kLocalHistoryKey, raw);
  }

  Future<void> _loadFromSupabase() async {
    try {
      final userId = ref.read(authProvider).user?.id;
      if (userId == null) return;
      final rows = await Supabase.instance.client.from('chat_messages').select().eq('user_id', userId).order('timestamp', ascending: true);
      final list = (rows as List<dynamic>).map((e) => ChatMessage.fromJson(e as Map<String, dynamic>)).toList();
      state = state.copyWith(messages: list);
    } catch (_) {
      // non bloquant
    }
  }

  Future<void> _persistMessage(ChatMessage message) async {
    if (_isAuthenticated) {
      try {
        final userId = ref.read(authProvider).user!.id;
        await Supabase.instance.client.from('chat_messages').insert({...message.toJson(), 'user_id': userId});
      } catch (_) {
        // échec silencieux
      }
    } else {
      await _saveToLocal();
    }
  }

  Future<void> sendMessage(String text, {Experience? experienceContext}) async {
    if (text.trim().isEmpty) return;

    final userMessage = ChatMessage(id: _uuid.v4(), role: ChatRole.user, content: text.trim(), timestamp: DateTime.now(), experienceId: experienceContext?.id);
    state = state.copyWith(messages: [...state.messages, userMessage], isResponding: true);
    await _persistMessage(userMessage);

    List<Experience> allExperiences = [];
    try {
      allExperiences = await ref.read(experiencesProvider.future);
    } catch (_) {}

    final replyText = await _service.ask(text, context: experienceContext, allExperiences: allExperiences);

    final assistantMessage = ChatMessage(id: _uuid.v4(), role: ChatRole.assistant, content: replyText, timestamp: DateTime.now(), experienceId: experienceContext?.id);
    state = state.copyWith(messages: [...state.messages, assistantMessage], isResponding: false);
    await _persistMessage(assistantMessage);
  }

  Future<void> clearLocalHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kLocalHistoryKey);
    state = const ChatState();
  }
}

final chatProvider = StateNotifierProvider<ChatNotifier, ChatState>((ref) {
  final notifier = ChatNotifier(ref);
  ref.listen(authProvider, (previous, next) {
    if (previous?.status == AuthStatus.authenticated && next.status == AuthStatus.unauthenticated) {
      notifier.clearLocalHistory();
    }
  });
  return notifier;
});

import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/conversation.dart';
import '../models/message.dart';
import '../services/messaging_service.dart';
import '../services/supabase_client_provider.dart';
import 'auth_provider.dart';

final messagingServiceProvider = Provider((ref) {
  final client = ref.watch(supabaseClientProvider);
  return MessagingService(client);
});

final conversationsProvider = FutureProvider<List<Conversation>>((ref) async {
  final userId = ref.watch(authProvider).user?.id;
  if (userId == null) return [];
  final service = ref.watch(messagingServiceProvider);
  return service.fetchConversations(userId);
});

final conversationsStreamProvider = StreamProvider<List<Conversation>>((ref) async* {
  final userId = ref.watch(authProvider).user?.id;
  if (userId == null) {
    yield [];
    return;
  }
  final service = ref.watch(messagingServiceProvider);
  yield* service.subscribeToConversations(userId);
});

final conversationProvider = FutureProvider.family<Conversation?, String>((ref, conversationId) async {
  final userId = ref.watch(authProvider).user?.id;
  if (userId == null) return null;
  final conversations = await ref.watch(conversationsProvider.future);
  try {
    return conversations.firstWhere((c) => c.id == conversationId);
  } catch (_) {
    return null;
  }
});

final messagesProvider = FutureProvider.family<List<MessageModel>, String>((ref, conversationId) async {
  final service = ref.watch(messagingServiceProvider);
  return service.fetchMessages(conversationId);
});

final messagesStreamProvider = StreamProvider.family<List<MessageModel>, String>((ref, conversationId) {
  final service = ref.watch(messagingServiceProvider);
  return service.subscribeToMessages(conversationId);
});

final sendMessageProvider = Provider.family<SendMessageNotifier, String>((ref, conversationId) {
  return SendMessageNotifier(ref, conversationId);
});

class SendMessageNotifier {
  final Ref _ref;
  final String conversationId;

  SendMessageNotifier(this._ref, this.conversationId);

  Future<void> send(String content) async {
    final userId = _ref.read(authProvider).user?.id;
    if (userId == null) throw Exception('Connecte-toi pour envoyer un message.');
    if (content.trim().isEmpty) return;
    final service = _ref.read(messagingServiceProvider);
    await service.sendMessage(conversationId, userId, content.trim());
  }
}

final createConversationProvider = Provider((ref) {
  return CreateConversationNotifier(ref);
});

class CreateConversationNotifier {
  final Ref _ref;
  CreateConversationNotifier(this._ref);

  Future<Conversation> call({
    required String bookingId,
    required String experienceId,
    required String experienceTitle,
    required String participantOne,
    required String participantTwo,
  }) async {
    final service = _ref.read(messagingServiceProvider);
    return service.getOrCreateConversation(
      bookingId: bookingId,
      experienceId: experienceId,
      experienceTitle: experienceTitle,
      participantOne: participantOne,
      participantTwo: participantTwo,
    );
  }
}

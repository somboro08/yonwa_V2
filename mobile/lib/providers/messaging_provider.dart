import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/conversation.dart';
import '../models/message.dart';
import '../models/ticket.dart';
import 'package:image_picker/image_picker.dart';
import '../services/messaging_service.dart';
import '../services/supabase_client_provider.dart';
import 'auth_provider.dart';

final messagingServiceProvider = Provider((ref) {
  final client = ref.watch(supabaseClientProvider);
  final service = MessagingService(client);
  ref.onDispose(service.dispose);
  return service;
});

final conversationsProvider = FutureProvider<List<Conversation>>((ref) async {
  final userId = ref.watch(authProvider).user?.id;
  if (userId == null) return [];
  final service = ref.watch(messagingServiceProvider);
  return service.fetchConversations(userId);
});

final conversationsStreamProvider =
    StreamProvider.autoDispose<List<Conversation>>((ref) async* {
  final userId = ref.watch(authProvider).user?.id;
  if (userId == null) {
    yield [];
    return;
  }
  final service = ref.watch(messagingServiceProvider);
  yield* service.subscribeToConversations(userId);
});

final unreadConversationCountsProvider =
    StreamProvider.autoDispose.family<Map<String, int>, String>((ref, userId) =>
  ref.watch(messagingServiceProvider).subscribeToUnreadCounts(userId));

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

final messagesStreamProvider = StreamProvider.autoDispose.family<List<MessageModel>, String>((ref, conversationId) {
  final service = ref.watch(messagingServiceProvider);
  return service.subscribeToMessages(conversationId);
});

final markMessagesReadProvider = Provider((ref) => MarkMessagesReadNotifier(ref));

class MarkMessagesReadNotifier {
  final Ref _ref;
  MarkMessagesReadNotifier(this._ref);
  Future<void> call(String conversationId) async {
    final userId = _ref.read(authProvider).user?.id;
    if (userId != null) await _ref.read(messagingServiceProvider).markIncomingMessagesRead(conversationId, userId);
  }
}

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

  Future<void> sendTicket({
    required Ticket ticket,
    required Uint8List pdfBytes,
    required String experienceTitle,
  }) async {
    final userId = _ref.read(authProvider).user?.id;
    if (userId == null) throw Exception('Connecte-toi pour partager un billet.');
    await _ref.read(messagingServiceProvider).sendTicketPdf(
      conversationId: conversationId,
      senderId: userId,
      pdfBytes: pdfBytes,
      experienceTitle: experienceTitle,
      ticketMetadata: {
        'type': 'ticket',
        'ticket_id': ticket.id,
        'ticket_code': ticket.ticketCode,
        'qr_token': ticket.qrToken,
        'experience_id': ticket.experienceId,
        'experience_title': experienceTitle,
        'ticket_status': ticket.status,
      },
    );
  }

  Future<void> sendImage(XFile image, {String caption = ''}) async {
    final userId = _ref.read(authProvider).user?.id;
    if (userId == null) throw Exception('Connecte-toi pour envoyer une photo.');
    await _ref.read(messagingServiceProvider).sendImage(conversationId, userId, image, caption: caption);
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

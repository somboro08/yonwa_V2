import 'dart:async';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../models/conversation.dart';
import '../models/message.dart';

class MessagingService {
  final SupabaseClient? _client;

  MessagingService(this._client);

  bool get _ready => _client != null;

  RealtimeChannel? _conversationsChannel;
  final Map<String, RealtimeChannel> _messageChannels = {};

  void _dispatchPush(String messageId) {
    unawaited(() async {
      try {
        await _client!.functions.invoke(
          'dispatch-push',
          body: {'event_type': 'message', 'message_id': messageId},
        );
      } catch (_) {
        // Le message reste envoyé même si le service push est momentanément indisponible.
      }
    }());
  }

  Future<List<Conversation>> fetchConversations(String userId) async {
    if (!_ready) return [];
    final response = await _client!
        .from('conversations')
        .select()
        .or('participant_one.eq.$userId,participant_two.eq.$userId')
        .order('last_message_at', ascending: false);
    final rows = (response as List<dynamic>)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
    if (rows.isEmpty) return [];

    final participantIds = rows
        .expand((row) => [
              row['participant_one'] as String,
              row['participant_two'] as String,
            ])
        .toSet()
        .toList();
    final profileRows = await _client!
        .from('profiles')
        .select('id, display_name, avatar_url')
        .inFilter('id', participantIds);
    final profiles = {
      for (final row in profileRows as List<dynamic>)
        row['id'] as String: Map<String, dynamic>.from(row as Map),
    };

    return rows.map((data) {
      final p1 = profiles[data['participant_one'] as String];
      final p2 = profiles[data['participant_two'] as String];
      return Conversation(
        id: data['id'] as String,
        bookingId: data['booking_id'] as String?,
        experienceId: data['experience_id'] as String,
        experienceTitle: data['experience_title'] as String? ?? '',
        participantOneId: data['participant_one'] as String,
        participantTwoId: data['participant_two'] as String,
        participantOneName: p1?['display_name'] as String?,
        participantOneAvatar: p1?['avatar_url'] as String?,
        participantTwoName: p2?['display_name'] as String?,
        participantTwoAvatar: p2?['avatar_url'] as String?,
        lastMessage: data['last_message'] as String?,
        lastMessageAt: data['last_message_at'] != null
            ? DateTime.parse(data['last_message_at'] as String)
            : null,
        createdAt: DateTime.parse(data['created_at'] as String),
      );
    }).toList();
  }

  Future<List<MessageModel>> fetchMessages(String conversationId) async {
    if (!_ready) return [];
    final response = await _client!
        .from('messages')
        .select()
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true);
    final messages = <MessageModel>[];
    for (final item in response as List<dynamic>) {
      final data = Map<String, dynamic>.from(item as Map);
      final attachmentPath = data['attachment_path'] as String?;
      if (attachmentPath != null && attachmentPath.isNotEmpty) {
        try {
          data['attachment_url'] = await _client!.storage
              .from('chat-attachments')
              .createSignedUrl(attachmentPath, 3600);
        } catch (_) {}
      }
      messages.add(MessageModel.fromJson(data));
    }
    return messages;
  }

  Future<MessageModel> sendMessage(
      String conversationId, String senderId, String content) async {
    if (!_ready) throw Exception('Supabase non disponible.');
    final receiverId = await _receiverId(conversationId, senderId);
    final response = await _client!
        .from('messages')
        .insert({
          'conversation_id': conversationId,
          'sender_id': senderId,
          'receiver_id': receiverId,
          'content': content
        })
        .select()
        .single();
    await _client.from('conversations').update({
      'last_message': content,
      'last_message_at': DateTime.now().toIso8601String()
    }).eq('id', conversationId);
    _dispatchPush(response['id'] as String);
    return MessageModel.fromJson(response);
  }

  Future<MessageModel> sendImage(
      String conversationId, String senderId, XFile image,
      {String caption = ''}) async {
    if (!_ready) throw Exception('Supabase non disponible.');
    final receiverId = await _receiverId(conversationId, senderId);
    final name =
        path.basename(image.name).replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final objectPath = '$conversationId/$senderId/${const Uuid().v4()}_$name';
    final mime = image.mimeType ?? 'image/jpeg';
    await _client!.storage.from('chat-attachments').uploadBinary(
          objectPath,
          await image.readAsBytes(),
          fileOptions: FileOptions(contentType: mime, upsert: false),
        );
    try {
      final response = await _client
          .from('messages')
          .insert({
            'conversation_id': conversationId,
            'sender_id': senderId,
            'receiver_id': receiverId,
            'content': caption,
            'attachment_path': objectPath,
            'attachment_name': name,
            'attachment_mime_type': mime,
          })
          .select()
          .single();
      await _client.from('conversations').update({
        'last_message': caption.isEmpty ? '📷 Photo' : caption,
        'last_message_at': DateTime.now().toIso8601String(),
      }).eq('id', conversationId);
      final data = Map<String, dynamic>.from(response);
      data['attachment_url'] = await _client.storage
          .from('chat-attachments')
          .createSignedUrl(objectPath, 3600);
      _dispatchPush(data['id'] as String);
      return MessageModel.fromJson(data);
    } catch (_) {
      await _client.storage.from('chat-attachments').remove([objectPath]);
      rethrow;
    }
  }

  Future<MessageModel> sendTicketPdf({
    required String conversationId,
    required String senderId,
    required Uint8List pdfBytes,
    required String experienceTitle,
    required Map<String, dynamic> ticketMetadata,
  }) async {
    if (!_ready) throw Exception('Supabase non disponible.');
    final receiverId = await _receiverId(conversationId, senderId);
    final objectPath = '$conversationId/$senderId/${const Uuid().v4()}_ticket-yonwa.pdf';
    await _client!.storage.from('chat-attachments').uploadBinary(
      objectPath,
      pdfBytes,
      fileOptions: const FileOptions(contentType: 'application/pdf', upsert: false),
    );
    try {
      final content = '🎟 Billet Yonwa · $experienceTitle';
      final response = await _client.from('messages').insert({
        'conversation_id': conversationId,
        'sender_id': senderId,
        'receiver_id': receiverId,
        'content': content,
        'attachment_path': objectPath,
        'attachment_name': 'Billet-Yonwa.pdf',
        'attachment_mime_type': 'application/pdf',
        'attachment_metadata': ticketMetadata,
      }).select().single();
      await _client.from('conversations').update({
        'last_message': content,
        'last_message_at': DateTime.now().toIso8601String(),
      }).eq('id', conversationId);
      final data = Map<String, dynamic>.from(response);
      data['attachment_url'] = await _client.storage
          .from('chat-attachments')
          .createSignedUrl(objectPath, 3600);
      _dispatchPush(data['id'] as String);
      return MessageModel.fromJson(data);
    } catch (_) {
      await _client.storage.from('chat-attachments').remove([objectPath]);
      rethrow;
    }
  }

  Future<String> _receiverId(String conversationId, String senderId) async {
    final row = await _client!
        .from('conversations')
        .select('participant_one,participant_two')
        .eq('id', conversationId)
        .single();
    if (row['participant_one'] == senderId)
      return row['participant_two'] as String;
    if (row['participant_two'] == senderId)
      return row['participant_one'] as String;
    throw Exception('Tu ne fais pas partie de cette conversation.');
  }

  Future<void> markIncomingMessagesRead(
      String conversationId, String userId) async {
    if (!_ready) return;
    await _client!
        .from('messages')
        .update({'read': true})
        .eq('conversation_id', conversationId)
        .eq('receiver_id', userId)
        .eq('read', false);
  }

  Future<Conversation> getOrCreateConversation({
    required String bookingId,
    required String experienceId,
    required String experienceTitle,
    required String participantOne,
    required String participantTwo,
  }) async {
    if (!_ready) throw Exception('Supabase non disponible.');
    final query = _client!.from('conversations').select();
    final existing = bookingId.isEmpty
        ? await query
            .isFilter('booking_id', null)
            .eq('experience_id', experienceId)
            .eq('participant_one', participantOne)
            .eq('participant_two', participantTwo)
            .maybeSingle()
        : await query.eq('booking_id', bookingId).maybeSingle();
    if (existing != null) {
      final data = existing;
      return Conversation(
        id: data['id'] as String,
        bookingId: data['booking_id'] as String?,
        experienceId: data['experience_id'] as String,
        experienceTitle: data['experience_title'] as String? ?? '',
        participantOneId: data['participant_one'] as String,
        participantTwoId: data['participant_two'] as String,
        participantTwoName: data['participant_two_name'] as String?,
        participantTwoAvatar: data['participant_two_avatar'] as String?,
        lastMessage: data['last_message'] as String?,
        lastMessageAt: data['last_message_at'] != null
            ? DateTime.parse(data['last_message_at'] as String)
            : null,
        createdAt: DateTime.parse(data['created_at'] as String),
      );
    }
    final response = await _client
        .from('conversations')
        .insert({
          'booking_id': bookingId.isEmpty ? null : bookingId,
          'experience_id': experienceId,
          'experience_title': experienceTitle,
          'participant_one': participantOne,
          'participant_two': participantTwo,
        })
        .select()
        .single();
    final data = response;
    return Conversation(
      id: data['id'] as String,
      bookingId: data['booking_id'] as String?,
      experienceId: data['experience_id'] as String,
      experienceTitle: data['experience_title'] as String? ?? '',
      participantOneId: data['participant_one'] as String,
      participantTwoId: data['participant_two'] as String,
      lastMessage: null,
      lastMessageAt: null,
      createdAt: DateTime.parse(data['created_at'] as String),
    );
  }

  Stream<List<Conversation>> subscribeToConversations(String userId) {
    final controller = StreamController<List<Conversation>>();
    Future<void> emitLatest() async {
      try {
        final conversations = await fetchConversations(userId);
        if (!controller.isClosed) controller.add(conversations);
      } catch (error, stack) {
        if (!controller.isClosed) controller.addError(error, stack);
      }
    }
    final channel = _client!
        .channel(
            'conversations-channel-$userId-${DateTime.now().microsecondsSinceEpoch}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'conversations',
          filter: PostgresChangeFilter(
            column: 'participant_one',
            type: PostgresChangeFilterType.eq,
            value: userId,
          ),
          callback: (_) => emitLatest(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'conversations',
          filter: PostgresChangeFilter(
            column: 'participant_two',
            type: PostgresChangeFilterType.eq,
            value: userId,
          ),
          callback: (_) => emitLatest(),
        )
        .subscribe();
    emitLatest();
    controller.onCancel = () {
      unawaited(channel.unsubscribe());
    };
    return controller.stream;
  }

  Stream<List<MessageModel>> subscribeToMessages(String conversationId) {
    final controller = StreamController<List<MessageModel>>();
    final channel = _client!
        .channel(
            'messages-$conversationId-${DateTime.now().microsecondsSinceEpoch}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            column: 'conversation_id',
            type: PostgresChangeFilterType.eq,
            value: conversationId,
          ),
          callback: (_) async {
            try {
              final messages = await fetchMessages(conversationId);
              if (!controller.isClosed) controller.add(messages);
            } catch (error, stack) {
              if (!controller.isClosed) controller.addError(error, stack);
            }
          },
        )
        .subscribe();
    _messageChannels[conversationId] = channel;
    fetchMessages(conversationId).then((m) {
      if (!controller.isClosed) controller.add(m);
    }).catchError((Object error, StackTrace stack) {
      if (!controller.isClosed) controller.addError(error, stack);
    });
    controller.onCancel = () {
      _messageChannels.remove(conversationId);
      unawaited(channel.unsubscribe());
    };
    return controller.stream;
  }

  Future<Map<String, int>> fetchUnreadCounts(String userId) async {
    if (!_ready) return {};
    final rows = await _client!
        .from('messages')
        .select('conversation_id')
        .eq('receiver_id', userId)
        .eq('read', false);
    final counts = <String, int>{};
    for (final row in rows as List) {
      final id = row['conversation_id'] as String?;
      if (id != null)
        counts.update(id, (value) => value + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  Stream<Map<String, int>> subscribeToUnreadCounts(String userId) {
    if (!_ready) return Stream.value(const {});
    final controller = StreamController<Map<String, int>>();
    final channel = _client!
        .channel(
            'unread-messages-$userId-${DateTime.now().microsecondsSinceEpoch}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
              column: 'receiver_id',
              type: PostgresChangeFilterType.eq,
              value: userId),
          callback: (_) async {
            try {
              final counts = await fetchUnreadCounts(userId);
              if (!controller.isClosed) controller.add(counts);
            } catch (error, stack) {
              if (!controller.isClosed) controller.addError(error, stack);
            }
          },
        )
        .subscribe();
    fetchUnreadCounts(userId).then((counts) {
      if (!controller.isClosed) controller.add(counts);
    }).catchError((Object error, StackTrace stack) {
      if (!controller.isClosed) controller.addError(error, stack);
    });
    controller.onCancel = () => unawaited(channel.unsubscribe());
    return controller.stream;
  }

  void dispose() {
    _conversationsChannel?.unsubscribe();
    for (final ch in _messageChannels.values) {
      ch.unsubscribe();
    }
    _messageChannels.clear();
  }
}

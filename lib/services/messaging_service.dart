import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/conversation.dart';
import '../models/message.dart';

class MessagingService {
  final SupabaseClient? _client;

  MessagingService(this._client);

  bool get _ready => _client != null;

  RealtimeChannel? _conversationsChannel;
  final Map<String, RealtimeChannel> _messageChannels = {};

  Future<List<Conversation>> fetchConversations(String userId) async {
    if (!_ready) return [];
    final response = await _client!
        .from('conversations')
        .select('*, participant_two_profile:profiles!participant_two(display_name, avatar_url)')
        .or('participant_one.eq.$userId,participant_two.eq.$userId')
        .order('last_message_at', ascending: false);
    return (response as List<dynamic>).map((e) {
      final data = e as Map<String, dynamic>;
      final p2 = data['participant_two_profile'] as Map<String, dynamic>?;
      return Conversation(
        id: data['id'] as String,
        bookingId: data['booking_id'] as String,
        experienceId: data['experience_id'] as String,
        experienceTitle: data['experience_title'] as String? ?? '',
        participantOneId: data['participant_one'] as String,
        participantTwoId: data['participant_two'] as String,
        participantTwoName: p2?['display_name'] as String?,
        participantTwoAvatar: p2?['avatar_url'] as String?,
        lastMessage: data['last_message'] as String?,
        lastMessageAt: data['last_message_at'] != null ? DateTime.parse(data['last_message_at'] as String) : null,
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
    return (response as List<dynamic>)
        .map((e) => MessageModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<MessageModel> sendMessage(String conversationId, String senderId, String content) async {
    if (!_ready) throw Exception('Supabase non disponible.');
    final response = await _client!
        .from('messages')
        .insert({'conversation_id': conversationId, 'sender_id': senderId, 'content': content})
        .select()
        .single();
    await _client!
        .from('conversations')
        .update({'last_message': content, 'last_message_at': DateTime.now().toIso8601String()})
        .eq('id', conversationId);
    return MessageModel.fromJson(response);
  }

  Future<Conversation> getOrCreateConversation({
    required String bookingId,
    required String experienceId,
    required String experienceTitle,
    required String participantOne,
    required String participantTwo,
  }) async {
    if (!_ready) throw Exception('Supabase non disponible.');
    final existing = await _client!
        .from('conversations')
        .select()
        .eq('booking_id', bookingId)
        .maybeSingle();
    if (existing != null) {
      final data = existing as Map<String, dynamic>;
      return Conversation(
        id: data['id'] as String,
        bookingId: data['booking_id'] as String,
        experienceId: data['experience_id'] as String,
        experienceTitle: data['experience_title'] as String? ?? '',
        participantOneId: data['participant_one'] as String,
        participantTwoId: data['participant_two'] as String,
        participantTwoName: data['participant_two_name'] as String?,
        participantTwoAvatar: data['participant_two_avatar'] as String?,
        lastMessage: data['last_message'] as String?,
        lastMessageAt: data['last_message_at'] != null ? DateTime.parse(data['last_message_at'] as String) : null,
        createdAt: DateTime.parse(data['created_at'] as String),
      );
    }
    final response = await _client!
        .from('conversations')
        .insert({
          'booking_id': bookingId,
          'experience_id': experienceId,
          'experience_title': experienceTitle,
          'participant_one': participantOne,
          'participant_two': participantTwo,
        })
        .select()
        .single();
    final data = response as Map<String, dynamic>;
    return Conversation(
      id: data['id'] as String,
      bookingId: data['booking_id'] as String,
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
    final controller = StreamController<List<Conversation>>.broadcast();
    _conversationsChannel = _client!.channel('conversations-channel')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'conversations',
        filter: PostgresChangeFilter(
          column: 'participant_one',
          type: PostgresChangeFilterType.eq,
          value: userId,
        ),
        callback: (_) async {
          final conversations = await fetchConversations(userId);
          controller.add(conversations);
        },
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
        callback: (_) async {
          final conversations = await fetchConversations(userId);
          controller.add(conversations);
        },
      )
      .subscribe();
    fetchConversations(userId).then((c) => controller.add(c));
    return controller.stream;
  }

  Stream<List<MessageModel>> subscribeToMessages(String conversationId) {
    final controller = StreamController<List<MessageModel>>.broadcast();
    final channel = _client!.channel('messages-$conversationId')
      .onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'messages',
        filter: PostgresChangeFilter(
          column: 'conversation_id',
          type: PostgresChangeFilterType.eq,
          value: conversationId,
        ),
        callback: (_) async {
          final messages = await fetchMessages(conversationId);
          controller.add(messages);
        },
      )
      .subscribe();
    _messageChannels[conversationId] = channel;
    fetchMessages(conversationId).then((m) => controller.add(m));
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

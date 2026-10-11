import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/app_notification.dart';

class NotificationService {
  final SupabaseClient? _client;
  NotificationService(this._client);

  Future<List<AppNotification>> fetch(String userId) async {
    if (_client == null) return [];
    final rows = await _client!.from('notifications').select()
        .eq('user_id', userId).order('created_at', ascending: false).limit(100);
    return (rows as List).map((row) => AppNotification.fromJson(Map<String, dynamic>.from(row as Map))).toList();
  }

  Stream<List<AppNotification>> watch(String userId) {
    if (_client == null) return Stream.value(const []);
    final controller = StreamController<List<AppNotification>>();
    final channel = _client!.channel('notifications-$userId-${DateTime.now().microsecondsSinceEpoch}')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'notifications',
        filter: PostgresChangeFilter(column: 'user_id', type: PostgresChangeFilterType.eq, value: userId),
        callback: (_) async {
          try { controller.add(await fetch(userId)); } catch (error, stack) { controller.addError(error, stack); }
        },
      ).subscribe();
    fetch(userId).then(controller.add).catchError((Object error, StackTrace stack) => controller.addError(error, stack));
    controller.onCancel = () => channel.unsubscribe();
    return controller.stream;
  }

  Future<void> markRead(String id) async {
    if (_client == null) return;
    await _client!.from('notifications').update({'read': true}).eq('id', id).eq('read', false);
  }

  Future<void> markAllRead(String userId) async {
    if (_client == null) return;
    await _client!.from('notifications').update({'read': true}).eq('user_id', userId).eq('read', false);
  }
}

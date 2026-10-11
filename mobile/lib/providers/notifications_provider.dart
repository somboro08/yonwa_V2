import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/app_notification.dart';
import '../services/notification_service.dart';
import '../services/supabase_client_provider.dart';
import 'auth_provider.dart';

final notificationServiceProvider = Provider((ref) => NotificationService(ref.watch(supabaseClientProvider)));

final notificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  final userId = ref.watch(authProvider).user?.id;
  if (userId == null) return Stream.value(const []);
  return ref.watch(notificationServiceProvider).watch(userId);
});

final unreadNotificationCountProvider = Provider<int>((ref) =>
  ref.watch(notificationsProvider).maybeWhen(data: (items) => items.where((item) => !item.isRead).length, orElse: () => 0));

final notificationActionsProvider = Provider((ref) => NotificationActions(ref));

class NotificationActions {
  final Ref _ref;
  NotificationActions(this._ref);
  Future<void> markRead(String id) async => _ref.read(notificationServiceProvider).markRead(id);
  Future<void> markAllRead() async {
    final userId = _ref.read(authProvider).user?.id;
    if (userId != null) await _ref.read(notificationServiceProvider).markAllRead(userId);
  }
}

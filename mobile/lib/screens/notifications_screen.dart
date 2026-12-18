import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../core/navigation/yonwa_page_transition.dart';
import '../providers/notifications_provider.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final soft = dark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final items = ref.watch(notificationsProvider);
    return Scaffold(
      backgroundColor: dark ? AppColors.darkBg : AppColors.lightBg,
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [TextButton(onPressed: ref.read(notificationActionsProvider).markAllRead, child: const Text('Tout lire'))],
      ),
      body: items.when(
        data: (notifications) => notifications.isEmpty
          ? Center(child: Text('Tu es à jour. Aucune notification pour le moment.', style: TextStyle(color: soft)))
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: notifications.length,
              separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
              itemBuilder: (context, index) {
                final item = notifications[index];
                return Appear(
                  index: index,
                  offset: const Offset(0, 0.16),
                  scale: 0.98,
                  child: ListTile(
                  onTap: item.isRead ? null : () => ref.read(notificationActionsProvider).markRead(item.id),
                  leading: CircleAvatar(
                    backgroundColor: item.isRead ? soft.withOpacity(.12) : AppColors.accentBlue.withOpacity(.12),
                    child: Icon(item.type.contains('message') ? Icons.chat_bubble_outline : Icons.notifications_none,
                      color: item.isRead ? soft : AppColors.accentBlue, size: 20),
                  ),
                  title: Text(item.title, style: TextStyle(fontWeight: item.isRead ? FontWeight.w500 : FontWeight.w700)),
                  subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (item.body.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(item.body)),
                    Padding(padding: const EdgeInsets.only(top: 5), child: Text(DateFormat('d MMM, HH:mm', 'fr_FR').format(item.createdAt), style: TextStyle(color: soft, fontSize: 11))),
                  ]),
                  trailing: item.isRead ? null : const CircleAvatar(radius: 4, backgroundColor: AppColors.accentBlue),
                ));
              },
            ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(child: Text('Impossible de charger les notifications.', style: TextStyle(color: soft))),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../providers/messaging_provider.dart';
import '../providers/auth_provider.dart';
import 'chat_screen.dart';

class ConversationsScreen extends ConsumerWidget {
  const ConversationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final userId = ref.watch(authProvider).user?.id;

    if (userId == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              HugeIcon(icon: HugeIcons.strokeRoundedMessage01, color: inkSoft, size: 40),
              const SizedBox(height: 14),
              Text('Connecte-toi pour voir tes messages', style: TextStyle(fontSize: 15, color: ink, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: ref.watch(conversationsStreamProvider).when(
        data: (conversations) {
          if (conversations.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    HugeIcon(icon: HugeIcons.strokeRoundedMessage01, color: inkSoft, size: 40),
                    const SizedBox(height: 14),
                    Text('Aucune conversation', style: TextStyle(fontSize: 15, color: ink, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Text('Les conversations liées à tes réservations apparaîtront ici.', style: TextStyle(fontSize: 12.5, color: inkSoft)),
                  ],
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: conversations.length,
            separatorBuilder: (_, __) => Divider(height: 1, color: border),
            itemBuilder: (context, i) {
              final conv = conversations[i];
              final isParticipantOne = conv.participantOneId == userId;
              final otherName = isParticipantOne ? (conv.participantTwoName ?? 'Artisan') : 'Voyageur';
              final lastMsg = conv.lastMessage ?? 'Nouvelle conversation';
              final timeStr = conv.lastMessageAt != null
                  ? DateFormat('d MMM', 'fr_FR').format(conv.lastMessageAt!)
                  : '';

              return GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ChatScreen(conversation: conv),
                  ),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.accentBlue.withOpacity(0.15),
                        child: Text(
                          otherName.isNotEmpty ? otherName[0].toUpperCase() : '?',
                          style: const TextStyle(color: AppColors.accentBlue, fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(otherName, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ink)),
                                if (timeStr.isNotEmpty) Text(timeStr, style: TextStyle(fontSize: 11, color: inkSoft)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              lastMsg,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, color: inkSoft),
                            ),
                            if (conv.experienceTitle.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(conv.experienceTitle, style: TextStyle(fontSize: 11, color: inkSoft.withOpacity(0.7), fontStyle: FontStyle.italic)),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      HugeIcon(icon: HugeIcons.strokeRoundedArrowRight01, color: inkSoft, size: 14),
                    ],
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => Center(child: Text('Erreur de chargement.', style: TextStyle(color: inkSoft))),
      ),
    );
  }
}

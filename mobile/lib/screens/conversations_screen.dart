import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../core/navigation/yonwa_page_transition.dart';
import '../models/conversation.dart';
import '../providers/messaging_provider.dart';
import '../providers/auth_provider.dart';
import '../core/utils/adaptive_sheet.dart';
import '../widgets/auth_sheet.dart';
import 'chat_screen.dart';

class ConversationsScreen extends ConsumerStatefulWidget {
  final bool showAppBar;
  const ConversationsScreen({super.key, this.showAppBar = true});

  @override
  ConsumerState<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends ConsumerState<ConversationsScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final soft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final userId = ref.watch(authProvider).user?.id;

    if (userId == null) {
      return Scaffold(
        backgroundColor: AppColors.lightBg,
        appBar: widget.showAppBar
            ? AppBar(
                backgroundColor: AppColors.lightBg,
                foregroundColor: AppColors.lightInk,
                title: const Text(
                  'Messages',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
                ),
              )
            : null,
        body: _EmptyMessages(
          ink: AppColors.lightInk,
          soft: AppColors.lightInkSoft,
          signedOut: true,
          onSignIn: () => showAdaptiveSheet(
            context: context,
            builder: (_) => const AuthSheet(),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
      appBar: widget.showAppBar ? AppBar(
        titleSpacing: 20,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Messages', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
            Text('Tes échanges avec les artisans', style: TextStyle(fontSize: 12, color: soft, fontWeight: FontWeight.w400)),
          ],
        ),
      ) : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Rechercher une conversation',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
                filled: true,
                fillColor: surface,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              ),
            ),
          ),
          Expanded(
            child: ref.watch(conversationsStreamProvider).when(
              data: (conversations) {
                final unread = ref.watch(unreadConversationCountsProvider(userId)).valueOrNull ?? const <String, int>{};
                final filtered = conversations.where((conv) {
                  final otherName = _otherName(conv, userId).toLowerCase();
                  return otherName.contains(_query) || conv.experienceTitle.toLowerCase().contains(_query) || (conv.lastMessage ?? '').toLowerCase().contains(_query);
                }).toList();
                if (filtered.isEmpty) {
                  return _EmptyMessages(ink: ink, soft: soft, searched: _query.isNotEmpty);
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) => Appear(
                    index: index,
                    offset: const Offset(-0.18, 0),
                    scale: 0.97,
                    child: _ConversationTile(
                    conversation: filtered[index],
                    userId: userId,
                    unreadCount: unread[filtered[index].id] ?? 0,
                    isDark: isDark,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChatScreen(conversation: filtered[index]))),
                  )),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => _EmptyMessages(
                ink: ink,
                soft: soft,
                error: true,
                onRetry: () => ref.invalidate(conversationsStreamProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _otherName(Conversation conv, String userId) => conv.participantOneId == userId
      ? (conv.participantTwoName ?? 'Artisan')
      : (conv.participantOneName ?? 'Voyageur');
}

class _ConversationTile extends StatelessWidget {
  final Conversation conversation;
  final String userId;
  final bool isDark;
  final int unreadCount;
  final VoidCallback onTap;

  const _ConversationTile({required this.conversation, required this.userId, required this.isDark, required this.unreadCount, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final soft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final isParticipantOne = conversation.participantOneId == userId;
    final name = isParticipantOne ? (conversation.participantTwoName ?? 'Artisan') : (conversation.participantOneName ?? 'Voyageur');
    final avatar = isParticipantOne ? conversation.participantTwoAvatar : conversation.participantOneAvatar;
    final timestamp = conversation.lastMessageAt;
    final time = timestamp == null
        ? ''
        : DateUtils.isSameDay(timestamp, DateTime.now())
            ? DateFormat('HH:mm', 'fr_FR').format(timestamp)
            : DateFormat('d MMM', 'fr_FR').format(timestamp);

    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 27,
                backgroundColor: AppColors.accentBlue.withOpacity(.12),
                backgroundImage: avatar == null || avatar.isEmpty ? null : NetworkImage(avatar),
                child: avatar == null || avatar.isEmpty
                    ? Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: const TextStyle(color: AppColors.accentBlue, fontWeight: FontWeight.w700))
                    : null,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w700))),
                      if (unreadCount > 0) Container(
                        margin: const EdgeInsets.only(right: 7), padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(color: AppColors.accentBlue, borderRadius: BorderRadius.circular(10)),
                        child: Text(unreadCount > 99 ? '99+' : '$unreadCount', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                      ),
                      if (time.isNotEmpty) Text(time, style: TextStyle(color: soft, fontSize: 11)),
                    ]),
                    const SizedBox(height: 5),
                    Text(conversation.lastMessage ?? 'Démarrer la conversation', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: soft, fontSize: 13, fontWeight: unreadCount > 0 ? FontWeight.w700 : FontWeight.w400)),
                    if (conversation.experienceTitle.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(children: [
                        const Icon(Icons.confirmation_number_outlined, size: 13, color: AppColors.accentBlue),
                        const SizedBox(width: 5),
                        Expanded(child: Text(conversation.experienceTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.accentBlue, fontSize: 11, fontWeight: FontWeight.w600))),
                      ]),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: soft, size: 21),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyMessages extends StatelessWidget {
  final Color ink;
  final Color soft;
  final bool signedOut;
  final bool searched;
  final bool error;
  final VoidCallback? onRetry;
  final VoidCallback? onSignIn;

  const _EmptyMessages({required this.ink, required this.soft, this.signedOut = false, this.searched = false, this.error = false, this.onRetry, this.onSignIn});

  @override
  Widget build(BuildContext context) {
    final title = error ? 'Messages indisponibles' : signedOut ? 'Connecte-toi pour retrouver tes échanges' : searched ? 'Aucun résultat' : 'Pas encore de conversation';
    final subtitle = error ? 'Vérifie ta connexion et réessaie.' : signedOut ? 'Tes échanges avec les artisans apparaîtront ici.' : searched ? 'Essaie un autre nom ou une expérience.' : 'Après une réservation, tu pourras écrire directement à ton artisan.';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(36),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 74, height: 74, decoration: BoxDecoration(color: AppColors.accentBlue.withOpacity(.1), shape: BoxShape.circle), child: const Center(child: Icon(Icons.forum_outlined, color: AppColors.accentBlue, size: 32))),
          const SizedBox(height: 18),
          Text(title, textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 7),
          Text(subtitle, textAlign: TextAlign.center, style: TextStyle(color: soft, fontSize: 13, height: 1.45)),
          if (signedOut && onSignIn != null) ...[
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onSignIn,
              icon: const Icon(Icons.login_rounded, size: 18),
              label: const Text('Se connecter'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accentBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                    horizontal: 22, vertical: 13),
              ),
            ),
          ],
          if (error && onRetry != null) ...[
            const SizedBox(height: 14),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Réessayer'),
            ),
          ],
        ]),
      ),
    );
  }
}

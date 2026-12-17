import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/conversation.dart';
import '../models/ticket.dart';
import '../providers/auth_provider.dart';
import '../providers/experiences_provider.dart';
import '../providers/messaging_provider.dart';
import '../screens/chat_screen.dart';
import '../services/ticket_pdf_service.dart';

/// Envoie un ticket dans une conversation Yonwa choisie par l'utilisateur.
Future<void> showSendTicketSheet(
    BuildContext context, WidgetRef ref, Ticket ticket) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final userId = ref.read(authProvider).user?.id;
  if (userId == null) return;
  final title = ticket.experienceTitle ?? 'Expérience Yonwa';

  try {
    ref.invalidate(conversationsProvider);
    final conversations = await ref.read(conversationsProvider.future);
    final experiences = ref.read(experiencesProvider).valueOrNull ?? [];
    final guideId = experiences
        .where((e) => e.id == ticket.experienceId)
        .map((e) => e.guideId)
        .firstOrNull;
    final canContactArtisan = guideId != null &&
        guideId.isNotEmpty &&
        guideId != userId &&
        !conversations.any((c) => c.experienceId == ticket.experienceId);
    if (!context.mounted) return;

    // null = feuille fermée ; chaîne vide = nouvelle conversation avec l'artisan.
    final choice = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          const Text('Envoyer le ticket à',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          if (canContactArtisan)
            ListTile(
              leading: const Icon(Icons.handyman_outlined),
              title: const Text('L’artisan de cette expérience'),
              onTap: () => Navigator.of(sheetContext).pop(''),
            ),
          for (final conversation in conversations)
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline),
              title: Text(conversation.participantOneId == userId
                  ? conversation.participantTwoName ?? 'Artisan'
                  : conversation.participantOneName ?? 'Voyageur'),
              subtitle: Text(conversation.experienceTitle,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => Navigator.of(sheetContext).pop(conversation),
            ),
          if (!canContactArtisan && conversations.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Aucune conversation pour le moment. Utilise « Partager le billet ».'),
            ),
        ],
      ),
    );
    if (choice == null) return;

    final conversation = choice is Conversation
        ? choice
        : await ref.read(createConversationProvider).call(
              bookingId: ticket.bookingId,
              experienceId: ticket.experienceId,
              experienceTitle: title,
              participantOne: userId,
              participantTwo: guideId!,
            );
    messenger.showSnackBar(const SnackBar(content: Text('Envoi du ticket…')));
    final pdf = await TicketPdfService.buildShareableReceipt(
        ticket: ticket, experienceTitle: title);
    await ref.read(sendMessageProvider(conversation.id)).sendTicket(
          ticket: ticket,
          pdfBytes: pdf,
          experienceTitle: title,
        );
    messenger.hideCurrentSnackBar();
    navigator.push(MaterialPageRoute(
        builder: (_) => ChatScreen(conversation: conversation)));
  } catch (error) {
    messenger.showSnackBar(
        SnackBar(content: Text('Le ticket n’a pas pu être envoyé : $error')));
  }
}

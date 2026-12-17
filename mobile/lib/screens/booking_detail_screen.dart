import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/constants/app_colors.dart';
import '../models/booking.dart';
import '../core/utils/session_format.dart';
import '../models/payment_method.dart';
import '../models/ticket.dart';
import '../services/checkout_service.dart';
import '../services/ticket_pdf_service.dart';
import '../widgets/checkout_success.dart';
import '../widgets/send_ticket_sheet.dart';
import 'ticket_view_screen.dart';
import '../providers/bookings_provider.dart';
import '../providers/messaging_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/experiences_provider.dart';
import '../providers/tickets_provider.dart';
import 'chat_screen.dart';
import 'conversations_screen.dart';

class BookingDetailScreen extends ConsumerWidget {
  final Booking booking;
  const BookingDetailScreen({super.key, required this.booking});

  /// Règle (en simulation) une réservation restée en attente.
  Future<void> _pay(BuildContext context, WidgetRef ref, Booking booking) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    final api = ref.read(checkoutApiProvider);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Paiement simulé'),
        content: Text(
            'Régler ${booking.totalFcfa} FCFA ? Aucun argent ne sera débité.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Non')),
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Payer')),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
          canPop: false, child: Center(child: CircularProgressIndicator())),
    );
    try {
      final result = await api.payBooking(booking.id);
      navigator.pop();
      ref.invalidate(bookingsProvider);
      ref.invalidate(myTicketsProvider);
      ref.invalidate(bookingTicketsProvider);
      if (!context.mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (sheetContext) => FractionallySizedBox(
          heightFactor: .92,
          child: CheckoutSuccess(
              result: result, onDone: () => Navigator.of(sheetContext).pop()),
        ),
      );
    } catch (error) {
      navigator.pop();
      messenger.showSnackBar(SnackBar(
          content: Text(error is CheckoutException
              ? error.message
              : 'Paiement impossible. Vérifie ta connexion.')));
    }
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Annuler la réservation ?'),
        content: const Text(
            'Êtes-vous sûr de vouloir annuler cette réservation ? Cette action est irréversible.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Non')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Oui, annuler',
                  style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await ref.read(bookingsProvider.notifier).cancelBooking(booking.id);
      scaffoldMessenger
          .showSnackBar(const SnackBar(content: Text('Réservation annulée.')));
      navigator.pop();
    } catch (e) {
      scaffoldMessenger.showSnackBar(SnackBar(content: Text('Erreur : $e')));
    }
  }

  Future<void> _openChat(BuildContext context, WidgetRef ref) async {
    final userId = ref.read(authProvider).user?.id;
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Connecte-toi pour discuter avec l\'artisan.')));
      return;
    }
    final experiences = ref.read(experiencesProvider).valueOrNull ?? [];
    final exp =
        experiences.where((e) => e.id == booking.experienceId).firstOrNull;
    if (exp == null || exp.guideId.isEmpty) {
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const ConversationsScreen()));
      return;
    }
    try {
      final conversation = await ref.read(createConversationProvider).call(
            bookingId: booking.id,
            experienceId: booking.experienceId,
            experienceTitle: booking.experienceTitle,
            participantOne: userId,
            participantTwo: exp.guideId,
          );
      if (!context.mounted) return;
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ChatScreen(conversation: conversation)));
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Erreur : $e')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // La version la plus récente, après un paiement ou une mise à jour.
    final booking = ref
            .watch(bookingsProvider)
            .valueOrNull
            ?.where((b) => b.id == this.booking.id)
            .firstOrNull ??
        this.booking;
    // Un artisan consulte aussi les réservations de ses clients, sans leurs QR.
    final isMine = ref.watch(authProvider).user?.id == booking.userId;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Scaffold(
      appBar: AppBar(title: const Text('Détails de réservation')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Référence',
                        style: TextStyle(fontSize: 13, color: inkSoft)),
                    Text(booking.id.substring(0, 8).toUpperCase(),
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: ink)),
                  ],
                ),
                const Divider(height: 24),
                _Row(
                    label: 'Expérience',
                    value: booking.experienceTitle,
                    ink: ink,
                    inkSoft: inkSoft),
                _Row(
                    label: 'Nom',
                    value: booking.fullName,
                    ink: ink,
                    inkSoft: inkSoft),
                _Row(
                    label: 'Téléphone',
                    value: booking.phone,
                    ink: ink,
                    inkSoft: inkSoft),
                _Row(
                    label: 'Date',
                    value: formatSession(booking.date,
                        withTime: booking.timeSlotId != null),
                    ink: ink,
                    inkSoft: inkSoft),
                _Row(
                    label: 'Participants',
                    value: '${booking.participants}',
                    ink: ink,
                    inkSoft: inkSoft),
                if (booking.paymentMethod != null)
                  _Row(
                      label: 'Paiement',
                      value: booking.paymentMethod!.label,
                      ink: ink,
                      inkSoft: inkSoft),
                if (booking.paymentStatus != null)
                  _Row(
                      label: 'Statut paiement',
                      value: booking.paymentStatus!.label,
                      ink: ink,
                      inkSoft: inkSoft),
                if (booking.note != null && booking.note!.isNotEmpty)
                  _Row(
                      label: 'Note',
                      value: booking.note!,
                      ink: ink,
                      inkSoft: inkSoft),
                const Divider(height: 24),
                _Row(
                    label: 'Total',
                    value: '${booking.totalFcfa} FCFA',
                    ink: ink,
                    inkSoft: inkSoft,
                    bold: true),
                _Row(
                    label: 'Statut',
                    value: booking.statusLabel.toUpperCase(),
                    ink: booking.isCancelled
                        ? Colors.red
                        : (booking.isPaid ? Colors.green : Colors.orange),
                    inkSoft: inkSoft,
                    bold: true),
              ],
            ),
          ),
          const SizedBox(height: 24),
          if (isMine) _BookingTickets(booking: booking),
          if (isMine &&
              !booking.isCancelled &&
              !booking.isPaid &&
              !booking.isCash &&
              booking.paymentStatus != PaymentStatus.completed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ElevatedButton.icon(
                onPressed: () => _pay(context, ref, booking),
                icon: const Icon(Icons.lock_outline),
                label: Text('Régler ${booking.totalFcfa} FCFA (simulation)'),
              ),
            ),
          if (!booking.isCancelled && !booking.isPaid)
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red, foregroundColor: Colors.white),
              onPressed: () => _cancel(context, ref),
              child: const Text('Annuler la réservation'),
            ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            icon: const Icon(Icons.chat_outlined, size: 18),
            onPressed: () => _openChat(context, ref),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accentBlue,
                foregroundColor: Colors.white),
            label: const Text('Contacter l\'artisan'),
          ),
        ],
      ),
    );
  }
}

/// Tickets de la réservation : voir, partager, télécharger, envoyer.
class _BookingTickets extends ConsumerWidget {
  final Booking booking;
  const _BookingTickets({required this.booking});

  Future<void> _download(BuildContext context, List<Ticket> tickets) async {
    try {
      final bytes = await TicketPdfService.buildTicketsPdf(tickets);
      await Printing.layoutPdf(
          onLayout: (_) async => bytes,
          name: 'tickets-${booking.id.substring(0, 8)}.pdf');
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Impossible de préparer le PDF : $error')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(bookingTicketsProvider(booking.id));
    return async.when(
      loading: () => const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator())),
      error: (_, __) => TextButton.icon(
          onPressed: () => ref.invalidate(bookingTicketsProvider(booking.id)),
          icon: const Icon(Icons.refresh),
          label: const Text('Tickets indisponibles. Réessayer')),
      data: (tickets) {
        if (tickets.isEmpty) {
          return booking.isCancelled
              ? const SizedBox.shrink()
              : const Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: Text('Tes tickets apparaîtront ici après le paiement.',
                      textAlign: TextAlign.center),
                );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tickets.length > 1 ? 'Mes tickets' : 'Mon ticket',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final ticket in tickets)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      QrImageView(
                          data: ticket.qrToken,
                          size: 140,
                          backgroundColor: Colors.white),
                      const SizedBox(height: 8),
                      Text(
                          '${ticket.ticketCode} · ${ticket.status == 'VALID' ? 'VALIDE' : ticket.status == 'USED' ? 'UTILISÉ' : ticket.status}',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                    builder: (_) =>
                                        TicketViewScreen(ticket: ticket))),
                            icon: const Icon(Icons.visibility_outlined, size: 18),
                            label: const Text('Voir et partager'),
                          ),
                          if (ticket.status == 'VALID')
                            OutlinedButton.icon(
                              onPressed: () =>
                                  showSendTicketSheet(context, ref, ticket),
                              icon: const Icon(Icons.send_outlined, size: 18),
                              label: const Text('Envoyer par message'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ElevatedButton.icon(
              onPressed: () => _download(context, tickets),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text('Télécharger le PDF'),
            ),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String value;
  final Color ink;
  final Color inkSoft;
  final bool bold;

  const _Row(
      {required this.label,
      required this.value,
      required this.ink,
      required this.inkSoft,
      this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: inkSoft)),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                  fontSize: 13.5,
                  color: ink,
                  fontWeight: bold ? FontWeight.bold : FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

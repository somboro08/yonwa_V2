import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:kkiapay_flutter_sdk/kkiapay_flutter_sdk.dart';
import '../core/constants/app_colors.dart';
import '../models/booking.dart';
import '../models/payment_method.dart';
import '../providers/bookings_provider.dart';
import '../providers/messaging_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/experiences_provider.dart';
import '../providers/tickets_provider.dart';
import '../services/supabase_client_provider.dart';
import 'chat_screen.dart';
import 'conversations_screen.dart';

class BookingDetailScreen extends ConsumerWidget {
  final Booking booking;
  const BookingDetailScreen({super.key, required this.booking});

  Future<void> _pay(BuildContext context, WidgetRef ref) async {
    final client = ref.read(supabaseClientProvider);
    if (client == null) return;
    final key = const String.fromEnvironment('KKIAPAY_PUBLIC_KEY');
    if (key.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Le paiement n’est pas configuré.')));
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(sheetContext).size.height * .78,
          child: KKiaPay(
            amount: booking.totalFcfa,
            apikey: key,
            sandbox: const bool.fromEnvironment('KKIAPAY_SANDBOX',
                defaultValue: true),
            name: booking.fullName,
            phone: booking.phone,
            data: booking.id,
            callback: (response, callbackContext) async {
              final transactionId = (response['transactionId'] ??
                      response['transaction_id'] ??
                      '')
                  .toString();
              if (transactionId.isEmpty) return;
              try {
                await client.functions.invoke('verify_payment', body: {
                  'transaction_id': transactionId,
                  'booking_id': booking.id
                });
                if (!context.mounted) return;
                Navigator.of(sheetContext).pop();
                await ref.read(bookingsProvider.notifier).fetchBookings();
                ref.invalidate(myTicketsProvider);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text(
                        'Paiement confirmé. Tes billets sont disponibles dans Tickets.')));
              } catch (error) {
                if (context.mounted)
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('Confirmation impossible : $error')));
              }
            },
          ),
        ),
      ),
    );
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
                    value:
                        DateFormat('d MMMM yyyy', 'fr_FR').format(booking.date),
                    ink: ink,
                    inkSoft: inkSoft),
                if (booking.slotStartTime != null)
                  _Row(
                      label: 'Créneau',
                      value:
                          '${booking.slotStartTime} — ${booking.slotEndTime ?? ""}',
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
                    value: booking.status.toUpperCase(),
                    ink:
                        booking.status == 'annulée' ? Colors.red : Colors.green,
                    inkSoft: inkSoft,
                    bold: true),
              ],
            ),
          ),
          const SizedBox(height: 32),
          if (booking.status != 'annulée' &&
              booking.status != 'paid' &&
              booking.paymentStatus != PaymentStatus.completed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ElevatedButton.icon(
                onPressed: () => _pay(context, ref),
                icon: const Icon(Icons.lock_outline),
                label: Text('Régler ${booking.totalFcfa} FCFA'),
              ),
            ),
          if (booking.status != 'annulée')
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

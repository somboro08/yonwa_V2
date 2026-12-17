import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/session_format.dart';
import '../models/ticket.dart';
import '../screens/ticket_view_screen.dart';
import '../services/checkout_service.dart';
import '../services/ticket_pdf_service.dart';
import 'flower_rain.dart';

/// Confirmation affichée après un paiement (ou une réservation sur place).
class CheckoutSuccess extends StatelessWidget {
  final CheckoutResult result;
  final VoidCallback onDone;

  const CheckoutSuccess({super.key, required this.result, required this.onDone});

  Future<void> _download(BuildContext context) async {
    try {
      final bytes = await TicketPdfService.buildTicketsPdf(result.tickets);
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: 'ticket-${result.tickets.first.ticketCode}.pdf',
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Impossible de préparer le PDF : $error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final soft = theme.brightness == Brightness.dark
        ? AppColors.darkInkSoft
        : AppColors.lightInkSoft;
    final paid = result.tickets.isNotEmpty;

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          children: [
            const CircleAvatar(
              radius: 34,
              backgroundColor: AppColors.success,
              child: Icon(Icons.check_rounded, color: Colors.white, size: 40),
            ),
            const SizedBox(height: 14),
            Text(
              paid ? 'Paiement réussi !' : 'Réservation enregistrée !',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              !paid
                  ? 'Tu paieras ${result.amount} FCFA en espèces à l’artisan. Tes tickets apparaîtront après le paiement.'
                  : result.emailSent
                      ? 'Un e-mail avec ton ticket en PDF a été envoyé à ${result.email}.'
                      : 'L’e-mail n’a pas pu être envoyé. Ton ticket reste disponible dans Réservations.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: soft),
            ),
            const SizedBox(height: 18),
            for (final ticket in result.tickets) _TicketTile(ticket: ticket),
            const SizedBox(height: 8),
            if (paid) ...[
              ElevatedButton.icon(
                onPressed: () => _download(context),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Télécharger le PDF'),
              ),
              const SizedBox(height: 10),
            ],
            OutlinedButton(onPressed: onDone, child: const Text('Terminer')),
          ],
        ),
        if (paid) const Positioned.fill(child: FlowerRain()),
      ],
    );
  }
}

class _TicketTile extends StatelessWidget {
  final Ticket ticket;
  const _TicketTile({required this.ticket});

  @override
  Widget build(BuildContext context) {
    final date = ticket.experienceDate;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => TicketViewScreen(ticket: ticket))),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              QrImageView(
                data: ticket.qrToken,
                size: 84,
                padding: const EdgeInsets.all(4),
                backgroundColor: Colors.white,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ticket.experienceTitle ?? 'Ticket Yonwa',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (date != null)
                      Text(formatSession(date, withTime: ticket.hasSlot),
                          style: const TextStyle(fontSize: 12)),
                    const SizedBox(height: 4),
                    Text(ticket.ticketCode,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, letterSpacing: 1)),
                    const Text('Voir, partager, envoyer', style: TextStyle(fontSize: 11, color: AppColors.accentBlue)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

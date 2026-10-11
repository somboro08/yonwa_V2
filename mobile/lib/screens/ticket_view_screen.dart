import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../core/constants/app_colors.dart';
import '../models/ticket.dart';

/// Écran de visualisation d'un ticket individuel.
/// Le ticket RESTE rattaché à l'acheteur initial (purchaser_user_id).
/// Toute personne qui possède ce ticket (QR code, numéro ou PDF) peut l'utiliser.
class TicketViewScreen extends StatelessWidget {
  final Ticket ticket;

  /// Titre de l'expérience (optionnel, pour affichage enrichi)
  final String? experienceTitle;

  /// Lieu de l'expérience
  final String? experienceCity;

  /// Date de l'expérience
  final DateTime? experienceDate;

  /// Créneau horaire
  final String? slotTime;

  const TicketViewScreen({
    super.key,
    required this.ticket,
    this.experienceTitle,
    this.experienceCity,
    this.experienceDate,
    this.slotTime,
  });

  // ── Génération PDF locale ──────────────────────────────────────────────────
  // Le QR embarqué contient le qr_token cryptographique fourni par le serveur.
  // La sécurité ne dépend pas du contenu du PDF, mais de la validation serveur.
  Future<Uint8List> _buildPdf() async {
    final doc = pw.Document();
    final qrData = ticket.qrToken;

    doc.addPage(
      pw.Page(
        pageFormat: const PdfPageFormat(360, 520, marginAll: 18),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Align(
              alignment: pw.Alignment.topRight,
              child: pw.Row(mainAxisSize: pw.MainAxisSize.min, children: [
                pw.Container(width: 18, height: 18, alignment: pw.Alignment.center, decoration: pw.BoxDecoration(color: PdfColors.blueGrey800, borderRadius: pw.BorderRadius.circular(4)), child: pw.Text('Y', style: pw.TextStyle(color: PdfColors.white, fontSize: 11, fontWeight: pw.FontWeight.bold))),
                pw.SizedBox(width: 5),
                pw.Text('yonwa', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
              ]),
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              'Ticket d\'expérience',
              style: const pw.TextStyle(fontSize: 16, color: PdfColors.grey700),
            ),
            pw.Divider(height: 30),
            if (experienceTitle != null) ...[
              pw.Text(
                experienceTitle!,
                style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 8),
            ],
            if (experienceCity != null)
              pw.Text('📍 $experienceCity', style: const pw.TextStyle(fontSize: 14)),
            if (experienceDate != null)
              pw.Text(
                '📅 ${DateFormat('d MMMM yyyy', 'fr_FR').format(experienceDate!)}${slotTime != null ? " · $slotTime" : ""}',
                style: const pw.TextStyle(fontSize: 14),
              ),
            pw.SizedBox(height: 20),
            pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(),
              data: qrData,
              width: 132,
              height: 132,
            ),
            pw.SizedBox(height: 12),
            pw.Text(
              ticket.ticketCode,
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, letterSpacing: 3),
            ),
            pw.SizedBox(height: 8),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Text(
                'Statut : ${ticket.status}',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
            ),
            pw.SizedBox(height: 24),
            pw.Divider(),
            pw.SizedBox(height: 10),
            pw.Text(
              'Ce ticket n\'est pas nominatif.',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12),
              textAlign: pw.TextAlign.center,
            ),
            pw.Text(
              'Toute personne qui possède ce ticket peut vivre l\'expérience.',
              style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
              textAlign: pw.TextAlign.center,
            ),
            pw.Text(
              'Il ne peut être utilisé qu\'une seule fois.',
              style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
              textAlign: pw.TextAlign.center,
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  Future<void> _sharePdf(BuildContext context) async {
    try {
      final bytes = await _buildPdf();
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'ticket-${ticket.ticketCode}.pdf',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors du partage du PDF : $e')),
        );
      }
    }
  }

  Future<void> _downloadPdf(BuildContext context) async {
    try {
      final bytes = await _buildPdf();
      await Printing.layoutPdf(onLayout: (_) async => bytes, name: 'ticket-${ticket.ticketCode}.pdf');
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Impossible de préparer le PDF : $e')));
    }
  }

  Future<void> _copyCode(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: ticket.ticketCode));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Code copié dans le presse-papier !')),
      );
    }
  }

  Color _statusColor() {
    switch (ticket.status) {
      case 'VALID':
        return AppColors.success;
      case 'USED':
        return AppColors.warning;
      case 'CANCELLED':
        return AppColors.danger;
      default:
        return AppColors.danger;
    }
  }

  String _statusLabel() {
    switch (ticket.status) {
      case 'VALID':
        return 'VALIDE';
      case 'USED':
        return 'UTILISÉ';
      case 'CANCELLED':
        return 'ANNULÉ';
      case 'EXPIRED':
        return 'EXPIRÉ';
      default:
        return ticket.status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final bg = isDark ? AppColors.darkSurface : AppColors.lightSurface;

    return Scaffold(
      appBar: AppBar(title: const Text('Mon Ticket')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // ── Card ticket ───────────────────────────────────────────────
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  )
                ],
              ),
              child: Column(
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.accentBlue.withOpacity(0.08),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(width: 22, height: 22, alignment: Alignment.center, decoration: BoxDecoration(color: AppColors.accentBlue, borderRadius: BorderRadius.circular(7)), child: const Text('Y', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900))),
                              const SizedBox(width: 6),
                              Text('yonwa', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: .5, color: AppColors.accentBlue)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (experienceTitle != null)
                          Text(
                            experienceTitle!,
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink),
                            textAlign: TextAlign.center,
                          ),
                        if (experienceCity != null) ...[
                          const SizedBox(height: 4),
                          Text('📍 $experienceCity', style: TextStyle(fontSize: 13, color: inkSoft)),
                        ],
                        if (experienceDate != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            '📅 ${DateFormat('d MMMM yyyy', 'fr_FR').format(experienceDate!)}${slotTime != null ? " · $slotTime" : ""}',
                            style: TextStyle(fontSize: 13, color: inkSoft),
                          ),
                        ],
                      ],
                    ),
                  ),
                  // Statut
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Statut', style: TextStyle(fontSize: 13, color: inkSoft)),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: _statusColor().withOpacity(0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _statusLabel(),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _statusColor(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: List.generate(22, (_) => Container(width: 4, height: 4, decoration: BoxDecoration(color: border, shape: BoxShape.circle)))),
                  ),

                  // QR Code
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: ticket.status == 'VALID'
                        ? QrImageView(
                            data: ticket.qrToken,
                            version: QrVersions.auto,
                            size: 144,
                            eyeStyle: QrEyeStyle(
                              eyeShape: QrEyeShape.square,
                              color: ink,
                            ),
                            dataModuleStyle: QrDataModuleStyle(
                              dataModuleShape: QrDataModuleShape.square,
                              color: ink,
                            ),
                          )
                        : Container(
                            width: 200,
                            height: 200,
                            decoration: BoxDecoration(
                              color: border,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: Text(
                                _statusLabel(),
                                style: TextStyle(color: _statusColor(), fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                  ),

                  // Code lisible
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                    child: GestureDetector(
                      onTap: () => _copyCode(context),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: border),
                        ),
                        child: Column(
                          children: [
                            Text(
                              ticket.ticketCode,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 4,
                                color: ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Appuyez pour copier le code',
                              style: TextStyle(fontSize: 10, color: inkSoft),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Avertissement
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.warningBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Ce ticket n\'est pas nominatif.',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.warning),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Toute personne qui possède ce ticket peut vivre l\'expérience. Il ne peut être utilisé qu\'une seule fois.',
                            style: TextStyle(fontSize: 11, color: AppColors.warning),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ── Boutons ────────────────────────────────────────────────────
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Télécharger le PDF'),
                onPressed: () => _downloadPdf(context),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.share_outlined),
                label: const Text('Partager le billet'),
                onPressed: () => _sharePdf(context),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.copy_outlined),
                label: const Text('Copier le code du ticket'),
                onPressed: () => _copyCode(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

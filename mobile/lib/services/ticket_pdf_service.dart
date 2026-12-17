import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../core/utils/session_format.dart';
import '../models/ticket.dart';

/// Génère le reçu horizontal partagé dans Yonwa et imprimable en PDF.
class TicketPdfService {
  // La police PDF par défaut ne couvre que le latin occidental.
  static String _printable(String value) => value
      .replaceAll('ɛ', 'e')
      .replaceAll('Ɛ', 'E')
      .replaceAll('ɔ', 'o')
      .replaceAll('Ɔ', 'O')
      .replaceAll('ɖ', 'd')
      .replaceAll('Ɖ', 'D')
      .replaceAll(RegExp('[\u2018\u2019]'), "'")
      .replaceAll(RegExp('[\u2013\u2014]'), '-')
      .replaceAll(RegExp('[^\x20-\x7e\u00a0-\u00ff]'), '');

  /// Un ticket par page, à télécharger ou partager.
  static Future<Uint8List> buildTicketsPdf(
    List<Ticket> tickets, {
    String? experienceTitle,
  }) async {
    final document = pw.Document();
    for (final ticket in tickets) {
      final title = experienceTitle ?? ticket.experienceTitle;
      final date = ticket.experienceDate;
      document.addPage(
        pw.Page(
          pageFormat: const PdfPageFormat(360, 520, marginAll: 18),
          build: (_) => pw.Center(
            child: pw.Column(
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                pw.Text('YONWA', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 16),
                if (title != null)
                  pw.Text(_printable(title), textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                if (ticket.experienceCity != null) ...[
                  pw.SizedBox(height: 6),
                  pw.Text(_printable(ticket.experienceCity!), style: const pw.TextStyle(fontSize: 12)),
                ],
                if (date != null) ...[
                  pw.SizedBox(height: 4),
                  pw.Text(_printable(formatSession(date, withTime: ticket.hasSlot)), style: const pw.TextStyle(fontSize: 12)),
                ],
                pw.SizedBox(height: 22),
                pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: ticket.qrToken, width: 170, height: 170),
                pw.SizedBox(height: 14),
                pw.Text(ticket.ticketCode, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, letterSpacing: 2)),
                pw.SizedBox(height: 18),
                pw.Text("Ce ticket n'est pas nominatif.", style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                pw.Text("Il ne peut être utilisé qu'une seule fois.", style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
          ),
        ),
      );
    }
    return document.save();
  }

  static Future<Uint8List> buildShareableReceipt({
    required Ticket ticket,
    required String experienceTitle,
  }) async {
    final document = pw.Document();
    document.addPage(
      pw.Page(
        pageFormat: const PdfPageFormat(720, 220, marginAll: 12),
        build: (_) => pw.Stack(
          children: [
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.blueGrey700, width: 1.2),
              ),
              padding: const pw.EdgeInsets.all(10),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  pw.SizedBox(
                    width: 145,
                    child: pw.Column(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        pw.Text('YONWA', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, letterSpacing: 2)),
                        pw.SizedBox(height: 7),
                        pw.BarcodeWidget(
                          barcode: pw.Barcode.qrCode(),
                          data: ticket.qrToken,
                          width: 104,
                          height: 104,
                        ),
                        pw.SizedBox(height: 5),
                        pw.Text('SCANNER POUR ENTRER', style: const pw.TextStyle(fontSize: 7)),
                      ],
                    ),
                  ),
                  pw.Container(width: 1, color: PdfColors.blueGrey400, margin: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 12)),
                  pw.Expanded(
                    flex: 3,
                    child: pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        mainAxisAlignment: pw.MainAxisAlignment.center,
                        children: [
                          pw.Text('EXPÉRIENCE', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                          pw.SizedBox(height: 6),
                          pw.Text(experienceTitle, maxLines: 2, style: pw.TextStyle(fontSize: 19, fontWeight: pw.FontWeight.bold)),
                          pw.SizedBox(height: 8),
                          pw.Text('Billet non nominatif · utilisable par son détenteur', style: const pw.TextStyle(fontSize: 9)),
                        ],
                      ),
                    ),
                  ),
                  pw.Container(width: 1, color: PdfColors.blueGrey400, margin: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 12)),
                  pw.Expanded(
                    flex: 2,
                    child: pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        mainAxisAlignment: pw.MainAxisAlignment.center,
                        children: [
                          pw.Text('RÉSERVATION', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                          pw.SizedBox(height: 8),
                          pw.Text('Référence', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                          pw.Text(ticket.bookingId, maxLines: 1, style: const pw.TextStyle(fontSize: 9)),
                          pw.SizedBox(height: 7),
                          pw.Text('Statut', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                          pw.Text(ticket.status, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                  pw.Container(width: 1, color: PdfColors.blueGrey400, margin: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 12)),
                  pw.Expanded(
                    flex: 2,
                    child: pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        mainAxisAlignment: pw.MainAxisAlignment.center,
                        children: [
                          pw.Text('CODE DU BILLET', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                          pw.SizedBox(height: 7),
                          pw.Text(ticket.ticketCode, maxLines: 1, style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, letterSpacing: 1.5)),
                          pw.SizedBox(height: 9),
                          pw.Text('Valable une seule fois.', style: const pw.TextStyle(fontSize: 8)),
                          pw.Text('Vérification en ligne obligatoire.', style: const pw.TextStyle(fontSize: 8)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return document.save();
  }
}

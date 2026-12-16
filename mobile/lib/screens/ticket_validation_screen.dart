import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../core/constants/app_colors.dart';
import '../services/tickets_service.dart';
import '../services/supabase_client_provider.dart';

/// Écran réservé aux artisans et administrateurs.
/// Permet de scanner le QR code d'un ticket ou de saisir le code manuellement.
/// La validation est 100% serveur (Edge Function validate_ticket).
class TicketValidationScreen extends ConsumerStatefulWidget {
  const TicketValidationScreen({super.key});

  @override
  ConsumerState<TicketValidationScreen> createState() => _TicketValidationScreenState();
}

class _TicketValidationScreenState extends ConsumerState<TicketValidationScreen> {
  final MobileScannerController _scannerController = MobileScannerController();
  final TextEditingController _manualCodeCtrl = TextEditingController();

  bool _isProcessing = false;
  bool _useManualInput = false;
  String? _resultMessage;
  bool? _resultSuccess;

  @override
  void dispose() {
    _scannerController.dispose();
    _manualCodeCtrl.dispose();
    super.dispose();
  }

  Future<void> _validate({String? qrToken, String? ticketCode}) async {
    if (_isProcessing) return;
    setState(() {
      _isProcessing = true;
      _resultMessage = null;
      _resultSuccess = null;
    });

    try {
      final client = ref.read(supabaseClientProvider);
      final service = TicketsService(client);
      await service.validateTicket(qrToken: qrToken, ticketCode: ticketCode);
      if (!mounted) return;
      setState(() {
        _resultMessage = '✅ Ticket validé avec succès !';
        _resultSuccess = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _resultMessage = '❌ ${e.toString().replaceFirst('Exception: ', '')}';
        _resultSuccess = false;
      });
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scanner un ticket'),
        actions: [
          IconButton(
            icon: Icon(_useManualInput ? Icons.qr_code_scanner : Icons.keyboard_alt_outlined),
            tooltip: _useManualInput ? 'Scanner QR' : 'Saisir le code',
            onPressed: () => setState(() => _useManualInput = !_useManualInput),
          )
        ],
      ),
      body: _isProcessing
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // ── Zone de scan / saisie ───────────────────────────────
                Expanded(
                  child: _useManualInput
                      ? Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Saisir le code du ticket',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _manualCodeCtrl,
                                textCapitalization: TextCapitalization.characters,
                                decoration: InputDecoration(
                                  hintText: 'Ex : YON-7K4P-1',
                                  hintStyle: TextStyle(color: inkSoft),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                  suffixIcon: const Icon(Icons.search),
                                ),
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  icon: const Icon(Icons.check_circle_outline),
                                  label: const Text('Valider ce ticket'),
                                  onPressed: () {
                                    final code = _manualCodeCtrl.text.trim();
                                    if (code.isNotEmpty) _validate(ticketCode: code);
                                  },
                                ),
                              ),
                            ],
                          ),
                        )
                      : Stack(
                          children: [
                            MobileScanner(
                              controller: _scannerController,
                              onDetect: (capture) async {
                                if (_isProcessing) return;
                                for (final barcode in capture.barcodes) {
                                  final value = barcode.rawValue?.trim();
                                  if (value == null || value.isEmpty) continue;
                                  await _scannerController.stop();
                                  if (value.startsWith('YON-')) {
                                    await _validate(ticketCode: value);
                                  } else {
                                    await _validate(qrToken: value);
                                  }
                                  if (mounted && !_useManualInput) {
                                    await Future<void>.delayed(const Duration(seconds: 2));
                                    if (mounted && !_useManualInput) {
                                      await _scannerController.start();
                                    }
                                  }
                                  break;
                                }
                              },
                            ),
                            Center(
                              child: Container(
                                width: 220,
                                height: 220,
                                decoration: BoxDecoration(
                                  border: Border.all(color: AppColors.accentBlue, width: 2.5),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),

                // ── Résultat ─────────────────────────────────────────────
                if (_resultMessage != null)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    color: _resultSuccess == true ? AppColors.successBg : AppColors.dangerBg,
                    child: Text(
                      _resultMessage!,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: _resultSuccess == true ? AppColors.success : AppColors.danger,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kkiapay_flutter_sdk/kkiapay_flutter_sdk.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../models/experience.dart';
import '../models/time_slot.dart';
import '../providers/bookings_provider.dart';
import '../providers/tickets_provider.dart';
import '../services/tickets_service.dart';
import '../services/supabase_client_provider.dart';
import '../widgets/slot_picker_sheet.dart';
import 'ticket_view_screen.dart';

/// Écran d'achat de ticket.
///
/// Le prix est TOUJOURS calculé côté serveur via l'Edge Function [init_payment].
/// Le frontend n'envoie jamais un montant qu'il a calculé lui-même.
class BuyTicketScreen extends ConsumerStatefulWidget {
  final Experience experience;
  const BuyTicketScreen({super.key, required this.experience});

  @override
  ConsumerState<BuyTicketScreen> createState() => _BuyTicketScreenState();
}

class _BuyTicketScreenState extends ConsumerState<BuyTicketScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _couponCtrl = TextEditingController();
  int _quantity = 1;
  String _paymentMethod = 'kkiapay';
  DateTime? _selectedDate;
  TimeSlot? _selectedSlot;

  bool _isLoadingPrice = false;
  bool _isProcessingPayment = false;
  String? _error;

  /// Montant retourné par le serveur (calculé côté serveur).
  int? _serverAmount;
  String? _pendingBookingId;

  TicketsService get _ticketsService => TicketsService(ref.read(supabaseClientProvider));

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _selectedSlot = null;
        _serverAmount = null;
        _pendingBookingId = null;
      });
    }
  }

  void _openSlotPicker() {
    if (_selectedDate == null) {
      setState(() => _error = 'Choisis d\'abord une date.');
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SlotPickerSheet(
        artisanId: widget.experience.guideId,
        experienceId: widget.experience.id,
        selectedDate: _selectedDate!,
        onSlotSelected: (slot) => setState(() { _selectedSlot = slot; _serverAmount = null; }),
        onNoSlotSelected: () => setState(() => _selectedSlot = null),
      ),
    );
  }

  /// Appelle le serveur pour obtenir le montant réel.
  Future<void> _fetchServerPrice() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDate == null) {
      setState(() => _error = 'Choisis une date.');
      return;
    }

    setState(() { _isLoadingPrice = true; _error = null; });
    try {
      final bookingDate = _slotAdjustedDate();
      final result = await _ticketsService.initPayment(
        experienceId: widget.experience.id,
        quantity: _quantity,
        date: bookingDate.toIso8601String(),
        fullName: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        paymentMethod: _paymentMethod,
        quoteOnly: _paymentMethod == 'cash',
        couponCode: _couponCtrl.text.trim().isEmpty ? null : _couponCtrl.text.trim(),
        timeSlotId: _selectedSlot?.id,
        note: null,
      );
      setState(() {
        _serverAmount = result['amount'] as int;
        _pendingBookingId = result['booking_id'] as String?;
      });
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      setState(() => _isLoadingPrice = false);
    }
  }

  DateTime _slotAdjustedDate() {
    if (_selectedSlot != null && _selectedDate != null) {
      final parts = _selectedSlot!.startTime.split(':');
      return DateTime(
        _selectedDate!.year, _selectedDate!.month, _selectedDate!.day,
        int.parse(parts[0]), int.parse(parts[1]),
      );
    }
    return _selectedDate!;
  }

  void _launchKkiapay() {
    if (_serverAmount == null || _pendingBookingId == null) return;
    if (!mounted) return;

    setState(() => _isProcessingPayment = true);

    // La clé publique (apikey) est la SEULE valeur Kkiapay présente dans Flutter.
    // Les clés privées restent dans les Secrets Supabase.
    final kkiapayWidget = KKiaPay(
      amount: _serverAmount!,
      apikey: const String.fromEnvironment('KKIAPAY_PUBLIC_KEY', defaultValue: ''),
      sandbox: true, // Passer à false en production
      name: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      data: _pendingBookingId!, // On passe le booking_id pour traçabilité
      callback: _onKkiapaySuccess,
    );

    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => kkiapayWidget),
    );
  }

  Future<void> _confirmCashReservation() async {
    if (_serverAmount == null) return;
    setState(() => _isProcessingPayment = true);
    try {
      final reservation = await _ticketsService.initPayment(
        experienceId: widget.experience.id,
        quantity: _quantity,
        date: _slotAdjustedDate().toIso8601String(),
        fullName: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        paymentMethod: 'cash',
        couponCode: _couponCtrl.text.trim().isEmpty ? null : _couponCtrl.text.trim(),
        timeSlotId: _selectedSlot?.id,
      );
      final bookingId = reservation['booking_id'] as String?;
      if (bookingId == null || bookingId.isEmpty) {
        throw Exception('La réservation n’a pas été créée. Réessaie.');
      }
      _pendingBookingId = bookingId;
      _serverAmount = reservation['amount'] as int? ?? _serverAmount;
      await ref.read(bookingsProvider.notifier).fetchBookings();
      ref.invalidate(myTicketsProvider);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.check_circle_outline, color: AppColors.success, size: 42),
          title: const Text('RÃ©servation enregistrÃ©e'),
          content: Text(
            'Tu paieras $_serverAmount FCFA en espÃ¨ces auprÃ¨s de l’artisan, le jour de l’expÃ©rience. Ta rÃ©servation apparaÃ®t dans ton historique; les tickets seront disponibles aprÃ¨s confirmation du paiement.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Compris'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'La rÃ©servation n’a pas pu Ãªtre actualisÃ©e : $error');
      }
    } finally {
      if (mounted) setState(() => _isProcessingPayment = false);
    }
  }

  void _selectPaymentMethod(String method) {
    if (_paymentMethod == method) return;
    setState(() {
      _paymentMethod = method;
      _serverAmount = null;
      _pendingBookingId = null;
      _error = null;
    });
  }

  /// Callback appelé par le SDK Kkiapay v1 après un paiement.
  /// Le paramètre [response] contient la transactionId.
  /// IMPORTANT : Ce callback n'est PAS une preuve de paiement.
  /// On doit obligatoirement vérifier côté serveur via [verifyPayment].
  Future<void> _onKkiapaySuccess(response, BuildContext ctx) async {
    final transactionId = response is Map
        ? (response['transactionId'] ?? response['transaction_id'] ?? '').toString()
        : '';
    if (transactionId.isEmpty) {
      setState(() {
        _error = 'Paiement non confirmé : identifiant de transaction manquant.';
        _isProcessingPayment = false;
      });
      return;
    }

    try {
      await _ticketsService.verifyPayment(
        transactionId: transactionId,
        bookingId: _pendingBookingId!,
      );
      // Les tickets ont été générés côté serveur. On les récupère pour affichage.
      if (!mounted) return;
      final tickets = await _ticketsService.fetchTicketsForBooking(_pendingBookingId!);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => _PaymentSuccessScreen(
          tickets: tickets,
          experienceTitle: widget.experience.title,
          experienceCity: widget.experience.city,
          experienceDate: _slotAdjustedDate(),
          slotTime: _selectedSlot != null ? '${_selectedSlot!.startTime} — ${_selectedSlot!.endTime}' : null,
        ),
      ));
    } catch (e) {
      setState(() => _error = 'Paiement non confirmé : ${e.toString().replaceFirst('Exception: ', '')}');
    } finally {
      if (mounted) setState(() => _isProcessingPayment = false);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _couponCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final exp = widget.experience;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Scaffold(
      appBar: AppBar(title: const Text('Acheter un ticket')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Expérience summary
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(exp.title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ink)),
                  const SizedBox(height: 4),
                  Text('${exp.city} · ${exp.guideName}', style: TextStyle(fontSize: 12, color: inkSoft)),
                  const SizedBox(height: 6),
                  Text('${exp.priceFcfa} FCFA / personne', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.accentBlue)),
                ],
              ),
            ),

            // Info non nominatif
            Container(
              margin: const EdgeInsets.only(top: 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.successBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                '🎟 Ce ticket peut être utilisé par toi ou envoyé à quelqu\'un d\'autre. Il n\'est pas nominatif.',
                style: TextStyle(fontSize: 12, color: AppColors.success),
              ),
            ),

            const SizedBox(height: 20),

            // Erreur
            if (_error != null)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(color: AppColors.dangerBg, borderRadius: BorderRadius.circular(12)),
                child: Text(_error!, style: const TextStyle(fontSize: 12.5, color: AppColors.danger)),
              ),

            // Nom
            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Votre nom (pour l\'historique uniquement)'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Requis' : null,
            ),
            const SizedBox(height: 12),

            // Téléphone
            TextFormField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Téléphone'),
              validator: (v) => (v == null || v.trim().length < 8) ? 'Numéro invalide' : null,
            ),
            const SizedBox(height: 14),

            // Date
            GestureDetector(
              onTap: _pickDate,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Icon(Icons.calendar_today_outlined, color: inkSoft, size: 18),
                  const SizedBox(width: 10),
                  Text(
                    _selectedDate == null ? 'Choisir une date' : DateFormat('d MMMM yyyy', 'fr_FR').format(_selectedDate!),
                    style: TextStyle(fontSize: 14, color: _selectedDate == null ? inkSoft : ink),
                  ),
                ]),
              ),
            ),

            // Créneau
            if (exp.guideId.isNotEmpty && _selectedDate != null) ...[
              const SizedBox(height: 10),
              GestureDetector(
                onTap: _openSlotPicker,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                  decoration: BoxDecoration(
                    border: Border.all(color: _selectedSlot != null ? AppColors.accentBlue : border),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(children: [
                    Icon(Icons.access_time, color: _selectedSlot != null ? AppColors.accentBlue : inkSoft, size: 18),
                    const SizedBox(width: 10),
                    Text(
                      _selectedSlot != null
                          ? '${_selectedSlot!.startTime} — ${_selectedSlot!.endTime}'
                          : 'Choisir un créneau',
                      style: TextStyle(fontSize: 14, color: _selectedSlot != null ? AppColors.accentBlue : inkSoft),
                    ),
                  ]),
                ),
              ),
            ],

            const SizedBox(height: 18),

            // Quantité
            Text('Nombre de tickets', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: ink)),
            const SizedBox(height: 8),
            Row(children: [
              _QtyBtn(icon: Icons.remove, onTap: () => setState(() { _quantity = (_quantity - 1).clamp(1, 20); _serverAmount = null; })),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Text('$_quantity', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink))),
              _QtyBtn(icon: Icons.add, onTap: () => setState(() { _quantity = (_quantity + 1).clamp(1, 20); _serverAmount = null; })),
            ]),

            const SizedBox(height: 18),

            // Code coupon
            TextFormField(
              controller: _couponCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'Code promo ou coupon (optionnel)',
                suffixIcon: _couponCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () { _couponCtrl.clear(); setState(() => _serverAmount = null); },
                      )
                    : null,
              ),
              onChanged: (_) => setState(() => _serverAmount = null),
            ),

            const SizedBox(height: 20),
            Text('Mode de paiement', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: ink)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _PaymentMethodOption(
                    label: 'Kkiapay',
                    icon: Icons.phone_android_rounded,
                    selected: _paymentMethod == 'kkiapay',
                    onTap: () => _selectPaymentMethod('kkiapay'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _PaymentMethodOption(
                    label: 'EspÃ¨ces sur place',
                    icon: Icons.payments_outlined,
                    selected: _paymentMethod == 'cash',
                    onTap: () => _selectPaymentMethod('cash'),
                  ),
                ),
              ],
            ),
            if (_paymentMethod == 'cash') ...[
              const SizedBox(height: 8),
              Text('Tu rÃ¨gleras l’artisan en espÃ¨ces le jour de l’activitÃ©.', style: TextStyle(fontSize: 12, color: inkSoft)),
            ],

            const SizedBox(height: 24),

            // Résumé prix serveur
            if (_serverAmount != null)
              Container(
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Total (calculé par le serveur)', style: TextStyle(fontSize: 12, color: inkSoft)),
                        Text('$_quantity ticket${_quantity > 1 ? 's' : ''}', style: TextStyle(fontSize: 12, color: inkSoft)),
                      ],
                    ),
                    Text('$_serverAmount FCFA', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
                  ],
                ),
              ),

            // Actions
            if (_serverAmount == null)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoadingPrice ? null : _fetchServerPrice,
                  child: _isLoadingPrice
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Voir le prix'),
                ),
              )
            else
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.payment),
                  label: _isProcessingPayment
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(_paymentMethod == 'cash'
                          ? 'RÃ©server et payer sur place'
                          : 'Payer $_serverAmount FCFA avec Kkiapay'),
                  onPressed: _isProcessingPayment
                      ? null
                      : (_paymentMethod == 'cash'
                          ? _confirmCashReservation
                          : _launchKkiapay),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PaymentMethodOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _PaymentMethodOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.accentBlue.withOpacity(0.08) : null,
          border: Border.all(
            color: selected ? AppColors.accentBlue : border,
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, size: 19, color: selected ? AppColors.accentBlue : ink),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppColors.accentBlue : ink,
                ),
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle, color: AppColors.accentBlue, size: 17),
          ],
        ),
      ),
    );
  }
}

class _QtyBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _QtyBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36, height: 36,
        decoration: BoxDecoration(
          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 18, color: isDark ? AppColors.darkInk : AppColors.lightInk),
      ),
    );
  }
}

/// Écran de confirmation après paiement réussi.
class _PaymentSuccessScreen extends StatelessWidget {
  final List<dynamic> tickets;
  final String experienceTitle;
  final String? experienceCity;
  final DateTime experienceDate;
  final String? slotTime;

  const _PaymentSuccessScreen({
    required this.tickets,
    required this.experienceTitle,
    this.experienceCity,
    required this.experienceDate,
    this.slotTime,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 20),
              Container(
                width: 70, height: 70,
                decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
                child: const Icon(Icons.check, color: Colors.white, size: 36),
              ),
              const SizedBox(height: 18),
              Text('Expérience enregistrée !', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ink)),
              const SizedBox(height: 4),
              Text('Ton paiement a été effectué avec succès.', style: TextStyle(fontSize: 13.5, color: inkSoft), textAlign: TextAlign.center),
              const SizedBox(height: 6),
              Text(
                '${tickets.length} ticket${tickets.length > 1 ? 's' : ''} ${tickets.length > 1 ? 'ont été générés' : 'a été généré'} pour toi.',
                style: TextStyle(fontSize: 13, color: inkSoft),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Expanded(
                child: ListView.separated(
                  itemCount: tickets.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final t = tickets[i];
                    return ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder)),
                      leading: const Icon(Icons.qr_code_2, color: AppColors.success),
                      title: Text(t.ticketCode, style: TextStyle(fontWeight: FontWeight.w700, color: ink)),
                      subtitle: Text('Ticket ${i + 1}/${tickets.length}', style: TextStyle(color: inkSoft)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => TicketViewScreen(
                          ticket: t,
                          experienceTitle: experienceTitle,
                          experienceCity: experienceCity,
                          experienceDate: experienceDate,
                          slotTime: slotTime,
                        ),
                      )),
                    );
                  },
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                  child: const Text('Retour à l\'accueil'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

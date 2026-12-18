import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../core/constants/app_colors.dart';
import '../core/navigation/yonwa_page_transition.dart';
import '../core/utils/session_format.dart';
import '../models/experience.dart';
import '../providers/auth_provider.dart';
import '../providers/bookings_provider.dart';
import '../providers/tickets_provider.dart';
import '../services/checkout_service.dart';
import 'checkout_success.dart';
import 'week_agenda.dart';

/// Ouvre l'achat de ticket en trois étapes dans un bottom sheet.
Future<void> showTicketCheckout(
    BuildContext context, WidgetRef ref, Experience experience) {
  final auth = ref.read(authProvider);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // Un geste accidentel ne doit pas faire perdre la saisie ou le paiement.
    isDismissible: false,
    enableDrag: false,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => TicketCheckoutSheet(
      experience: experience,
      initialName: auth.profile?.displayName ?? '',
      initialPhone: auth.profile?.phone ?? '',
      initialEmail: auth.user?.email ?? auth.profile?.email ?? '',
    ),
  );
}

class TicketCheckoutSheet extends ConsumerStatefulWidget {
  final Experience experience;
  final String initialName;
  final String initialPhone;
  final String initialEmail;

  const TicketCheckoutSheet({
    super.key,
    required this.experience,
    this.initialName = '',
    this.initialPhone = '',
    this.initialEmail = '',
  });

  @override
  ConsumerState<TicketCheckoutSheet> createState() => _TicketCheckoutSheetState();
}

class _TicketCheckoutSheetState extends ConsumerState<TicketCheckoutSheet> {
  static const _titles = ['Tes informations', 'Choisis ton créneau', 'Paiement'];

  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initialName);
  late final _phone = TextEditingController(text: widget.initialPhone);
  late final _email = TextEditingController(text: widget.initialEmail);
  final _coupon = TextEditingController();

  int _step = 0;
  bool _busy = false;
  String? _error;
  CheckoutResult? _result;

  final DateTime _now = DateTime.now();
  late DateTime _monday = mondayOf(_now);
  late DateTime _day = dayOnly(_now);
  AgendaSlot? _slot;
  List<AgendaSlot> _slots = const [];
  bool? _hasAgenda;
  bool _loadingWeek = false;
  int _weekRequest = 0;

  int _quantity = 1;
  String _method = 'mobile_money';
  String? _appliedCoupon;
  int? _amount;
  String _requestId = const Uuid().v4();

  CheckoutApi get _api => ref.read(checkoutApiProvider);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _coupon.dispose();
    super.dispose();
  }

  CheckoutOrder get _order => CheckoutOrder(
        experienceId: widget.experience.id,
        quantity: _quantity,
        date: _day,
        timeSlotId: _slot?.id,
        fullName: _name.text.trim(),
        phone: _phone.text.trim(),
        email: _email.text.trim(),
        paymentMethod: _method,
        couponCode: _appliedCoupon,
        requestId: _requestId,
      );

  Future<void> _loadWeek(DateTime monday) async {
    final request = ++_weekRequest;
    setState(() {
      _monday = monday;
      _loadingWeek = true;
      _error = null;
      _slots = const [];
      final today = dayOnly(_now);
      _day = monday.isBefore(today) ? today : monday;
      _slot = null;
    });
    try {
      final experience = widget.experience;
      _hasAgenda ??= await _api.hasAgenda(experience.guideId, experience.id);
      final slots = _hasAgenda!
          ? await _api.week(experience.guideId, experience.id, monday)
          : const <AgendaSlot>[];
      if (!mounted || request != _weekRequest) return;
      setState(() {
        _slots = slots;
        // Ouvre directement le premier jour qui a un créneau libre.
        final free = slots.where((s) => !s.booked && s.startsAt.isAfter(_now));
        if (free.isNotEmpty) _day = dayOnly(free.first.date);
      });
    } catch (_) {
      if (mounted && request == _weekRequest) {
        setState(() => _error = 'Impossible de charger l’agenda. Vérifie ta connexion.');
      }
    } finally {
      if (mounted && request == _weekRequest) setState(() => _loadingWeek = false);
    }
  }

  Future<void> _refreshAmount() async {
    setState(() {
      _busy = true;
      _amount = null;
      _error = null;
      _requestId = const Uuid().v4();
    });
    try {
      final amount = await _api.quote(_order);
      if (mounted) setState(() => _amount = amount);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = _message(error);
          // Un code refusé ne doit pas bloquer l'achat au plein tarif.
          _appliedCoupon = null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _message(Object error) => error is CheckoutException
      ? error.message
      : 'Connexion impossible. Vérifie ton réseau et réessaie.';

  Future<void> _pay() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await _api.checkout(_order);
      if (!mounted) return;
      ref.invalidate(myTicketsProvider);
      ref.invalidate(bookingsProvider);
      ref.invalidate(bookingTicketsProvider);
      setState(() => _result = result);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (_step == 0) {
      if (!_formKey.currentState!.validate()) return;
      setState(() => _step = 1);
      if (_hasAgenda == null || _slots.isEmpty) _loadWeek(_monday);
    } else if (_step == 1) {
      setState(() => _step = 2);
      _refreshAmount();
    } else {
      _pay();
    }
  }

  void _back() {
    setState(() {
      _step -= 1;
      _error = null;
    });
    // Le créneau peut avoir été pris entre-temps.
    if (_step == 1) _loadWeek(_monday);
  }

  bool get _canContinue {
    if (_busy) return false;
    if (_step == 1) {
      if (_loadingWeek || _hasAgenda == null) return false;
      return !_hasAgenda! || _slot != null;
    }
    if (_step == 2) return _amount != null;
    return true;
  }

  String get _actionLabel {
    if (_step < 2) return 'Continuer';
    if (_amount == null) return 'Calcul du total…';
    return _method == 'cash' ? 'Réserver, payer sur place' : 'Payer $_amount FCFA';
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final height = math.min(
      media.size.height * .92,
      media.size.height - media.viewInsets.bottom - media.padding.top,
    );

    return PopScope(
      canPop: !_busy && (_result != null || _step == 0),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy && _step > 0 && _result == null) _back();
      },
      child: Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: SizedBox(
          height: height,
          child: _result != null
              ? CheckoutSuccess(result: _result!, onDone: () => Navigator.of(context).pop())
              : Column(
                  children: [
                    Appear(index: 0, offset: const Offset(0, 0.16), scale: 0.98, child: _header()),
                    Expanded(
                      child: ListView(
                        key: ValueKey('step-$_step'),
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                        children: [
                          if (_error != null) Appear(index: 0, offset: const Offset(0, 0.16), child: _errorBox()),
                          if (_step == 0) Appear(index: 1, offset: const Offset(0, 0.18), child: _contactStep()),
                          if (_step == 1) Appear(index: 1, offset: const Offset(0, 0.18), child: _agendaStep()),
                          if (_step == 2) Appear(index: 1, offset: const Offset(0, 0.18), child: _paymentStep()),
                        ],
                      ),
                    ),
                    Appear(index: 2, offset: const Offset(0, 0.18), scale: 0.98, child: _footer()),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Étape ${_step + 1} sur 3 · ${widget.experience.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: AppColors.accentBlue)),
                    Text(_titles[_step],
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Fermer',
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: i == 2 ? 0 : 6),
                      decoration: BoxDecoration(
                        color: i <= _step
                            ? AppColors.accentBlue
                            : AppColors.accentBlue.withValues(alpha: .18),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorBox() => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: AppColors.dangerBg, borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            Expanded(
              child: Text(_error!, style: const TextStyle(fontSize: 13, color: AppColors.danger)),
            ),
            if (_step == 1)
              TextButton(onPressed: () => _loadWeek(_monday), child: const Text('Réessayer')),
            if (_step == 2 && _amount == null)
              TextButton(onPressed: _refreshAmount, child: const Text('Réessayer')),
          ],
        ),
      );

  Widget _contactStep() {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            decoration: const InputDecoration(labelText: 'Nom complet'),
            validator: (v) => (v ?? '').trim().length < 2 ? 'Indique ton nom' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.telephoneNumber],
            decoration: const InputDecoration(labelText: 'Téléphone'),
            validator: (v) => (v ?? '').replaceAll(RegExp(r'\D'), '').length < 8
                ? 'Numéro invalide'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'E-mail',
              helperText: 'Ton ticket y sera envoyé. Tu peux le modifier.',
            ),
            validator: (v) => RegExp(r'^[^\s@<>,;]+@[^\s@<>,;]+\.[^\s@<>,;]+$')
                    .hasMatch((v ?? '').trim())
                ? null
                : 'E-mail invalide',
          ),
        ],
      ),
    );
  }

  Widget _agendaStep() => WeekAgenda(
        monday: _monday,
        selectedDay: _day,
        now: _now,
        slots: _slots,
        selectedSlot: _slot,
        hasAgenda: _hasAgenda ?? true,
        loading: _loadingWeek,
        onWeekChanged: _loadWeek,
        onDaySelected: (day) => setState(() {
          _day = day;
          _slot = null;
        }),
        onSlotSelected: (slot) => setState(() => _slot = slot),
      );

  Widget _line(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 82, child: Text(label, style: const TextStyle(fontSize: 12.5))),
            Expanded(
              child: Text(value,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );

  void _setQuantity(int value) {
    setState(() => _quantity = value.clamp(1, 20));
    _refreshAmount();
  }

  void _setMethod(String method) {
    setState(() => _method = method);
    _refreshAmount();
  }

  void _applyCoupon() {
    FocusScope.of(context).unfocus();
    final code = _coupon.text.trim().toUpperCase();
    setState(() => _appliedCoupon = code.isEmpty ? null : code);
    _refreshAmount();
  }

  Widget _paymentStep() {
    final when = formatSession(_day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _line('Date', _slot == null ? when : '$when · ${_slot!.start} – ${_slot!.end}'),
        _line('Nom', _name.text.trim()),
        _line('Téléphone', _phone.text.trim()),
        _line('E-mail', _email.text.trim()),
        const Divider(height: 24),
        Row(
          children: [
            const Expanded(child: Text('Nombre de tickets')),
            IconButton.outlined(
              tooltip: 'Retirer un ticket',
              onPressed: _busy || _quantity <= 1 ? null : () => _setQuantity(_quantity - 1),
              icon: const Icon(Icons.remove),
            ),
            SizedBox(
              width: 36,
              child: Text('$_quantity',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
            IconButton.outlined(
              tooltip: 'Ajouter un ticket',
              onPressed: _busy || _quantity >= 20 ? null : () => _setQuantity(_quantity + 1),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _coupon,
          textCapitalization: TextCapitalization.characters,
          onSubmitted: (_) => _applyCoupon(),
          decoration: InputDecoration(
            labelText: 'Code promo (optionnel)',
            suffixIcon: TextButton(
              onPressed: _busy ? null : _applyCoupon,
              child: const Text('Appliquer'),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Mobile Money (simulé)'),
              selected: _method == 'mobile_money',
              onSelected: _busy ? null : (_) => _setMethod('mobile_money'),
            ),
            ChoiceChip(
              label: const Text('Espèces sur place'),
              selected: _method == 'cash',
              onSelected: _busy ? null : (_) => _setMethod('cash'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          _method == 'cash'
              ? 'Tu règleras l’artisan le jour de l’activité.'
              : 'Mode simulation : aucun argent ne sera débité.',
          style: const TextStyle(fontSize: 12),
        ),
        const Divider(height: 28),
        Row(
          children: [
            const Expanded(child: Text('Total', style: TextStyle(fontWeight: FontWeight.w700))),
            Text(
              _amount == null ? '—' : '$_amount FCFA',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ],
    );
  }

  Widget _footer() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
        child: Row(
          children: [
            if (_step > 0) ...[
              OutlinedButton(
                onPressed: _busy ? null : _back,
                child: const Text('Retour'),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: ElevatedButton(
                onPressed: _canContinue ? _next : null,
                child: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_actionLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

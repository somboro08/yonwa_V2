import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../models/experience.dart';
import '../models/booking.dart';
import '../models/payment_method.dart';
import '../models/time_slot.dart';
import '../providers/bookings_provider.dart';
import '../widgets/slot_picker_sheet.dart';

class BookingFormScreen extends ConsumerStatefulWidget {
  final Experience experience;
  const BookingFormScreen({super.key, required this.experience});

  @override
  ConsumerState<BookingFormScreen> createState() => _BookingFormScreenState();
}

class _BookingFormScreenState extends ConsumerState<BookingFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  int _participants = 1;
  DateTime? _selectedDate;
  PaymentMethod _paymentMethod = PaymentMethod.cash;
  bool _isSubmitting = false;
  String? _error;
  TimeSlot? _selectedSlot;

  Future<void> _pickDate() async {
    final picked = await showDatePicker(context: context, initialDate: DateTime.now().add(const Duration(days: 2)), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
    if (picked != null) setState(() {
      _selectedDate = picked;
      _selectedSlot = null;
    });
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
        onSlotSelected: (slot) {
          setState(() {
            _selectedSlot = slot;
            _error = null;
          });
        },
        onNoSlotSelected: () {
          setState(() {
            _selectedSlot = null;
          });
        },
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDate == null) {
      setState(() => _error = 'Choisis une date pour ta réservation.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      // Si un créneau est sélectionné, combiner date + heure du créneau
      DateTime bookingDate = _selectedDate!;
      if (_selectedSlot != null) {
        final parts = _selectedSlot!.startTime.split(':');
        bookingDate = DateTime(
          _selectedDate!.year, _selectedDate!.month, _selectedDate!.day,
          int.parse(parts[0]), int.parse(parts[1]),
        );
      }

      final booking = await ref.read(bookingsProvider.notifier).createBooking(
            experience: widget.experience,
            fullName: _nameController.text.trim(),
            phone: _phoneController.text.trim(),
            participants: _participants,
            date: bookingDate,
            paymentMethod: _paymentMethod,
            timeSlotId: _selectedSlot?.id,
            slotStartTime: _selectedSlot?.startTime,
            slotEndTime: _selectedSlot?.endTime,
          );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => BookingReceiptScreen(booking: booking)));
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final exp = widget.experience;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final total = exp.priceFcfa * _participants;

    return Scaffold(
      appBar: AppBar(title: const Text('Réservation')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(exp.title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink)),
                        const SizedBox(height: 4),
                        Text('${exp.city} · ${exp.guideName}', style: TextStyle(fontSize: 12.5, color: inkSoft)),
                      ],
                    ),
                  ),
                  Text('${exp.priceFcfa} FCFA', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ink)),
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (_error != null)
              Container(
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(color: AppColors.dangerBg, borderRadius: BorderRadius.circular(14)),
                child: Row(
                  children: [
                    const HugeIcon(icon: HugeIcons.strokeRoundedAlert02, color: AppColors.danger, size: 18),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_error!, style: const TextStyle(fontSize: 12.5, color: AppColors.danger))),
                  ],
                ),
              ),
            TextFormField(controller: _nameController, decoration: const InputDecoration(labelText: 'Nom complet'), validator: (v) => (v == null || v.trim().isEmpty) ? 'Ton nom est requis' : null),
            const SizedBox(height: 14),
            TextFormField(controller: _phoneController, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Téléphone'), validator: (v) => (v == null || v.trim().length < 8) ? 'Numéro invalide' : null),
            const SizedBox(height: 14),
            GestureDetector(
              onTap: _pickDate,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(12)),
                child: Row(
                  children: [
                    HugeIcon(icon: HugeIcons.strokeRoundedCalendar03, color: inkSoft, size: 18),
                    const SizedBox(width: 10),
                    Text(_selectedDate == null ? 'Choisir une date' : DateFormat('d MMMM yyyy', 'fr_FR').format(_selectedDate!), style: TextStyle(fontSize: 14, color: _selectedDate == null ? inkSoft : ink)),
                  ],
                ),
              ),
            ),
            if (widget.experience.guideId.isNotEmpty && _selectedDate != null) ...[
              const SizedBox(height: 12),
              GestureDetector(
                onTap: _openSlotPicker,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                  decoration: BoxDecoration(
                    border: Border.all(color: _selectedSlot != null ? AppColors.accentBlue : border),
                    borderRadius: BorderRadius.circular(12),
                    color: _selectedSlot != null ? AppColors.accentBlue.withValues(alpha: 0.06) : null,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.access_time, color: _selectedSlot != null ? AppColors.accentBlue : inkSoft, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _selectedSlot != null
                              ? '${_selectedSlot!.startTime} — ${_selectedSlot!.endTime}${_selectedSlot!.title != null ? ' (${_selectedSlot!.title})' : ''}'
                              : 'Choisir un créneau horaire',
                          style: TextStyle(fontSize: 14, color: _selectedSlot != null ? AppColors.accentBlue : inkSoft, fontWeight: _selectedSlot != null ? FontWeight.w600 : FontWeight.normal),
                        ),
                      ),
                      Icon(Icons.chevron_right, color: inkSoft, size: 18),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Text('Nombre de participants', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: ink)),
            const SizedBox(height: 10),
            Row(
              children: [
                _StepperButton(icon: HugeIcons.strokeRoundedRemove01, onTap: () => setState(() => _participants = (_participants - 1).clamp(1, 20))),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Text('$_participants', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink))),
                _StepperButton(icon: HugeIcons.strokeRoundedAdd01, onTap: () => setState(() => _participants = (_participants + 1).clamp(1, 20))),
              ],
            ),
            const SizedBox(height: 28),
            Text('Moyen de paiement', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: ink)),
            const SizedBox(height: 10),
            ...PaymentMethod.values.map((method) {
              final selected = _paymentMethod == method;
              return GestureDetector(
                onTap: () => setState(() => _paymentMethod = method),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    border: Border.all(color: selected ? AppColors.accentBlue : border, width: selected ? 1.5 : 0.8),
                    borderRadius: BorderRadius.circular(14),
                    color: selected ? AppColors.accentBlue.withOpacity(0.08) : Colors.transparent,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        method == PaymentMethod.orangeMoney
                            ? Icons.phone_android
                            : method == PaymentMethod.mtnMoMo
                                ? Icons.phone_iphone
                                : Icons.money,
                        color: selected ? AppColors.accentBlue : inkSoft,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(method.label, style: TextStyle(fontSize: 13.5, color: selected ? AppColors.accentBlue : ink, fontWeight: selected ? FontWeight.w600 : FontWeight.w500)),
                      ),
                      if (selected)
                        const Icon(Icons.check_circle, color: AppColors.accentBlue, size: 20),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised, borderRadius: BorderRadius.circular(16)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Total', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink)),
                  Text('$total FCFA', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink)),
                ],
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isSubmitting ? null : _submit,
              child: _isSubmitting ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Confirmer la réservation'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  final dynamic icon;
  final VoidCallback onTap;
  const _StepperButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return GestureDetector(
      onTap: onTap,
      child: Container(width: 36, height: 36, decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(10)), child: HugeIcon(icon: icon, color: ink, size: 16)),
    );
  }
}

/// Reçu affiché après confirmation de la réservation.
class BookingReceiptScreen extends StatelessWidget {
  final Booking booking;
  const BookingReceiptScreen({super.key, required this.booking});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 20),
              Container(width: 64, height: 64, decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle), child: const Icon(Icons.check, color: Colors.white, size: 30)),
              const SizedBox(height: 18),
              Text('Réservation confirmée', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink)),
              const SizedBox(height: 6),
              Text('Un reçu a été généré ci-dessous', style: TextStyle(fontSize: 13, color: inkSoft)),
              const SizedBox(height: 28),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(18)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ReceiptRow(label: 'Expérience', value: booking.experienceTitle, ink: ink, inkSoft: inkSoft),
                    _ReceiptRow(label: 'Nom', value: booking.fullName, ink: ink, inkSoft: inkSoft),
                    _ReceiptRow(label: 'Téléphone', value: booking.phone, ink: ink, inkSoft: inkSoft),
                    _ReceiptRow(label: 'Date', value: DateFormat('d MMMM yyyy', 'fr_FR').format(booking.date), ink: ink, inkSoft: inkSoft),
                    if (booking.slotStartTime != null)
                      _ReceiptRow(label: 'Créneau', value: '${booking.slotStartTime} — ${booking.slotEndTime ?? ""}', ink: ink, inkSoft: inkSoft),
                    _ReceiptRow(label: 'Participants', value: '${booking.participants}', ink: ink, inkSoft: inkSoft),
                    if (booking.paymentMethod != null) _ReceiptRow(label: 'Paiement', value: booking.paymentMethod!.label, ink: ink, inkSoft: inkSoft),
                    Divider(color: border, height: 28),
                    _ReceiptRow(label: 'Total', value: '${booking.totalFcfa} FCFA', ink: ink, inkSoft: inkSoft, bold: true),
                    _ReceiptRow(label: 'Référence', value: booking.id.substring(0, 8).toUpperCase(), ink: ink, inkSoft: inkSoft),
                  ],
                ),
              ),
              const Spacer(),
              SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst), child: const Text('Retour à l\'accueil'))),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  final String label;
  final String value;
  final Color ink;
  final Color inkSoft;
  final bool bold;

  const _ReceiptRow({required this.label, required this.value, required this.ink, required this.inkSoft, this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: inkSoft)),
          Text(value, style: TextStyle(fontSize: 13.5, color: ink, fontWeight: bold ? FontWeight.w700 : FontWeight.w500)),
        ],
      ),
    );
  }
}

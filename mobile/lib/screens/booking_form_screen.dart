import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/icons/app_icons.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../core/navigation/yonwa_page_transition.dart';
import '../models/experience.dart';
import '../models/booking.dart';
import '../models/payment_method.dart';
import '../models/time_slot.dart';
import '../providers/bookings_provider.dart';
import '../providers/time_slots_provider.dart';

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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDate == null || _selectedSlot == null) {
      setState(() => _error = 'Choisis une date pour ta réservation.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      // Si un créneau est sélectionné, combiner date + heure du créneau
      final parts = _selectedSlot!.startTime.split(':');
      final bookingDate = DateTime(
        _selectedDate!.year, _selectedDate!.month, _selectedDate!.day,
        int.parse(parts[0]), int.parse(parts[1]),
      );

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

  Widget _buildAvailabilitySection({
    required UpcomingSlotsQuery query,
    required AsyncValue<List<TimeSlot>> slotsAsync,
    required Color ink,
    required Color inkSoft,
    required Color border,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Créneaux disponibles', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ink)),
        const SizedBox(height: 4),
        Text('Choisis directement une date et une heure parmi les disponibilités à venir.', style: TextStyle(fontSize: 12, color: inkSoft)),
        const SizedBox(height: 12),
        slotsAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ),
          error: (error, _) => Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              Expanded(child: Text('Impossible de charger les disponibilités. Réessaie.', style: TextStyle(color: inkSoft, fontSize: 12.5))),
              TextButton(onPressed: () => ref.invalidate(upcomingAvailableSlotsProvider(query)), child: const Text('Réessayer')),
            ]),
          ),
          data: (slots) {
            if (slots.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(12)),
                child: Text('Aucun créneau futur n’est disponible pour le moment.', style: TextStyle(color: inkSoft, fontSize: 12.5)),
              );
            }
            return SizedBox(
              height: 276,
              child: ListView.separated(
                itemCount: slots.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final slot = slots[index];
                  final date = slot.slotDate!;
                  final selected = _selectedSlot?.id == slot.id &&
                      _selectedDate?.year == date.year &&
                      _selectedDate?.month == date.month &&
                      _selectedDate?.day == date.day;
                  return Material(
                    color: selected ? AppColors.accentBlue.withValues(alpha: 0.08) : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() {
                        _selectedDate = date;
                        _selectedSlot = slot;
                        _error = null;
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          border: Border.all(color: selected ? AppColors.accentBlue : border),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(children: [
                          Icon(Icons.calendar_today_outlined, size: 17, color: selected ? AppColors.accentBlue : inkSoft),
                          const SizedBox(width: 10),
                          Expanded(child: Text(DateFormat('EEE d MMM yyyy', 'fr_FR').format(date), style: TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w500))),
                          Text('${slot.startTime} – ${slot.endTime}', style: TextStyle(color: selected ? AppColors.accentBlue : ink, fontSize: 13, fontWeight: FontWeight.w600)),
                          if (selected) ...[
                            const SizedBox(width: 6),
                            const Icon(Icons.check_circle, color: AppColors.accentBlue, size: 17),
                          ],
                        ]),
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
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
    final slotsQuery = UpcomingSlotsQuery(artisanId: exp.guideId, experienceId: exp.id);
    final slotsAsync = ref.watch(upcomingAvailableSlotsProvider(slotsQuery));

    return Scaffold(
      appBar: AppBar(title: const Text('Réservation')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Appear(index: 0, offset: const Offset(0, 0.12), scale: 0.96, child: Container(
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
            )),
            const SizedBox(height: 24),
            if (_error != null)
              Container(
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(color: AppColors.dangerBg, borderRadius: BorderRadius.circular(14)),
                child: Row(
                  children: [
                    const AppIcon(icon: AppIcons.warning, color: AppColors.danger, size: 18),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_error!, style: const TextStyle(fontSize: 12.5, color: AppColors.danger))),
                  ],
                ),
              ),
            TextFormField(controller: _nameController, decoration: const InputDecoration(labelText: 'Nom complet'), validator: (v) => (v == null || v.trim().isEmpty) ? 'Ton nom est requis' : null),
            const SizedBox(height: 14),
            TextFormField(controller: _phoneController, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Téléphone'), validator: (v) => (v == null || v.trim().length < 8) ? 'Numéro invalide' : null),
            const SizedBox(height: 14),
            _buildAvailabilitySection(query: slotsQuery, slotsAsync: slotsAsync, ink: ink, inkSoft: inkSoft, border: border),
            const SizedBox(height: 20),
            Text('Nombre de participants', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: ink)),
            const SizedBox(height: 10),
            Row(
              children: [
                _StepperButton(icon: AppIcons.minus, onTap: () => setState(() => _participants = (_participants - 1).clamp(1, 20))),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Text('$_participants', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink))),
                _StepperButton(icon: AppIcons.add, onTap: () => setState(() => _participants = (_participants + 1).clamp(1, 20))),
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
      child: Container(width: 36, height: 36, decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(10)), child: AppIcon(icon: icon, color: ink, size: 16)),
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';
import '../models/time_slot.dart';
import '../providers/time_slots_provider.dart';

/// Sheet bottom pour choisir un créneau lors de la réservation.
/// Si l'artisan n'a pas de créneaux, affiche un message et permet de continuer.
class SlotPickerSheet extends ConsumerStatefulWidget {
  final String artisanId;
  final String? experienceId;
  final DateTime selectedDate;
  final Function(TimeSlot slot) onSlotSelected;
  final VoidCallback onNoSlotSelected;

  const SlotPickerSheet({
    super.key,
    required this.artisanId,
    this.experienceId,
    required this.selectedDate,
    required this.onSlotSelected,
    required this.onNoSlotSelected,
  });

  @override
  ConsumerState<SlotPickerSheet> createState() => _SlotPickerSheetState();
}

class _SlotPickerSheetState extends ConsumerState<SlotPickerSheet> {
  late DateTime _currentDate;

  @override
  void initState() {
    super.initState();
    _currentDate = widget.selectedDate;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final query = AvailableSlotsQuery(
      artisanId: widget.artisanId,
      date: _currentDate,
      experienceId: widget.experienceId,
    );
    final slotsAsync = ref.watch(availableSlotsProvider(query));

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Container(width: 40, height: 4, decoration: BoxDecoration(color: border, borderRadius: BorderRadius.circular(2))),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Choisir un créneau', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ink)),
                      const SizedBox(height: 4),
                      Text(_formatDate(_currentDate), style: TextStyle(fontSize: 13, color: inkSoft)),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          // Date navigation
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _DateNavBtn(
                  icon: Icons.chevron_left,
                  onTap: () => setState(() => _currentDate = _currentDate.subtract(const Duration(days: 1))),
                  border: border,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    onTap: _pickDate,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        border: Border.all(color: border),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.calendar_today, size: 14, color: ink),
                          const SizedBox(width: 6),
                          Text(_formatDateShort(_currentDate), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: ink)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _DateNavBtn(
                  icon: Icons.chevron_right,
                  onTap: () => setState(() => _currentDate = _currentDate.add(const Duration(days: 1))),
                  border: border,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Slots list
          Flexible(
            child: slotsAsync.when(
              loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
              error: (e, st) => Padding(padding: const EdgeInsets.all(24), child: Text('Erreur de chargement', style: TextStyle(color: inkSoft))),
              data: (slots) {
                if (slots.isEmpty) {
                  return _buildNoSlots(ink, inkSoft, border);
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: slots.length,
                  itemBuilder: (context, i) => _buildSlotCard(slots[i], ink, inkSoft, border),
                );
              },
            ),
          ),
          // "Any time" option
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: border)),
            ),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () {
                  widget.onNoSlotSelected();
                  Navigator.pop(context);
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: BorderSide(color: border),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text('Choisir n\'importe quel créneau', style: TextStyle(color: inkSoft, fontSize: 13)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoSlots(Color ink, Color inkSoft, Color border) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          HugeIcon(icon: HugeIcons.strokeRoundedCalendar03, color: inkSoft, size: 36),
          const SizedBox(height: 12),
          Text('Aucun créneau disponible', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ink)),
          const SizedBox(height: 6),
          Text(
            'L\'artisan n\'a pas défini de créneaux pour cette date.\nTu peux choisir n\'importe quel horaire.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: inkSoft),
          ),
        ],
      ),
    );
  }

  Widget _buildSlotCard(TimeSlot slot, Color ink, Color inkSoft, Color border) {
    return GestureDetector(
      onTap: () {
        widget.onSlotSelected(slot);
        Navigator.pop(context);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.accentBlue,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${slot.startTime} — ${slot.endTime}',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink),
                  ),
                  if (slot.title != null && slot.title!.isNotEmpty)
                    Text(slot.title!, style: TextStyle(fontSize: 12.5, color: inkSoft)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: inkSoft, size: 20),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _currentDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _currentDate = picked);
  }

  String _formatDate(DateTime d) {
    const months = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  String _formatDateShort(DateTime d) => '${d.day}/${d.month}/${d.year}';
}

class _DateNavBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color border;

  const _DateNavBtn({required this.icon, required this.onTap, required this.border});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, size: 18),
      ),
    );
  }
}

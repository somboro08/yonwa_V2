import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../services/checkout_service.dart';

DateTime dayOnly(DateTime date) => DateTime(date.year, date.month, date.day);
DateTime mondayOf(DateTime date) =>
    DateTime(date.year, date.month, date.day - (date.weekday - 1));
bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Semaine de l'agenda de l'artisan, avec les créneaux du jour sélectionné.
class WeekAgenda extends StatelessWidget {
  final DateTime monday;
  final DateTime selectedDay;
  final DateTime now;
  final List<AgendaSlot> slots;
  final AgendaSlot? selectedSlot;
  final bool hasAgenda;
  final bool loading;
  final ValueChanged<DateTime> onWeekChanged;
  final ValueChanged<DateTime> onDaySelected;
  final ValueChanged<AgendaSlot> onSlotSelected;

  const WeekAgenda({
    super.key,
    required this.monday,
    required this.selectedDay,
    required this.now,
    required this.slots,
    required this.selectedSlot,
    required this.hasAgenda,
    required this.loading,
    required this.onWeekChanged,
    required this.onDaySelected,
    required this.onSlotSelected,
  });

  bool get _canGoBack => monday.isAfter(mondayOf(now));

  void _shift(int weeks) {
    if (weeks < 0 && !_canGoBack) return;
    onWeekChanged(DateTime(monday.year, monday.month, monday.day + 7 * weeks));
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final soft = dark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final sunday = DateTime(monday.year, monday.month, monday.day + 6);
    final daySlots = slots.where((s) => sameDay(s.date, selectedDay)).toList();
    final dayLabel = DateFormat('EEEE d MMMM', 'fr_FR').format(selectedDay);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Semaine précédente',
              onPressed: _canGoBack ? () => _shift(-1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${DateFormat('d MMM', 'fr_FR').format(monday)} – ${DateFormat('d MMM yyyy', 'fr_FR').format(sunday)}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: 'Semaine suivante',
              onPressed: () => _shift(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        GestureDetector(
          onHorizontalDragEnd: (details) {
            final velocity = details.primaryVelocity ?? 0;
            if (velocity.abs() > 100) _shift(velocity < 0 ? 1 : -1);
          },
          child: Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(child: _day(DateTime(monday.year, monday.month, monday.day + i), i, soft)),
            ],
          ),
        ),
        const Divider(height: 24),
        Text(
          '${dayLabel[0].toUpperCase()}${dayLabel.substring(1)}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        if (loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (!hasAgenda)
          Text(
            'L’artisan n’a pas défini de créneaux : la date suffit.',
            style: TextStyle(color: soft),
          )
        else if (daySlots.isEmpty)
          Text('Aucun créneau ce jour. Choisis un autre jour ou une autre semaine.',
              style: TextStyle(color: soft))
        else
          for (final slot in daySlots) _slot(slot, soft),
      ],
    );
  }

  Widget _day(DateTime date, int index, Color soft) {
    final past = date.isBefore(dayOnly(now));
    final selected = sameDay(date, selectedDay);
    final daySlots = slots.where((s) => sameDay(s.date, date));
    final free = daySlots.any((s) => !s.booked && s.startsAt.isAfter(now));
    return InkWell(
      key: ValueKey('day-${date.year}-${date.month}-${date.day}'),
      borderRadius: BorderRadius.circular(12),
      onTap: past ? null : () => onDaySelected(date),
      child: Column(
        children: [
          Text(const ['L', 'M', 'M', 'J', 'V', 'S', 'D'][index],
              style: TextStyle(fontSize: 11, color: soft)),
          const SizedBox(height: 4),
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? AppColors.accentBlue : null,
              border: sameDay(date, now) && !selected
                  ? Border.all(color: AppColors.accentBlue, width: 1.5)
                  : null,
            ),
            child: Text(
              '${date.day}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : (past ? soft.withValues(alpha: .45) : null),
              ),
            ),
          ),
          const SizedBox(height: 3),
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: past || daySlots.isEmpty
                  ? Colors.transparent
                  : (free ? AppColors.accentBlue : soft),
            ),
          ),
        ],
      ),
    );
  }

  Widget _slot(AgendaSlot slot, Color soft) {
    final past = !slot.startsAt.isAfter(now);
    final available = !slot.booked && !past;
    final selected = selectedSlot != null &&
        selectedSlot!.id == slot.id &&
        sameDay(selectedSlot!.date, slot.date);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: available ? () => onSlotSelected(slot) : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.accentBlue.withValues(alpha: .1) : null,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.accentBlue : soft.withValues(alpha: .3),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${slot.start} – ${slot.end}${slot.title == null ? '' : ' · ${slot.title}'}',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: available ? null : soft,
                    decoration: slot.booked ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (slot.booked)
                Text('Pris', style: TextStyle(fontSize: 12, color: soft))
              else if (past)
                Text('Passé', style: TextStyle(fontSize: 12, color: soft))
              else
                Icon(selected ? Icons.check_circle : Icons.circle_outlined,
                    size: 20, color: selected ? AppColors.accentBlue : soft),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/app_colors.dart';
import '../core/navigation/yonwa_page_transition.dart';
import '../models/time_slot.dart';
import '../providers/auth_provider.dart';
import '../providers/time_slots_provider.dart';

class ArtisanCalendarScreen extends ConsumerStatefulWidget {
  const ArtisanCalendarScreen({super.key});

  @override
  ConsumerState<ArtisanCalendarScreen> createState() => _ArtisanCalendarScreenState();
}

class _ArtisanCalendarScreenState extends ConsumerState<ArtisanCalendarScreen> {
  DateTime _focusedMonth = DateTime.now();
  DateTime? _selectedDate;
  bool _weekView = false;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final bg = isDark ? AppColors.darkBg : AppColors.lightBg;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: const Text('Mon Agenda'),
        actions: [
          IconButton(
            icon: Icon(_weekView ? Icons.calendar_month : Icons.view_week, color: ink),
            onPressed: () => setState(() => _weekView = !_weekView),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: AppColors.accentBlue),
            onPressed: () => _openSlotCreator(context),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildMonthHeader(ink, border, surface),
          if (!_weekView)
            _buildWeekdayLabels(inkSoft)
          else
            const SizedBox.shrink(),
          if (_weekView && _selectedDate != null)
            _buildWeekStrip(ink, border, surface),
          Expanded(
            child: _weekView ? _buildWeekView(ink, inkSoft, border, surface) : _buildMonthView(ink, inkSoft, border, surface),
          ),
          if (_selectedDate != null) ...[
            Container(
              decoration: BoxDecoration(
                color: surface,
                border: Border(top: BorderSide(color: border)),
              ),
              padding: const EdgeInsets.all(16),
              child: _buildDaySlots(ink, inkSoft, border),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMonthHeader(Color ink, Color border, Color surface) {
    final monthNames = ['Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin', 'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: surface,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left, size: 22),
            onPressed: () => setState(() {
              _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1);
            }),
          ),
          Text(
            '${monthNames[_focusedMonth.month - 1]} ${_focusedMonth.year}',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right, size: 22),
            onPressed: () => setState(() {
              _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1);
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekdayLabels(Color inkSoft) {
    const days = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: days.map((d) => Expanded(
          child: Center(child: Text(d, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: inkSoft))),
        )).toList(),
      ),
    );
  }

  Widget _buildMonthView(Color ink, Color inkSoft, Color border, Color surface) {
    final year = _focusedMonth.year;
    final month = _focusedMonth.month;
    final firstDay = DateTime(year, month, 1);
    final lastDay = DateTime(year, month + 1, 0);
    final startOffset = (firstDay.weekday - 1) % 7;
    final totalDays = lastDay.day;
    final slotsAsync = ref.watch(timeSlotsNotifierProvider);
    final slots = slotsAsync.valueOrNull ?? [];

    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, childAspectRatio: 1),
      itemCount: startOffset + totalDays,
      itemBuilder: (context, index) {
        if (index < startOffset) return const SizedBox();
        final day = index - startOffset + 1;
        final date = DateTime(year, month, day);
        final isToday = _isSameDay(date, DateTime.now());
        final isSelected = _selectedDate != null && _isSameDay(date, _selectedDate!);
        final hasSlots = _dateHasSlots(date, slots);

        return Appear(index: (day - 1) % 7, offset: const Offset(0, 0.06), scale: 0.82, child: GestureDetector(
          onTap: () => setState(() => _selectedDate = date),
          child: Container(
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.accentBlue
                  : isToday
                      ? AppColors.accentBlue.withValues(alpha: 0.12)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: isToday && !isSelected ? Border.all(color: AppColors.accentBlue.withValues(alpha: 0.3)) : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isToday || isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? Colors.white : ink,
                  ),
                ),
                if (hasSlots)
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(color: AppColors.accentBlue, shape: BoxShape.circle),
                  ),
              ],
            ),
          ),
        ));
      },
    );
  }

  Widget _buildWeekStrip(Color ink, Color border, Color surface) {
    final start = _selectedDate!.subtract(Duration(days: _selectedDate!.weekday - 1));
    final slotsAsync = ref.watch(timeSlotsNotifierProvider);
    final slots = slotsAsync.valueOrNull ?? [];

    return Container(
      color: surface,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: List.generate(7, (i) {
          final date = start.add(Duration(days: i));
          final isToday = _isSameDay(date, DateTime.now());
          final isSelected = _isSameDay(date, _selectedDate!);
          final hasSlots = _dateHasSlots(date, slots);
          final dayLabels = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _selectedDate = date),
              child: Column(
                children: [
                  Text(dayLabels[i], style: TextStyle(fontSize: 10, color: ink, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 4),
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.accentBlue : Colors.transparent,
                      shape: BoxShape.circle,
                      border: isToday && !isSelected ? Border.all(color: AppColors.accentBlue, width: 1.5) : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${date.day}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isSelected ? Colors.white : ink,
                          ),
                        ),
                        if (hasSlots)
                          Container(
                            width: 4,
                            height: 4,
                            margin: const EdgeInsets.only(top: 1),
                            decoration: BoxDecoration(
                              color: isSelected ? Colors.white : AppColors.accentBlue,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildWeekView(Color ink, Color inkSoft, Color border, Color surface) {
    final start = _selectedDate!.subtract(Duration(days: _selectedDate!.weekday - 1));
    final slotsAsync = ref.watch(timeSlotsNotifierProvider);
    final slots = slotsAsync.valueOrNull ?? [];

    return Row(
      children: List.generate(7, (i) {
        final date = start.add(Duration(days: i));
        final daySlots = _getSlotsForDate(date, slots);
        final isToday = _isSameDay(date, DateTime.now());
        final isSelected = _selectedDate != null && _isSameDay(date, _selectedDate!);

        return Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _selectedDate = date),
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  right: BorderSide(color: border, width: 0.5),
                  bottom: BorderSide(color: border, width: 0.5),
                ),
                color: isSelected ? AppColors.accentBlue.withValues(alpha: 0.06) : null,
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    color: isToday ? AppColors.accentBlue.withValues(alpha: 0.12) : null,
                    child: Text(
                      '${date.day}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isToday ? AppColors.accentBlue : ink,
                      ),
                    ),
                  ),
                  Expanded(
                    child: daySlots.isEmpty
                        ? const SizedBox()
                        : ListView.builder(
                            padding: const EdgeInsets.all(2),
                            itemCount: daySlots.length,
                            itemBuilder: (context, j) {
                              final slot = daySlots[j];
                              return Container(
                                margin: const EdgeInsets.only(bottom: 2),
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.accentBlue.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      slot.startTime,
                                      style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: AppColors.accentBlue),
                                    ),
                                    if (slot.title != null)
                                      Text(slot.title!, style: TextStyle(fontSize: 8, color: inkSoft), maxLines: 1, overflow: TextOverflow.ellipsis),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildDaySlots(Color ink, Color inkSoft, Color border) {
    final slotsAsync = ref.watch(timeSlotsNotifierProvider);
    return slotsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, st) => Text('Erreur', style: TextStyle(color: inkSoft)),
      data: (allSlots) {
        final daySlots = _selectedDate != null ? _getSlotsForDate(_selectedDate!, allSlots) : [];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _selectedDate != null ? _formatDate(_selectedDate!) : '',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink),
                ),
                TextButton.icon(
                  onPressed: () => _openSlotCreator(context),
                  icon: const Icon(Icons.add, size: 16, color: AppColors.accentBlue),
                  label: const Text('Ajouter', style: TextStyle(color: AppColors.accentBlue, fontSize: 12)),
                ),
              ],
            ),
            if (daySlots.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('Aucun créneau ce jour', style: TextStyle(fontSize: 13, color: inkSoft)),
              )
            else
              ...daySlots.map((slot) => _buildSlotTile(slot, ink, inkSoft, border)),
          ],
        );
      },
    );
  }

  Widget _buildSlotTile(TimeSlot slot, Color ink, Color inkSoft, Color border) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(12),
        color: slot.isActive ? null : AppColors.dangerBg,
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 36,
            decoration: BoxDecoration(
              color: slot.isActive ? AppColors.accentBlue : AppColors.danger,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${slot.startTime} — ${slot.endTime}',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ink),
                ),
                if (slot.title != null && slot.title!.isNotEmpty)
                  Text(slot.title!, style: TextStyle(fontSize: 12, color: inkSoft)),
                Text(slot.recurrenceLabel, style: TextStyle(fontSize: 11, color: inkSoft)),
              ],
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (action) => _handleSlotAction(action, slot),
            itemBuilder: (context) => [
              PopupMenuItem(value: 'toggle', child: Text(slot.isActive ? 'Désactiver' : 'Activer')),
              const PopupMenuItem(value: 'edit', child: Text('Modifier')),
              const PopupMenuItem(value: 'delete', child: Text('Supprimer', style: TextStyle(color: AppColors.danger))),
            ],
          ),
        ],
      ),
    );
  }

  void _handleSlotAction(String action, TimeSlot slot) {
    switch (action) {
      case 'toggle':
        ref.read(timeSlotsNotifierProvider.notifier).toggleSlot(slot.id, slot.isActive);
        break;
      case 'delete':
        _confirmDelete(slot);
        break;
      case 'edit':
        _openSlotEditor(context, slot);
        break;
    }
  }

  void _confirmDelete(TimeSlot slot) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce créneau ?'),
        content: const Text('Cette action est irréversible.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          TextButton(
            onPressed: () {
              ref.read(timeSlotsNotifierProvider.notifier).deleteSlot(slot.id);
              Navigator.pop(ctx);
            },
            child: const Text('Supprimer', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
  }

  void _openSlotCreator(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _SlotFormSheet(
        selectedDate: _selectedDate ?? DateTime.now(),
        onSave: (slot) async {
          final userId = ref.read(authProvider).user?.id;
          if (userId == null) return;
          await ref.read(timeSlotsNotifierProvider.notifier).createSlot(
            artisanId: userId,
            title: slot.title,
            startTime: slot.startTime,
            endTime: slot.endTime,
            slotDate: slot.slotDate,
            recurrence: slot.recurrence,
            validFrom: slot.validFrom,
            validUntil: slot.validUntil,
            dayOfWeek: slot.dayOfWeek,
          );
          if (context.mounted) Navigator.pop(context);
        },
      ),
    );
  }

  void _openSlotEditor(BuildContext context, TimeSlot slot) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _SlotFormSheet(
        selectedDate: slot.slotDate ?? DateTime.now(),
        existingSlot: slot,
        onSave: (updated) async {
          await ref.read(timeSlotsNotifierProvider.notifier).updateSlot(slot.id, updated.toJson()..remove('id')..remove('created_at'));
          if (context.mounted) Navigator.pop(context);
        },
      ),
    );
  }

  bool _dateHasSlots(DateTime date, List<TimeSlot> slots) {
    return _getSlotsForDate(date, slots).isNotEmpty;
  }

  List<TimeSlot> _getSlotsForDate(DateTime date, List<TimeSlot> slots) {
    final dow = date.weekday % 7;
    return slots.where((s) {
      if (s.recurrence == RecurrenceType.once) {
        return s.slotDate != null && _isSameDay(s.slotDate!, date);
      } else if (s.recurrence == RecurrenceType.weekly) {
        if (s.dayOfWeek != dow) return false;
        if (s.validFrom != null && date.isBefore(s.validFrom!)) return false;
        if (s.validUntil != null && date.isAfter(s.validUntil!)) return false;
        return true;
      } else if (s.recurrence == RecurrenceType.daily) {
        if (s.validFrom != null && date.isBefore(s.validFrom!)) return false;
        if (s.validUntil != null && date.isAfter(s.validUntil!)) return false;
        return true;
      }
      return false;
    }).toList();
  }

  bool _isSameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  String _formatDate(DateTime d) {
    const months = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
    const days = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
    return '${days[d.weekday - 1]} ${d.day} ${months[d.month - 1]}';
  }
}

// ── Sheet de création / modification de créneau ──
class _SlotFormSheet extends StatefulWidget {
  final DateTime selectedDate;
  final TimeSlot? existingSlot;
  final Future<void> Function(TimeSlot) onSave;

  const _SlotFormSheet({required this.selectedDate, this.existingSlot, required this.onSave});

  @override
  State<_SlotFormSheet> createState() => _SlotFormSheetState();
}

class _SlotFormSheetState extends State<_SlotFormSheet> {
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  final _titleController = TextEditingController();
  RecurrenceType _recurrence = RecurrenceType.once;
  DateTime? _validFrom;
  DateTime? _validUntil;
  int? _dayOfWeek;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.existingSlot != null) {
      final s = widget.existingSlot!;
      _startTime = _parseTime(s.startTime);
      _endTime = _parseTime(s.endTime);
      _titleController.text = s.title ?? '';
      _recurrence = s.recurrence;
      _validFrom = s.validFrom;
      _validUntil = s.validUntil;
      _dayOfWeek = s.dayOfWeek;
    } else {
      _startTime = const TimeOfDay(hour: 9, minute: 0);
      _endTime = const TimeOfDay(hour: 12, minute: 0);
      _dayOfWeek = widget.selectedDate.weekday % 7;
    }
  }

  TimeOfDay _parseTime(String t) {
    final parts = t.split(':');
    return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
  }

  String _fmtTime(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 20, right: 20, top: 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(width: 40, height: 4, decoration: BoxDecoration(color: border, borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 16),
            Text(
              widget.existingSlot != null ? 'Modifier le créneau' : 'Nouveau créneau',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink),
            ),
            const SizedBox(height: 20),
            // Title
            TextField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: 'Titre (optionnel)',
                hintText: 'Ex: Matin, Après-midi...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 16),
            // Time pickers
            Row(
              children: [
                Expanded(
                  child: _TimePickerTile(
                    label: 'Début',
                    time: _startTime,
                    border: border,
                    ink: ink,
                    inkSoft: inkSoft,
                    onTap: () async {
                      final picked = await showTimePicker(context: context, initialTime: _startTime);
                      if (picked != null) setState(() => _startTime = picked);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _TimePickerTile(
                    label: 'Fin',
                    time: _endTime,
                    border: border,
                    ink: ink,
                    inkSoft: inkSoft,
                    onTap: () async {
                      final picked = await showTimePicker(context: context, initialTime: _endTime);
                      if (picked != null) setState(() => _endTime = picked);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Recurrence
            Text('Récurrence', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ink)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: RecurrenceType.values.map((r) {
                final selected = _recurrence == r;
                final labels = {RecurrenceType.once: 'Une fois', RecurrenceType.weekly: 'Chaque semaine', RecurrenceType.daily: 'Tous les jours'};
                return ChoiceChip(
                  label: Text(labels[r]!, style: TextStyle(fontSize: 12)),
                  selected: selected,
                  onSelected: (_) => setState(() => _recurrence = r),
                  selectedColor: AppColors.accentBlue.withValues(alpha: 0.15),
                  labelStyle: TextStyle(color: selected ? AppColors.accentBlue : inkSoft),
                );
              }).toList(),
            ),
            if (_recurrence == RecurrenceType.weekly) ...[
              const SizedBox(height: 12),
              Text('Jour de la semaine', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ink)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: List.generate(7, (i) {
                  const dayNames = ['Dim', 'Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam'];
                  final selected = _dayOfWeek == i;
                  return ChoiceChip(
                    label: Text(dayNames[i], style: TextStyle(fontSize: 11)),
                    selected: selected,
                    onSelected: (_) => setState(() => _dayOfWeek = i),
                    selectedColor: AppColors.accentBlue.withValues(alpha: 0.15),
                    labelStyle: TextStyle(color: selected ? AppColors.accentBlue : inkSoft),
                  );
                }),
              ),
            ],
            if (_recurrence != RecurrenceType.once) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _DatePickTile(
                      label: 'Valide du',
                      date: _validFrom,
                      border: border,
                      ink: ink,
                      inkSoft: inkSoft,
                      onTap: () async {
                        final picked = await showDatePicker(context: context, initialDate: _validFrom ?? DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
                        if (picked != null) setState(() => _validFrom = picked);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _DatePickTile(
                      label: 'Valide jusqu\'au',
                      date: _validUntil,
                      border: border,
                      ink: ink,
                      inkSoft: inkSoft,
                      onTap: () async {
                        final picked = await showDatePicker(context: context, initialDate: _validUntil ?? DateTime.now().add(const Duration(days: 30)), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
                        if (picked != null) setState(() => _validUntil = picked);
                      },
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(widget.existingSlot != null ? 'Enregistrer' : 'Créer le créneau'),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    final slot = TimeSlot(
      id: widget.existingSlot?.id ?? '',
      artisanId: widget.existingSlot?.artisanId ?? '',
      title: _titleController.text.trim().isEmpty ? null : _titleController.text.trim(),
      startTime: _fmtTime(_startTime),
      endTime: _fmtTime(_endTime),
      slotDate: _recurrence == RecurrenceType.once ? widget.selectedDate : null,
      recurrence: _recurrence,
      validFrom: _validFrom,
      validUntil: _validUntil,
      dayOfWeek: _recurrence == RecurrenceType.weekly ? _dayOfWeek : null,
      createdAt: widget.existingSlot?.createdAt ?? DateTime.now(),
    );
    await widget.onSave(slot);
    if (mounted) setState(() => _isSaving = false);
  }
}

class _TimePickerTile extends StatelessWidget {
  final String label;
  final TimeOfDay time;
  final Color border;
  final Color ink;
  final Color inkSoft;
  final VoidCallback onTap;

  const _TimePickerTile({required this.label, required this.time, required this.border, required this.ink, required this.inkSoft, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final timeStr = '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(10)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: inkSoft)),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.access_time, size: 16, color: ink),
                const SizedBox(width: 6),
                Text(timeStr, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DatePickTile extends StatelessWidget {
  final String label;
  final DateTime? date;
  final Color border;
  final Color ink;
  final Color inkSoft;
  final VoidCallback onTap;

  const _DatePickTile({required this.label, this.date, required this.border, required this.ink, required this.inkSoft, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dateStr = date != null ? '${date!.day}/${date!.month}/${date!.year}' : 'Choisir';
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(10)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: inkSoft)),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.calendar_today, size: 14, color: ink),
                const SizedBox(width: 6),
                Text(dateStr, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: date != null ? ink : inkSoft)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

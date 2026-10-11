import 'package:equatable/equatable.dart';

enum RecurrenceType { once, weekly, daily }

class TimeSlot extends Equatable {
  final String id;
  final String artisanId;
  final String? experienceId;
  final String? title;
  final String startTime; // "HH:mm"
  final String endTime; // "HH:mm"
  final DateTime? slotDate;
  final RecurrenceType recurrence;
  final DateTime? validFrom;
  final DateTime? validUntil;
  final int? dayOfWeek; // 0=Dim..6=Sam
  final bool isActive;
  final DateTime createdAt;

  const TimeSlot({
    required this.id,
    required this.artisanId,
    this.experienceId,
    this.title,
    required this.startTime,
    required this.endTime,
    this.slotDate,
    this.recurrence = RecurrenceType.once,
    this.validFrom,
    this.validUntil,
    this.dayOfWeek,
    this.isActive = true,
    required this.createdAt,
  });

  factory TimeSlot.fromJson(Map<String, dynamic> json) {
    String timeValue(dynamic value) {
      final time = value?.toString() ?? '00:00';
      return time.length >= 5 ? time.substring(0, 5) : time;
    }

    return TimeSlot(
      id: json['id'] as String,
      artisanId: json['artisan_id']?.toString() ?? '',
      experienceId: json['experience_id'] as String?,
      title: json['title'] as String?,
      startTime: timeValue(json['start_time']),
      endTime: timeValue(json['end_time']),
      slotDate: json['slot_date'] != null ? DateTime.parse(json['slot_date'] as String) : null,
      recurrence: RecurrenceType.values.firstWhere(
        (e) => e.name == json['recurrence'],
        orElse: () => RecurrenceType.once,
      ),
      validFrom: json['valid_from'] != null ? DateTime.parse(json['valid_from'] as String) : null,
      validUntil: json['valid_until'] != null ? DateTime.parse(json['valid_until'] as String) : null,
      dayOfWeek: json['day_of_week'] as int?,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: json['created_at'] is String
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'artisan_id': artisanId,
        'experience_id': experienceId,
        'title': title,
        'start_time': startTime,
        'end_time': endTime,
        'slot_date': slotDate?.toIso8601String().split('T').first,
        'recurrence': recurrence.name,
        'valid_from': validFrom?.toIso8601String().split('T').first,
        'valid_until': validUntil?.toIso8601String().split('T').first,
        'day_of_week': dayOfWeek,
        'is_active': isActive,
        'created_at': createdAt.toIso8601String(),
      };

  TimeSlot copyWith({
    String? id,
    String? artisanId,
    String? experienceId,
    String? title,
    String? startTime,
    String? endTime,
    DateTime? slotDate,
    RecurrenceType? recurrence,
    DateTime? validFrom,
    DateTime? validUntil,
    int? dayOfWeek,
    bool? isActive,
    DateTime? createdAt,
  }) {
    return TimeSlot(
      id: id ?? this.id,
      artisanId: artisanId ?? this.artisanId,
      experienceId: experienceId ?? this.experienceId,
      title: title ?? this.title,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      slotDate: slotDate ?? this.slotDate,
      recurrence: recurrence ?? this.recurrence,
      validFrom: validFrom ?? this.validFrom,
      validUntil: validUntil ?? this.validUntil,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  String get dayOfWeekLabel {
    const days = ['Dim', 'Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam'];
    if (dayOfWeek != null && dayOfWeek! >= 0 && dayOfWeek! < 7) {
      return days[dayOfWeek!];
    }
    return '';
  }

  String get recurrenceLabel {
    switch (recurrence) {
      case RecurrenceType.once:
        return 'Une fois';
      case RecurrenceType.weekly:
        return 'Chaque $dayOfWeekLabel';
      case RecurrenceType.daily:
        return 'Tous les jours';
    }
  }

  @override
  List<Object?> get props => [id, artisanId, startTime, endTime, slotDate, recurrence, isActive];
}

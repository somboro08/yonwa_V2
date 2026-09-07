class ScratchCard {
  final String id;
  final String userId;
  final String status; // UNSCRATCHED, REVEALED, USED, EXPIRED
  final String? rewardType; // PERCENT_DISCOUNT, FIXED_DISCOUNT, FREE_TICKET, NONE
  final double? rewardValue;
  final String? experienceId;
  final DateTime? expiresAt;
  final DateTime? revealedAt;
  final DateTime? usedAt;
  final DateTime createdAt;

  ScratchCard({
    required this.id,
    required this.userId,
    required this.status,
    this.rewardType,
    this.rewardValue,
    this.experienceId,
    this.expiresAt,
    this.revealedAt,
    this.usedAt,
    required this.createdAt,
  });

  factory ScratchCard.fromJson(Map<String, dynamic> json) {
    return ScratchCard(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      status: json['status'] as String,
      rewardType: json['reward_type'] as String?,
      rewardValue: json['reward_value'] != null ? (json['reward_value'] as num).toDouble() : null,
      experienceId: json['experience_id'] as String?,
      expiresAt: json['expires_at'] != null ? DateTime.parse(json['expires_at'] as String) : null,
      revealedAt: json['revealed_at'] != null ? DateTime.parse(json['revealed_at'] as String) : null,
      usedAt: json['used_at'] != null ? DateTime.parse(json['used_at'] as String) : null,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  bool get isUnscratched => status == 'UNSCRATCHED';
  bool get isRevealed => status == 'REVEALED';
  bool get isUsed => status == 'USED';
  bool get isExpired => status == 'EXPIRED';

  String get rewardDescription {
    switch (rewardType) {
      case 'PERCENT_DISCOUNT':
        return '${rewardValue?.toStringAsFixed(0)}% de réduction';
      case 'FIXED_DISCOUNT':
        return '${rewardValue?.toStringAsFixed(0)} FCFA offerts';
      case 'FREE_TICKET':
        return 'Ticket gratuit !';
      default:
        return 'Pas de gain cette fois';
    }
  }
}

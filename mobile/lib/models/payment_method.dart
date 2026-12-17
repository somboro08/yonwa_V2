enum PaymentMethod { orangeMoney, mtnMoMo, cash, kkiapay }

enum PaymentStatus { pending, completed, failed, partial, simulated }

extension PaymentMethodX on PaymentMethod {
  String get label {
    switch (this) {
      case PaymentMethod.orangeMoney:
        return 'Orange Money';
      case PaymentMethod.mtnMoMo:
        return 'MTN MoMo';
      case PaymentMethod.cash:
        return 'Espèces (sur place)';
      case PaymentMethod.kkiapay:
        return 'Mobile Money';
    }
  }

  String get icon {
    switch (this) {
      case PaymentMethod.orangeMoney:
        return 'orange_money';
      case PaymentMethod.mtnMoMo:
        return 'mtn_momo';
      case PaymentMethod.cash:
        return 'cash';
      case PaymentMethod.kkiapay:
        return 'kkiapay';
    }
  }
}

extension PaymentStatusX on PaymentStatus {
  String get label {
    switch (this) {
      case PaymentStatus.pending:
        return 'En attente';
      case PaymentStatus.completed:
        return 'Payé';
      case PaymentStatus.failed:
        return 'Échoué';
      case PaymentStatus.partial:
        return 'Partiel';
      case PaymentStatus.simulated:
        return 'Payé (simulation)';
    }
  }
}

enum PaymentMethod { orangeMoney, mtnMoMo, cash }

enum PaymentStatus { pending, completed, failed }

extension PaymentMethodX on PaymentMethod {
  String get label {
    switch (this) {
      case PaymentMethod.orangeMoney:
        return 'Orange Money';
      case PaymentMethod.mtnMoMo:
        return 'MTN MoMo';
      case PaymentMethod.cash:
        return 'Espèces (sur place)';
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
    }
  }
}

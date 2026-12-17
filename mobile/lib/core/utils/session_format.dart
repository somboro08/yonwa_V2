import 'package:intl/intl.dart';

/// Les dates de réservation sont stockées en « heure murale » UTC : 09:00 au
/// Bénin est enregistré 09:00+00. On les affiche donc sans conversion.
String formatSession(DateTime date, {bool withTime = false}) {
  final day = DateFormat('d MMMM yyyy', 'fr_FR').format(date);
  return withTime ? '$day · ${DateFormat('HH:mm').format(date)}' : day;
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/ticket.dart';
import '../services/tickets_service.dart';
import '../services/supabase_client_provider.dart';
import 'auth_provider.dart';

/// Provider du service tickets
final ticketsServiceProvider = Provider<TicketsService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return TicketsService(client);
});

/// Provider pour tous les tickets de l'utilisateur connecté.
final myTicketsProvider = FutureProvider<List<Ticket>>((ref) async {
  final userId = ref.watch(authProvider).user?.id;
  if (userId == null) return [];
  return ref.read(ticketsServiceProvider).fetchMyTickets();
});

/// Provider pour les tickets d'une réservation spécifique.
final bookingTicketsProvider = FutureProvider.autoDispose.family<List<Ticket>, String>((ref, bookingId) async {
  return ref.read(ticketsServiceProvider).fetchTicketsForBooking(bookingId);
});

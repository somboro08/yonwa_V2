import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../models/booking.dart';
import '../providers/auth_provider.dart';
import '../providers/bookings_provider.dart';
import '../core/utils/adaptive_sheet.dart';
import '../widgets/auth_sheet.dart';
import 'booking_detail_screen.dart';

class BookingsScreen extends ConsumerStatefulWidget {
  const BookingsScreen({super.key});

  @override
  ConsumerState<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends ConsumerState<BookingsScreen> with SingleTickerProviderStateMixin {
  TabController? _tabController;

  @override
  void initState() {
    super.initState();
    final isArtisan = ref.read(authProvider).isArtisan;
    if (isArtisan) {
      _tabController = TabController(length: 2, vsync: this);
    }
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final authState = ref.watch(authProvider);

    if (!authState.isAuthenticated) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              HugeIcon(icon: HugeIcons.strokeRoundedCalendar03, color: inkSoft, size: 40),
              const SizedBox(height: 14),
              Text('Connecte-toi pour voir tes réservations', style: TextStyle(fontSize: 15, color: ink, fontWeight: FontWeight.w600)),
              const SizedBox(height: 18),
              ElevatedButton(onPressed: () => showAdaptiveSheet(context: context, builder: (context) => const AuthSheet()), child: const Text('Se connecter')),
            ],
          ),
        ),
      );
    }

    final isArtisan = authState.isArtisan;

    // Si l'utilisateur change de rôle dynamique, réinitialise le TabController
    if (isArtisan && _tabController == null) {
      _tabController = TabController(length: 2, vsync: this);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Text('Réservations', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ink)),
        ),
        if (isArtisan && _tabController != null)
          TabBar(
            controller: _tabController,
            labelColor: ink,
            unselectedLabelColor: inkSoft,
            indicatorColor: AppColors.accentBlue,
            tabs: const [
              Tab(text: 'Mes voyages'),
              Tab(text: 'Mes expériences (Artisan)'),
            ],
          ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: isArtisan && _tabController != null
                  ? TabBarView(
                      controller: _tabController,
                      children: [
                        _UserBookingsList(ref: ref),
                        _ArtisanBookingsList(ref: ref),
                      ],
                    )
                  : _UserBookingsList(ref: ref),
            ),
          ),
        ),
      ],
    );
  }
}

class _UserBookingsList extends StatelessWidget {
  final WidgetRef ref;

  const _UserBookingsList({required this.ref});

  @override
  Widget build(BuildContext context) {
    final bookingsAsync = ref.watch(bookingsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return RefreshIndicator(
      onRefresh: () async => ref.read(bookingsProvider.notifier).fetchBookings(),
      child: bookingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => Center(child: Text('Erreur de chargement.', style: TextStyle(color: inkSoft))),
        data: (bookings) {
          if (bookings.isEmpty) {
            return const _EmptyState(message: 'Aucune réservation pour le moment.');
          }
          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: bookings.length,
            itemBuilder: (context, i) {
              final b = bookings[i];
              return _BookingCard(booking: b, border: border, ink: ink, inkSoft: inkSoft);
            },
          );
        },
      ),
    );
  }
}

class _ArtisanBookingsList extends StatelessWidget {
  final WidgetRef ref;

  const _ArtisanBookingsList({required this.ref});

  @override
  Widget build(BuildContext context) {
    final bookingsAsync = ref.watch(artisanBookingsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return RefreshIndicator(
      onRefresh: () async => ref.refresh(artisanBookingsProvider),
      child: bookingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => Center(child: Text('Erreur de chargement.', style: TextStyle(color: inkSoft))),
        data: (bookings) {
          if (bookings.isEmpty) {
            return const _EmptyState(message: 'Aucune réservation reçue pour le moment.');
          }
          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: bookings.length,
            itemBuilder: (context, i) {
              final b = bookings[i];
              return _BookingCard(booking: b, border: border, ink: ink, inkSoft: inkSoft);
            },
          );
        },
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  final Booking booking;
  final Color border;
  final Color ink;
  final Color inkSoft;

  const _BookingCard({required this.booking, required this.border, required this.ink, required this.inkSoft});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => BookingDetailScreen(booking: booking)),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            if (booking.experienceImageUrl != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  booking.experienceImageUrl!,
                  width: 50,
                  height: 50,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(booking.experienceTitle, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: ink)),
                  const SizedBox(height: 4),
                  Text(DateFormat('d MMMM yyyy', 'fr_FR').format(booking.date), style: TextStyle(fontSize: 12.5, color: inkSoft)),
                  if (booking.fullName.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text('Par: ${booking.fullName}', style: TextStyle(fontSize: 11.5, color: inkSoft)),
                  ],
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${booking.totalFcfa} FCFA', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: ink)),
                const SizedBox(height: 6),
                _StatusBadge(status: booking.status),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String message;

  const _EmptyState({required this.message});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            HugeIcon(icon: HugeIcons.strokeRoundedCalendar03, color: inkSoft, size: 40),
            const SizedBox(height: 14),
            Text(message, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: ink, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final map = {
      'confirmée': (AppColors.success, AppColors.successBg),
      'en attente': (AppColors.warning, AppColors.warningBg),
      'annulée': (AppColors.danger, AppColors.dangerBg),
    };
    final colors = map[status] ?? (AppColors.accentBlue, AppColors.accentBlue);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: colors.$2, borderRadius: BorderRadius.circular(20)),
      child: Text(status, style: TextStyle(color: colors.$1, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }
}

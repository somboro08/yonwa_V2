import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/icons/app_icons.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../providers/bookings_provider.dart';
import '../models/payment_method.dart';

class TravelJournalScreen extends ConsumerWidget {
  final bool showAppBar;
  const TravelJournalScreen({super.key, this.showAppBar = true});

  static const _badges = [
    {'icon': Icons.explore, 'label': 'Explorateur', 'description': 'Première expérience réservée'},
    {'icon': Icons.map, 'label': 'Globe-trotter', 'description': '3 expériences complétées'},
    {'icon': Icons.emoji_events, 'label': 'Ambassadeur', 'description': '5 expériences complétées'},
    {'icon': Icons.favorite, 'label': 'Cœur d\'artisan', 'description': 'Avis laissé sur une expérience'},
    {'icon': Icons.lightbulb, 'label': 'Curieux', 'description': '2 catégories différentes'},
    {'icon': Icons.flight, 'label': 'Voyageur', 'description': '2 villes différentes visitées'},
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final bg = isDark ? AppColors.darkBg : AppColors.lightBg;
    final bookingsAsync = ref.watch(bookingsProvider);

    return Scaffold(
      backgroundColor: bg,
      appBar: showAppBar ? AppBar(title: const Text('Carnet de voyage')) : null,
      body: bookingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => Center(child: Text('Impossible de charger ton carnet.', style: TextStyle(color: inkSoft))),
        data: (bookings) {
          if (bookings.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!showAppBar) ...[
                      Text('Carnet de voyage', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: ink)),
                      const SizedBox(height: 18),
                    ],
                    AppIcon(icon: AppIcons.discover, color: inkSoft, size: 48),
                    const SizedBox(height: 16),
                    Text('Pas encore de voyage', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: ink)),
                    const SizedBox(height: 6),
                    Text('Réserve ta première expérience pour commencer ton carnet de voyage.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: inkSoft)),
                  ],
                ),
              ),
            );
          }

          final completed = bookings.where((b) => b.status == 'confirmée' || b.status == 'effectuée').toList();
          final cities = bookings.map((b) => b.experienceTitle).toSet();

          // Calculate earned badges
          final earnedBadges = <Map<String, dynamic>>[];
          if (bookings.isNotEmpty) earnedBadges.add(_badges[0]); // Explorateur
          if (completed.length >= 3) earnedBadges.add(_badges[1]); // Globe-trotter
          if (completed.length >= 5) earnedBadges.add(_badges[2]); // Ambassadeur
          if (bookings.any((b) => b.status == 'effectuée')) earnedBadges.add(_badges[3]); // Cœur d'artisan
          if (cities.length >= 2) earnedBadges.add(_badges[4]); // Curieux
          if (cities.length >= 2) earnedBadges.add(_badges[5]); // Voyageur

          final lockedBadges = _badges.where((b) => !earnedBadges.contains(b)).toList();

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (!showAppBar) ...[
                Text('Carnet de voyage', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: ink)),
                const SizedBox(height: 18),
              ],
              // Stats summary
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [AppColors.accentBlue, Color(0xFF1D4ED8)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    const Text('Mon aventure', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: _StatItem(value: '${bookings.length}', label: 'Expériences', isDark: true)),
                        Expanded(child: _StatItem(value: '${completed.length}', label: 'Complétées', isDark: true)),
                        Expanded(child: _StatItem(value: '${earnedBadges.length}', label: 'Badges', isDark: true)),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Badges section
              Text('Badges obtenus', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink)),
              const SizedBox(height: 12),
              SizedBox(
                height: 90,
                child: earnedBadges.isEmpty
                    ? Center(child: Text('Encore aucun badge. Réserve des expériences pour en gagner !', style: TextStyle(fontSize: 12.5, color: inkSoft)))
                    : ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: earnedBadges.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, i) {
                          final badge = earnedBadges[i];
                          return Column(
                            children: [
                              Container(
                                width: 48, height: 48,
                                decoration: const BoxDecoration(color: AppColors.accentYellow, shape: BoxShape.circle),
                                child: Icon(badge['icon'] as IconData, color: Colors.white, size: 22),
                              ),
                              const SizedBox(height: 6),
                              Text(badge['label'] as String, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: ink)),
                            ],
                          );
                        },
                      ),
              ),

              if (lockedBadges.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 80,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: lockedBadges.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, i) {
                      final badge = lockedBadges[i];
                      return Column(
                        children: [
                          Container(
                            width: 44, height: 44,
                            decoration: BoxDecoration(color: border, shape: BoxShape.circle),
                            child: Icon(badge['icon'] as IconData, color: inkSoft, size: 20),
                          ),
                          const SizedBox(height: 4),
                          Text(badge['label'] as String, style: TextStyle(fontSize: 10, color: inkSoft)),
                        ],
                      );
                    },
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // Timeline
              Text('Ma timeline', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink)),
              const SizedBox(height: 12),
              ...bookings.asMap().entries.map((entry) {
                final i = entry.key;
                final booking = entry.value;
                final isLast = i == bookings.length - 1;

                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 32,
                        child: Column(
                          children: [
                            Container(
                              width: 12, height: 12,
                              decoration: BoxDecoration(
                                color: booking.status == 'confirmée' || booking.status == 'effectuée' ? AppColors.success : AppColors.accentBlue,
                                shape: BoxShape.circle,
                                border: Border.all(color: bg, width: 2),
                              ),
                            ),
                            if (!isLast)
                              Expanded(child: Container(width: 2, color: border)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(booking.experienceTitle, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: ink)),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: booking.status == 'confirmée' || booking.status == 'effectuée'
                                          ? AppColors.success.withValues(alpha: 0.12)
                                          : AppColors.accentBlue.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      booking.status == 'effectuée' ? 'Fait' : (booking.status == 'confirmée' ? 'Confirmé' : 'À venir'),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: booking.status == 'confirmée' || booking.status == 'effectuée' ? AppColors.success : AppColors.accentBlue,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${DateFormat('d MMMM yyyy', 'fr_FR').format(booking.date)} — ${booking.participants} participant${booking.participants > 1 ? 's' : ''}',
                                style: TextStyle(fontSize: 12, color: inkSoft),
                              ),
                              if (booking.paymentMethod != null) ...[
                                const SizedBox(height: 4),
                                Text('Paiement : ${booking.paymentMethod!.label}', style: TextStyle(fontSize: 11, color: inkSoft)),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String value;
  final String label;
  final bool isDark;

  const _StatItem({required this.value, required this.label, this.isDark = false});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: isDark ? Colors.white : (Theme.of(context).brightness == Brightness.dark ? AppColors.darkInk : AppColors.lightInk))),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 12, color: isDark ? Colors.white.withValues(alpha: 0.7) : (Theme.of(context).brightness == Brightness.dark ? AppColors.darkInkSoft : AppColors.lightInkSoft))),
      ],
    );
  }
}

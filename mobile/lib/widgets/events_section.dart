import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../core/icons/app_icons.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../core/navigation/yonwa_page_transition.dart';
import '../models/event.dart';
import '../providers/events_provider.dart';
import 'section_load_error.dart';

class EventsSection extends ConsumerWidget {
  final void Function(Event) onEventTap;

  const EventsSection({super.key, required this.onEventTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventsAsync = ref.watch(eventsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;

    return eventsAsync.when(
      loading: () => const SizedBox(),
      error: (_, __) => SectionLoadError(
        message: 'Les événements ne sont pas disponibles.',
        onRetry: () => ref.invalidate(eventsProvider),
      ),
      data: (events) {
        if (events.isEmpty) return const SizedBox();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Événements clés',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600, color: ink),
                  ),
                  AppIcon(
                      icon: AppIcons.calendar,
                      color: AppColors.accentBlue,
                      size: 18),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 200,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: events.length,
                separatorBuilder: (_, __) => const SizedBox(width: 14),
                itemBuilder: (context, index) {
                  final event = events[index];
                  return Appear(index: index, offset: Offset.zero, scale: 0.82, child: _EventCard(
                    event: event,
                    onTap: () => onEventTap(event),
                    isDark: isDark,
                    ink: ink,
                    inkSoft: inkSoft,
                  ));
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _EventCard extends StatelessWidget {
  final Event event;
  final VoidCallback onTap;
  final bool isDark;
  final Color ink;
  final Color inkSoft;

  const _EventCard({
    required this.event,
    required this.onTap,
    required this.isDark,
    required this.ink,
    required this.inkSoft,
  });

  String _formatDate(DateTime? date) {
    if (date == null) return 'Date à confirmer';
    return DateFormat('dd MMM yyyy', 'fr').format(date);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 260,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: isDark
              ? AppColors.darkSurfaceRaised
              : AppColors.lightSurfaceRaised,
          border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Poster image
            Expanded(
              flex: 3,
              child: event.posterUrl != null && event.posterUrl!.isNotEmpty
                  ? ClipRRect(
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(16)),
                      child: CachedNetworkImage(
                        imageUrl: event.posterUrl!,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorWidget: (c, u, e) => Container(
                          color: AppColors.accentBlue.withValues(alpha: 0.1),
                          child: const Center(
                              child: AppIcon(
                                  icon: AppIcons.calendar,
                                  color: AppColors.accentBlue,
                                  size: 32)),
                        ),
                      ),
                    )
                  : Container(
                      decoration: BoxDecoration(
                        color: AppColors.accentBlue.withValues(alpha: 0.1),
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(16)),
                      ),
                      child: const Center(
                          child: AppIcon(
                              icon: AppIcons.calendar,
                              color: AppColors.accentBlue,
                              size: 32)),
                    ),
            ),
            // Info
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: ink),
                    ),
                    if (event.subtitle != null &&
                        event.subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        event.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: inkSoft),
                      ),
                    ],
                    const Spacer(),
                    Row(
                      children: [
                        const Icon(Icons.calendar_today,
                            color: AppColors.accentBlue, size: 12),
                        const SizedBox(width: 4),
                        Text(
                          _formatDate(event.eventDate),
                          style: const TextStyle(
                              color: AppColors.accentBlue,
                              fontSize: 11,
                              fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

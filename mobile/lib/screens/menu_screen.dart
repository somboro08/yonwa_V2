import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/navigation/yonwa_page_transition.dart';
import 'bookings_screen.dart';
import 'conversations_screen.dart';

/// Espace mobile : bascule entre les réservations et les conversations.
class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(19),
                border: Border.all(color: border.withValues(alpha: .75)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? .16 : .045),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: TabBar(
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: AppColors.accentBlue,
                  borderRadius: BorderRadius.circular(15),
                ),
                labelColor: Colors.white,
                unselectedLabelColor: inkSoft,
                labelStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                unselectedLabelStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                overlayColor: WidgetStateProperty.all(Colors.transparent),
                tabs: [
                  Appear(index: 0, offset: const Offset(0.16, 0), scale: 0.94, child: const Tab(height: 46, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.calendar_month_outlined, size: 17),
                    SizedBox(width: 7),
                    Text('Réservation'),
                  ]))),
                  Appear(index: 1, offset: const Offset(0.16, 0), scale: 0.94, child: const Tab(height: 46, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.chat_bubble_outline_rounded, size: 17),
                    SizedBox(width: 7),
                    Text('Discussion'),
                  ]))),
                ],
              ),
            ),
          ),
          const Expanded(
            child: TabBarView(
              children: [
                BookingsScreen(),
                ConversationsScreen(showAppBar: false),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final bg = isDark ? AppColors.darkBg : AppColors.lightBg;

    return Scaffold(
      backgroundColor: bg,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Image.asset(
                'assets/icons/icon.png',
                width: 80,
                height: 80,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 18),
            Text('yonva', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ink)),
            const SizedBox(height: 6),
            Text("Vis le Bénin autrement", style: TextStyle(fontSize: 13, color: isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft)),
          ],
        ),
      ),
    );
  }
}

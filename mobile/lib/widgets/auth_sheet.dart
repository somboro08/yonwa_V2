import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';
import '../providers/auth_provider.dart';

class AuthSheet extends ConsumerStatefulWidget {
  const AuthSheet({super.key});

  @override
  ConsumerState<AuthSheet> createState() => _AuthSheetState();
}

class _AuthSheetState extends ConsumerState<AuthSheet> {
  bool _isSignUp = false;
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  bool _showVerifyEmailNotice = false;

  Future<void> _submit() async {
    final notifier = ref.read(authProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _showVerifyEmailNotice = false);

    if (_emailController.text.trim().isEmpty || _passwordController.text.isEmpty) {
      return;
    }

    final success = _isSignUp
        ? await notifier.signUpWithEmail(
            _emailController.text.trim(),
            _passwordController.text,
            displayName: _nameController.text.trim(),
          )
        : await notifier.signInWithEmail(
            _emailController.text.trim(),
            _passwordController.text,
          );

    if (!mounted) return;

    final error = ref.read(authProvider).errorMessage;
    if (error == 'VERIFY_EMAIL') {
      setState(() => _showVerifyEmailNotice = true);
      return;
    }
    if (success) {
      Navigator.of(context).pop();
      messenger.showSnackBar(const SnackBar(content: Text('Connexion réussie. Bienvenue sur Yonwa !')));
    }
  }

  Future<void> _signInWithGoogle() async {
    final messenger = ScaffoldMessenger.of(context);
    final success = await ref.read(authProvider.notifier).signInWithGoogle();
    if (success && mounted) {
      Navigator.of(context).pop();
      messenger.showSnackBar(const SnackBar(content: Text('Connexion Google réussie. Bienvenue sur Yonwa !')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final authState = ref.watch(authProvider);

    return Container(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      decoration: const BoxDecoration(color: Colors.transparent),
      child: Container(
        decoration: BoxDecoration(color: surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(width: 36, height: 4, decoration: BoxDecoration(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, borderRadius: BorderRadius.circular(4))),
              ),
              const SizedBox(height: 18),
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF4E4),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.accentBlue.withOpacity(0.16)),
                      ),
                      child: Image.asset('assets/images/yonwa_logo_transparent.png'),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'YONWA',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 1.4, color: ink),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(_isSignUp ? 'Créer un compte' : 'Se connecter', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: ink)),
              const SizedBox(height: 6),
              Text("Nécessaire pour réserver, publier un avis ou sauvegarder tes favoris.", style: TextStyle(fontSize: 13, color: inkSoft)),
              const SizedBox(height: 22),
              if (_showVerifyEmailNotice)
                Container(
                  padding: const EdgeInsets.all(14),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(14)),
                  child: Row(
                    children: [
                      const HugeIcon(icon: HugeIcons.strokeRoundedMailValidation02, color: AppColors.warning, size: 18),
                      const SizedBox(width: 10),
                      Expanded(child: Text("Vérifie ta boîte mail pour confirmer ton adresse avant de te connecter.", style: TextStyle(fontSize: 12.5, color: AppColors.warning.withOpacity(0.9)))),
                    ],
                  ),
                ),
              if (authState.errorMessage != null && authState.errorMessage != 'VERIFY_EMAIL')
                Container(
                  padding: const EdgeInsets.all(14),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(color: AppColors.dangerBg, borderRadius: BorderRadius.circular(14)),
                  child: Row(
                    children: [
                      const HugeIcon(icon: HugeIcons.strokeRoundedAlert02, color: AppColors.danger, size: 18),
                      const SizedBox(width: 10),
                      Expanded(child: Text(authState.errorMessage!, style: const TextStyle(fontSize: 12.5, color: AppColors.danger))),
                    ],
                  ),
                ),
              if (_isSignUp) ...[
                TextField(
                  controller: _nameController,
                  decoration: InputDecoration(labelText: 'Nom complet', filled: true, fillColor: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: border))),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: 'Email', filled: true, fillColor: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: border))),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: InputDecoration(labelText: 'Mot de passe', filled: true, fillColor: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: border))),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: authState.isLoading ? null : _submit,
                  child: authState.isLoading
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(_isSignUp ? "S'inscrire" : 'Se connecter'),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: Divider(color: border)),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text('ou', style: TextStyle(color: inkSoft, fontSize: 12))),
                  Expanded(child: Divider(color: border)),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: authState.isLoading ? null : _signInWithGoogle,
                  icon: authState.isLoading
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accentBlue))
                      : const _GoogleGMark(size: 20),
                  label: Text(authState.isLoading ? 'Ouverture de Google…' : 'Continuer avec Google'),
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), side: BorderSide(color: border), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                ),
              ),
              const SizedBox(height: 18),
              Center(
                child: GestureDetector(
                  onTap: () => setState(() {
                    _isSignUp = !_isSignUp;
                    _showVerifyEmailNotice = false;
                  }),
                  child: Text(_isSignUp ? 'Déjà un compte ? Se connecter' : "Pas encore de compte ? S'inscrire", style: const TextStyle(color: AppColors.accentBlue, fontSize: 13, fontWeight: FontWeight.w500)),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text.rich(
                    TextSpan(
                      style: TextStyle(fontSize: 11.5, height: 1.45, color: inkSoft),
                      children: const [
                        TextSpan(text: 'En appuyant sur Se connecter ou Continuer avec Google, tu acceptes les '),
                        TextSpan(text: 'Conditions d’utilisation', style: TextStyle(fontWeight: FontWeight.w600)),
                        TextSpan(text: ' et la '),
                        TextSpan(text: 'Politique de confidentialité', style: TextStyle(fontWeight: FontWeight.w600)),
                        TextSpan(text: ' de Yonwa.'),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GoogleGMark extends StatelessWidget {
  final double size;
  const _GoogleGMark({required this.size});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _GoogleGMarkPainter(),
      );
}

class _GoogleGMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.39;
    final stroke = size.width * 0.18;
    final ring = Rect.fromCircle(center: center, radius: radius);
    final colors = const [
      Color(0xFF4285F4),
      Color(0xFF34A853),
      Color(0xFFFBBC05),
      Color(0xFFEA4335),
    ];
    final starts = [-0.78, 0.78, 2.35, 3.92];
    for (var i = 0; i < colors.length; i++) {
      final paint = Paint()
        ..color = colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(ring, starts[i], 1.48, false, paint);
    }
    canvas.drawLine(
      Offset(center.dx + radius * 0.04, center.dy),
      Offset(size.width - stroke * 0.15, center.dy),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt,
    );
  }

  @override
  bool shouldRepaint(covariant _GoogleGMarkPainter oldDelegate) => false;
}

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
  bool _isArtisan = false;
  bool _showVerifyEmailNotice = false;

  Future<void> _submit() async {
    final notifier = ref.read(authProvider.notifier);
    setState(() => _showVerifyEmailNotice = false);

    if (_emailController.text.trim().isEmpty || _passwordController.text.isEmpty) {
      return;
    }

    final success = _isSignUp
        ? await notifier.signUpWithEmail(
            _emailController.text.trim(),
            _passwordController.text,
            displayName: _nameController.text.trim(),
            isArtisan: _isArtisan,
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
    if (success) Navigator.of(context).pop();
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
              const SizedBox(height: 16),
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
              if (_isSignUp) ...[
                Row(
                  children: [
                    Checkbox(
                      value: _isArtisan,
                      onChanged: (val) => setState(() => _isArtisan = val ?? false),
                      activeColor: AppColors.accentBlue,
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _isArtisan = !_isArtisan),
                        child: Text(
                          "Je suis un artisan / guide local",
                          style: TextStyle(fontSize: 13.5, color: ink, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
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
                  onPressed: authState.isLoading ? null : () => ref.read(authProvider.notifier).signInWithGoogle(),
                  icon: const HugeIcon(icon: HugeIcons.strokeRoundedGoogle, size: 18),
                  label: const Text('Continuer avec Google'),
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
            ],
          ),
        ),
      ),
    );
  }
}

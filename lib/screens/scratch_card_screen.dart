import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/app_colors.dart';
import '../models/scratch_card.dart';
import '../services/tickets_service.dart';
import '../services/supabase_client_provider.dart';

/// Provider pour les cartes à gratter de l'utilisateur connecté.
final scratchCardsProvider = FutureProvider<List<ScratchCard>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return [];
  return TicketsService(client).fetchMyScratchCards();
});

/// Écran de carte à gratter.
/// L'animation de grattage est côté client, mais la récompense
/// est attribuée côté serveur (Edge Function reveal_scratch_card).
class ScratchCardScreen extends ConsumerStatefulWidget {
  final ScratchCard card;
  const ScratchCardScreen({super.key, required this.card});

  @override
  ConsumerState<ScratchCardScreen> createState() => _ScratchCardScreenState();
}

class _ScratchCardScreenState extends ConsumerState<ScratchCardScreen>
    with SingleTickerProviderStateMixin {
  late ScratchCard _card;
  bool _isRevealing = false;
  bool _revealed = false;
  late AnimationController _animCtrl;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _card = widget.card;
    _revealed = _card.isRevealed || _card.isUsed || _card.isExpired;
    _animCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _scaleAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.elasticOut);
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _reveal() async {
    if (_revealed || _isRevealing || !_card.isUnscratched) return;
    setState(() => _isRevealing = true);
    try {
      final client = ref.read(supabaseClientProvider);
      final revealed = await TicketsService(client!).revealScratchCard(_card.id);
      setState(() {
        _card = revealed;
        _revealed = true;
      });
      _animCtrl.forward();
      // Invalider le provider pour rafraîchir la liste
      ref.invalidate(scratchCardsProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur : ${e.toString().replaceFirst('Exception: ', '')}')),
        );
      }
    } finally {
      if (mounted) setState(() => _isRevealing = false);
    }
  }

  Color _rewardColor() {
    switch (_card.rewardType) {
      case 'PERCENT_DISCOUNT':
      case 'FIXED_DISCOUNT':
        return AppColors.success;
      case 'FREE_TICKET':
        return AppColors.accentBlue;
      default:
        return AppColors.warning;
    }
  }

  IconData _rewardIcon() {
    switch (_card.rewardType) {
      case 'PERCENT_DISCOUNT':
      case 'FIXED_DISCOUNT':
        return Icons.local_offer_outlined;
      case 'FREE_TICKET':
        return Icons.confirmation_number_outlined;
      default:
        return Icons.sentiment_neutral_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;

    return Scaffold(
      appBar: AppBar(title: const Text('Ta carte surprise')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // ── Visual de la carte ────────────────────────────────────
              GestureDetector(
                onTap: _reveal,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 400),
                  width: 280,
                  height: 180,
                  decoration: BoxDecoration(
                    gradient: _revealed
                        ? LinearGradient(
                            colors: [_rewardColor().withOpacity(0.12), _rewardColor().withOpacity(0.04)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          )
                        : const LinearGradient(
                            colors: [Color(0xFF1A2A4A), Color(0xFF0B1220)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: _revealed ? _rewardColor() : AppColors.accentBlue,
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (_revealed ? _rewardColor() : AppColors.accentBlue).withOpacity(0.18),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      )
                    ],
                  ),
                  child: _isRevealing
                      ? const Center(child: CircularProgressIndicator())
                      : _revealed
                          ? ScaleTransition(
                              scale: _scaleAnim,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(_rewardIcon(), size: 48, color: _rewardColor()),
                                  const SizedBox(height: 10),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 20),
                                    child: Text(
                                      _card.rewardDescription,
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        color: _rewardColor(),
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text('🎁', style: TextStyle(fontSize: 48)),
                                const SizedBox(height: 12),
                                Text(
                                  'Appuie pour gratter !',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white.withOpacity(0.85),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Ta surprise t\'attend',
                                  style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.5)),
                                ),
                              ],
                            ),
                ),
              ),

              const SizedBox(height: 32),

              // ── Message d'état ────────────────────────────────────────
              if (!_revealed && _card.isUnscratched)
                Text(
                  'Touche la carte pour révéler ta récompense.',
                  style: TextStyle(fontSize: 13.5, color: inkSoft),
                  textAlign: TextAlign.center,
                ),

              if (_revealed && _card.rewardType != null && _card.rewardType != 'NONE') ...[
                const SizedBox(height: 8),
                Text(
                  'Ta récompense a été enregistrée sur ton compte.',
                  style: TextStyle(fontSize: 13, color: inkSoft),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  'Elle sera appliquée automatiquement lors de ta prochaine réservation.',
                  style: TextStyle(fontSize: 12, color: inkSoft),
                  textAlign: TextAlign.center,
                ),
              ],

              if (_card.isExpired)
                Text(
                  'Cette carte est expirée.',
                  style: TextStyle(fontSize: 13.5, color: AppColors.danger),
                  textAlign: TextAlign.center,
                ),

              const SizedBox(height: 24),

              if (!_revealed && _card.isUnscratched)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.auto_awesome),
                    label: const Text('Gratter maintenant'),
                    onPressed: _isRevealing ? null : _reveal,
                  ),
                ),

              if (_revealed)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.home_outlined),
                    label: const Text('Retour à l\'accueil'),
                    onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

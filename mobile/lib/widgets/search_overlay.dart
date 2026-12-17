import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_colors.dart';
import '../core/icons/app_icons.dart';
import '../models/experience.dart';
import '../providers/experiences_provider.dart';

/// Recherche superposée : l'accueil reste monté derrière et conserve son état.
Future<void> showYonwaSearch(BuildContext context, {required ValueChanged<Experience> onExperienceTap}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fermer la recherche',
    barrierColor: Colors.black.withValues(alpha: .38),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (_, __, ___) => _SearchOverlay(onExperienceTap: onExperienceTap),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, .035), end: Offset.zero).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _SearchOverlay extends ConsumerStatefulWidget {
  const _SearchOverlay({required this.onExperienceTap});
  final ValueChanged<Experience> onExperienceTap;

  @override
  ConsumerState<_SearchOverlay> createState() => _SearchOverlayState();
}

class _SearchOverlayState extends ConsumerState<_SearchOverlay> {
  static const _historyKey = 'yonwa_search_history_v1';
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  List<String> _history = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final history = prefs.getStringList(_historyKey) ?? const <String>[];
      if (mounted) setState(() => _history = history);
    } catch (_) {}
  }

  Future<void> _saveQuery(String value) async {
    final query = value.trim();
    if (query.isEmpty) return;
    final updated = [query, ..._history.where((item) => item.toLowerCase() != query.toLowerCase())].take(8).toList();
    if (mounted) setState(() => _history = updated);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_historyKey, updated);
    } catch (_) {}
  }

  Future<void> _clearHistory() async {
    setState(() => _history = []);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_historyKey);
    } catch (_) {}
  }

  void _selectExperience(Experience experience) {
    _saveQuery(_controller.text);
    Navigator.of(context).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onExperienceTap(experience));
  }

  List<Experience> _matches(List<Experience> experiences, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return experiences.take(5).toList();
    return experiences.where((experience) {
      final searchable = [
        experience.title, experience.tagline, experience.description,
        experience.city, experience.category, experience.guideName,
      ].join(' ').toLowerCase();
      return searchable.contains(q);
    }).take(20).toList();
  }

  @override
  Widget build(BuildContext context) {
    final experiencesAsync = ref.watch(experiencesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBg : AppColors.lightBg;
    final surface = isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final soft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final query = _controller.text;
    final experiences = experiencesAsync.asData?.value ?? const <Experience>[];
    final results = _matches(experiences, query);

    return Material(
      color: bg,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Row(children: [
                IconButton(
                  tooltip: 'Fermer',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: AppIcon(icon: AppIcons.back, color: ink, size: 22),
                ),
                Expanded(
                  child: Container(
                    height: 50,
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: border),
                    ),
                    child: Row(children: [
                      const SizedBox(width: 14),
                      AppIcon(icon: AppIcons.search, color: soft, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          focusNode: _focusNode,
                          autofocus: true,
                          textInputAction: TextInputAction.search,
                          onChanged: (_) => setState(() {}),
                          onSubmitted: _saveQuery,
                          style: TextStyle(color: ink, fontSize: 15),
                          decoration: InputDecoration(
                            hintText: 'Rechercher une expérience, une ville...',
                            hintStyle: TextStyle(color: soft, fontSize: 13),
                            border: InputBorder.none,
                            isCollapsed: true,
                          ),
                        ),
                      ),
                      if (query.isNotEmpty)
                        IconButton(
                          tooltip: 'Effacer',
                          onPressed: () { _controller.clear(); setState(() {}); _focusNode.requestFocus(); },
                          icon: AppIcon(icon: AppIcons.close, color: soft, size: 18),
                        ),
                    ]),
                  ),
                ),
              ]),
            ),
            Expanded(
              child: experiencesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => Center(child: Text('La recherche est momentanément indisponible.', style: TextStyle(color: soft))),
                data: (all) => ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  children: [
                    if (query.isEmpty && _history.isNotEmpty) ...[
                      Row(children: [
                        Expanded(child: Text('Recherches récentes', style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w700))),
                        TextButton(onPressed: _clearHistory, child: const Text('Effacer')),
                      ]),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _history.map((item) => ActionChip(
                          avatar: AppIcon(icon: AppIcons.clock, color: soft, size: 15),
                          label: Text(item),
                          onPressed: () {
                            _controller.text = item;
                            _controller.selection = TextSelection.collapsed(offset: item.length);
                            setState(() {});
                            _focusNode.requestFocus();
                          },
                        )).toList(),
                      ),
                      const SizedBox(height: 22),
                    ],
                    Text(query.isEmpty ? 'Suggestions pour vous' : 'Résultats',
                      style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    if (results.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 34),
                        child: Center(child: Text(
                          query.isEmpty ? 'Aucune suggestion pour le moment.' : 'Aucun résultat pour « ${query} ».',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: soft),
                        )),
                      )
                    else
                      ...results.map((experience) => _SearchResultTile(
                        experience: experience, ink: ink, soft: soft,
                        onTap: () => _selectExperience(experience),
                      )),
                    if (query.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: TextButton.icon(
                          onPressed: () => _saveQuery(query),
                          icon: const AppIcon(icon: AppIcons.clock, color: AppColors.accentBlue, size: 17),
                          label: const Text('Enregistrer cette recherche'),
                        ),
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

class _SearchResultTile extends StatelessWidget {
  const _SearchResultTile({required this.experience, required this.ink, required this.soft, required this.onTap});
  final Experience experience;
  final Color ink;
  final Color soft;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: SizedBox(
                width: 58, height: 58,
                child: experience.images.isEmpty
                  ? Container(color: AppColors.accentBlue.withValues(alpha: .12), child: const AppIcon(icon: AppIcons.discover, color: AppColors.accentBlue))
                  : Image.network(experience.images.first, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(color: AppColors.accentBlue.withValues(alpha: .12), child: const AppIcon(icon: AppIcons.image, color: AppColors.accentBlue))),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(experience.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text([experience.city, experience.category].where((e) => e.isNotEmpty).join(' · '),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: soft, fontSize: 12)),
              const SizedBox(height: 3),
              Text('${experience.priceFcfa} FCFA', style: TextStyle(color: AppColors.accentBlue, fontSize: 12, fontWeight: FontWeight.w700)),
            ])),
            AppIcon(icon: AppIcons.chevronRight, color: soft, size: 18),
          ]),
        ),
      ),
    );
  }
}

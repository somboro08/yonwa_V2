import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final _rng = Random();

/// Savoirs culturels sur le Bénin — utilisés par le mode compagnon
/// pour afficher des notifications contextuelles et proactives.
const _culturalFacts = <String, List<String>>{
  'culture': [
    "Savais-tu que le Bénin est considéré comme le berceau du vaudou ? Cette religion est reconnue officiellement depuis 1996.",
    "Le Bénin compte plus de 40 ethnies différentes, dont les Fon, les Yoruba et les Bariba.",
    "La ville d'Abomey était la capitale du royaume du Dahomey, l'un des plus puissants d'Afrique de l'Ouest.",
    "Les palais royaux d'Abomey sont classés au patrimoine mondial de l'UNESCO.",
    "Le vaudou béninois a influencé de nombreuses cultures à travers la diaspora africaine.",
  ],
  'artisanat': [
    "Les artisans béninois transmettent leur savoir-faire de génération en génération depuis des siècles.",
    "Le tissage du coton est une tradition ancestrale au Bénin, particulièrement dans le nord du pays.",
    "Les potières de Ganvié façonnent l'argile du lac Nokoué avec des gestes transmis depuis des générations.",
    "Chaque motif des tissus béninois raconte une histoire ou un proverbe.",
    "La vannerie béninoise est reconnue pour sa finesse et sa diversité régionale.",
  ],
  'danse': [
    "Les danses traditionnelles béninoises racontent des histoires de chasse, de récolte et de cérémonies.",
    "Le Zinli est une danse endiablée originaire du département du Couffo, pratiquée lors des grandes célébrations.",
    "La danse Gelede, inscrite au patrimoine immatériel de l'UNESCO, honore les mères et les ancêtres.",
    "Chaque ethnie béninoise a ses propres danses et rythmes distincts.",
    "Les tambours parlants béninois peuvent transmettre des messages sur plusieurs kilomètres.",
  ],
  'gastronomie': [
    "La pâte d'arachide est un ingrédient de base dans de nombreux plats béninois, dont le fameux 'kuli-kuli'.",
    "Le piment est utilisé dans presque tous les plats béninois — maison prévient les voyageurs !",
    "Le 'telibo' est une boisson fermentée traditionnelle à base de vin de palme.",
    "Au Bénin, le repas se partage souvent dans un plat commun, symbole de convivialité.",
    "Le gari (farine de manioc) est un accompagnement incontournable de la cuisine béninoise.",
  ],
  'general': [
    "Le Bénin est l'un des pays les plus stables et démocratiques d'Afrique de l'Ouest.",
    "Ganvié, la 'Venise de l'Afrique', est le plus grand village lacustre du continent avec plus de 20 000 habitants.",
    "La Route des Esclaves à Ouidah est un lieu de mémoire et de recueillement incontournable.",
    "Le parc national de la Pendjari abrite l'une des plus importantes populations d'éléphants d'Afrique de l'Ouest.",
    "Le Bénin compte 12 départements, chacun avec ses propres traditions et dialectes.",
  ],
};

String _randomFact(String category) {
  final facts = _culturalFacts['general']!;
  if (category.isNotEmpty && _culturalFacts.containsKey(category)) {
    final catFacts = _culturalFacts[category]!;
    return _rng.nextDouble() < 0.6 ? catFacts[_rng.nextInt(catFacts.length)] : facts[_rng.nextInt(facts.length)];
  }
  return facts[_rng.nextInt(facts.length)];
}

final _companionStateProvider = StateProvider<String?>((ref) => null);

final companionTipProvider = Provider<String>((ref) {
  final context = ref.watch(_companionStateProvider);
  return _randomFact(context ?? '');
});

final companionSetContextProvider = Provider<void Function(String?)>((ref) {
  return (String? category) => ref.read(_companionStateProvider.notifier).state = category;
});

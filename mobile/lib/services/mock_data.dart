import '../models/experience.dart';

/// Données de démo — utilisées tant que Supabase n'est pas configuré,
/// pour que les écrans ne soient jamais vides en développement.
final List<Experience> mockExperiences = [
  const Experience(
    id: 'exp-1', title: 'Danse Gèlèdé traditionnelle',
    tagline: "Vibrez au rythme des esprits anciens",
    description: "Découvrez la danse sacrée des masques Gèlèdé, une tradition fon vieille de plusieurs siècles. "
        "Une expérience immersive avec des danseurs certifiés, dans un cadre authentique à Cotonou.",
    city: 'Cotonou', category: 'danse', guideName: 'Adjovi Kponou', guideId: 'guide-1',
    images: [
      'https://images.unsplash.com/photo-1493225457124-a3eb161ffa5f?w=800',
      'https://images.unsplash.com/photo-1460749411175-04bf5292ceea?w=800',
    ],
    videos: [],
    rating: 4.9, reviewCount: 12, duration: '2h', groupSize: '4-8 personnes', priceFcfa: 15000, latitude: 6.3703, longitude: 2.3912,
  ),
  const Experience(
    id: 'exp-2', title: 'Atelier de sculpture sur bois',
    tagline: "Créez votre propre chef-d'œuvre",
    description: "Apprenez les techniques ancestrales de la sculpture béninoise directement auprès d'un maître "
        "artisan à Abomey, dans son atelier familial transmis depuis trois générations.",
    city: 'Abomey', category: 'sculpture', guideName: 'Foly Assogba', guideId: 'guide-2',
    images: [
      'https://images.unsplash.com/photo-1578926078328-123c4e6f50b0?w=800',
      'https://images.unsplash.com/photo-1513364776144-60967b0f800f?w=800',
    ],
    videos: [],
    rating: 4.8, reviewCount: 8, duration: '3h', groupSize: '2-6 personnes', priceFcfa: 20000, latitude: 7.1833, longitude: 1.9833,
  ),
  const Experience(
    id: 'exp-3', title: 'Production traditionnelle de sel marin',
    tagline: "Explorez le savoir-faire millénaire",
    description: "Suivez les producteurs de sel traditionnels dans leurs étangs et participez au processus "
        "complet, de la récolte au conditionnement, sur la côte de Ouidah.",
    city: 'Ouidah', category: 'gastronomie', guideName: 'Kokou Dansou', guideId: 'guide-3',
    images: [
      'https://images.unsplash.com/photo-1600003014755-ba31b42eb72a?w=800',
      'https://images.unsplash.com/photo-1495989549975-a66d1fcd1b42?w=800',
    ],
    videos: [],
    rating: 4.7, reviewCount: 5, duration: '4h', groupSize: '5-15 personnes', priceFcfa: 12000, latitude: 6.3667, longitude: 2.0833,
  ),
  const Experience(
    id: 'exp-4', title: 'Couture de tissus traditionnels',
    tagline: "Vis l'art du pagne comme un local",
    description: "Rejoins un atelier de couturières à Cotonou pour découvrir la confection de vêtements "
        "traditionnels et repartir avec ta propre création.",
    city: 'Cotonou', category: 'artisanat', guideName: 'Nadège Houinsou', guideId: 'guide-4',
    images: [
      'https://images.unsplash.com/photo-1489987707025-afc232f7ea0f?w=800',
      'https://images.unsplash.com/photo-1445205170230-053b83016050?w=800',
    ],
    videos: [],
    rating: 4.6, reviewCount: 3, duration: '2h30', groupSize: '3-8 personnes', priceFcfa: 14000, latitude: 6.3703, longitude: 2.3912,
  ),
];

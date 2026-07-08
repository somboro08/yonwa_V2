class OnboardingOption {
  final String label;
  final String value;
  final List<String> images;
  const OnboardingOption({required this.label, required this.value, required this.images});
}

class OnboardingQuestion {
  final String id;
  final String question;
  final bool multiSelect;
  final List<OnboardingOption> options;
  const OnboardingQuestion({required this.id, required this.question, required this.options, this.multiSelect = false});
}

/// Chaque option vient avec plusieurs images à feuilleter — l'utilisateur
/// explore visuellement avant de choisir, même sans connaître le sujet.
const List<OnboardingQuestion> onboardingQuestions = [
  OnboardingQuestion(
    id: 'interests',
    question: "Quel type d'expérience t'intéresse ?",
    multiSelect: true,
    options: [
      OnboardingOption(label: 'Danse & Musique', value: 'danse', images: [
        'https://images.unsplash.com/photo-1493225457124-a3eb161ffa5f?w=500',
        'https://images.unsplash.com/photo-1460749411175-04bf5292ceea?w=500',
      ]),
      OnboardingOption(label: 'Art & Sculpture', value: 'sculpture', images: [
        'https://images.unsplash.com/photo-1578926078328-123c4e6f50b0?w=500',
        'https://images.unsplash.com/photo-1513364776144-60967b0f800f?w=500',
      ]),
      OnboardingOption(label: 'Gastronomie', value: 'gastronomie', images: [
        'https://images.unsplash.com/photo-1495989549975-a66d1fcd1b42?w=500',
        'https://images.unsplash.com/photo-1600003014755-ba31b42eb72a?w=500',
      ]),
      OnboardingOption(label: 'Artisanat & Textile', value: 'artisanat', images: [
        'https://images.unsplash.com/photo-1489987707025-afc232f7ea0f?w=500',
        'https://images.unsplash.com/photo-1445205170230-053b83016050?w=500',
      ]),
    ],
  ),
  OnboardingQuestion(
    id: 'city',
    question: "Quelle région t'attire le plus ?",
    multiSelect: false,
    options: [
      OnboardingOption(label: 'Cotonou', value: 'Cotonou', images: ['https://images.unsplash.com/photo-1469022563149-aa64dbd37dae?w=500']),
      OnboardingOption(label: 'Abomey', value: 'Abomey', images: ['https://images.unsplash.com/photo-1488675426888-b0b50ecf6881?w=500']),
      OnboardingOption(label: 'Ouidah', value: 'Ouidah', images: ['https://images.unsplash.com/photo-1506905925346-21bda4d32df4?w=500']),
      OnboardingOption(label: 'Toutes les régions', value: 'all', images: ['https://images.unsplash.com/photo-1488646953014-85cb44e25828?w=500']),
    ],
  ),
];

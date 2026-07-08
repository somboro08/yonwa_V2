# Béninexpé — Plateforme d'expériences culturelles

Prototype Flutter complet : mobile + web, même codebase. Gestion d'état avec
**Riverpod** (StateNotifier + AsyncValue partout où il y a du chargement réseau).

## Démarrage rapide

```bash
flutter pub get
flutter run
```

Sans configuration, l'app tourne en **mode démo** : données mockées dans
`lib/services/mock_data.dart`, pas d'authentification réelle possible.

## Configuration Supabase

1. Crée un projet sur [supabase.com](https://supabase.com).
2. Exécute `supabase_schema.sql` dans l'éditeur SQL du projet.
3. Active le provider **Google** dans Authentication → Providers.
4. Remplis `.env` à la racine :

```
SUPABASE_URL=https://ton-projet.supabase.co
SUPABASE_ANON_KEY=ta-clé-anon
GEMINI_API_KEY=ta-clé-gemini
```

5. Pour Google Sign-In sur mobile, configure aussi le fichier
   `google-services.json` (Android) / `GoogleService-Info.plist` (iOS)
   selon la doc Supabase Auth + Google OAuth.

## Structure du projet

```
lib/
  core/            # thème, couleurs, constantes
  models/          # Experience, Booking, ChatMessage, UserPreferences
  providers/       # tout Riverpod : auth, thème, expériences, chat, réservations
  services/        # Supabase, Gemini, données mock, données onboarding
  screens/         # écrans complets (accueil, explorer, détail, réservation...)
  widgets/         # composants réutilisables (carte, sidebar, bottom nav...)
```

## Gestion d'état (Riverpod)

- `authProvider` — état de connexion, jamais imposé, déclenché à la demande.
- `themeProvider` — light/dark persisté.
- `preferencesProvider` — réponses de l'onboarding, persistées localement.
- `experiencesProvider` — `FutureProvider`, gère loading/data/error nativement.
- `filtersProvider` + `filteredExperiencesProvider` — filtres dérivés, jamais bloquants.
- `chatProvider` — historique assistant, Supabase si connecté sinon local (effacé à la déconnexion).
- `bookingsProvider` — `AsyncValue<List<Booking>>`, création avec gestion d'erreur explicite.

## Icônes et police

- Police : **Jost** (via `google_fonts`, chargée automatiquement).
- Icônes : **Hugeicons** (`package:hugeicons/hugeicons.dart`), style stroke-rounded
  pour les bordures coupées demandées. Si un nom d'icône ne compile pas chez toi,
  cherche l'équivalent exact sur https://hugeicons.com/icons — certains noms
  peuvent différer légèrement selon la version du package.

## Ce qui reste à brancher

- Remplacer les données mock par de vraies requêtes une fois `experiences`
  peuplée dans Supabase.
- Ajouter la vraie logique "Mes favoris" (table `favorites` déjà prête dans le SQL).
- Brancher les notifications (actuellement un bouton silencieux dans le header).
- Ajouter la carte de localisation des expériences (Google Maps / Mapbox —
  pas inclus ici pour garder le prototype léger).
"# yonwa_V2" 

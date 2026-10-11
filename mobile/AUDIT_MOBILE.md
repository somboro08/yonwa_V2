# Audit fonctionnel de l’application mobile Yonwa

Date : 30 septembre 2026  
Périmètre : `mobile/lib` (30 écrans, 19 widgets, 20 providers) et configuration Flutter.

## Résumé

L’audit statique a trouvé cinq actions sans effet, une dépendance des polices à Internet qui remontait des exceptions dans l’interface, des listes qui transformaient silencieusement des erreurs réseau en listes vides et des abonnements Realtime déclarés mais jamais démarrés par la navigation principale. Ces points ont été corrigés. Les changements d’onglet et les routes ont maintenant des transitions cohérentes.

## Corrections livrées

- **Chargement et cache des sections publiques d’accueil** : expériences, événements, carrousel, annuaire des artisans et Reels réutilisent une copie locale versionnée valide jusqu’à 30 jours, s’affichent sans attendre le réseau puis se resynchronisent en arrière-plan. Les gros catalogues sont plafonnés (150 expériences et 120 Reels, 512 Ko chacun ; 100 événements et 256 Ko). Une réponse Supabase réussie remplace le cache ; les erreurs du cache n’interrompent jamais la requête. Les images distantes restent gérées par `CachedNetworkImage`.
- **Actualisation des données** : les abonnements Realtime des expériences, événements, carrousel, profils artisans et contenus immersifs sont maintenant actifs dans `AppShell`. Les réservations se rafraîchissent sur les événements Realtime de la table `bookings`. Les messageries utilisent déjà leurs streams. Les mutations locales existantes invalident également leurs providers.
- **Erreurs visibles** : les timeouts des Reels ne produisent plus une liste vide ; s’il existe un cache, il reste affiché, sinon une erreur réessayable remonte. Les sections artisans, Reels, événements et carrousel de l’accueil affichent un message de chargement et une action de nouvel essai au lieu de disparaître silencieusement. Les erreurs de récupération des expériences d’un artisan, des médias d’événements et des favoris ne sont plus converties en données vides.
- **Démarrage hors ligne** : le téléchargement runtime Jost/Sora est désactivé. L’interface ne dépend plus d’un accès à `fonts.gstatic.com` au premier rendu ; les polices de repli du système sont utilisées si les polices Google ne sont pas embarquées.
- **Actions réparées** : le bouton desktop « Créer » ouvre l’authentification, la candidature artisan ou la publication selon le profil ; « Notifications » ouvre le centre existant ; « Aide & support » affiche les FAQ ; dans la galerie événementielle, enregistrer ajoute/retire l’événement des favoris et partager copie le lien du média. La zone de lecture vidéo couvre correctement l’écran et les actions ont une cible tactile de 48 px.
- **Transitions** : les routes `MaterialPageRoute`, Griot, les onglets de navigation et les changements d’écran racine (splash → intro → accueil) partagent maintenant le même fondu, glissement court et léger zoom. Durée : 300 ms à l’entrée, 240 ms au retour. Les animations respectent le réglage système de réduction des mouvements.

## Inventaire des écrans inclus

`app_shell`, `splash`, `home`, `explore`, `experience_detail`, `favorites`, `artisan_profile`, `artisan_application`, `artisan_experiences`, `artisan_media_manager`, `artisan_calendar`, `artisan_balance`, `publish_experience`, `profile`, `edit_profile`, `travel_journal`, `bookings`, `booking_form`, `booking_detail`, `buy_ticket`, `ticket_view`, `ticket_validation`, `scratch_card`, `conversations`, `chat`, `notifications`, `griot_chat`, `immersive_gallery`, `admin_events` et `admin_video`.

## Contrôles et résultats

- Recherche statique de callbacks vides (`onTap` / `onPressed`), TODO/FIXME et actions déclarées mais sans gestionnaire : les cinq callbacks vides repérés ont été traités ; aucune occurrence vide ne reste dans `lib` après correction.
- Vérification ciblée par `flutter analyze` sur les 21 fichiers concernés : **aucune erreur ni warning**, avec des remarques informatives de style/dépréciation restantes.
- `flutter analyze --no-pub` sur tout le dossier `mobile` : il signale aussi des erreurs syntaxiques/type dans les scripts préexistants `tools/run_migration.dart` et `tools/test_reviews.dart`, en dehors du code de l’application et de cet audit. Les avertissements/info préexistants de l’application restent visibles dans ce rapport global.

## Points qui nécessitent un contrôle sur appareil / backend

- L’audit de code ne remplace pas le clic manuel de chaque parcours avec des comptes client, artisan et admin. Les opérations de paiement, autorisations RLS, téléversements et navigation externe nécessitent un backend configuré et des données réelles ; je n’ai pas prétendu les valider sans ces accès.
- Aucun appareil Android n’était connecté à ADB pendant cette passe (`adb devices` ne retournait aucun appareil). Le contrôle du style est donc fondé sur les tokens Flutter, le thème, les composants et le code responsive, sans captures visuelles de chaque écran.
- Realtime pour expériences, événements et réservations dépend de l’activation de ces tables dans la publication Realtime Supabase et des politiques RLS correspondantes. La version locale se rafraîchit toujours après ses propres mutations.
- Les abonnements Realtime supplémentaires (profils publics, carrousel, Reels et compteurs associés) dépendent aussi de leur activation côté Supabase ; les rafraîchissements sont regroupés pour limiter les requêtes répétées sur les Reels.
- L’aide présente les réponses et permet de copier un diagnostic, mais aucun courriel, téléphone ou canal de support n’est configuré dans le projet : l’application ne peut donc pas encore transmettre directement une demande à l’équipe.
- Les listes privées (réservations, conversations et profil) ne sont pas conservées dans les préférences locales ; seuls les catalogues publics sont mis en cache. Cela évite de stocker des informations de compte en clair dans le cache ajouté.

## Fichiers principaux modifiés

- `lib/main.dart`, `lib/core/theme/app_theme.dart`
- `lib/services/experiences_service.dart`, `lib/providers/experiences_provider.dart`
- `lib/services/events_service.dart`, `lib/providers/events_provider.dart`
- `lib/providers/bookings_provider.dart`, `lib/screens/app_shell.dart`
- `lib/widgets/glass_header.dart`, `lib/screens/profile_screen.dart`
- `lib/widgets/event_gallery_screen.dart`, `lib/widgets/events_section.dart`

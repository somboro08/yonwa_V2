# Notifications Android et téléchargement PDF — Yonwa

## Téléchargement des billets

Le bouton « Télécharger le PDF » utilise Android MediaStore et enregistre le fichier dans :

`Téléchargements/Yonwa/Yonwa-ticket-<code>.pdf`

Sur Android 10 et versions ultérieures, Android autorise l'écriture dans le dossier public Téléchargements via MediaStore sans demander l'accès global au stockage. Yonwa ne demande donc pas une permission de stockage inutile. La permission de notifications Android 13+ est demandée séparément ; si elle est refusée, le PDF est tout de même enregistré, mais aucune notification de confirmation n'est affichée.

Le message de succès n'est montré qu'après que MediaStore a confirmé l'écriture du fichier. Le partage du billet reste distinct et continue d'utiliser le flux de partage PDF.

## Notifications push Firebase — intégrées sur Android

Le projet Firebase Android Yonwa est configuré avec l'identifiant de package `com.yonwa.app` et le fichier client `mobile/android/app/google-services.json`. Le plugin Google Services est appliqué dans Gradle. Le fichier client ne contient pas la clé privée du compte de service.

### Côté application

- Firebase est initialisé après Supabase, uniquement sur Android.
- Après connexion, l'application demande l'autorisation de notifications, récupère le token FCM et l'enregistre via l'Edge Function `dispatch-push`.
- Les renouvellements de token sont synchronisés automatiquement.
- Le token est désenregistré avant la déconnexion afin de ne plus associer l'appareil à l'ancien compte.
- Les notifications reçues lorsque l'application est au premier plan sont affichées via `flutter_local_notifications`. En arrière-plan, Android affiche la notification FCM.

### Côté Supabase

L'Edge Function `dispatch-push` utilise les secrets serveur suivants :

- `FIREBASE_PROJECT_ID` : identifiant du projet Firebase.
- `FIREBASE_CLIENT_EMAIL` : adresse du compte de service Firebase.
- `FIREBASE_PRIVATE_KEY` : clé PEM complète du compte de service.

La clé privée ne doit jamais être commitée dans Git, intégrée à l'APK ou envoyée au client. Seule l'Edge Function l'utilise pour obtenir un jeton OAuth Google et envoyer les messages via FCM HTTP v1.

Les tables `push_tokens` et `push_dispatches` ont RLS activé et aucun accès client direct : seul le code serveur avec le rôle de service peut les lire ou les modifier. La première stocke les tokens par utilisateur/appareil ; la seconde empêche les envois en double pour un même message ou une même réservation.

### Événements couverts

- Nouveau message texte, image ou billet PDF partagé : notification au destinataire.
- Nouvelle réservation : notification à l'artisan.
- Réservation enregistrée : notification au client.

Chaque événement push est aussi enregistré dans la table `notifications`. Cette inbox persistante permet de retrouver les notifications manquées lorsque l'utilisateur rouvre l'application après une période hors ligne, même si la livraison FCM n'a pas abouti.

## Validation restante

Le code et l'Edge Function sont déployés, et les secrets Firebase ont été configurés. Il reste à valider la livraison réelle sur un appareil Android connecté au projet Firebase : premier plan, arrière-plan, application arrêtée, permission refusée, renouvellement du token et retour en ligne. Le build CI de cette version doit également être vert avant de considérer la branche prête à fusionner.

La notification locale de téléchargement PDF reste indépendante de Firebase.

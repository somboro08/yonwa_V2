# Notifications Android et téléchargement PDF — Yonwa

## Téléchargement des billets

Le bouton « Télécharger le PDF » utilise désormais Android MediaStore et enregistre le fichier dans :

`Téléchargements/Yonwa/Yonwa-ticket-<code>.pdf`

Sur Android 10 et versions ultérieures, Android autorise l'écriture dans le dossier public Téléchargements via MediaStore sans demander l'accès global au stockage. Yonwa ne demande donc pas une permission de stockage inutile. La permission de notifications Android 13+ est demandée séparément ; si elle est refusée, le PDF est tout de même enregistré, mais aucune notification de confirmation n'est affichée.

Le message de succès n'est montré qu'après que MediaStore a confirmé l'écriture du fichier. Le partage du billet reste distinct et continue d'utiliser le flux de partage PDF.

## Notifications push : configuration Firebase encore nécessaire

Le dépôt ne contient pas encore de projet Firebase, de `google-services.json`, ni de configuration FCM. Les notifications push à distance (nouvelle réservation artisan, nouveau message, notifications reçues pendant que l'application est fermée) ne peuvent donc pas être activées ou testées dans cette branche.

Étapes nécessaires avant activation :
1. Créer un projet Firebase pour Yonwa et enregistrer l'application Android avec l'identifiant `com.yonwa.app`.
2. Télécharger `google-services.json` et le placer dans `mobile/android/app/google-services.json` (ce fichier de configuration client ne remplace pas une clé de service privée).
3. Activer Firebase Cloud Messaging.
4. Configurer les identifiants de compte de service Firebase comme secrets Supabase Edge Function ; ne jamais committer la clé privée dans Git.
5. Ajouter l'enregistrement sécurisé des tokens FCM par utilisateur/appareil dans Supabase.
6. Déclencher les notifications à partir des événements persistés de réservation et de message, puis synchroniser l'inbox Supabase au retour en ligne afin de récupérer les notifications manquées sans doublons.
7. Tester sur un appareil Android réel : premier plan, arrière-plan, application arrêtée, permission refusée et reconnexion après hors ligne.

La notification locale de téléchargement PDF est indépendante de Firebase et fonctionne sans projet Firebase.

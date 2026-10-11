# État actuel de Yonwa

**Mis à jour le 28 septembre 2026** · **Version Flutter déclarée : 1.0.0+1**

## Résumé à partager

> Yonwa dispose d’un MVP avancé composé d’une application Flutter Android/iOS/Web, d’une application Web séparée et d’un backend Supabase. Les principaux parcours sont développés : découverte, profils, réservations, paiement et billets, espace artisan, contenu immersif, messagerie, notifications et assistant Grio. Une phase de consolidation a renforcé la sécurité des clés et des accès Supabase et complété plusieurs fonctions de messagerie. La bêta n’est pas encore validée : les identifiants Google, les secrets fournisseurs, les builds signés, les essais de paiement et les comptes de publication doivent encore être configurés et vérifiés.

## Produit et architecture

| Partie | État |
|---|---|
| Flutter | Client mobile et Web, navigation adaptative, Riverpod, Supabase Auth, catalogue, réservations, espace artisan, billets/QR, contenu immersif, avis, Grio, voix et messagerie. |
| `YONWA-WEB/` | Application React/TanStack Start distincte. L’état utilisateur côté client lit maintenant la session Supabase partagée avec Flutter. |
| `yonwa_landing/` | Site vitrine React/Vite séparé. |
| Backend | Supabase Auth, Postgres, Storage, Realtime, migrations et Edge Functions paiement, tickets, assistant et jeton Deepgram temporaire. |
| Sources du schéma | Les migrations `supabase/migrations/` sont la référence. Le fichier racine `supabase_schema.sql` est un ancien snapshot et ne doit pas servir seul à créer une nouvelle base. |

## Changements réalisés dans cette phase

- Retrait du `.env` des assets Flutter. L’application lit les valeurs publiques Supabase et les identifiants clients Google via `config.local.json` et `--dart-define-from-file` ; les clés privées IA/Deepgram ne sont plus lues par le client.
- Assistant Grio relié à l’Edge Function authentifiée `grio_agent`. La fonction est déployée sur Supabase.
- Voix Deepgram reliée à `deepgram_token`, déployée avec vérification JWT. Le serveur délivre un jeton temporaire à la demande ; la clé Deepgram reste un secret serveur.
- Messagerie : accusés de lecture, compteur de messages non lus, envoi de photos dans un bucket privé, URL signée de courte durée, validation des membres de conversation et protection des champs d’identité de conversation.
- Notifications Supabase affichées dans Flutter, avec compteur non lu, liste et marquage comme lu. Cela couvre les notifications dans l’application ; le push natif n’est pas activé.
- Durcissement Supabase : politiques RLS des notifications et messages, blocage de l’auto-attribution du rôle administrateur, désactivation des anciens accès clients aux tables de commande non utilisées, restriction des RPC et protection des écritures client sur les réservations.
- Paiement Kkiapay renforcé : `init_payment` et `verify_payment` sont déployées avec JWT obligatoire. Le serveur calcule le prix, vérifie l’expérience et le créneau, réserve les usages de coupon sans dépasser leur quota, vérifie le montant et la référence de transaction, puis crée les billets de façon réessayable.
- Harmonisation de l’identité utilisateur web/mobile vers Supabase Auth. Le code serveur historique Better Auth est encore présent dans le dépôt, mais le hook utilisateur de l’interface Web lit maintenant Supabase.
- Proposition d’identifiant applicatif `com.yonwa.app` appliquée aux projets Android/iOS ; nom iOS corrigé en « Yonwa ».
- README et configuration locale documentés dans [`README.md`](README.md) et [`config.example.json`](config.example.json).

Les migrations de messagerie, notifications et sécurité ont été appliquées au projet Supabase connecté. L’audit Supabase ne signale plus de table publique avec RLS désactivé. Il reste des avertissements sans accès client sur des tables héritées volontairement fermées, ainsi qu’un réglage de protection des mots de passe compromis à activer dans le tableau de bord Supabase.

## Fonctionnalités métier présentes

| Parcours | État du code | Validation restante |
|---|---|---|
| Découverte | Accueil, exploration, recherche, filtres, cartes, détails, événements et recommandations. | Remplir le catalogue réel et valider ses données sur appareils. |
| Comptes | Email/mot de passe et Google natif prévu dans Flutter ; session Supabase partagée avec le client Web. | Configurer les clients OAuth, URL de redirection, empreintes Android et schéma URL iOS, puis tester avec les vrais comptes. |
| Réservations | Formulaires, historique, annulation, agenda artisan, créneaux et RPC Supabase. | Vérifier les règles de disponibilité, la concurrence et tous les scénarios avec des comptes de test. |
| Paiements et billets | Initialisation et vérification serveur déployées, montant/coupon/créneau contrôlés, tickets idempotents et validation QR présents. | Ajouter les clés Kkiapay de test, puis vérifier succès, échec, doublon et remboursement en mode test. Aucun paiement réel n’a été effectué ici. |
| Messagerie | Texte Realtime, photos privées, accusés de lecture et compteurs non lus. | La saisie en cours et les notifications push ne sont pas activées. Vérifier l’expérience entre clients mobile et Web. |
| Espace artisan | Profil, publication, médias et calendrier. | Tester les permissions et uploads de bout en bout sur les comptes réels. |
| Contenu immersif | Vidéos, séries, galerie, commentaires, réactions, sauvegardes et administration. | Valider chaque parcours avec un jeu de données représentatif. |
| Assistant et voix | Appel serveur à Grio ; jeton Deepgram temporaire pour transcription/TTS. | Configurer les clés secrètes sur Supabase et vérifier quotas, latence et coût. |

## Configuration externe encore nécessaire

1. Copier `config.example.json` en `config.local.json` et saisir l’URL/clé publique Supabase ainsi que les clients Google Web/iOS. Ce fichier local est ignoré par Git.
2. Dans les secrets Edge Functions Supabase, ajouter `MISTRAL_API_KEY` et/ou `GEMINI_API_KEY`, `DEEPGRAM_API_KEY` (rôle autorisé à créer des jetons temporaires) et les secrets Kkiapay de test/production.
3. Vérifier que `com.yonwa.app` est libre pour Yonwa. Utiliser cet identifiant lors de l’enregistrement Play/App Store et de la création des clients OAuth ; télécharger/mettre à jour les fichiers et URL schemes Android/iOS.
4. Renseigner les domaines Web et les URL OAuth autorisées dans Supabase, Google et l’hébergeur choisi.
5. Activer la protection Supabase contre les mots de passe compromis ; préparer push Firebase si nécessaire, sauvegardes, alertes et suivi d’incidents.
6. Compléter avec les informations réelles les conditions d’utilisation, la politique de confidentialité, remboursements, modération, support et coordonnées légales.
7. Configurer signature Android, certificats/provisioning iOS, comptes Play Console/App Store Connect, puis réaliser une bêta interne.

Ces éléments dépendent de comptes, secrets, identifiants, coordonnées ou décisions métier qui ne figurent pas dans le dépôt ; ils ne sont pas simulés dans le code.

## Build et validation

La dernière commande `flutter run` connue a échoué avant compilation, faute d’espace sur le disque système pendant l’écriture de `app.dill` et l’installation Gradle. Aucun build complet, test métier, test OAuth, paiement réel ou déploiement de store n’est donc attesté. Les tests n’ont pas été lancés pendant cette phase.

Pour lancer le client après avoir créé `config.local.json` :

```powershell
flutter pub get
flutter run --dart-define-from-file=config.local.json
```

## Conclusion

Le travail de code sur les principaux blocages de sécurité, la messagerie, les notifications dans l’application et la cohérence d’identité est réalisé. Yonwa reste au stade **MVP avancé en consolidation** jusqu’à la configuration des accès externes et à la validation de builds signés et des parcours de bout en bout.

# Matrice API et interfaces Yonwa

Cette matrice indique ce que l'API expose aujourd'hui. Elle ne signifie pas que les fronts utilisent déjà ces routes : `web/`, `mobile/` et `admin/` appellent toujours principalement Supabase. Le raccordement est une tranche de travail distincte.

| Parcours | Contrat API disponible | État / adaptation nécessaire |
|---|---|---|
| Accueil, recherche, exploration, détail | `GET /v1/experiences`, `/search`, `/:id`; `GET /v1/immersive`; `GET /v1/community/carousel`; `GET /v1/events` | Lecture disponible. Vérifier pagination, filtres et forme de payload écran par écran lors du branchement. |
| Profils publics, profil courant | `GET /v1/profiles/:id`, `PATCH /v1/profiles/me`, `GET /v1/auth/me` | Lecture/édition de base disponibles; l'inscription, le mot de passe, OAuth/Google et la session/refresh restent au fournisseur d'identité. |
| Candidature artisan | `GET /v1/artisan/application`, `PUT /draft`, `POST /submit`, messages; upload S3 privé; revue et URL privée via `/v1/admin` | Fonctionnel côté API sous réserve de migrer les données et de raccorder les appels multipart/signés des fronts. |
| Publication d'expérience | `POST/PATCH/DELETE /v1/experiences`, `POST /v1/storage/signed-upload`, `POST /complete-upload` | API disponible. Elle exige un profil artisan validé; elle n'est pas branchée au formulaire web/mobile. |
| Agenda de l'artisan et disponibilités visibles | `GET /v1/availability/:artisanId/slots`; gestion authentifiée sous `/:artisanId/manage` | Disponibilités API disponibles; adapter les anciens RPC Supabase et confirmer le format date/fuseau des clients. |
| Réservation, espèces, Kkiapay et billets | `POST /v1/bookings`, `/quote`, `/:id/cancel`; `GET /:id`, liste; paiements participant et vérification; tickets | Parcours de base disponible. Kkiapay credentials/provider, webhook/reconciliation, remboursements et robustesse de reprise doivent être vérifiés sur staging. Une réservation payée ne peut pas être annulée directement par le client. |
| Messagerie, pièces jointes, temps réel | conversations, historique, envoi, lecture, flux SSE sous `/v1/messaging`; upload/download privé sous `/v1/storage` | API disponible. Remplacer Realtime Supabase par SSE et adapter le client à la reconnexion, aux événements `ready/message/ping` et à la pagination. |
| Reels immersifs | liste, création/modification/suppression, compteur de vues, commentaires, réaction, sauvegarde et like de commentaire sous `/v1/immersive` | Opérations principales présentes; vérifier la parité des champs et le dédoublonnage des vues avec les deux clients. |
| Avis, favoris, notifications, événements | avis/favoris/notifications sous `/v1/community`; SSE notifications; `GET /v1/events`; réactions/commentaires événement | Les opérations usuelles sont présentes; confirmer les champs consommés dans les trois UIs. |
| Solde et retraits artisan | `GET /v1/artisan/ledger`, `POST /payout` | Consultation et demande exposées; rail de paiement mobile money/carte, approbation/rejet par admin et remboursement complet restent à intégrer/compléter selon le modèle métier. |
| Griot et voix | `POST /v1/ai/griot`, `POST /v1/voice/deepgram-token` | Disponibles avec clés serveur; à tester avec quotas et réseau de staging. |
| Administration | candidatures/revue, liste profils/expériences, statut expérience, gestion carousel, événements et médias sous `/v1/admin` | Gestion courante disponible. Manquent notamment édition/création complète d'expérience, gestion admin des rôles/comptes, et opérations de masse/réordonnancement dédié si l'écran actuel les requiert. |
| Cache / invalidation | `Cache-Control: no-store` sur réponses API | Cache client local et invalidation inter-appareils ne sont pas encore un domaine backend : utiliser des clés TTL côté client et invalider après mutations; prévoir un bus partagé si le nombre d'instances augmente. |

## Points bloquants avant bascule réelle

1. Choisir et configurer un issuer JWT compatible (claim `sub` UUID stable); migrer les identités ou établir un mapping. Les identifiants Supabase actuels ne doivent pas être supposés compatibles.
2. Exécuter les migrations sur une base PostgreSQL vide de staging. Le schéma est un nouveau contrat et ne migre pas automatiquement les tables Supabase ni leurs données.
3. Copier les médias en conservant les clés/URLs et renseigner les deux buckets S3; faire un test réel de PUT signé, validation HEAD, URL publique et URL privée.
4. Remplacer les accès directs Supabase progressivement dans chacun des trois fronts et vérifier les états de chargement, erreur, vide, refresh de token, cache, uploads, flux SSE et navigation.
5. Comparer les réponses API avec les modèles TypeScript et Dart existants. Les endpoints sont versionnés `/v1`, mais les adaptateurs front n'existent pas encore.
6. Compléter les fonctions admin/finance ci-dessus et basculer seulement après tests d'intégration avec comptes standard, artisan et admin.

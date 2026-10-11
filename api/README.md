# API centrale Yonwa

API HTTP écrite en TypeScript avec Bun et Hono. Elle porte les règles métier Yonwa et accède directement à PostgreSQL via `postgres`; aucun SDK Supabase, schéma `auth`, fonction Edge ou Storage Supabase n'est requis. Supabase peut rester temporairement l'hébergeur PostgreSQL, mais l'API doit également fonctionner avec un PostgreSQL standard compatible avec les migrations fournies.

## Démarrage

Prérequis : Bun, PostgreSQL 14+, un fournisseur d'identité OIDC/JWT et un stockage objet compatible S3 pour les médias. En local :

```powershell
cd api
Copy-Item .env.example .env
# Renseigner DATABASE_URL et l'authentification dans .env
bun install
bun run db:migrate
bun run dev
```

Le serveur écoute sur `http://localhost:8787`. `GET /health/live` vérifie le processus; `GET /health/ready` vérifie la base. Les migrations sont versionnées sous `db/migrations` et appliquées avec verrou consultatif; elles n'importent aucune migration Supabase.

## Configuration

- `DATABASE_URL`, `PG_SSLMODE`: connexion PostgreSQL; production doit utiliser TLS (`require` ou `verify-full`).
- `AUTH_JWKS_URL`, `AUTH_ISSUER`, `AUTH_AUDIENCE`: validation de JWT via JWKS OIDC. Alternative de développement : `JWT_SECRET` (HS256, secret aléatoire long). Le claim `sub` est un UUID stable correspondant à `profiles.id`; les identifiants d'un fournisseur d'identité doivent donc être UUID ou être convertis par l'issuer.
- `ALLOWED_ORIGINS`: liste séparée par virgules d'origines web exactes. Les clients mobiles peuvent omettre `Origin`.
- `S3_ENDPOINT`, `S3_REGION`, `S3_PUBLIC_BUCKET`, `S3_PRIVATE_BUCKET`, `S3_ACCESS_KEY_ID`, `S3_SECRET_ACCESS_KEY`, `S3_PUBLIC_BASE_URL`: fournisseur S3 ou compatible (MinIO, R2, etc.). Configurer deux buckets distincts; le bucket privé ne doit pas avoir d'accès public. Les droits lecture publique du bucket public sont configurés chez le fournisseur.
- Clés facultatives de fournisseurs : `KKIAPAY_PRIVATE_KEY`, `DEEPGRAM_API_KEY`, `MISTRAL_API_KEY`, `GEMINI_API_KEY`.
- `TRUST_PROXY_HEADERS=true` uniquement si le reverse proxy de confiance remplace les en-têtes d'adresse client. Sans cela, l'API ne fait pas confiance à `X-Forwarded-For` fourni par l'appelant.

Ne jamais mettre une clé serveur, un secret JWT, un mot de passe PostgreSQL ou une clé S3 dans un des trois frontends.

## Domaines et routes

Toutes les routes applicatives sont sous `/v1`. Les routes privées acceptent `Authorization: Bearer <JWT>` et dérivent l'utilisateur de `sub`, jamais d'un identifiant client fourni dans le corps.

| Domaine | Routes principales |
|---|---|
| Session / profils | `GET /auth/me`, `GET /profiles/:id`, `PATCH /profiles/me` |
| Expériences / agenda | `GET /experiences`, `/search`, `/:id`, `/mine`; `POST /`, `PATCH /:id`, `DELETE /:id`; `GET /availability/:artisanId/slots`; CRUD `POST/PATCH/DELETE /availability/slots/:id` |
| Réservations / paiements | `GET /bookings`, `GET /:id`, `POST /`, `/quote`, `POST /:id/cancel`; `GET /payments/participant/:token`, `POST /payments/verify` |
| Tickets / récompenses | `GET /tickets`, `POST /tickets/:id/validate`; liste et révélation sous `/rewards/scratch-cards` |
| Conversations | `GET/POST /messaging/conversations`, messages, lecture et flux SSE sous `/messaging/conversations/:id` |
| Reels | liste, création, édition, suppression, vues, commentaires, réactions, sauvegardes et likes commentaires sous `/immersive` |
| Communauté | avis, favoris, notifications et SSE, carousel public, réactions/commentaires d'événements sous `/community`; événements sous `/events` |
| Artisan | candidature/dossier/messages, portefeuille, ledger et demande de retrait sous `/artisan` |
| Administration | candidatures/revue, profils, expériences, carousel, événements et médias sous `/admin`; toutes ces routes contrôlent le rôle admin en base |
| Fichiers / fournisseurs | dépôt signé et vérification sous `/storage`; jeton Deepgram sous `/voice`; assistant sous `/ai/griot`; Kkiapay via `/payments` |

Le contrat détaillé des écrans et des fonctionnalités est dans [`CLIENT_COVERAGE.md`](./CLIENT_COVERAGE.md). Les URLs utilisent les noms JSON `snake_case`; les montants, rôles, statuts de paiement et propriétaires doivent être déterminés ou contrôlés côté serveur.

## Architecture et sécurité

Chaque `src/modules/*` contient les routes d'un domaine; `src/lib/database.ts` et `src/lib/storage.ts` isolent respectivement PostgreSQL et S3. Les transactions PostgreSQL préservent les invariants financiers et les changements concurrents. Les pièces privées ne sont distribuées qu'avec des URLs signées temporaires et les imports doivent être enregistrés puis validés (`POST /storage/complete-upload`) avant usage métier.

L'API applique validation de corps, taille maximale JSON, CORS configurable, en-têtes de sécurité, JWT, contrôles de propriété, erreurs publiques sans détail SQL et limites de fréquence. Le limiteur est en mémoire : adapté à une instance, mais il faudra un store partagé (Redis/KV) avant plusieurs réplicas. La diffusion temps réel utilise PostgreSQL `LISTEN/NOTIFY` et SSE; les instances multiples nécessiteront également un bus commun ou une stratégie de fan-out.

## État du raccordement des applications

Cette API est construite comme contrat commun pour `web/`, `mobile/` et `admin/`, mais les applications utilisent encore leurs appels Supabase actuels. Ne désactive pas Supabase Auth/Storage/Realtime/Edge et ne bascule aucun écran avant d'avoir configuré un issuer de JWT compatible, migré les comptes/profils et médias, appliqué les migrations sur staging, puis raccordé et vérifié les trois clients. Voir la matrice de couverture pour les fonctions encore manquantes ou à adapter.

## Vérification locale

```powershell
bun run typecheck
bun run db:migrate
bun run dev
```

Le typage et `/health/live` ne prouvent pas que les identifiants de base, le fournisseur JWT, S3, paiements ou les données réelles sont corrects. Une intégration staging avec PostgreSQL propre, rôles utilisateur/artisan/admin et les trois interfaces est nécessaire avant mise en production.

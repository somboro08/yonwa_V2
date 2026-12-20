# Yonwa API (Go)

Backend HTTP unique de Yonwa. **PostgreSQL et le stockage restent sur Supabase** ; tout le reste (auth, règles métier, paiements, IA, fichiers, e-mails) vit ici, en modules interchangeables.

```
backend/
  cmd/api/                 point d'entrée (api | api migrate | api healthcheck)
  internal/app/            assemblage : seul endroit qui connaît les implémentations concrètes
  internal/config/         configuration par variables d'environnement (validée au démarrage)
  internal/platform/       briques techniques : apperr, db, httpx, ratelimit, seal (chiffrement/jetons),
                           resilience (retry + disjoncteur), httpc, idempotency, audit, migrate
  internal/modules/        auth · storage · payments · ai · mail · catalog · booking · messaging
                           content · artisan · admin   (+ kit : dépendances communes)
  migrations/              migrations SQL propres à l'API (tables api_*, fonctions de règlement)
  scripts/                 base de test locale, jeu de données, test de bout en bout
```

## Principes

- **Ports et adaptateurs.** Auth, stockage, paiement, IA et e-mail sont des interfaces ; chaque fournisseur est un adaptateur. Changer de fournisseur = écrire un adaptateur + le déclarer dans `internal/app/app.go` (ou changer une variable d'environnement).
- **Les réponses gardent les noms de colonnes Supabase** (snake_case) : les modèles `fromJson` de l'app mobile fonctionnent tels quels.
- **Défense en profondeur.** Les requêtes « au nom de l'utilisateur » s'exécutent avec `set local role authenticated` + les claims du JWT : les politiques RLS de Supabase restent la dernière barrière. Les opérations sensibles passent par des fonctions SQL atomiques (`book_ticket_v2`, `api_settle_*`).
- **Erreurs uniformes** : `{"error": "message en français", "code": "...", "details": {...}, "request_id": "..."}`. Les erreurs métier SQL (`RAISE EXCEPTION`) deviennent des 409 lisibles ; aucune erreur interne n'est exposée.

## Sécurité

| Sujet | Mise en œuvre |
|---|---|
| Authentification | Jetons Supabase vérifiés localement (HS256 ou JWKS ES256/RS256), `role=authenticated` uniquement, audience et émetteur contrôlés |
| Révocation | Table `api_revoked_sessions` (déconnexion = session révoquée côté API), cache mémoire de 5 s |
| Rôles | `is_artisan` / `is_admin` relus en base (cache court, invalidé lors d'une revue de candidature) ; jamais lus dans le JWT ; l'artisan ne peut pas s'auto-déclarer |
| Chiffrement | AES-256-GCM avec identifiant de clé et AAD (`enc:v1:<kid>:…`), **rotation** : la 1re clé de `ENCRYPTION_KEYS` chiffre, les suivantes déchiffrent encore ; sert aux charges utiles de paiement |
| Jetons applicatifs | `yw1.<kid>.<charge>.<mac>` HMAC-SHA256, audience + expiration (tickets de flux SSE, 2 min) |
| Débit | Seau à jetons en mémoire + fenêtre fixe Postgres, combinables (`layered`) ; règles par IP, utilisateur, e-mail ; **fail-closed** sur connexion, paiement, retrait |
| Idempotence | En-tête `Idempotency-Key` (rejeu de la réponse, 422 si le corps diffère, 409 si en cours) + `request_id` métier pour l'achat |
| Paiements | Montants recalculés côté serveur ; règlement idempotent et atomique en SQL ; webhooks authentifiés, dédupliqués et **revérifiés auprès du fournisseur** ; le mode simulé ne crédite jamais un artisan |
| Fichiers | Type détecté par signature (pas par extension), clés `{uid}/{uuid}.ext`, politique par bucket (taille, types, lecture), URL signées courtes |
| HTTP | CORS en liste blanche, en-têtes de sécurité, limite de corps, délais, récupération de panics, identifiant de requête, IP client via proxys de confiance uniquement |
| Traçabilité | `api_audit_log` (connexions, achats, validations, actions d'administration) |
| Secrets | Variables d'environnement uniquement ; la production refuse de démarrer si une clé manque |

## Modules

### Auth (`modules/auth`)
`IdentityProvider` (Supabase GoTrue aujourd'hui) : inscription, connexion, Google (jeton d'identité), rafraîchissement, déconnexion, mot de passe oublié (réponse toujours 202), URL OAuth avec liste blanche de redirections. Pour passer à un autre fournisseur d'identité, implémenter l'interface et vérifier ses jetons via `Verifier`.

### Stockage (`modules/storage`)
`Provider` : **Supabase**, **S3-compatible** (AWS, Cloudflare R2, MinIO, Scaleway – SigV4 écrit sans dépendance), **disque local**. Pour délocaliser :
- tout : `STORAGE_DRIVER=s3` ;
- un bucket : `STORAGE_BUCKET_DRIVERS=video_immersive=s3` ;
- redondance : `STORAGE_MIRROR_DRIVER=s3` (copie asynchrone + lecture de secours si le principal échoue).
Les envois passent par l'API (`POST /v1/storage/{bucket}/upload`) ou en direct vers le fournisseur via une URL signée (`…/uploads` puis `…/complete`) pour les vidéos.

### Paiements (`modules/payments`)
`Provider` (init, vérification, webhook) + `Registry` avec disjoncteurs et repli. Fournisseurs : **KKiaPay** (SDK client, vérification serveur) et **simulé** (tests, jamais en repli automatique, désactivable). Ajouter un agrégateur (FedaPay, CinetPay, Stripe…) :
1. créer `payments/<nom>.go` implémentant `Provider` ;
2. l'enregistrer dans `buildPayments` (`internal/app/app.go`) ;
3. l'ajouter à `PAYMENT_PROVIDERS` (l'ordre = ordre de repli) et à la validation de `config.go`.
Aucune migration n'est nécessaire : `api_payment_attempts` est indexée par `(provider, provider_ref)`.

### IA (`modules/ai`)
`Provider` (Mistral, Gemini) enchaînés dans une `Chain` : si un modèle échoue ou est saturé, le suivant prend le relais (disjoncteur par fournisseur). L'agent « Griot » interroge le catalogue côté serveur (outil de recherche), applique un quota quotidien, et conserve l'historique. Changer de modèle : `MISTRAL_MODEL=…` ; ajouter un fournisseur : implémenter `Provider` (une méthode `Chat`). La voix passe par `VoiceProvider` (Deepgram, jetons courts).

### E-mail (`modules/mail`)
`mail.Provider` (Resend). Les billets partent en PDF avec QR ; un échec d'envoi n'annule jamais un achat (renvoi via `POST /v1/bookings/{id}/tickets/email`).

### Domaines métier
`catalog` (expériences, avis, favoris, créneaux, profils, carrousel) · `booking` (devis, achat, billets PDF, contrôle à l'entrée atomique) · `messaging` (conversations, pièces jointes, billets partagés, SSE) · `content` (immersif, événements, notifications, cartes à gratter, liste d'attente) · `artisan` (candidature, finances, retraits) · `admin` (revue de candidatures, utilisateurs, retraits, remboursements, événements, carrousel, coupons, audit).

## API (préfixe `/v1`)

| Domaine | Routes principales |
|---|---|
| Santé | `GET /health/live`, `GET /health/ready`, `GET /v1/meta` |
| Auth | `POST /auth/signup · login · google · refresh · logout · password/recover`, `GET /auth/oauth/{provider}`, `GET /auth/me` |
| Catalogue | `GET /experiences` (filtres : city, category, q, min_price, max_price, guide_id, sort, limit, offset), `GET/POST/PATCH/DELETE /experiences/{id}`, `GET /experiences/mine`, `GET/POST /experiences/{id}/reviews`, `GET /favorites`, `PUT/DELETE /favorites/{experience_id}`, `GET /artisans`, `GET /artisans/{id}/agenda · slots`, `GET/POST/PATCH/DELETE /slots`, `GET /carousel`, `GET /profiles/{id}`, `PATCH /profiles/me` |
| Achat | `POST /checkout/quote`, `POST /checkout/tickets` (mode `simulated` · `pending` · `cash`), `GET /bookings`, `GET /bookings/{id}`, `POST /bookings/{id}/cancel`, `GET /bookings/{id}/tickets · tickets.pdf`, `POST /bookings/{id}/tickets/email`, `GET /tickets`, `POST /tickets/validate`, `GET /artisan/bookings` |
| Paiement | `GET /payments/providers`, `POST /payments/initiate · verify`, `GET /payments/participant/{token}` (+ `/initiate`, `/verify`), `POST /payments/webhooks/{provider}` |
| Messagerie | `GET/POST /conversations`, `GET/POST /conversations/{id}/messages`, `POST …/read`, `POST …/stream-ticket`, `GET …/stream?ticket=` (SSE) |
| Contenu | `/immersive…`, `/immersive-comments/{id}…`, `/events…`, `/event-comments/{id}`, `/notifications…`, `/scratch-cards…`, `POST /waitlist` |
| Artisan | `GET/PUT /artisan/application`, `POST …/submit`, `GET …/messages`, `GET /artisan/finance · payouts · refunds`, `POST /artisan/payouts` |
| IA & voix | `POST /ai/griot`, `GET/DELETE /ai/history`, `POST /voice/token` |
| Fichiers | `POST /storage/{bucket}/upload · uploads`, `GET …/sign · object`, `DELETE …/object` |
| Admin | `/admin/stats · audit · applications · users · experiences · payouts · refunds · events · carousel · coupons · scratch-cards` |

La pagination utilise `?limit=&offset=`. Les routes d'écriture sensibles acceptent `Idempotency-Key`.

## Démarrer

```bash
cp .env.example .env        # puis renseigner les secrets (ne jamais commiter .env)
set -a && . ./.env && set +a
go run ./cmd/api            # AUTO_MIGRATE=true applique migrations/ au démarrage
go run ./cmd/api migrate    # ou à part, avant un déploiement
```

Générer des clés : `head -c32 /dev/urandom | base64` puis `ENCRYPTION_KEYS=k1:<base64>`.

**Avant le premier déploiement, appliquer sur Supabase** les migrations du dépôt (dont `20261219100000_fix_review_rating_trigger.sql`, qui répare le recalcul de la note des expériences) et vérifier que l'URL `DATABASE_URL` est celle du pooler.

## Tests

```bash
bash scripts/reset_test_env.sh                      # PostgreSQL local + schéma Supabase rejoué + données de test
export TEST_DATABASE_URL='postgres://postgres@/yonwa?host=/tmp/pg&port=5433'
go vet ./... && go test -race ./...                 # unitaires + intégration (règlement concurrent, montants, simulé)
python3 scripts/e2e_smoke.py                        # parcours complet contre un serveur lancé en local (voir .github/workflows/backend.yml)
```

Les dépendances sont **vendorisées** (`vendor/`) : le build est reproductible sans réseau (`go build -mod=vendor ./...`). Docker : `docker build -t yonwa-api backend` (image distroless, utilisateur non-root, `HEALTHCHECK` intégré).

## Déploiement

Un conteneur sans état : plusieurs instances derrière un équilibreur fonctionnent (limites de débit, idempotence, révocations et verrous de migration sont partagés via Postgres). Régler `TRUSTED_PROXIES` sur les CIDR de l'équilibreur, `RATE_LIMIT_BACKEND=layered`, `PAYMENT_SIMULATED_ENABLED=false`. Les webhooks KKiaPay pointent vers `https://<api>/v1/payments/webhooks/kkiapay` avec `KKIAPAY_WEBHOOK_SECRET`.

## Relation avec le reste du dépôt

- `api/` (Node) : première ébauche, **remplacée** par ce backend ; elle peut être archivée une fois l'app migrée.
- `supabase/functions` (`checkout_ticket`, `validate_ticket`, `reveal_scratch_card`…) : leurs règles sont portées ici (`booking`, `content`) ; elles peuvent être retirées après la bascule du mobile.
- **Mobile** : l'app parle encore directement à Supabase. La migration se fait écran par écran en remplaçant les appels `supabase.from(...)` par des appels HTTP vers `/v1` (mêmes formes de réponse) ; l'auth reste un jeton Supabase transmis en `Authorization: Bearer`. Une fois tout migré, on peut révoquer les droits `anon`/`authenticated` sur les tables et ne laisser que l'API (clé service) y accéder.

## Limites connues

- Les coordonnées de destination des retraits sont stockées en clair par la fonction SQL historique `request_artisan_payout` (à chiffrer lors d'une prochaine migration).
- Le flux SSE interroge la base toutes les 2 s : suffisant à l'échelle actuelle, à remplacer par LISTEN/NOTIFY ou Supabase Realtime si besoin.
- KKiaPay en production et Resend n'ont pas été testés contre les vrais services (aucun accès réseau/clé ici) : les adaptateurs sont couverts par la logique et les tests locaux du mode simulé.

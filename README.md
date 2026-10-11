# Yonwa

Yonwa rassemble une application Flutter, une application web React/TypeScript, un site vitrine, une console d’administration et un backend Supabase.

## Organisation du dépôt

- `mobile/` : application Flutter (Android, iOS, Web et desktop).
- `web/` : application React/TanStack Start en TypeScript.
- `landing/` : site vitrine.
- `admin/` : console d’administration web.
- `supabase/` : migrations et Edge Functions.

## Démarrer l’application mobile

Prérequis : Flutter 3.22+ et Dart 3.3+.

```powershell
cd mobile
Copy-Item config.example.json config.local.json
# Compléter les paramètres publics Supabase et Google dans config.local.json
flutter pub get
flutter run --dart-define-from-file=config.local.json
```

Construire Android, iOS ou Flutter Web depuis `mobile/` avec la même option `--dart-define-from-file=config.local.json`. Le package proposé est `com.yonwa.app`.

## Démarrer l’application web

Prérequis : Bun (version du projet) ou Node/npm.

```powershell
cd web
npm install
```

Configurer `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` et `VITE_KKIAPAY_PUBLIC_KEY`, puis lancer `npm run dev`. Pour générer le site : `npm run build`.

## Démarrer le site vitrine

```powershell
cd landing
bun install
bun run dev
```

## Fonctionnalités artisan

Tous les comptes commencent comme clients. Une candidature artisan se remplit en plusieurs étapes, conserve un brouillon reprenable, accepte des médias et une pièce d’identité privée, puis passe en révision. L’administration peut approuver, mettre en attente ou refuser le dossier avec un message qui apparaît dans le profil et les notifications. L’approbation active les droits de publication côté base de données.

Le profil artisan contient le solde, les demandes de retrait, l’historique des paiements/remboursements et les réservations à encaisser. Les demandes de reversement sont enregistrées et suivies par Yonwa. Les liens de paiement de réservation peuvent être ouverts depuis l’application ou le web.

## Supabase et sécurité

`supabase/migrations/` est la source de vérité du schéma. Les Edge Functions contiennent la logique nécessitant les secrets de serveur. Ne place jamais une clé de service Supabase ou une clé privée Kkiapay dans le code client, `.env` publié ou les paramètres Flutter. L’application admin utilise seulement une clé publique; les permissions sont vérifiées par RLS et par le rôle du profil.

Renseigner les secrets côté Supabase avant la mise en production, notamment les clés Kkiapay. Activer Google dans Supabase Auth et configurer les URL de redirection des environnements utilisés.

## CI mobile

Les workflows dans `.github/workflows/` construisent l’application mobile depuis `mobile/`. Les secrets de signature, Supabase et stockage des livrables doivent être configurés dans GitHub Actions.

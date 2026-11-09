# Yonwa — Waitlist

Application indépendante de préinscription, ajoutée au dépôt sans modifier les applications existantes.

## Stack
- React 19 + TypeScript + Vite
- Supabase (Postgres + Realtime)
- Supabase Edge Function pour les inscriptions et l'envoi des e-mails via Google SMTP

## Démarrage local
```bash
cd waitlist
cp .env.example .env
# Renseigner les variables Supabase dans .env
bun install
bun run dev
```

L'application est servie par défaut sur http://localhost:5174.

## Configuration Supabase
1. Appliquer la migration `supabase/migrations/20261108000100_create_waitlist.sql`.
2. Déployer la fonction : `supabase functions deploy waitlist-register`.
3. Définir les secrets de fonction :
   - `SUPABASE_URL`
   - `SUPABASE_SERVICE_ROLE_KEY`
   - `GOOGLE_SMTP_USER` : adresse Gmail d'expédition
   - `GOOGLE_SMTP_APP_PASSWORD` : mot de passe d'application Google (pas le mot de passe du compte)
   - `WAITLIST_FROM_NAME` (facultatif, défaut : Yonwa)
   - `WAITLIST_ALLOWED_ORIGIN` (facultatif, origine du site en production)
4. Configurer `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` et `VITE_WAITLIST_FUNCTION_URL` dans `waitlist/.env`.

Le frontend ne reçoit jamais la clé service_role ni les identifiants SMTP. La table privée contient les coordonnées; la table `waitlist_public` ne contient que le prénom, l'initiale du nom et la date, et alimente la liste publique en temps réel.

## Déploiement
Le dossier peut être déployé indépendamment sur Vercel ou Netlify avec `waitlist` comme répertoire racine et `bun run build` comme commande. Ajouter les trois variables Vite au projet d'hébergement.

## À personnaliser
La vidéo botanique fournie est déjà intégrée dans `public/hero.mp4.part1` et `public/hero.mp4.part2` (segments binaires assemblés côté navigateur pour préserver le fichier dans le dépôt). Le composant `BotanicalBackdrop` la joue en boucle, sans son, avec un voile clair pour conserver la lisibilité. Pour la remplacer, remplacez les deux segments par ceux de la nouvelle vidéo et conservez le mécanisme d'assemblage, ou ajoutez un fichier `hero.mp4` classique et adaptez la source du composant. La galerie est volontairement absente pour cette première version.

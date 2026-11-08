# Yonwa â€” Waitlist

Application indÃ©pendante de prÃ©inscription, ajoutÃ©e au dÃ©pÃ´t sans modifier les applications existantes.

## Stack
- React 19 + TypeScript + Vite
- Supabase (Postgres + Realtime)
- Supabase Edge Function pour les inscriptions et l'envoi des e-mails via Google SMTP

## DÃ©marrage local
```bash
cd waitlist
cp .env.example .env
# Renseigner les variables Supabase dans .env
bun install
bun run dev
``

L'application est servie par dÃ©faut sur http://localhost:5174.

## Configuration Supabase
1. Appliquer la migration `supabase/migrations/20261108000100_create_waitlist.sql`.
2. DÃ©ployer la fonction : `supabase functions deploy waitlist-register`.
3. DÃ©finir les secrets de fonction :
   - `SUPABASE_URL`
   - `SUPABASE_SERVICE_ROLE_KEY`
   - `GOOGLE_SMTP_USER` : adresse Gmail d'expÃ©dition
   - `GOOGLE_SMTP_APP_PASSWORD` : mot de passe d'application Google (pas le mot de passe du compte)
   - `WAITLIST_FROM_NAME` (facultatif, dÃ©faut : Yonwa)
   - `WAITLIST_ALLOWED_ORIGIN` (facultatif, origine du site en production)
4. Configurer `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` et `VITE_WAITLIST_FUNCTION_URL` dans `waitlist/.env`.

Le frontend ne reÃ§oit jamais la clÃ© service_role ni les identifiants SMTP. La table privÃ©e contient les coordonnÃ©es; la table `waitlist_public` ne contient que le prÃ©nom, l'initiale du nom et la date, et alimente la liste publique en temps rÃ©el.

## DÃ©ploiement
Le dossier peut Ãªtre dÃ©ployÃ© indÃ©pendamment sur Vercel ou Netlify avec `waitlist` comme rÃ©pertoire racine et `bun run build` comme commande. Ajouter les trois variables Vite au projet d'hÃ©bergement.

## Ã€ personnaliser
Le fond botanique est actuellement une illustration SVG animÃ©e trÃ¨s lÃ©gÃ¨re. Remplacer le composant `BotanicalBackdrop` dans `src/App.tsx` par la vidÃ©o finale (balise `video`, autoplay, muted, loop, playsInline) lorsque le fichier sera fourni. La galerie est volontairement absente pour cette premiÃ¨re version.


# Yonwa Web

Version web TypeScript de Yonwa, alignée sur l'application Flutter.

## Développement

```bash
bun install
copy .env.example .env.local
bun run dev
```

Renseigner `VITE_SUPABASE_URL` et `VITE_SUPABASE_ANON_KEY` dans `.env.local`. La clé service-role Supabase ne doit jamais être placée dans les variables `VITE_*`.

## Validation

```bash
bun run typecheck
bun run lint
bun run build
```

Les migrations du dossier parent `../supabase/migrations` doivent être appliquées au projet Supabase. La migration `20260920120000_web_parity_security.sql` sécurise les RPC utilisées par le web et ajoute la ville des événements.

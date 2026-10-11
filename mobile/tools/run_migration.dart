// Run: dart run tools/run_migration.dart
// Ce script utilise la clé service_role pour exécuter le SQL de migration
// via l'API REST de Supabase.

import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

Future<void> main() async {
  final envFile = File('.env');
  if (!await envFile.exists()) {
    print('❌ Fichier .env introuvable');
    exit(1);
  }

  final lines = await envFile.readAsLines();
  String? supabaseUrl;
  String? serviceRoleKey;

  for (final line in lines) {
    if (line.startsWith('SUPABASE_URL=')) {
      supabaseUrl = line.substring('SUPABASE_URL='.length).trim();
    } else if (line.startsWith('SUPABASE_SERVICE_ROLE=')) {
      serviceRoleKey = line.substring('SUPABASE_SERVICE_ROLE='.length).trim();
    }
  }

  if (supabaseUrl == null || serviceRoleKey == null) {
    print('❌ SUPABASE_URL ou SUPABASE_SERVICE_ROLE manquant dans .env');
    exit(1);
  }

  final headers = {
    'Content-Type': 'application/json',
    'apikey': serviceRoleKey,
    'Authorization': 'Bearer $serviceRoleKey',
  };

  print('🔌 Connexion à Supabase...');

  // Vérifier si la table profiles existe déjà
  final checkResponse = await http.get(
    Uri.parse('$supabaseUrl/rest/v1/profiles?limit=1'),
    headers: headers,
  );

  if (checkResponse.statusCode == 200) {
    print('✅ Les tables existent déjà sur Supabase');
    print('Aucune migration nécessaire.');
    exit(0);
  }

  print('📦 Tables non trouvées, exécution du SQL de migration...');

  // Le SQL de migration
  final sql = '''
create extension if not exists "uuid-ossp";

create table if not exists profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '',
  email text,
  avatar_url text,
  phone text,
  bio text,
  is_artisan boolean not null default false,
  created_at timestamptz default now()
);

alter table profiles enable row level security;
create policy if not exists "Profils visibles publiquement" on profiles for select using (true);
create policy if not exists "Un utilisateur modifie son propre profil" on profiles for update using (auth.uid() = id);
create policy if not exists "Un utilisateur insère son propre profil" on profiles for insert with check (auth.uid() = id);

create or replace function public.handle_new_user()
returns trigger as \\$\\$
begin
  insert into public.profiles (id, email, display_name)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data->>'display_name', split_part(new.email, '@', 1))
  );
  return new;
end;
\\$\\$ language plpgsql security definer;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create table if not exists experiences (
  id uuid primary key default uuid_generate_v4(),
  title text not null,
  tagline text,
  description text,
  city text not null,
  category text not null,
  guide_name text,
  guide_id uuid references profiles(id),
  images text[] not null default '{}',
  videos text[] not null default '{}',
  rating numeric(2,1) default 0,
  review_count integer default 0,
  duration text,
  group_size text,
  price_fcfa integer not null default 0,
  latitude double precision,
  longitude double precision,
  is_active boolean not null default true,
  created_at timestamptz default now()
);

alter table experiences enable row level security;
create policy if not exists "Lecture publique des expériences actives" on experiences for select using (is_active = true);
create policy if not exists "Un artisan crée ses propres expériences" on experiences for insert with check (auth.uid() = guide_id);
create policy if not exists "Un artisan modifie ses propres expériences" on experiences for update using (auth.uid() = guide_id);
create policy if not exists "Un artisan supprime ses propres expériences" on experiences for delete using (auth.uid() = guide_id);

create index if not exists idx_experiences_city on experiences(city);
create index if not exists idx_experiences_category on experiences(category);
create index if not exists idx_experiences_guide on experiences(guide_id);
create index if not exists idx_experiences_active on experiences(is_active);
''';

  // Utilisation de l'API SQL de Supabase (nécessite le service_role key)
  // On exécute via le endpoint /rest/v1/rpc/ avec une fonction pg_query
  final response = await http.post(
    Uri.parse('$supabaseUrl/rest/v1/rpc/'),
    headers: headers,
    body: jsonEncode({'query': sql}),
  );

  if (response.statusCode == 200) {
    print('✅ Migration exécutée avec succès !');
  } else {
    print('❌ Erreur: ${response.statusCode} ${response.body}');
    print('');
    print('⚠️  La migration n\'a pas pu être exécutée automatiquement.');
    print('');
    print('📋 Copie le contenu du fichier supabase/migrations/20260707151313_init_schema.sql');
    print('   et exécute-le dans l\'éditeur SQL de Supabase (SQL Editor → New Query).');
    exit(1);
  }
}

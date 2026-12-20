-- Correctif : la fonction de recalcul de la note utilisait des tables non qualifiées alors que
-- search_path est vide (durcissement de sécurité) -> « relation "reviews" does not exist » à chaque avis.
-- SECURITY DEFINER : le client qui note ne peut pas modifier `experiences` lui-même.
create or replace function public.update_experience_rating()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_experience uuid := coalesce(new.experience_id, old.experience_id);
  avg_rating numeric(2,1);
  total_reviews integer;
begin
  select coalesce(round(avg(rating)::numeric, 1), 0), count(*)
    into avg_rating, total_reviews
  from public.reviews
  where experience_id = v_experience;

  update public.experiences
  set rating = avg_rating, review_count = total_reviews
  where id = v_experience;

  return coalesce(new, old);
end;
$$;
revoke all on function public.update_experience_rating() from public, anon, authenticated;

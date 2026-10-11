create or replace function public.increment_immersive_content_view(p_content_id uuid)
returns integer
language sql
security definer
set search_path = ''
as $$
  update public.immersive_contents
  set view_count = view_count + 1,
      updated_at = now()
  where id = p_content_id
    and is_active = true
  returning view_count;
$$;

revoke all on function public.increment_immersive_content_view(uuid) from public;
grant execute on function public.increment_immersive_content_view(uuid) to anon, authenticated;

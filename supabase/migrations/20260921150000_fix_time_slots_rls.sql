-- Repare les policies de l'agenda apres une application manuelle partielle.
alter table public.time_slots enable row level security;

grant select on public.time_slots to anon;
grant select, insert, update, delete on public.time_slots to authenticated;

drop policy if exists "Public can view active time slots" on public.time_slots;
drop policy if exists "Artisans can view own time slots" on public.time_slots;
drop policy if exists "Artisans can create time slots" on public.time_slots;
drop policy if exists "Artisans can update own time slots" on public.time_slots;
drop policy if exists "Artisans can delete own time slots" on public.time_slots;

create policy "Public can view active time slots"
  on public.time_slots for select
  using (is_active = true);

create policy "Artisans can view own time slots"
  on public.time_slots for select
  to authenticated
  using (auth.uid() = artisan_id);

create policy "Artisans can create time slots"
  on public.time_slots for insert
  to authenticated
  with check (auth.uid() = artisan_id);

create policy "Artisans can update own time slots"
  on public.time_slots for update
  to authenticated
  using (auth.uid() = artisan_id)
  with check (auth.uid() = artisan_id);

create policy "Artisans can delete own time slots"
  on public.time_slots for delete
  to authenticated
  using (auth.uid() = artisan_id);

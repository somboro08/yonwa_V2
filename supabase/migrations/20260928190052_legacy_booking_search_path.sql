-- The legacy 13-argument overload is no longer callable by client roles, but
-- keep its search_path fixed so it cannot become unsafe if permissions change.
ALTER FUNCTION public.create_booking(
  uuid, text, uuid, text, text, timestamptz, integer,
  text, integer, text, text, text, text
) SET search_path = '';

-- Données de test locales (jamais appliquées en production).
insert into auth.users(id,email,raw_user_meta_data) values
 ('11111111-1111-1111-1111-111111111111','guide@test.bj','{"display_name":"Guide Test"}'),
 ('22222222-2222-2222-2222-222222222222','client@test.bj','{"display_name":"Client Test"}'),
 ('33333333-3333-3333-3333-333333333333','admin@test.bj','{"display_name":"Admin Test"}') on conflict do nothing;
insert into public.profiles(id,email,display_name) values
 ('11111111-1111-1111-1111-111111111111','guide@test.bj','Guide Test'),
 ('22222222-2222-2222-2222-222222222222','client@test.bj','Client Test'),
 ('33333333-3333-3333-3333-333333333333','admin@test.bj','Admin Test') on conflict do nothing;
update public.profiles set is_artisan=true where id='11111111-1111-1111-1111-111111111111';
update public.profiles set is_admin=true where id='33333333-3333-3333-3333-333333333333';
insert into public.experiences(id,title,tagline,description,city,category,guide_name,guide_id,images,price_fcfa,is_active)
 values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','Visite Ouidah','Route des esclaves','desc','Ouidah','culture','Guide Test','11111111-1111-1111-1111-111111111111','{https://x.y/a.jpg}',10000,true) on conflict do nothing;
insert into public.coupons(code,discount_type,discount_value,max_uses,current_uses) values ('PROMO10','PERCENT',10,5,0) on conflict do nothing;

create or replace function yonwa_notify_message_insert()
returns trigger language plpgsql as $$
begin
  perform pg_notify('yonwa_message_events',json_build_object('conversation_id',new.conversation_id,'message_id',new.id)::text);
  return new;
end;
$$;
drop trigger if exists yonwa_message_insert_notify on messages;
create trigger yonwa_message_insert_notify after insert on messages for each row execute function yonwa_notify_message_insert();

create or replace function yonwa_notify_user_notification()
returns trigger language plpgsql as $$
begin
  perform pg_notify('yonwa_notification_events',json_build_object('user_id',new.user_id,'notification_id',new.id)::text);
  return new;
end;
$$;
drop trigger if exists yonwa_notification_insert_notify on notifications;
create trigger yonwa_notification_insert_notify after insert on notifications for each row execute function yonwa_notify_user_notification();

create or replace function yonwa_update_experience_review_score()
returns trigger language plpgsql as $$
declare target uuid := coalesce(new.experience_id,old.experience_id);
begin
  update experiences set rating=coalesce((select round(avg(rating)::numeric,1) from reviews where experience_id=target),0),review_count=(select count(*) from reviews where experience_id=target) where id=target;
  if tg_op='DELETE' then return old; else return new; end if;
end;
$$;
drop trigger if exists yonwa_review_score_update on reviews;
create trigger yonwa_review_score_update after insert or update or delete on reviews for each row execute function yonwa_update_experience_review_score();

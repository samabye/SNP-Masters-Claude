-- SNP Masters V15 : socle Supabase (étape 2). À tester sur un projet vierge.
create table members(id uuid primary key default gen_random_uuid(),auth_user_id uuid unique references auth.users on delete set null,display_name text not null,birth_year int,role text not null default 'rameur' check(role in('rameur','coach','admin')),active bool not null default true);
create table training_sessions(id uuid primary key default gen_random_uuid(),day date not null,start_time time,title text not null,kind text,state text not null default 'brouillon' check(state in('brouillon','publie','annule')));
create table training_attendance(session_id uuid references training_sessions on delete cascade,member_id uuid references members,answer text not null check(answer in('present','absent','incertain')),updated_at timestamptz default now(),primary key(session_id,member_id));
create schema if not exists private;
create function private.me() returns uuid language sql stable security definer set search_path='' as $$select id from public.members where auth_user_id=auth.uid() and active$$;
create function private.is_coach() returns bool language sql stable security definer set search_path='' as $$select exists(select 1 from public.members where auth_user_id=auth.uid() and active and role in('coach','admin'))$$;
alter table members enable row level security;alter table training_sessions enable row level security;alter table training_attendance enable row level security;
revoke all on members,training_sessions,training_attendance from anon,authenticated;
grant select on members(id,display_name),training_sessions to authenticated;grant select on training_attendance to authenticated;
create policy m_read on members for select to authenticated using(private.me() is not null);
create policy s_read on training_sessions for select to authenticated using(private.me() is not null and (state='publie' or private.is_coach()));
create policy a_read on training_attendance for select to authenticated using(member_id=private.me() or private.is_coach());
-- Écriture uniquement via cette fonction (le client ne choisit jamais le membre).
create function public.set_reply(p_session uuid,p_answer text) returns void language plpgsql security definer set search_path='' as $$
begin
 if private.me() is null then raise exception 'Compte non autorisé'; end if;
 if p_answer is null then delete from public.training_attendance where session_id=p_session and member_id=private.me();
 else insert into public.training_attendance(session_id,member_id,answer) values(p_session,private.me(),p_answer)
  on conflict(session_id,member_id) do update set answer=excluded.answer,updated_at=now(); end if;
end$$;
revoke execute on function public.set_reply from public,anon;grant execute on function public.set_reply to authenticated;
-- À ajouter ensuite : clôture jeudi 22 h Europe/Paris, saisons, équipages, compétitions.

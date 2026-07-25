-- =============================================================
-- 1) Unique usernames for every profile
-- =============================================================
alter table public.user_profiles add column if not exists username text;

-- Slugify a display name and append a counter until it is unique.
create or replace function public.generate_username(p_name text)
returns text
language plpgsql
as $$
declare
  base text;
  candidate text;
  n int := 1;
begin
  base := lower(regexp_replace(
    coalesce(nullif(trim(p_name), ''), 'user'), '[^a-zA-Z0-9]+', '-', 'g'));
  base := trim(both '-' from base);
  if base = '' then
    base := 'user';
  end if;
  base := left(base, 24);
  candidate := base;
  while exists (
    select 1 from public.user_profiles where lower(username) = candidate
  ) loop
    n := n + 1;
    candidate := base || '-' || n;
  end loop;
  return candidate;
end;
$$;

-- Backfill row by row so each generated name sees the previous one.
do $$
declare r record;
begin
  for r in select id, name from public.user_profiles where username is null loop
    update public.user_profiles
      set username = public.generate_username(r.name)
      where id = r.id;
  end loop;
end $$;

-- Auto-assign when the client does not supply one.
create or replace function public.set_username_if_null()
returns trigger language plpgsql as $$
begin
  if new.username is null or trim(new.username) = '' then
    new.username := public.generate_username(new.name);
  end if;
  new.username := lower(trim(new.username));
  return new;
end;
$$;

drop trigger if exists trg_set_username on public.user_profiles;
create trigger trg_set_username
  before insert or update on public.user_profiles
  for each row execute function public.set_username_if_null();

alter table public.user_profiles alter column username set not null;

create unique index if not exists user_profiles_username_key
  on public.user_profiles (lower(username));

-- =============================================================
-- 2) Track who initiated a connection so each side sees the
--    requests that are actually theirs to act on.
-- =============================================================
alter table public.doctor_patient_connections
  add column if not exists initiated_by text not null default 'patient';

alter table public.doctor_patient_connections
  drop constraint if exists doctor_patient_connections_initiated_by_check;

alter table public.doctor_patient_connections
  add constraint doctor_patient_connections_initiated_by_check
  check (initiated_by in ('patient', 'doctor'));

-- Doctors may now create a request, but only as themselves.
create policy "Doctors request connections to patients"
  on public.doctor_patient_connections for insert
  with check (
    auth.uid()::text = doctor_id
    and initiated_by = 'doctor'
  );

-- =============================================================
-- 3) Exact-username patient lookup for doctors.
--    SECURITY DEFINER so it can see profiles RLS would hide, but it
--    only ever returns a single exact match and only to a caller
--    whose own profile is a doctor. No partial matching, no listing,
--    so patients cannot be enumerated.
-- =============================================================
create or replace function public.find_patient_by_username(p_username text)
returns table (id text, name text, username text)
language sql
security definer
set search_path = public
as $$
  select p.id, p.name, p.username
  from public.user_profiles p
  where lower(p.username) = lower(trim(p_username))
    and p.role = 'patient'
    and exists (
      select 1 from public.user_profiles d
      where d.id = auth.uid()::text and d.role = 'doctor'
    )
  limit 1;
$$;

revoke all on function public.find_patient_by_username(text) from public, anon;
grant execute on function public.find_patient_by_username(text) to authenticated;

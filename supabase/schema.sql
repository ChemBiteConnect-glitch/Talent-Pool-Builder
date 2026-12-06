-- Smile Talent Pool Builder: Supabase schema
-- Documents are stored as JSONB (the app's own record shape) with generated columns for querying.
-- Only signed-in users whose email is listed in tp_team can read or write anything.

create table if not exists public.tp_team (
  email text primary key check (email = lower(email)),
  added_at timestamptz not null default now()
);

create table if not exists public.tp_company (
  id text primary key default 'company',
  data jsonb not null default '{}'::jsonb,
  name text generated always as (data->>'name') stored,
  updated_at timestamptz not null default now()
);

create table if not exists public.tp_roles (
  id text primary key,
  data jsonb not null,
  title text generated always as (data->>'title') stored,
  status text generated always as (data->>'status') stored,
  updated_at timestamptz not null default now()
);

create table if not exists public.tp_candidates (
  id text primary key,
  data jsonb not null,
  name text generated always as (data->>'name') stored,
  email text generated always as (lower(nullif(data->>'email', ''))) stored,
  location text generated always as (data->>'location') stored,
  designation text generated always as (data->>'designation') stored,
  updated_at timestamptz not null default now()
);
create index if not exists tp_candidates_email_idx on public.tp_candidates (email);

-- One row per candidate-role pipeline entry, for reporting in SQL.
create or replace view public.tp_applications with (security_invoker = true) as
select c.id as candidate_id, c.name as candidate_name, a.key as role_id, r.title as role_title,
       a.value->>'stage' as stage, a.value->>'nextFollow' as next_follow_up,
       a.value->>'nextAction' as next_action, a.value->>'lastContact' as last_contact
from public.tp_candidates c
cross join lateral jsonb_each(coalesce(c.data->'apps', '{}'::jsonb)) a
left join public.tp_roles r on r.id = a.key;

create or replace function public.tp_touch() returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end $$;
drop trigger if exists tp_company_touch on public.tp_company;
create trigger tp_company_touch before update on public.tp_company for each row execute function public.tp_touch();
drop trigger if exists tp_roles_touch on public.tp_roles;
create trigger tp_roles_touch before update on public.tp_roles for each row execute function public.tp_touch();
drop trigger if exists tp_candidates_touch on public.tp_candidates;
create trigger tp_candidates_touch before update on public.tp_candidates for each row execute function public.tp_touch();

create or replace function public.tp_is_member() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.tp_team where email = lower(coalesce(auth.jwt()->>'email', '')))
$$;
revoke all on function public.tp_is_member() from public, anon;
grant execute on function public.tp_is_member() to authenticated;

alter table public.tp_team enable row level security;
alter table public.tp_company enable row level security;
alter table public.tp_roles enable row level security;
alter table public.tp_candidates enable row level security;

drop policy if exists tp_team_self on public.tp_team;
create policy tp_team_self on public.tp_team for select to authenticated
  using (email = lower(coalesce(auth.jwt()->>'email', '')));

drop policy if exists tp_company_team on public.tp_company;
create policy tp_company_team on public.tp_company for all to authenticated
  using (public.tp_is_member()) with check (public.tp_is_member());
drop policy if exists tp_roles_team on public.tp_roles;
create policy tp_roles_team on public.tp_roles for all to authenticated
  using (public.tp_is_member()) with check (public.tp_is_member());
drop policy if exists tp_candidates_team on public.tp_candidates;
create policy tp_candidates_team on public.tp_candidates for all to authenticated
  using (public.tp_is_member()) with check (public.tp_is_member());

revoke all on public.tp_team, public.tp_company, public.tp_roles, public.tp_candidates, public.tp_applications from anon;
grant select on public.tp_team to authenticated;
grant select, insert, update, delete on public.tp_company, public.tp_roles, public.tp_candidates to authenticated;
grant select on public.tp_applications to authenticated;

-- Live updates between recruiters
do $$ begin
  begin alter publication supabase_realtime add table public.tp_company; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.tp_roles; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.tp_candidates; exception when duplicate_object then null; end;
end $$;

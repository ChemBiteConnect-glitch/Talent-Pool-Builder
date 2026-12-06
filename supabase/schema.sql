-- Talent Pool: Supabase schema
-- Documents are stored as JSONB (the app's own record shape) with generated columns for querying.
-- OPEN ACCESS: there is no sign-in. Anyone with the page address (and the public publishable key)
-- can read, change and delete every record. Do not store real candidate data unless that is acceptable.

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
  recruiter text generated always as (data->>'recruiter') stored,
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
drop view if exists public.tp_applications;
create view public.tp_applications with (security_invoker = true) as
select c.id as candidate_id, c.name as candidate_name, a.key as role_id, r.title as role_title, r.recruiter,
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

alter table public.tp_company enable row level security;
alter table public.tp_roles enable row level security;
alter table public.tp_candidates enable row level security;

drop policy if exists tp_company_open on public.tp_company;
create policy tp_company_open on public.tp_company for all to anon, authenticated using (true) with check (true);
drop policy if exists tp_roles_open on public.tp_roles;
create policy tp_roles_open on public.tp_roles for all to anon, authenticated using (true) with check (true);
drop policy if exists tp_candidates_open on public.tp_candidates;
create policy tp_candidates_open on public.tp_candidates for all to anon, authenticated using (true) with check (true);

grant select, insert, update, delete on public.tp_company, public.tp_roles, public.tp_candidates to anon, authenticated;
grant select on public.tp_applications to anon, authenticated;

-- Live updates between recruiters
do $$ begin
  begin alter publication supabase_realtime add table public.tp_company; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.tp_roles; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.tp_candidates; exception when duplicate_object then null; end;
end $$;

-- Resume files: private bucket "resumes", one folder per candidate id.
-- The app opens files through short-lived signed links. OPEN ACCESS like the tables above (no sign-in).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('resumes', 'resumes', false, 10485760, array[
  'application/pdf',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'application/msword',
  'text/plain'
])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists tp_resumes_read on storage.objects;
create policy tp_resumes_read on storage.objects for select to anon, authenticated using (bucket_id = 'resumes');
drop policy if exists tp_resumes_insert on storage.objects;
create policy tp_resumes_insert on storage.objects for insert to anon, authenticated with check (bucket_id = 'resumes');
drop policy if exists tp_resumes_update on storage.objects;
create policy tp_resumes_update on storage.objects for update to anon, authenticated using (bucket_id = 'resumes') with check (bucket_id = 'resumes');
drop policy if exists tp_resumes_delete on storage.objects;
create policy tp_resumes_delete on storage.objects for delete to anon, authenticated using (bucket_id = 'resumes');

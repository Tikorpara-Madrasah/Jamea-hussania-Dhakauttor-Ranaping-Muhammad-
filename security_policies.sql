-- Run AFTER the initial 9-table schema has been created.
-- These policies intentionally deny private academic records to the public.

create or replace function public.is_madrasa_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles p
    where p.user_id = auth.uid()
      and p.role in ('super_admin', 'muhtamim', 'nazem')
  );
$$;

-- Automatically create a pending profile for each new authenticated user.
create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (user_id, full_name, role)
  values (new.id, coalesce(new.raw_user_meta_data->>'full_name', ''), 'pending')
  on conflict (user_id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created_profile on auth.users;
create trigger on_auth_user_created_profile
after insert on auth.users
for each row execute procedure public.handle_new_auth_user();

-- Departments are public read-only.
drop policy if exists departments_public_read on public.departments;
create policy departments_public_read on public.departments
for select to anon, authenticated using (true);
drop policy if exists departments_admin_write on public.departments;
create policy departments_admin_write on public.departments
for all to authenticated using (public.is_madrasa_admin())
with check (public.is_madrasa_admin());

-- Profiles: users can see their own profile; madrasa admins can manage all.
drop policy if exists profiles_self_or_admin_read on public.profiles;
create policy profiles_self_or_admin_read on public.profiles
for select to authenticated
using (user_id = auth.uid() or public.is_madrasa_admin());
drop policy if exists profiles_admin_write on public.profiles;
create policy profiles_admin_write on public.profiles
for all to authenticated
using (public.is_madrasa_admin())
with check (public.is_madrasa_admin());

-- Public may submit an admission application; only admins can read/manage it.
drop policy if exists admissions_public_submit on public.admissions;
create policy admissions_public_submit on public.admissions
for insert to anon, authenticated with check (status = 'pending');
drop policy if exists admissions_admin_read on public.admissions;
create policy admissions_admin_read on public.admissions
for select to authenticated using (public.is_madrasa_admin());
drop policy if exists admissions_admin_update on public.admissions;
create policy admissions_admin_update on public.admissions
for update to authenticated using (public.is_madrasa_admin())
with check (public.is_madrasa_admin());
drop policy if exists admissions_admin_delete on public.admissions;
create policy admissions_admin_delete on public.admissions
for delete to authenticated using (public.is_madrasa_admin());

-- Notices: published notices are public; draft/edit operations are admin-only.
drop policy if exists notices_public_read on public.notices;
create policy notices_public_read on public.notices
for select to anon, authenticated
using (status = 'published' and (publish_at is null or publish_at <= now())
       or public.is_madrasa_admin());
drop policy if exists notices_admin_write on public.notices;
create policy notices_admin_write on public.notices
for all to authenticated using (public.is_madrasa_admin())
with check (public.is_madrasa_admin());

-- Private academic/identity tables: admin-only for this first release.
-- Student/guardian self-service permissions can be added after account linking.
 do $$ declare t text; begin
   foreach t in array array['students','teachers','attendance','exams','results'] loop
     execute format('drop policy if exists %I on public.%I', t || '_admin_all', t);
     execute format('create policy %I on public.%I for all to authenticated using (public.is_madrasa_admin()) with check (public.is_madrasa_admin())', t || '_admin_all', t);
   end loop;
 end $$;

-- Explicitly ensure RLS remains enabled.
alter table public.departments enable row level security;
alter table public.profiles enable row level security;
alter table public.students enable row level security;
alter table public.teachers enable row level security;
alter table public.admissions enable row level security;
alter table public.attendance enable row level security;
alter table public.exams enable row level security;
alter table public.results enable row level security;
alter table public.notices enable row level security;

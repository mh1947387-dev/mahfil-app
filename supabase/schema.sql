-- =====================================================================
-- Mahfil app: Supabase database setup
-- Run this whole file once in Supabase Dashboard -> SQL Editor -> New query.
-- It is safe to re-run: it drops and recreates policies/triggers.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. Tables
-- ---------------------------------------------------------------------

-- Users (design doc section 4). Each row mirrors a Supabase auth user.
create table if not exists public.users (
  id             uuid primary key references auth.users (id) on delete cascade,
  email          text not null,
  name           text not null default '',
  role           text not null default 'user' check (role in ('user', 'admin')),
  email_verified boolean not null default false,
  blocked        boolean not null default false,   -- admin "block" (doc section 6, Users tab)
  created_at     timestamptz not null default now()
);

-- Districts: Bangladesh's 64 zilas, filled once below.
create table if not exists public.districts (
  id   smallint primary key,
  name text not null unique
);

-- Mahfils
create table if not exists public.mahfils (
  id          uuid primary key default gen_random_uuid(),
  created_by  uuid not null references public.users (id) on delete cascade,
  district_id smallint not null references public.districts (id),
  title       text not null check (char_length(trim(title)) between 1 and 200),
  place_name  text not null check (char_length(trim(place_name)) between 1 and 200),
  latitude    double precision not null check (latitude between -90 and 90),
  longitude   double precision not null check (longitude between -180 and 180),
  mahfil_date date not null,
  start_time  time not null,
  banner_url  text,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create index if not exists mahfils_date_idx     on public.mahfils (mahfil_date);
create index if not exists mahfils_district_idx on public.mahfils (district_id);
create index if not exists mahfils_creator_idx  on public.mahfils (created_by);

-- ---------------------------------------------------------------------
-- 2. Helper functions
-- ---------------------------------------------------------------------

-- Is the logged-in user an (unblocked) admin?
create or replace function public.is_admin()
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.users
    where id = auth.uid() and role = 'admin' and not blocked
  );
$$;

-- Is the logged-in user allowed to add/edit (verified email, not blocked)?
create or replace function public.is_active_user()
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.users
    where id = auth.uid() and email_verified and not blocked
  );
$$;

-- ---------------------------------------------------------------------
-- 3. Keep public.users in sync with Supabase Auth
-- ---------------------------------------------------------------------

create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql security definer
set search_path = public
as $$
begin
  insert into public.users (id, email, name, email_verified)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data ->> 'name', ''),
    new.email_confirmed_at is not null
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_auth_user();

create or replace function public.handle_updated_auth_user()
returns trigger
language plpgsql security definer
set search_path = public
as $$
begin
  update public.users
     set email = new.email,
         email_verified = new.email_confirmed_at is not null
   where id = new.id;
  return new;
end;
$$;

drop trigger if exists on_auth_user_updated on auth.users;
create trigger on_auth_user_updated
  after update of email, email_confirmed_at on auth.users
  for each row execute function public.handle_updated_auth_user();

-- Ordinary users may change only their own name. Role, block status,
-- email and verification can only be changed by an admin (or by the
-- auth triggers above / the SQL editor, where auth.uid() is null).
create or replace function public.guard_user_update()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if auth.uid() is not null and not public.is_admin() then
    if new.role is distinct from old.role
       or new.blocked is distinct from old.blocked
       or new.email is distinct from old.email
       or new.email_verified is distinct from old.email_verified
       or new.id is distinct from old.id then
      raise exception 'Only an admin can change this field';
    end if;
  end if;
  -- An admin cannot block or demote themselves (avoids locking everyone out).
  if auth.uid() is not null and new.id = auth.uid()
     and (new.blocked or new.role <> 'admin') and old.role = 'admin' then
    raise exception 'Admins cannot block or demote themselves';
  end if;
  return new;
end;
$$;

drop trigger if exists guard_user_update on public.users;
create trigger guard_user_update
  before update on public.users
  for each row execute function public.guard_user_update();

-- ---------------------------------------------------------------------
-- 4. Mahfil edit rule (design doc section 5)
--    The owner may change only date, time and banner.
--    An admin may change every field.
-- ---------------------------------------------------------------------

create or replace function public.guard_mahfil_update()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at := now();
  if auth.uid() is not null and not public.is_admin() then
    if new.created_by  is distinct from old.created_by
       or new.district_id is distinct from old.district_id
       or new.title       is distinct from old.title
       or new.place_name  is distinct from old.place_name
       or new.latitude    is distinct from old.latitude
       or new.longitude   is distinct from old.longitude
       or new.created_at  is distinct from old.created_at then
      raise exception 'You can only change the date, time and banner of your mahfil';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists guard_mahfil_update on public.mahfils;
create trigger guard_mahfil_update
  before update on public.mahfils
  for each row execute function public.guard_mahfil_update();

-- ---------------------------------------------------------------------
-- 5. Row-level security
-- ---------------------------------------------------------------------

alter table public.users     enable row level security;
alter table public.districts enable row level security;
alter table public.mahfils   enable row level security;

-- users
drop policy if exists users_select on public.users;
create policy users_select on public.users
  for select to authenticated
  using (id = auth.uid() or public.is_admin());

drop policy if exists users_update on public.users;
create policy users_update on public.users
  for update to authenticated
  using (id = auth.uid() or public.is_admin())
  with check (id = auth.uid() or public.is_admin());
-- (no insert/delete policy: rows are created by the auth trigger only)

-- districts: everyone can read
drop policy if exists districts_select on public.districts;
create policy districts_select on public.districts
  for select to anon, authenticated
  using (true);

-- mahfils: everyone (even without login) can read
drop policy if exists mahfils_select on public.mahfils;
create policy mahfils_select on public.mahfils
  for select to anon, authenticated
  using (true);

-- logged-in, verified, unblocked users can add, always as themselves
drop policy if exists mahfils_insert on public.mahfils;
create policy mahfils_insert on public.mahfils
  for insert to authenticated
  with check (created_by = auth.uid() and public.is_active_user());

-- edit: only the creator or an admin
drop policy if exists mahfils_update on public.mahfils;
create policy mahfils_update on public.mahfils
  for update to authenticated
  using ((created_by = auth.uid() and public.is_active_user()) or public.is_admin())
  with check ((created_by = auth.uid() and public.is_active_user()) or public.is_admin());

-- delete: admin only
drop policy if exists mahfils_delete on public.mahfils;
create policy mahfils_delete on public.mahfils
  for delete to authenticated
  using (public.is_admin());

-- ---------------------------------------------------------------------
-- 6. Banner image storage
--    Files live at banners/<user id>/<file name>. Public read.
-- ---------------------------------------------------------------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('banners', 'banners', true, 5242880,
        array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

drop policy if exists banners_insert on storage.objects;
create policy banners_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'banners'
    and (storage.foldername(name))[1] = auth.uid()::text
    and public.is_active_user()
  );

drop policy if exists banners_select on storage.objects;
create policy banners_select on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'banners');

drop policy if exists banners_delete on storage.objects;
create policy banners_delete on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'banners'
    and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin())
  );

-- ---------------------------------------------------------------------
-- 7. The 64 districts of Bangladesh (by division)
-- ---------------------------------------------------------------------

insert into public.districts (id, name) values
  -- Dhaka division
  (1, 'ঢাকা'), (2, 'গাজীপুর'), (3, 'নারায়ণগঞ্জ'), (4, 'নরসিংদী'),
  (5, 'মানিকগঞ্জ'), (6, 'মুন্সীগঞ্জ'), (7, 'টাঙ্গাইল'), (8, 'কিশোরগঞ্জ'),
  (9, 'ফরিদপুর'), (10, 'গোপালগঞ্জ'), (11, 'মাদারীপুর'), (12, 'রাজবাড়ী'),
  (13, 'শরীয়তপুর'),
  -- Chattogram division
  (14, 'চট্টগ্রাম'), (15, 'কক্সবাজার'), (16, 'কুমিল্লা'), (17, 'ব্রাহ্মণবাড়িয়া'),
  (18, 'চাঁদপুর'), (19, 'ফেনী'), (20, 'নোয়াখালী'), (21, 'লক্ষ্মীপুর'),
  (22, 'খাগড়াছড়ি'), (23, 'রাঙ্গামাটি'), (24, 'বান্দরবান'),
  -- Rajshahi division
  (25, 'রাজশাহী'), (26, 'বগুড়া'), (27, 'জয়পুরহাট'), (28, 'নওগাঁ'),
  (29, 'নাটোর'), (30, 'চাঁপাইনবাবগঞ্জ'), (31, 'পাবনা'), (32, 'সিরাজগঞ্জ'),
  -- Khulna division
  (33, 'খুলনা'), (34, 'বাগেরহাট'), (35, 'সাতক্ষীরা'), (36, 'যশোর'),
  (37, 'ঝিনাইদহ'), (38, 'মাগুরা'), (39, 'নড়াইল'), (40, 'কুষ্টিয়া'),
  (41, 'চুয়াডাঙ্গা'), (42, 'মেহেরপুর'),
  -- Barishal division
  (43, 'বরিশাল'), (44, 'ভোলা'), (45, 'ঝালকাঠি'), (46, 'পটুয়াখালী'),
  (47, 'পিরোজপুর'), (48, 'বরগুনা'),
  -- Sylhet division
  (49, 'সিলেট'), (50, 'মৌলভীবাজার'), (51, 'হবিগঞ্জ'), (52, 'সুনামগঞ্জ'),
  -- Rangpur division
  (53, 'রংপুর'), (54, 'দিনাজপুর'), (55, 'গাইবান্ধা'), (56, 'কুড়িগ্রাম'),
  (57, 'লালমনিরহাট'), (58, 'নীলফামারী'), (59, 'পঞ্চগড়'), (60, 'ঠাকুরগাঁও'),
  -- Mymensingh division
  (61, 'ময়মনসিংহ'), (62, 'জামালপুর'), (63, 'নেত্রকোনা'), (64, 'শেরপুর')
on conflict (id) do nothing;

-- ---------------------------------------------------------------------
-- 8. Make yourself admin (run AFTER you sign up in the app and verify email)
-- ---------------------------------------------------------------------
-- update public.users set role = 'admin' where email = 'your-email@example.com';

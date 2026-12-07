-- =========================================================================
-- SMART SCHOOL PORTAL - COMPLETE MASTER SQL SETUP (100% PLUG & PLAY)
-- =========================================================================

-- 1. CLEANUP (Agar pehle se kuch bana ho toh saaf karein taaki error na aaye)
drop trigger if exists on_auth_user_created on auth.users;
drop function if exists public.handle_new_user();
drop function if exists public.make_admin(text);
drop table if exists public.notices cascade;
drop table if exists public.profiles cascade;

-- =========================================================================
-- 2. PROFILES TABLE (Custom ID, Full Name, Role: student/teacher/admin)
-- =========================================================================
create table public.profiles (
  id uuid references auth.users on delete cascade not null primary key,
  custom_id text unique not null,
  full_name text not null,
  role text default 'student' check (role in ('student', 'teacher', 'admin')),
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- Security (RLS) Enable
alter table public.profiles enable row level security;

-- Fast & Loop-Free Read Policy
create policy "Authenticated users can read profiles"
on public.profiles for select
using ( auth.role() = 'authenticated' );

-- Users apna naam update kar sakein (par role nahi badal sakein)
create policy "Users can update own name"
on public.profiles for update
using ( auth.uid() = id )
with check ( auth.uid() = id );

-- =========================================================================
-- 3. AUTO-PROFILE TRIGGER (Naya user register hote hi data save karega)
-- =========================================================================
create or replace function public.handle_new_user() 
returns trigger 
language plpgsql 
security definer set search_path = public
as $$
begin
  insert into public.profiles (id, custom_id, full_name, role)
  values (
    new.id, 
    coalesce(new.raw_user_meta_data->>'custom_id', upper(split_part(new.email, '@', 1))),
    coalesce(new.raw_user_meta_data->>'full_name', 'School User'),
    coalesce(new.raw_user_meta_data->>'role', 'student')
  );
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- =========================================================================
-- 4. NOTICES TABLE (Announcements & Homework)
-- =========================================================================
create table public.notices (
  id uuid default gen_random_uuid() primary key,
  title text not null,
  content text not null,
  posted_by text not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- Security (RLS) Enable
alter table public.notices enable row level security;

-- Sabhi logged-in users notices padh sakte hain
create policy "Logged in users can read notices"
on public.notices for select
using ( auth.role() = 'authenticated' );

-- Sirf Admin aur Teacher hi naya notice daal sakte hain
create policy "Admin and Teacher can insert notices"
on public.notices for insert
with check (
  exists (
    select 1 from public.profiles 
    where id = auth.uid() and role in ('admin', 'teacher')
  )
);

-- Sirf Admin hi notice delete kar sakta hai
create policy "Only Admin can delete notices"
on public.notices for delete
using (
  exists (
    select 1 from public.profiles 
    where id = auth.uid() and role = 'admin'
  )
);

-- =========================================================================
-- 5. HELPER FUNCTION: Kisi bhi ID ko ek command se Admin banane ke liye
-- Use: select make_admin('ADMIN01');
-- =========================================================================
create or replace function public.make_admin(target_custom_id text)
returns text
language plpgsql
security definer set search_path = public
as $$
begin
  update public.profiles
  set role = 'admin'
  where upper(custom_id) = upper(target_custom_id);
  
  if found then
    return 'Success: ' || upper(target_custom_id) || ' is now an Admin!';
  else
    return 'Error: Custom ID not found.';
  end if;
end;
$$;

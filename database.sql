-- 1. PROFILES TABLE (Roles: student, teacher, admin)
create table public.profiles (
  id uuid references auth.users on delete cascade not null primary key,
  custom_id text unique not null,
  full_name text not null,
  role text default 'student' check (role in ('student', 'teacher', 'admin')),
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.profiles enable row level security;

-- Policies for Profiles
create policy "Users can view own profile" on public.profiles
  for select using (auth.uid() = id);

create policy "Admins can view all profiles" on public.profiles
  for select using (
    exists (select 1 from public.profiles where id = auth.uid() and role = 'admin')
  );

-- Auto-create profile trigger
create or replace function public.handle_new_user() 
returns trigger as $$
begin
  insert into public.profiles (id, custom_id, full_name, role)
  values (
    new.id, 
    new.raw_user_meta_data->>'custom_id',
    coalesce(new.raw_user_meta_data->>'full_name', 'User'),
    coalesce(new.raw_user_meta_data->>'role', 'student')
  );
  return new;
end;
$$ language plpgsql security definer;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- 2. NOTICES TABLE (School Announcements)
create table public.notices (
  id uuid default gen_random_uuid() primary key,
  title text not null,
  content text not null,
  posted_by text not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.notices enable row level security;

-- Sabhi logged-in users notices padh sakte hain
create policy "Logged in users can read notices" on public.notices
  for select using (auth.role() = 'authenticated');

-- Sirf Admin aur Teacher hi notice daal sakte hain
create policy "Admin and Teacher can insert notices" on public.notices
  for insert with check (
    exists (select 1 from public.profiles where id = auth.uid() and role in ('admin', 'teacher'))
  );

-- Sirf Admin hi notice delete kar sakta hai
create policy "Only Admin can delete notices" on public.notices
  for delete using (
    exists (select 1 from public.profiles where id = auth.uid() and role = 'admin')
  );

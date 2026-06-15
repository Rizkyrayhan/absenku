-- Users table (extends Supabase auth.users)
create table public.profiles (
  id uuid references auth.users(id) primary key,
  full_name text not null,
  email text not null,
  role text not null check (role in ('dosen', 'mahasiswa')),
  nim_nidn text,
  prodi text,
  institusi text,
  avatar_url text,
  created_at timestamptz default now()
);

-- Classes table
create table public.classes (
  id uuid primary key default gen_random_uuid(),
  dosen_id uuid references public.profiles(id) not null,
  nama_matkul text not null,
  kode_kelas text unique not null,
  tanggal date not null,
  jam_mulai time not null,
  jam_selesai time not null,
  password_hash text not null,
  radius_gps integer default 100,
  latitude double precision,
  longitude double precision,
  status text default 'aktif' check (status in ('aktif', 'selesai')),
  created_at timestamptz default now()
);

-- Attendance table
create table public.attendances (
  id uuid primary key default gen_random_uuid(),
  class_id uuid references public.classes(id) not null,
  mahasiswa_id uuid references public.profiles(id) not null,
  timestamp_hadir timestamptz default now(),
  latitude double precision not null,
  longitude double precision not null,
  distance_meters integer,
  gps_verified boolean default false,
  status text default 'hadir' check (status in ('hadir', 'tidak_hadir')),
  unique(class_id, mahasiswa_id)
);

-- Enable RLS
alter table public.profiles enable row level security;
alter table public.classes enable row level security;
alter table public.attendances enable row level security;

-- RLS Policies
create policy "Users can view own profile" on public.profiles
  for select using (auth.uid() = id);

create policy "Dosen can manage own classes" on public.classes
  for all using (auth.uid() = dosen_id);

create policy "Mahasiswa can view classes" on public.classes
  for select using (true);

create policy "Mahasiswa can insert own attendance" on public.attendances
  for insert with check (auth.uid() = mahasiswa_id);

create policy "Users can view attendance" on public.attendances
  for select using (
    auth.uid() = mahasiswa_id OR 
    auth.uid() = (select dosen_id from classes where id = class_id)
  );

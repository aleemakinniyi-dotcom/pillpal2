-- =============================================================
-- PillPal — Initial Schema
-- Reconstructed from source code (Supabase account was lost)
-- =============================================================

-- ── Extensions ───────────────────────────────────────────────
create extension if not exists "uuid-ossp";

-- ── user_profiles ────────────────────────────────────────────
-- One row per auth user. id mirrors auth.uid().
create table public.user_profiles (
    id                      text        primary key,
    email                   text        not null,
    name                    text        not null,
    age                     integer,
    medical_conditions      text,
    allergies               text,
    emergency_contact       text,
    emergency_contact_phone text,
    avatar_url              text,
    backup                  text,        -- full JSON export of local SQLite DB
    created_at              timestamptz not null default now(),
    updated_at              timestamptz not null default now()
);

-- Row Level Security
alter table public.user_profiles enable row level security;

create policy "Users can view their own profile"
    on public.user_profiles for select
    using (auth.uid()::text = id);

create policy "Users can insert their own profile"
    on public.user_profiles for insert
    with check (auth.uid()::text = id);

create policy "Users can update their own profile"
    on public.user_profiles for update
    using (auth.uid()::text = id)
    with check (auth.uid()::text = id);

-- ── Storage: avatars bucket ───────────────────────────────────
-- Public bucket — profile photos uploaded at {userId}/avatar.{ext}
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
    'avatars',
    'avatars',
    true,
    5242880,    -- 5 MB
    array['image/jpeg', 'image/png', 'image/webp', 'image/gif']
)
on conflict (id) do nothing;

-- Storage RLS: users can only touch their own folder
create policy "Users can upload their own avatar"
    on storage.objects for insert
    with check (
        bucket_id = 'avatars'
        and auth.uid()::text = (storage.foldername(name))[1]
    );

create policy "Users can update their own avatar"
    on storage.objects for update
    using (
        bucket_id = 'avatars'
        and auth.uid()::text = (storage.foldername(name))[1]
    );

create policy "Users can delete their own avatar"
    on storage.objects for delete
    using (
        bucket_id = 'avatars'
        and auth.uid()::text = (storage.foldername(name))[1]
    );

create policy "Anyone can view avatars"
    on storage.objects for select
    using (bucket_id = 'avatars');

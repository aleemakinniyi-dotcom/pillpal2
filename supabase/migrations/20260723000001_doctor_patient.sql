-- =============================================================
-- PillPal — Doctor / Patient Extension
-- =============================================================

-- Add role to user_profiles
alter table public.user_profiles
  add column if not exists role text not null default 'patient'
    check (role in ('patient', 'doctor'));

-- Doctors are searchable by name/email; patients are not exposed by default.
-- RLS: anyone authenticated can read doctors (for the search-to-connect flow).
create policy "Authenticated users can search doctors"
  on public.user_profiles for select
  using (
    auth.uid() is not null
    and role = 'doctor'
  );

-- ── doctor_patient_connections ────────────────────────────────
-- Patient initiates the connection; doctor accepts or it can be auto-accepted.
create table public.doctor_patient_connections (
  id           uuid primary key default gen_random_uuid(),
  doctor_id    text not null references public.user_profiles(id) on delete cascade,
  patient_id   text not null references public.user_profiles(id) on delete cascade,
  status       text not null default 'pending' check (status in ('pending', 'active', 'removed')),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (doctor_id, patient_id)
);

alter table public.doctor_patient_connections enable row level security;

-- Patients can see and manage their own connections
create policy "Patients manage their connections"
  on public.doctor_patient_connections for all
  using (auth.uid()::text = patient_id)
  with check (auth.uid()::text = patient_id);

-- Doctors can see their connections and update status (accept/remove)
create policy "Doctors see their connections"
  on public.doctor_patient_connections for select
  using (auth.uid()::text = doctor_id);

create policy "Doctors update connection status"
  on public.doctor_patient_connections for update
  using (auth.uid()::text = doctor_id)
  with check (auth.uid()::text = doctor_id);

-- ── patient_medications (Supabase-persisted copy) ─────────────
-- Medications currently live only in SQLite. We need them in Supabase
-- so doctors can read them. This mirrors the SQLite medications table.
create table public.patient_medications (
  id                     text primary key,
  user_id                text not null references public.user_profiles(id) on delete cascade,
  name                   text not null,
  dosage                 text not null,
  type                   text not null,
  schedule               text not null,
  reminder_times         text not null,   -- JSON array string
  start_date             text not null,
  end_date               text,
  total_pills            integer,
  remaining_pills        integer,
  notes                  text,
  status                 text not null default 'active',
  prescribed_by          text references public.user_profiles(id),
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now()
);

alter table public.patient_medications enable row level security;

-- Patients have full control of their own medications
create policy "Patients manage their medications"
  on public.patient_medications for all
  using (auth.uid()::text = user_id)
  with check (auth.uid()::text = user_id);

-- Doctors can read medications of their connected patients
create policy "Doctors read connected patient medications"
  on public.patient_medications for select
  using (
    exists (
      select 1 from public.doctor_patient_connections c
      where c.doctor_id = auth.uid()::text
        and c.patient_id = patient_medications.user_id
        and c.status = 'active'
    )
  );

-- Doctors can insert medications for their connected patients (prescribe)
create policy "Doctors prescribe to connected patients"
  on public.patient_medications for insert
  with check (
    exists (
      select 1 from public.doctor_patient_connections c
      where c.doctor_id = auth.uid()::text
        and c.patient_id = patient_medications.user_id
        and c.status = 'active'
    )
    and prescribed_by = auth.uid()::text
  );

-- ── doctor_notifications ──────────────────────────────────────
create table public.doctor_notifications (
  id           uuid primary key default gen_random_uuid(),
  doctor_id    text not null references public.user_profiles(id) on delete cascade,
  patient_id   text not null references public.user_profiles(id) on delete cascade,
  type         text not null check (type in ('low_stock', 'missed_doses')),
  medication_id text references public.patient_medications(id) on delete cascade,
  message      text not null,
  read         boolean not null default false,
  created_at   timestamptz not null default now()
);

alter table public.doctor_notifications enable row level security;

create policy "Doctors manage their notifications"
  on public.doctor_notifications for all
  using (auth.uid()::text = doctor_id)
  with check (auth.uid()::text = doctor_id);

-- Patients (via service role or edge function) can insert notifications for their doctor
create policy "Patients insert notifications for their doctor"
  on public.doctor_notifications for insert
  with check (
    auth.uid()::text = patient_id
    and exists (
      select 1 from public.doctor_patient_connections c
      where c.doctor_id = doctor_notifications.doctor_id
        and c.patient_id = auth.uid()::text
        and c.status = 'active'
    )
  );

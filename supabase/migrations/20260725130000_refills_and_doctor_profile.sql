-- =============================================================
-- 1) Doctor profile enrichment: specialty and clinic shown in
--    patient-facing doctor search.
-- =============================================================
alter table public.user_profiles add column if not exists specialty text;
alter table public.user_profiles add column if not exists clinic text;

-- Give the seeded test doctor a realistic profile
update public.user_profiles
set specialty = 'Cardiology', clinic = 'LAUTECH Teaching Hospital'
where email = 'doc1@gmail.com' and specialty is null;

-- =============================================================
-- 2) Refill requests: patient asks, doctor approves or denies,
--    patient acknowledges the outcome.
-- =============================================================
create table public.refill_requests (
  id              uuid primary key default gen_random_uuid(),
  patient_id      text not null references public.user_profiles(id) on delete cascade,
  doctor_id       text not null references public.user_profiles(id) on delete cascade,
  medication_id   text not null,
  medication_name text not null,
  status          text not null default 'pending' check (status in ('pending', 'approved', 'denied')),
  acknowledged    boolean not null default false,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

alter table public.refill_requests enable row level security;

-- Patients manage their own requests (create, read outcomes, acknowledge)
create policy "Patients manage their refill requests"
  on public.refill_requests for all
  using (auth.uid()::text = patient_id)
  with check (
    auth.uid()::text = patient_id
    and exists (
      select 1 from public.doctor_patient_connections c
      where c.doctor_id = refill_requests.doctor_id
        and c.patient_id = auth.uid()::text
        and c.status = 'active'
    )
  );

-- Doctors see and resolve requests addressed to them
create policy "Doctors read their refill requests"
  on public.refill_requests for select
  using (auth.uid()::text = doctor_id);

create policy "Doctors resolve their refill requests"
  on public.refill_requests for update
  using (auth.uid()::text = doctor_id)
  with check (auth.uid()::text = doctor_id);

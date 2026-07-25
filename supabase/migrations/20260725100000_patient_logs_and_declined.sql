-- =============================================================
-- 1) Allow 'declined' connection status so patients can see when
--    a doctor declines their request (previously lumped into
--    'removed', which silently hid the row from the patient).
-- =============================================================
alter table public.doctor_patient_connections
  drop constraint doctor_patient_connections_status_check;

alter table public.doctor_patient_connections
  add constraint doctor_patient_connections_status_check
  check (status in ('pending', 'active', 'removed', 'declined'));

-- =============================================================
-- 2) patient_medication_logs — synced copy of the local SQLite
--    medication_logs so doctors can see adherence stats.
-- =============================================================
create table public.patient_medication_logs (
  id              text primary key,
  user_id         text not null references public.user_profiles(id) on delete cascade,
  medication_id   text not null,
  medication_name text not null,
  scheduled_time  timestamptz not null,
  taken_time      timestamptz,
  status          text not null,
  notes           text,
  created_at      timestamptz not null default now()
);

create index patient_medication_logs_user_time_idx
  on public.patient_medication_logs (user_id, scheduled_time desc);

alter table public.patient_medication_logs enable row level security;

-- Patients have full control of their own logs
create policy "Patients manage their medication logs"
  on public.patient_medication_logs for all
  using (auth.uid()::text = user_id)
  with check (auth.uid()::text = user_id);

-- Doctors can read logs of actively connected patients
create policy "Doctors read connected patient logs"
  on public.patient_medication_logs for select
  using (
    exists (
      select 1 from public.doctor_patient_connections c
      where c.doctor_id = auth.uid()::text
        and c.patient_id = patient_medication_logs.user_id
        and c.status = 'active'
    )
  );

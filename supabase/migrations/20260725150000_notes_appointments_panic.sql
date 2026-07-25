-- =============================================================
-- 1) Panic alerts join the notification types
-- =============================================================
alter table public.doctor_notifications
  drop constraint doctor_notifications_type_check;

alter table public.doctor_notifications
  add constraint doctor_notifications_type_check
  check (type in ('low_stock', 'missed_doses', 'appointment', 'panic'));

-- =============================================================
-- 2) Private doctor notes on a connection (visible to the doctor
--    only through the app UI; the row itself is readable by both
--    parties, so nothing sensitive should imply otherwise).
-- =============================================================
alter table public.doctor_patient_connections
  add column if not exists doctor_notes text;

-- =============================================================
-- 3) Shared appointments: when a patient books with a connected
--    doctor, the appointment is mirrored here so the doctor sees
--    an upcoming-appointments list on their dashboard.
-- =============================================================
create table public.shared_appointments (
  id               text primary key,
  patient_id       text not null references public.user_profiles(id) on delete cascade,
  doctor_id        text not null references public.user_profiles(id) on delete cascade,
  appointment_date timestamptz not null,
  location         text not null,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);

alter table public.shared_appointments enable row level security;

create policy "Patients manage their shared appointments"
  on public.shared_appointments for all
  using (auth.uid()::text = patient_id)
  with check (
    auth.uid()::text = patient_id
    and exists (
      select 1 from public.doctor_patient_connections c
      where c.doctor_id = shared_appointments.doctor_id
        and c.patient_id = auth.uid()::text
        and c.status = 'active'
    )
  );

create policy "Doctors read their shared appointments"
  on public.shared_appointments for select
  using (auth.uid()::text = doctor_id);

-- =============================================================
-- 4) Doctors can pause/resume/stop medications of connected
--    patients (remote prescription management).
-- =============================================================
create policy "Doctors update connected patient medications"
  on public.patient_medications for update
  using (
    exists (
      select 1 from public.doctor_patient_connections c
      where c.doctor_id = auth.uid()::text
        and c.patient_id = patient_medications.user_id
        and c.status = 'active'
    )
  )
  with check (
    exists (
      select 1 from public.doctor_patient_connections c
      where c.doctor_id = auth.uid()::text
        and c.patient_id = patient_medications.user_id
        and c.status = 'active'
    )
  );

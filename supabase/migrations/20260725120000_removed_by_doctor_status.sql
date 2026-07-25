-- Distinguish a doctor ending a connection from a patient removing it,
-- so the patient can be told instead of the doctor silently vanishing.
alter table public.doctor_patient_connections
  drop constraint doctor_patient_connections_status_check;

alter table public.doctor_patient_connections
  add constraint doctor_patient_connections_status_check
  check (status in ('pending', 'active', 'removed', 'declined', 'removed_by_doctor'));

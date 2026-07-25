-- =============================================================
-- PillPal — Test seed data
-- Assumes these auth users already exist (created in dashboard):
--   user1@gmail.com  (patient)   password: test1234
--   user2@gmail.com  (patient)   password: test1234
--   doc1@gmail.com   (doctor)    password: test1234
-- IDs are resolved from auth.users by email, so nothing is
-- hardcoded. Every insert is idempotent (on conflict do nothing).
-- =============================================================

-- ── Profiles ─────────────────────────────────────────────────
insert into public.user_profiles (id, email, name, role, age, medical_conditions, created_at, updated_at)
select u.id::text, u.email, 'Tunde Adebayo', 'patient', 34, 'Hypertension', now(), now()
from auth.users u where u.email = 'user1@gmail.com'
on conflict (id) do nothing;

insert into public.user_profiles (id, email, name, role, age, allergies, created_at, updated_at)
select u.id::text, u.email, 'Amina Yusuf', 'patient', 27, 'Penicillin', now(), now()
from auth.users u where u.email = 'user2@gmail.com'
on conflict (id) do nothing;

insert into public.user_profiles (id, email, name, role, created_at, updated_at)
select u.id::text, u.email, 'Kemi Okafor', 'doctor', now(), now()
from auth.users u where u.email = 'doc1@gmail.com'
on conflict (id) do nothing;

-- ── Connections ──────────────────────────────────────────────
-- doc1 <-> user1: active (fully connected)
insert into public.doctor_patient_connections (doctor_id, patient_id, status)
select d.id::text, p.id::text, 'active'
from auth.users d, auth.users p
where d.email = 'doc1@gmail.com' and p.email = 'user1@gmail.com'
on conflict (doctor_id, patient_id) do nothing;

-- doc1 <-> user2: pending (request awaiting doctor approval)
insert into public.doctor_patient_connections (doctor_id, patient_id, status)
select d.id::text, p.id::text, 'pending'
from auth.users d, auth.users p
where d.email = 'doc1@gmail.com' and p.email = 'user2@gmail.com'
on conflict (doctor_id, patient_id) do nothing;

-- ── Medications (Supabase copies, visible to the doctor) ─────
-- user1: healthy stock
insert into public.patient_medications
  (id, user_id, name, dosage, type, schedule, reminder_times, start_date,
   total_pills, remaining_pills, status, created_at, updated_at)
select 'seed-med-user1-amlodipine', u.id::text, 'Amlodipine', '10mg', 'Tablet', 'Daily',
       '["08:00"]', now()::text, 30, 24, 'active', now(), now()
from auth.users u where u.email = 'user1@gmail.com'
on conflict (id) do nothing;

-- user1: low stock (5 left) — should show a red badge in the doctor view
insert into public.patient_medications
  (id, user_id, name, dosage, type, schedule, reminder_times, start_date,
   total_pills, remaining_pills, status, created_at, updated_at)
select 'seed-med-user1-lisinopril', u.id::text, 'Lisinopril', '20mg', 'Tablet', 'Daily',
       '["08:00","20:00"]', now()::text, 60, 5, 'active', now(), now()
from auth.users u where u.email = 'user1@gmail.com'
on conflict (id) do nothing;

-- user1: prescribed by doc1 — exercises the prescribed_by path
insert into public.patient_medications
  (id, user_id, name, dosage, type, schedule, reminder_times, start_date,
   total_pills, remaining_pills, status, prescribed_by, created_at, updated_at)
select 'seed-med-user1-metformin', p.id::text, 'Metformin', '500mg', 'Tablet', 'Daily',
       '["09:00"]', now()::text, 90, 88, 'active', d.id::text, now(), now()
from auth.users p, auth.users d
where p.email = 'user1@gmail.com' and d.email = 'doc1@gmail.com'
on conflict (id) do nothing;

-- user2: one medication (not visible to doc1 until connection accepted)
insert into public.patient_medications
  (id, user_id, name, dosage, type, schedule, reminder_times, start_date,
   total_pills, remaining_pills, status, created_at, updated_at)
select 'seed-med-user2-ibuprofen', u.id::text, 'Ibuprofen', '400mg', 'Tablet', 'Custom',
       '["12:00"]', now()::text, 20, 18, 'active', now(), now()
from auth.users u where u.email = 'user2@gmail.com'
on conflict (id) do nothing;

-- ── Medication logs (adherence history for doctor stats) ─────
-- user1: mostly-taken history over the last 5 days
insert into public.patient_medication_logs
  (id, user_id, medication_id, medication_name, scheduled_time, taken_time, status, created_at)
select v.id, u.id::text, v.med_id, v.med_name,
       now() - (v.days_ago || ' days')::interval,
       case when v.status = 'taken' then now() - (v.days_ago || ' days')::interval end,
       v.status, now()
from auth.users u,
     (values
       ('seed-log-u1-01', 'seed-med-user1-amlodipine', 'Amlodipine', '0', 'taken'),
       ('seed-log-u1-02', 'seed-med-user1-lisinopril', 'Lisinopril', '0', 'taken'),
       ('seed-log-u1-03', 'seed-med-user1-amlodipine', 'Amlodipine', '1', 'taken'),
       ('seed-log-u1-04', 'seed-med-user1-lisinopril', 'Lisinopril', '1', 'skipped'),
       ('seed-log-u1-05', 'seed-med-user1-amlodipine', 'Amlodipine', '2', 'taken'),
       ('seed-log-u1-06', 'seed-med-user1-lisinopril', 'Lisinopril', '2', 'taken'),
       ('seed-log-u1-07', 'seed-med-user1-amlodipine', 'Amlodipine', '3', 'taken'),
       ('seed-log-u1-08', 'seed-med-user1-lisinopril', 'Lisinopril', '3', 'taken'),
       ('seed-log-u1-09', 'seed-med-user1-amlodipine', 'Amlodipine', '4', 'skipped'),
       ('seed-log-u1-10', 'seed-med-user1-lisinopril', 'Lisinopril', '4', 'taken')
     ) as v(id, med_id, med_name, days_ago, status)
where u.email = 'user1@gmail.com'
on conflict (id) do nothing;

-- ── Doctor notifications ─────────────────────────────────────
-- Low-stock alert for doc1 about user1's Lisinopril
insert into public.doctor_notifications (doctor_id, patient_id, type, medication_id, message)
select d.id::text, p.id::text, 'low_stock', 'seed-med-user1-lisinopril',
       'Lisinopril: 5 pills remaining.'
from auth.users d, auth.users p
where d.email = 'doc1@gmail.com' and p.email = 'user1@gmail.com'
  and not exists (
    select 1 from public.doctor_notifications n
    where n.medication_id = 'seed-med-user1-lisinopril' and n.type = 'low_stock'
  );

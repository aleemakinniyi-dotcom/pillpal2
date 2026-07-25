-- Patients booking an appointment with a connected doctor now notify
-- that doctor through the existing alerts channel.
alter table public.doctor_notifications
  drop constraint doctor_notifications_type_check;

alter table public.doctor_notifications
  add constraint doctor_notifications_type_check
  check (type in ('low_stock', 'missed_doses', 'appointment'));

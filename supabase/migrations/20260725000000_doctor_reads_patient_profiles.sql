-- Doctors could see their connection rows but not the patient profiles
-- behind them (user_profiles only allowed self-reads and doctor-search
-- reads), so joined patient names came back null in the dashboard.
create policy "Doctors read connected patients' profiles"
  on public.user_profiles for select
  using (
    exists (
      select 1 from public.doctor_patient_connections c
      where c.patient_id = user_profiles.id
        and c.doctor_id = auth.uid()::text
        and c.status in ('pending', 'active')
    )
  );

begin;

-- Optional values transcribed from a body composition report.
alter table public.body_metrics
  add column measurement_method text check (measurement_method in ('bia', 'dxa', 'skinfold', 'other')),
  add column fat_mass_kg numeric(6,2) check (fat_mass_kg > 0 and fat_mass_kg <= 500),
  add column fat_free_mass_kg numeric(6,2) check (fat_free_mass_kg > 0 and fat_free_mass_kg <= 500),
  add column skeletal_muscle_kg numeric(6,2) check (skeletal_muscle_kg > 0 and skeletal_muscle_kg <= 500),
  add column total_body_water_l numeric(6,2) check (total_body_water_l > 0 and total_body_water_l <= 500);

-- The existing assignment, verified age and consent policies continue to apply.
commit;

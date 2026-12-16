-- Safe starter exercise library. Re-running this seed does not duplicate rows.
insert into public.exercises (name, muscle_group, instructions)
select v.name, v.muscle_group, v.instructions
from (values
  ('Squat','Bacak','Kontrollü şekilde çömel ve başlangıç pozisyonuna dön.'),
  ('Leg Press','Bacak','Dizleri kilitlemeden kontrollü itiş yap.'),
  ('Bench Press','Göğüs','Ağırlığı kontrollü indirip yukarı it.'),
  ('Push-up','Göğüs','Gövdeyi düz tutarak kontrollü tekrar yap.'),
  ('Lat Pulldown','Sırt','Barı göğsün üst kısmına doğru çek.'),
  ('Seated Row','Sırt','Omuzları yükseltmeden tutacağı gövdeye çek.'),
  ('Shoulder Press','Omuz','Ağırlığı kontrollü biçimde baş üzerine it.'),
  ('Lateral Raise','Omuz','Kolları hafif bükülü tutarak yana kaldır.'),
  ('Biceps Curl','Kol','Dirsekleri gövde yanında sabit tutarak kaldır.'),
  ('Triceps Pushdown','Kol','Dirsekleri sabit tutup kabloyu aşağı it.'),
  ('Plank','Karın','Gövdeyi düz çizgide sabit tut.'),
  ('Dead Bug','Karın','Bel boşluğunu kontrollü koruyarak karşı kol ve bacağı uzat.')
) as v(name, muscle_group, instructions)
where not exists (select 1 from public.exercises e where lower(e.name) = lower(v.name));

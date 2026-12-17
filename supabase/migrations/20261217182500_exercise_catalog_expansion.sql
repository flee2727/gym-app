-- Expand the shared exercise catalogue with additional equipment and bodyweight options.
-- Existing records and member workout logs are preserved.
begin;

with catalog(name, muscle_group, instructions) as (
  values
    ('Incline Push Up','Göğüs • Arka kol','Ellerini sabit bir yükseltiye yerleştir; gövdeni dengede tutarak kontrollü şınav yap.'),
    ('Decline Push Up','Üst göğüs • Omuz','Ayaklarını alçak ve sabit bir yükseltiye yerleştir; uygun seviyede kontrollü uygula.'),
    ('Assisted Dip','Arka kol • Göğüs','Makine desteğiyle omuzlarını rahat tutarak kontrollü inip kalk.'),
    ('Dumbbell Pullover','Göğüs • Sırt','Sırt desteğinde ağırlığı başının arkasına rahat aralıkta götürüp geri getir.'),
    ('T Bar Row','Sırt • Ön kol','Gövdeni sabit tutarak barı kontrollü biçimde kendine çek.'),
    ('Machine Row','Sırt • Ön kol','Göğüs desteğini koru; tutacakları kontrollü çekip bırak.'),
    ('Landmine Press','Omuz • Göğüs','Barın sabit ucunu kontrollü yukarı ve öne doğru it.'),
    ('Arnold Press','Omuz • Arka kol','Hafif ağırlıklarla avuç içlerini döndürerek kontrollü press uygula.'),
    ('Rear Delt Machine','Arka omuz','Makine pedlerini kontrollü geriye aç; boynunu sıkma.'),
    ('Cable Lateral Raise','Yan omuz','Kabloyu hafif yükle yana kaldırıp yavaşça başlangıca dön.'),
    ('Bulgarian Split Squat','Bacak • Kalça','Arka ayağını alçak sabit desteğe koy; dengeni koruyarak rahat aralıkta çömel.'),
    ('Sumo Squat','Bacak • Kalça','Ayaklarını rahat genişlikte aç; dizlerini ayak yönünde tutarak kontrollü çömel.'),
    ('Single Leg Press','Bacak • Kalça','Tek bacakla hafif yükte, rahat hareket aralığında itiş yap.'),
    ('Seated Hip Abduction','Kalça','Diz pedlerini kontrollü dışa açıp başlangıca dön.'),
    ('Cable Glute Kickback','Kalça','Gövdeni sabitle; bacağını kontrollü geriye uzatıp geri getir.'),
    ('Hanging Knee Raise','Karın • Gövde','Sallanmayı azalt; dizlerini kontrollü kaldırıp indir.'),
    ('Captain Chair Knee Raise','Karın • Gövde','Sırt desteğini koruyarak dizlerini kontrollü gövdene yaklaştır.'),
    ('Cable Crunch','Karın','Boynunu çekmeden gövdeni kontrollü öne bük.'),
    ('Russian Twist','Yan karın • Gövde','Hafif yükle veya yüksüz şekilde gövdeni küçük aralıkta sağa sola çevir.'),
    ('Stability Ball Crunch','Karın','Top üzerinde dengeni koruyarak küçük ve kontrollü gövde kaldırışı yap.'),
    ('Sled Push','Bacak • Kardiyo','Uygun dirençte, kontrollü adımlarla kızağı güvenli alanda it.'),
    ('Sled Pull','Sırt • Kardiyo','Halatı kontrollü çek; yükü ve mesafeyi seviyene göre ayarla.'),
    ('Ski Erg','Kardiyo • Üst vücut','Makineyi rahat tempoda kullan; hareketi kontrollü sürdür.'),
    ('Low Impact Step Touch','Kardiyo','Sağa ve sola ritmik adımlarla ilerle; zıplamadan da uygulanabilir.'),
    ('Recumbent Bike','Kardiyo • Bacak','Sırt destekli bisiklette rahat tempoda pedal çevir.'),
    ('Cable External Rotation','Rotator manşet • Omuz','Dirseğini gövdene yakın tutarak çok hafif dirençle dışa döndür.'),
    ('Cable Internal Rotation','Rotator manşet • Omuz','Dirseğini gövdene yakın tutarak hafif dirençle içe döndür.'),
    ('Scapular Retraction','Üst sırt • Omuz','Omuzlarını kulaklarından uzak tutup kürek kemiklerini nazikçe birbirine yaklaştır.'),
    ('Wall Sit','Bacak','Sırtını duvara dayayıp rahat bir açıda bekle; gerektiğinde erken bırak.'),
    ('Glute March','Kalça • Gövde','Köprü pozisyonunda kalçanı dengede tutarak ayaklarını sırayla kaldır.')
)
insert into public.exercises(name, muscle_group, instructions)
select c.name, c.muscle_group, c.instructions
from catalog c
where not exists (
  select 1 from public.exercises e where lower(e.name) = lower(c.name)
);

commit;

# Fonksiyon güvenliği ve veri doğrulama denetimi

## Doğrulanmış bulgular
- create_individual_nutrition_plan: aktif diyetisyen ataması ve güncel sağlık rızası kontrolü eksikti. 145929ea9392de915e4bb12e93959912440cc92b ile düzeltildi; gerçek rol testi bekliyor.
- get_member_strength_leaderboard: doğrulanmış yaş kontrolü yoktu. Aynı commit ile geçici olarak kapatıldı.
- has_active_assignment: atama rolü ve tarihlerini kontrol ediyor; mevcut profil rolüyle eşleşme ayrıca doğrulanmalı.
- create_individual_workout_program: rol ve aktif atama kontrolü mevcut. Gün başına öğe sayısı üst sınırı ve metin uzunluğu sınırları ayrıca denetlenmeli.
- owner_set_staff_role: owner kontrolü ve kendi rolünü değiştirme yasağı mevcut; eski atamaların rol değişiminden sonra geçersizleşmesi test edilmeli.

## Veri doğrulama ve açık işler
- profiles.birth_date mevcut; bağımsız yaş doğrulama alanı mevcut değil. Kullanıcı beyanı doğrulanmış yaş olarak kabul edilmemeli.
- Beslenme programı öğelerinde sayısal alanların negatif değer, üst sınır ve biçim kontrolleri ayrıca incelenmeli; mevcut tablo kısıtları doğrulanmadan açık olarak sınıflandırılmamalı.
- Ayrıcalıklı fonksiyonların tamamının gövde denetimi ve rol senaryoları henüz tamamlanmadı.
- AI aktarım izni, hesap silme, veli doğrulama ve saklama/imha süreçleri ayrı işlerdir.

## Kabul kriterleri
Yetkisiz rol, başka üyeye erişim, süresi dolmuş atama, geri çekilmiş rıza, eksik/geçersiz giriş ve eşzamanlı işlemler test edilmeli. Gerçek kullanıcı verisi kullanılmadan test ortamında doğrulama yapılmalı. Bu belge kod düzeltmesi veya yayın onayı değildir.

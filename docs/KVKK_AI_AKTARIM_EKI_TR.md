# Yapay zekâ ve yurt dışı veri aktarımı

## Sunucudaki uygulama

- Yönetici özeti salon sunucusunda hazırlanır. Üye, personel, ders ve randevu kayıtları Groq’a gönderilmez.
- Öğün kaydı açık kalır. Harici öğün analizi kapalıdır. Uç nokta öğünün içeriğini okumadan isteği reddeder.
- Spor asistanı, kullanıcının sorusunu sunucuda sabit bir eğitim konusuna eşler. Kayıtlar, antrenman programları ve sorunun metni sağlayıcıya gönderilmez. Harici hizmet kapalıyken hazır eğitim yanıtı gösterilir.
- Tüm Groq çağrıları ortak güvenlik katmanından yapılır. Katman yalnızca koddaki sabit eğitim isteklerini kabul eder. `AI_PUBLIC_EDUCATION_ENABLED` varsayılan olarak kapalıdır. Eski `AI_TRANSFER_APPROVED` anahtarı yeni kodda kişisel aktarımı açamaz.

## Hukuki değerlendirme

İsim maskeleme tek başına anonimleştirme sağlamaz. Bilgiler başka kayıtlarla birleştirildiğinde kişiye bağlanabiliyorsa kişisel veri olarak değerlendirilmelidir. Kişisel veri içeren harici AI işlevlerini yeniden tasarlamadan önce veri sorumlusu aktarımın amacını, veri kapsamını, KVKK m. 9 kapsamındaki aktarım dayanağını ve sağlayıcı şartlarını doğrulamalıdır. Standart sözleşme kullanılırsa imzaların tamamlanmasından itibaren beş iş günü içinde Kuruma bildirim yapılması gerekir.

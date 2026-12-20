# H2HFITNESS — Gizlilik politikası taslağı

Yayın öncesi veri sorumlusu ve hukuk onayı gereklidir. Veri sorumlusunun doğrulanmış adı, adresi ve iletişim kanalı tamamlanmalıdır.

Üyelik, iletişim, randevu, yoklama ve isteğe bağlı sağlık verileri hizmetin yürütülmesi ve ilgili hukuki yükümlülükler için işlenir. Sağlık verileri için ayrı açık rıza süreci bulunur.

## Yapay zekâ özellikleri ve yurt dışına veri aktarımı (TASLAK)

Uygulamadaki yapay zekâ destekli özellikler (spor asistanı, öğün besin tahmini ve sahip operasyon asistanı) tamamen isteğe bağlıdır. Bu özellikler aktif edildiğinde ve kullanıcı ayrıca izin verdiğinde, yalnızca ilgili özelliği çalıştırmak için gereken asgari veriler yurt dışında bulunan yapay zekâ hizmet sağlayıcısına (**Groq**) iletilebilir:

- **Öğün besin analizi (`meal-analysis`):** Yalnızca üyenin seçtiği öğünün türü ve açıklaması (yalnızca doğrulanmış yetişkin ve güncel sağlık verisi açık rızası bulunan üyeler için).
- **Spor asistanı (`sports-assistant`):** Üyenin sorusu ile kendi son antrenman kayıtları ve aktif antrenman programı (yalnızca doğrulanmış yaş/veli incelemesi ve aktif PT ataması bulunan üyeler için).
- **Yönetici operasyon asistanı (`owner-assistant`):** Yalnızca salon sahibinin sorusu ile toplu salon doluluğu, ders/randevu sayıları ve personel vardiya/müsaitlik bilgileri; üye adı, telefonu veya sağlık formu gönderilmez.

Bu aktarım, kullanıcının **ayrı açık iznine** ve yürürlükteki KVKK (özellikle yurt dışına veri aktarımı — md. 9) şartlarının tamamlanmasına bağlıdır. İzin verilmemesi temel salon üyeliğinden ve standart özelliklerden yararlanmayı engellemez. Kullanıcı, iznini dilediği zaman geleceğe etkili olarak uygulama içindeki gizlilik ayarlarından veya veri sorumlusuna başvurarak geri çekebilir. AI yanıtları yalnızca bilgilendirme amaçlıdır; tıbbi teşhis, tedavi veya profesyonel diyet reçetesi yerine geçmez.

Alıcılar, yurt dışı aktarım mekanizmaları (ör. standart sözleşme / açık rıza / kurul bildirim yükümlülükleri) ve kesin saklama süreleri yayına alınmadan önce işletme ve hukuk danışmanı tarafından doğrulanmalıdır.

Kullanıcılar erişim, düzeltme, silme ve ilgili diğer KVKK hakları için veri sorumlusuna başvurabilir. Hesap silme talebi kalıcı imhadan ayrıdır; yasal saklama istisnaları uygulanabilir. Çocukların yaş ve veli doğrulama süreçleri tamamlanmadan hassas özellikler açılmamalıdır.

Bu taslak kesinleşmiş gizlilik politikası veya hukuki onay değildir. İlgili belgeler: `privacy-retention-and-minors.md`, `privacy-age-account-deletion-audit.md` ve `KVKK_AI_AKTARIM_EKI_TR.md`.


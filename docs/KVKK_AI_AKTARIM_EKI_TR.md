# KVKK Aydınlatma Metni — Yapay Zekâ (AI) ve Yurt Dışı Veri Aktarım Eki (TASLAK)

> **Önemli Hukuki Uyarı:** Bu metin yalnızca **örnek taslaktır** ve hukuki danışmanlık yerine geçmez. Canlı kullanımda (`AI_TRANSFER_APPROVED=true`) KVKK md. 9 kapsamında yurt dışına veri aktarımı yükümlülükleri (uygun güvence, standart sözleşme ve gerekiyorsa Kişisel Verileri Koruma Kurumu bildirimi / açık rıza şartları) için Türkiye'de yetkin bir **hukukçu onayı** almanız gerekir. Köşeli parantezli alanları kendi işletme bilgilerinizle doldurun.

---

## Yönetim paneline eklenecek metin (Salon ayarları → KVKK aydınlatma metni)

> **Not:** Mevcut KVKK metninizin sonuna aşağıdaki bölümü ekleyin ve kaydetmeden önce **KVKK metin sürümü** alanını bir üst sürüme çıkarın (örneğin `v1` → `v2`). Böylece mevcut üyeler güncel metni yeniden görüp onaylar.

```text
YAPAY ZEKÂ (AI) DESTEKLİ ÖZELLİKLER VE YURT DIŞINA VERİ AKTARIMI

[İşletme Ticaret Unvanı] olarak sunduğumuz yapay zekâ destekli özellikler (spor eğitim asistanı ve öğün besin tahmini) tamamen isteğe bağlıdır. Bu özellikleri kullanmayı seçmeniz ve ayrı aktarım izninizi vermeniz hâlinde, yalnızca ilgili yanıtın üretilebilmesi için gereken sınırlı veriler yurt dışında bulunan yapay zekâ hizmet sağlayıcısına (Groq) aktarılabilir:

- Öğün besin tahmini: Yalnızca seçtiğiniz öğünün türü ve açıklaması (doğrulanmış yetişkin ve güncel sağlık verisi açık rızası bulunan üyeler için).
- Spor eğitim asistanı: Yazdığınız soru ile son antrenman kayıtlarınız ve aktif antrenman programınız (doğrulanmış yaş/veli incelemesi ve aktif PT ataması bulunan üyeler için).
- Sağlık formu yanıtlarınız, kimlik belgeleriniz ve iletişim bilgileriniz yapay zekâ sağlayıcısına gönderilmez.

Bu aktarım, 6698 sayılı KVKK'nın 9. maddesi kapsamında yürütülen ayrı izin/hukuki aktarım mekanizmasına dayanır. AI veri aktarım izni vermemeniz temel salon üyeliğinizden ve diğer standart hizmetlerden yararlanmanızı engellemez. Verdiğiniz izni dilediğiniz zaman uygulama içindeki gizlilik ayarlarından veya h2hfitness.destek@gmail.com adresine başvurarak geleceğe etkili şekilde geri çekebilirsiniz.

Yapay zekâ tarafından üretilen besin değerleri ve spor bilgilendirmeleri yalnızca yaklaşık tahmin ve genel bilgilendirme amaçlıdır; tıbbi teşhis, tedavi veya kişisel diyet reçetesi yerine geçmez.
```

---

## Canlıya almadan önce kontrol listesi
1. `[İşletme Ticaret Unvanı]` ve `h2hfitness.destek@gmail.com` alanlarını doldurun.
2. Metni bir hukukçuya inceletip KVKK md. 9 yurt dışı aktarım dayanağını (ör. standart sözleşme / açık rıza) onaylatın.
3. Yönetim panelinde **Salon ayarları → KVKK aydınlatma metni** bölümüne ekleyip **KVKK metin sürümü** numarasını artırın ve kaydedin.
4. `AI_TRANSFER_APPROVED=true` ayarını yalnızca bu metin ve hukuki süreç tamamlandıktan sonra aktif tutun.

## Gönderim öncesi veri azaltma

Yönetici sorusunun tamamı sağlayıcıya iletilmez: yerel konu sınıflandırması ve istek başına takma kodlar kullanılır. Spor asistanı ve isteğe bağlı öğün analizinde bilinen isimler ve e-posta, telefon, kimlik, IBAN, bağlantı ve anahtar kalıpları filtrelenir; spor programı başlığı ve kesin antrenman zamanları çıkarılır. Serbest metin maskelemesi tüm adları veya hassas bilgileri teşhis etmeyi garanti etmez. Kullanıcılar müşteri mesajını, kimlik ve sağlık bilgilerini yazmamalıdır. Maskeleme tek başına anonimleştirme veya KVKK m.9 uygunluğu değildir. Mevcut sunucu onay anahtarı ve kullanıcı izin kontrolü korunur; uygun aktarım mekanizması hukukçu/onaylı veri sorumlusu tarafından doğrulanmadan aktarım etkinleştirilmemelidir.

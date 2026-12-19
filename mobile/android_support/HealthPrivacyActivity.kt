import android.app.Activity
import android.os.Bundle
import android.widget.TextView
import android.widget.ScrollView

class HealthPrivacyActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val page = ScrollView(this)
        val notice = TextView(this)
        notice.textSize = 17f
        notice.setPadding(48, 48, 48, 48)
        notice.text = "H2HFİTNESS — Sağlık verisi izinleri\n\n" +
            "Health Connect bağlantısı isteğe bağlıdır. Adım bilgisi ve ayrıca izin verirseniz mesafe ile dinlenik nabız bilgileri cihazdan okunur ve günlük aktivite ekranında gösterilir. " +
            "Mesafe ve nabız bilgileri sunucuya gönderilmez. Adım bilgisi yalnızca ayrı paylaşım izninizle aktarılabilir. " +
            "İzinleri Health Connect ayarlarında dilediğiniz zaman kaldırabilirsiniz."
        page.addView(notice)
        setContentView(page)
    }
}

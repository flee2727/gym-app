import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterFragmentActivity() {
    private var photoResult: MethodChannel.Result? = null
    private val picker = registerForActivityResult(ActivityResultContracts.GetContent()) { uri ->
        val reply = photoResult
        photoResult = null
        if (reply != null) {
            if (uri == null) {
                reply.success(null)
            } else {
                Thread {
                    try {
                        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                        contentResolver.openInputStream(uri)?.use {
                            BitmapFactory.decodeStream(it, null, bounds)
                        }
                        require(bounds.outWidth in 1..16000 && bounds.outHeight in 1..16000)
                        var sample = 1
                        while (maxOf(bounds.outWidth, bounds.outHeight) / sample > 512) {
                            sample *= 2
                        }
                        val options = BitmapFactory.Options().apply { inSampleSize = sample }
                        val image = contentResolver.openInputStream(uri)?.use {
                            BitmapFactory.decodeStream(it, null, options)
                        } ?: error("Image unavailable")
                        val scale = minOf(1f, 256f / maxOf(image.width, image.height))
                        val scaled = Bitmap.createScaledBitmap(image,
                            maxOf(1, (image.width * scale).toInt()),
                            maxOf(1, (image.height * scale).toInt()), true)
                        val output = ByteArrayOutputStream()
                        check(scaled.compress(Bitmap.CompressFormat.JPEG, 88, output))
                        val bytes = output.toByteArray()
                        if (scaled !== image) scaled.recycle()
                        image.recycle()
                        require(bytes.size <= 256 * 1024)
                        runOnUiThread { reply.success(bytes) }
                    } catch (_: Exception) {
                        runOnUiThread { reply.error("photo_invalid", "Photo could not be opened", null) }
                    }
                }.start()
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "h2hfitness/profile_photo")
            .setMethodCallHandler { call, result ->
                if (call.method != "pickPhoto") {
                    result.notImplemented()
                } else if (photoResult != null) {
                    result.error("busy", "Photo selection already open", null)
                } else {
                    photoResult = result
                    try {
                        picker.launch("image/*")
                    } catch (_: Exception) {
                        photoResult = null
                        result.error("picker_unavailable", "Photo picker unavailable", null)
                    }
                }
            }
    }
}

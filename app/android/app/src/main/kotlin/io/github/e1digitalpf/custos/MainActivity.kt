package io.github.e1digitalpf.custos

import android.view.WindowManager.LayoutParams.FLAG_SECURE
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "custos/host")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "filesDir" -> result.success(filesDir.absolutePath)
                    "version" -> result.success(
                        packageManager.getPackageInfo(packageName, 0).versionName
                    )
                    // Keeps a typed phrase out of screenshots and the recent-apps preview.
                    "secure" -> {
                        if (call.arguments == true) window.addFlags(FLAG_SECURE)
                        else window.clearFlags(FLAG_SECURE)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}

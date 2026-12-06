package com.karimelabasy.synapse

import android.os.Build
import com.google.android.play.core.integrity.IntegrityManagerFactory
import com.google.android.play.core.integrity.IntegrityTokenRequest
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The `synapse/install_source` channel (store-only install, migration 20270512010100): which app installed SYNAPSE
 * (`com.android.vending` is Google Play) and, when the server asks with a nonce, a Play Integrity token that the
 * lease function verifies with Google. Never throws to Dart: a failure answers what it could read.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "synapse/install_source")
            .setMethodCallHandler { call, result ->
                if (call.method != "read") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val source = if (installerPackage() == "com.android.vending") "play" else "direct"
                val nonce = call.argument<String>("nonce")
                if (nonce.isNullOrEmpty()) {
                    result.success(mapOf("source" to source))
                    return@setMethodCallHandler
                }
                try {
                    IntegrityManagerFactory.create(applicationContext)
                        .requestIntegrityToken(IntegrityTokenRequest.builder().setNonce(nonce).build())
                        .addOnSuccessListener { response ->
                            result.success(mapOf("source" to source, "integrity_token" to response.token()))
                        }
                        .addOnFailureListener { result.success(mapOf("source" to source)) }
                } catch (e: Exception) {
                    result.success(mapOf("source" to source))
                }
            }
    }

    private fun installerPackage(): String? = try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            packageManager.getInstallSourceInfo(packageName).installingPackageName
        } else {
            @Suppress("DEPRECATION")
            packageManager.getInstallerPackageName(packageName)
        }
    } catch (e: Exception) {
        null
    }
}

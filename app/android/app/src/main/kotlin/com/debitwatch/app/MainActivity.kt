package com.debitwatch.app

import android.Manifest
import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import android.content.Intent
import android.content.pm.PackageManager
import android.provider.Settings
import android.net.Uri
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

/**
 * Hosts the Flutter app and answers the "debitwatch/sms" channel: asking for
 * READ_SMS and returning recent inbox messages. Messages are handed to the
 * Dart side on the device and are not sent anywhere from here.
 */
class MainActivity : FlutterActivity() {
    private val smsRequestCode = 4711
    private var pendingPermission: MethodChannel.Result? = null

    private val saveRequestCode = 4712
    private val openRequestCode = 4713
    private val unlockRequestCode = 4714
    private var pendingFile: MethodChannel.Result? = null
    private var pendingText: String? = null
    private var pendingUnlock: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "debitwatch/device")
            .setMethodCallHandler { call, result ->
                deviceCall(call.method, call.arguments as? Map<*, *>, result)
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "debitwatch/sms")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestPermission" -> requestSms(result)
                    "hasPermission" -> result.success(hasSms())
                    "readInbox" -> {
                        val since = call.argument<Number>("since")?.toLong() ?: 0L
                        readInbox(since, result)
                    }
                    "openAppSettings" -> {
                        startActivity(
                            Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.fromParts("package", packageName, null)
                            )
                        )
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * The "debitwatch/device" channel: saving and opening a file the user picks,
     * the unlock prompt, and refreshing the home-screen widget.
     */
    private fun deviceCall(method: String, args: Map<*, *>?, result: MethodChannel.Result) {
        when (method) {
            "saveFile" -> {
                pendingFile?.success(false)
                pendingFile = result
                pendingText = args?.get("text") as? String ?: ""
                startActivityForResult(
                    Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = args?.get("mime") as? String ?: "text/plain"
                        putExtra(Intent.EXTRA_TITLE, args?.get("name") as? String ?: "debitwatch.txt")
                    },
                    saveRequestCode
                )
            }
            "openFile" -> {
                pendingFile?.success(null)
                pendingFile = result
                startActivityForResult(
                    Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                    },
                    openRequestCode
                )
            }
            "canLock" -> {
                val guard = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
                result.success(guard.isDeviceSecure)
            }
            "unlock" -> unlock(args?.get("title") as? String ?: "Unlock DebitWatch", result)
            "updateWidget" -> {
                SummaryWidget.refresh(this)
                result.success(null)
            }
            "setSecure" -> {
                val secure = args?.get("secure") as? Boolean ?: false
                if (secure) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /** Asks for fingerprint, face or the screen lock. Answers true or false. */
    private fun unlock(title: String, result: MethodChannel.Result) {
        val guard = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        if (!guard.isDeviceSecure) {
            // No screen lock is set up, so there is nothing to check against.
            result.success(true)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val prompt = BiometricPrompt.Builder(this)
                .setTitle(title)
                .setAllowedAuthenticators(
                    BiometricManager.Authenticators.BIOMETRIC_WEAK or
                        BiometricManager.Authenticators.DEVICE_CREDENTIAL
                )
                .build()
            var answered = false
            prompt.authenticate(
                CancellationSignal(), mainExecutor,
                object : BiometricPrompt.AuthenticationCallback() {
                    override fun onAuthenticationSucceeded(r: BiometricPrompt.AuthenticationResult?) {
                        if (!answered) { answered = true; result.success(true) }
                    }

                    override fun onAuthenticationError(code: Int, message: CharSequence?) {
                        if (!answered) { answered = true; result.success(false) }
                    }
                }
            )
        } else {
            pendingUnlock?.success(false)
            pendingUnlock = result
            @Suppress("DEPRECATION")
            val intent = guard.createConfirmDeviceCredentialIntent(title, null)
            if (intent == null) {
                pendingUnlock = null
                result.success(true)
            } else {
                startActivityForResult(intent, unlockRequestCode)
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            unlockRequestCode -> {
                pendingUnlock?.success(resultCode == Activity.RESULT_OK)
                pendingUnlock = null
            }
            saveRequestCode -> {
                val reply = pendingFile
                val text = pendingText ?: ""
                pendingFile = null
                pendingText = null
                val uri = data?.data
                if (resultCode != Activity.RESULT_OK || uri == null) {
                    reply?.success(false)
                    return
                }
                thread {
                    try {
                        contentResolver.openOutputStream(uri, "wt")?.use {
                            it.write(text.toByteArray(Charsets.UTF_8))
                        }
                        runOnUiThread { reply?.success(true) }
                    } catch (e: Exception) {
                        runOnUiThread { reply?.error("save_failed", e.message, null) }
                    }
                }
            }
            openRequestCode -> {
                val reply = pendingFile
                pendingFile = null
                val uri = data?.data
                if (resultCode != Activity.RESULT_OK || uri == null) {
                    reply?.success(null)
                    return
                }
                thread {
                    try {
                        // A backup is small; refuse anything over 5 MB.
                        val bytes = contentResolver.openInputStream(uri)?.use { input ->
                            val out = java.io.ByteArrayOutputStream()
                            val buffer = ByteArray(8192)
                            while (true) {
                                val n = input.read(buffer)
                                if (n < 0) break
                                out.write(buffer, 0, n)
                                if (out.size() > 5_000_000) throw IllegalStateException("File is too large")
                            }
                            out.toByteArray()
                        }
                        val content = bytes?.toString(Charsets.UTF_8)
                        runOnUiThread { reply?.success(content) }
                    } catch (e: Exception) {
                        runOnUiThread { reply?.error("open_failed", e.message, null) }
                    }
                }
            }
        }
    }

    private fun hasSms() = ContextCompat.checkSelfPermission(
        this, Manifest.permission.READ_SMS
    ) == PackageManager.PERMISSION_GRANTED

    private fun requestSms(result: MethodChannel.Result) {
        if (hasSms()) {
            result.success(true)
            return
        }
        // Only one request can be in flight; answer any earlier one first.
        pendingPermission?.success(false)
        pendingPermission = result
        ActivityCompat.requestPermissions(
            this, arrayOf(Manifest.permission.READ_SMS), smsRequestCode
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != smsRequestCode) return
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        pendingPermission?.success(granted)
        pendingPermission = null
    }

    private fun readInbox(since: Long, result: MethodChannel.Result) {
        if (!hasSms()) {
            result.error("no_permission", "SMS access has not been granted", null)
            return
        }
        thread {
            try {
                val rows = ArrayList<Map<String, Any?>>()
                contentResolver.query(
                    Uri.parse("content://sms/inbox"),
                    arrayOf("address", "body", "date"),
                    "date >= ?",
                    arrayOf(since.toString()),
                    "date DESC"
                )?.use { c ->
                    val address = c.getColumnIndexOrThrow("address")
                    val body = c.getColumnIndexOrThrow("body")
                    val date = c.getColumnIndexOrThrow("date")
                    while (c.moveToNext() && rows.size < 15000) {
                        rows.add(
                            mapOf(
                                "address" to c.getString(address),
                                "body" to c.getString(body),
                                "date" to c.getLong(date)
                            )
                        )
                    }
                }
                runOnUiThread { result.success(rows) }
            } catch (e: Exception) {
                runOnUiThread { result.error("read_failed", e.message, null) }
            }
        }
    }
}

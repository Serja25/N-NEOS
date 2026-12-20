package com.example.test_fresh_project

import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.Executors

// Only a newer, identically signed NEOS package can reach the system installer.
object NeosUpdates {
    private val worker = Executors.newSingleThreadExecutor()

    @Suppress("DEPRECATION")
    fun install(activity: MainActivity, expected: String, result: MethodChannel.Result) {
        worker.execute {
            try {
                val file = File(activity.cacheDir, "neos-update/release.apk")
                val hash = MessageDigest.getInstance("SHA-256")
                file.inputStream().buffered().use { input ->
                    val buf = ByteArray(65536)
                    while (true) {
                        val count = input.read(buf)
                        if (count < 0) break
                        hash.update(buf, 0, count)
                    }
                }
                check(hash.digest().joinToString("") { "%02x".format(it.toInt() and 255) } == expected)
                val pm = activity.packageManager
                val flags = if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES
                val old = pm.getPackageInfo(activity.packageName, flags)
                val new = checkNotNull(pm.getPackageArchiveInfo(file.absolutePath, flags))
                check(new.packageName == old.packageName)
                if (Build.VERSION.SDK_INT >= 28) {
                    check(new.longVersionCode > old.longVersionCode)
                    val signer = checkNotNull(old.signingInfo).apkContentsSigners.single()
                    check(checkNotNull(new.signingInfo).apkContentsSigners.single() == signer)
                } else {
                    check(new.versionCode > old.versionCode)
                    check(checkNotNull(new.signatures).single() == checkNotNull(old.signatures).single())
                }
                val uri = FileProvider.getUriForFile(activity, activity.packageName + ".updates", file)
                activity.runOnUiThread {
                    try {
                        activity.startActivity(Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        })
                        result.success(true)
                    } catch (_: Exception) { result.error("install", "Installer unavailable", null) }
                }
            } catch (_: Exception) {
                activity.runOnUiThread { result.error("verify", "Update verification failed", null) }
            }
        }
    }
}

package com.haimingsun.meiqiu

import android.content.Context
import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.nio.charset.StandardCharsets
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

internal class SecureSessionChannel(context: Context) {
    private val appContext = context.applicationContext
    private val preferences = appContext.getSharedPreferences(
        "furball_secure_session",
        Context.MODE_PRIVATE,
    )

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL_NAME).setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            result.error(
                "UNSUPPORTED_PLATFORM",
                "Secure session storage requires Android 6.0 or newer.",
                null,
            )
            return
        }

        val namespace = call.argument<String>("namespace")
        if (namespace.isNullOrBlank()) {
            result.error("INVALID_ARGUMENT", "namespace is required", null)
            return
        }

        try {
            when (call.method) {
                "write" -> {
                    val value = call.argument<String>("value")
                    if (value == null) {
                        result.error("INVALID_ARGUMENT", "value is required", null)
                        return
                    }
                    val encrypted = encrypt(value)
                    // apply()：内存立即生效、磁盘异步落盘，避免在平台线程同步
                    // 写盘阻塞 UI（登录/刷新令牌都会走到这里）。落盘失败不再回
                    // STORAGE_WRITE_FAILED——写失败的后果只是重启后需要重新登录，
                    // 本次会话由 Dart 侧 SessionStore 内存缓存放行。
                    // clear() 保持 commit()：登出/过期必须确认落盘，避免进程被杀
                    // 后旧令牌残留在磁盘上被再次恢复。
                    preferences.edit().putString(namespace, encrypted).apply()
                    result.success(null)
                }

                "read" -> {
                    val encrypted = preferences.getString(namespace, null)
                    result.success(encrypted?.let(::decrypt))
                }

                "clear" -> {
                    // 登出/会话过期必须同步确认落盘（见 write 分支说明）。
                    if (!preferences.edit().remove(namespace).commit()) {
                        result.error("STORAGE_CLEAR_FAILED", "Unable to clear session", null)
                        return
                    }
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        } catch (error: Exception) {
            result.error("SECURE_STORAGE_FAILED", error.javaClass.simpleName, null)
        }
    }

    private fun encrypt(value: String): String {
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.ENCRYPT_MODE, getOrCreateKey())
        val encrypted = cipher.doFinal(value.toByteArray(StandardCharsets.UTF_8))
        val iv = Base64.encodeToString(cipher.iv, Base64.NO_WRAP)
        val payload = Base64.encodeToString(encrypted, Base64.NO_WRAP)
        return "$iv:$payload"
    }

    private fun decrypt(value: String): String {
        val parts = value.split(":", limit = 2)
        require(parts.size == 2) { "Invalid encrypted session payload" }
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(
            Cipher.DECRYPT_MODE,
            getOrCreateKey(),
            GCMParameterSpec(128, Base64.decode(parts[0], Base64.NO_WRAP)),
        )
        val decrypted = cipher.doFinal(Base64.decode(parts[1], Base64.NO_WRAP))
        return String(decrypted, StandardCharsets.UTF_8)
    }

    private fun getOrCreateKey(): SecretKey {
        val keyStore = KeyStore.getInstance(ANDROID_KEY_STORE).apply { load(null) }
        (keyStore.getKey(KEY_ALIAS, null) as? SecretKey)?.let { return it }

        val generator = KeyGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_AES,
            ANDROID_KEY_STORE,
        )
        generator.init(
            KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setRandomizedEncryptionRequired(true)
                .build(),
        )
        return generator.generateKey()
    }

    private companion object {
        const val CHANNEL_NAME = "furball_home/secure_session"
        const val ANDROID_KEY_STORE = "AndroidKeyStore"
        const val KEY_ALIAS = "furball_home_auth_session_v1"
        const val TRANSFORMATION = "AES/GCM/NoPadding"
    }
}

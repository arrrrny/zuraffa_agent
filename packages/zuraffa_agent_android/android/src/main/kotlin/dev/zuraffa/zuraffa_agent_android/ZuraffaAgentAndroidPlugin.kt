package dev.zuraffa.zuraffa_agent_android

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import java.security.KeyStore
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException
import javax.crypto.AEADBadTagException
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Android implementation of the dev.zuraffa/agent_platform channel
 * (spec 115): filesDir home + Android Keystore (AES/GCM) secure store.
 *
 * Secrets are encrypted with a Keystore-generated AES key and persisted
 * (IV + ciphertext, Base64) in regular preferences; the key material
 * never leaves the Keystore.
 */
class ZuraffaAgentAndroidPlugin : FlutterPlugin, MethodCallHandler {
    private var channel: MethodChannel? = null
    private var applicationContext: Context? = null
    private var ioExecutor: ExecutorService? = null
    private val mainHandler: Handler = Handler(Looper.getMainLooper())

    companion object {
        private const val CHANNEL = "dev.zuraffa/agent_platform"
        private const val KEYSTORE = "AndroidKeyStore"
        private const val MASTER_ALIAS = "zuraffa_agent_master"
        private const val PREFS = "zuraffa_agent_secure"
        private const val V2_PREFIX = "v2:"
        private const val GCM_TAG_BITS = 128
        private val MASTER_KEY_LOCK = Any()
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        applicationContext = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL)
        channel?.setMethodCallHandler(this)
        // A plugin instance can be re-attached to a new engine after being
        // detached: recreate the executor onAttachedToEngine shut down.
        ioExecutor = Executors.newSingleThreadExecutor()
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        applicationContext = null
        ioExecutor?.shutdown()
        ioExecutor = null
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        val context = applicationContext
        if (context == null) {
            result.error("unavailable", "engine not attached", null)
            return
        }
        try {
            when (call.method) {
                "getAgentHome" -> runOffMainThread(result, "unavailable") {
                    val home = java.io.File(context.filesDir, "zuraffa_agent")
                    // mkdirs() answers false both on failure and when the
                    // directory already exists: isDirectory tells them apart.
                    if (!home.mkdirs() && !home.isDirectory) {
                        throw IllegalStateException("home creation failed")
                    }
                    home.absolutePath
                }
                "secureRead", "secureWrite", "secureDelete" -> {
                    val key = call.argument<String>("key")
                    // Mirrors the platform interface's validateSecureStoreKey.
                    if (key.isNullOrEmpty() || key != key.trim() || key.contains('\u0000')) {
                        result.error("badArgs", "key must be non-empty, trimmed and NUL-free", null)
                        return
                    }
                    when (call.method) {
                        "secureRead" -> runOffMainThread(result) { readSecret(context, key) }
                        "secureWrite" -> {
                            val value = call.argument<String>("value")
                            if (value == null) {
                                result.error("badArgs", "missing value", null)
                                return
                            }
                            runOffMainThread(result) {
                                writeSecret(context, key, value)
                                null
                            }
                        }
                        else -> runOffMainThread(result) {
                            deleteSecret(context, key)
                            null
                        }
                    }
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("secureStoreFailure", e.message, null)
        }
    }

    /**
     * Runs [block] on the plugin's single I/O thread (Keystore, cipher and
     * SharedPreferences work never block the platform UI thread) and settles
     * [result] back on the main thread.
     */
    private fun runOffMainThread(
        result: Result,
        errorCode: String = "secureStoreFailure",
        block: () -> Any?
    ) {
        val executor = ioExecutor
        if (executor == null) {
            result.error("unavailable", "engine not attached", null)
            return
        }
        try {
            executor.execute {
                try {
                    val value = block()
                    mainHandler.post { result.success(value) }
                } catch (e: Throwable) {
                    mainHandler.post { result.error(errorCode, e.message, null) }
                }
            }
        } catch (e: RejectedExecutionException) {
            // A call can race detach: the executor is shut down between the
            // read above and execute(). Settle instead of crashing the app.
            result.error("unavailable", "engine detached", null)
        }
    }

    /**
     * The Keystore master key, created on first use.
     *
     * The lock matters: concurrent generations for the same alias can replace
     * the key while a cipher still holds the old one, making every stored
     * secret unreadable.
     */
    private fun masterKey(): SecretKey = synchronized(MASTER_KEY_LOCK) {
        val ks = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        val existing = ks.getKey(MASTER_ALIAS, null) as? SecretKey
        if (existing != null) {
            existing
        } else {
            val generator = KeyGenerator.getInstance(
                KeyProperties.KEY_ALGORITHM_AES, KEYSTORE
            )
            generator.init(
                KeyGenParameterSpec.Builder(
                    MASTER_ALIAS,
                    KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
                )
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .setKeySize(256)
                    .build()
            )
            generator.generateKey()
        }
    }

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun writeSecret(context: Context, key: String, value: String) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, masterKey())
        // Bind the ciphertext to its key name: a blob moved to another
        // preference entry fails authentication instead of decrypting.
        cipher.updateAAD(key.toByteArray(Charsets.UTF_8))
        val iv = cipher.iv
        val ciphertext = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
        val packed = V2_PREFIX + encodeBase64(iv) + ":" + encodeBase64(ciphertext)
        // commit(), not apply(): report success only once the write is durable.
        if (!prefs(context).edit().putString(key, packed).commit()) {
            throw IllegalStateException("could not persist secret")
        }
    }

    private fun readSecret(context: Context, key: String): String? {
        val packed = prefs(context).getString(key, null) ?: return null
        // v2 entries carry the version prefix; anything else was written
        // before the AAD binding existed.
        val versioned = packed.startsWith(V2_PREFIX)
        val body = if (versioned) packed.substring(V2_PREFIX.length) else packed
        val parts = body.split(":")
        // Fail closed: a malformed entry is corruption, not an absent key.
        if (parts.size != 2) throw IllegalStateException("corrupted secure store entry")
        val iv = decodeBase64(parts[0])
        val ciphertext = decodeBase64(parts[1])
        val aad = key.toByteArray(Charsets.UTF_8)
        // A v2 blob is AAD-bound: a bad tag is tamper or corruption, so it
        // fails closed instead of being retried as a legacy AAD-less entry.
        if (versioned) return decrypt(iv, ciphertext, aad)
        return try {
            decrypt(iv, ciphertext, aad)
        } catch (e: AEADBadTagException) {
            // Entries written before the AAD binding decrypt only without it.
            // Rewrite them with AAD before returning, so the unprotected blob
            // does not survive the migration; a failed rewrite fails closed.
            val legacy = decrypt(iv, ciphertext, null)
            writeSecret(context, key, legacy)
            legacy
        }
    }

    private fun decrypt(iv: ByteArray, ciphertext: ByteArray, aad: ByteArray?): String {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, masterKey(), GCMParameterSpec(GCM_TAG_BITS, iv))
        if (aad != null) cipher.updateAAD(aad)
        return String(cipher.doFinal(ciphertext), Charsets.UTF_8)
    }

    private fun deleteSecret(context: Context, key: String) {
        if (!prefs(context).edit().remove(key).commit()) {
            throw IllegalStateException("could not delete secret")
        }
    }

    // android.util.Base64, not java.util.Base64: the latter is API 26+ and
    // this plugin's minSdk is 24 (NoClassDefFoundError on API 24-25).
    private fun encodeBase64(bytes: ByteArray): String =
        Base64.encodeToString(bytes, Base64.NO_WRAP)

    private fun decodeBase64(value: String): ByteArray =
        Base64.decode(value, Base64.NO_WRAP)
}

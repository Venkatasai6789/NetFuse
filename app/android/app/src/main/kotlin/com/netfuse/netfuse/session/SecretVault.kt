package com.netfuse.netfuse.session

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.io.File
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Android Keystore AES-256-GCM encrypted vault for refresh tokens & device identity (ARCH §13, ADR-0003).
 * Refresh tokens NEVER cross into Dart or plain SharedPreferences.
 */
class SecretVault(private val context: Context) {
    private val keyAlias = "netfuse_vault_aes256"
    private val vaultFile = File(context.noBackupFilesDir, "nf_vault.bin")

    @Volatile
    private var cachedAccessToken: String? = null

    @Volatile
    private var accessTokenExpiryMs: Long = 0L

    private fun getOrCreateSecretKey(): SecretKey {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (ks.getKey(keyAlias, null) as? SecretKey)?.let { return it }
        val gen = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        val spec = KeyGenParameterSpec.Builder(
            keyAlias,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        gen.init(spec)
        return gen.generateKey()
    }

    fun storeRefreshToken(refreshToken: String) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, getOrCreateSecretKey())
        val iv = cipher.iv
        val ct = cipher.doFinal(refreshToken.toByteArray(Charsets.UTF_8))
        val encoded = Base64.encodeToString(iv, Base64.NO_WRAP) + ":" +
            Base64.encodeToString(ct, Base64.NO_WRAP)
        vaultFile.writeText(encoded)
    }

    fun loadRefreshToken(): String? {
        if (!vaultFile.exists()) return null
        return runCatching {
            val parts = vaultFile.readText().trim().split(":")
            if (parts.size != 2) return null
            val iv = Base64.decode(parts[0], Base64.NO_WRAP)
            val ct = Base64.decode(parts[1], Base64.NO_WRAP)
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.DECRYPT_MODE, getOrCreateSecretKey(), GCMParameterSpec(128, iv))
            String(cipher.doFinal(ct), Charsets.UTF_8)
        }.getOrNull()
    }

    fun cacheShortLivedAccessToken(token: String, ttlSeconds: Long = 900L) {
        cachedAccessToken = token
        accessTokenExpiryMs = System.currentTimeMillis() + ttlSeconds * 1000L
    }

    fun currentAccessToken(): String? {
        if (System.currentTimeMillis() >= accessTokenExpiryMs) return null
        return cachedAccessToken
    }

    fun clear() {
        cachedAccessToken = null
        accessTokenExpiryMs = 0L
        runCatching { if (vaultFile.exists()) vaultFile.delete() }
    }
}

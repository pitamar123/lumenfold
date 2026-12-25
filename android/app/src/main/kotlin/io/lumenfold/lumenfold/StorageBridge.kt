package io.lumenfold.lumenfold

import android.content.Context
import android.os.Handler
import android.os.Looper
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException

/**
 * Off-UI-thread atomic SharedPreferences key-value bridge using a single-threaded
 * sequential executor so writes stay strictly ordered and durable without blocking
 * Android's main Looper thread. Safely guards against post-shutdown submissions.
 */
class StorageBridge(context: Context) {
    private val appContext = context.applicationContext
    private val prefs by lazy {
        appContext.getSharedPreferences("lumenfold_store_v1", Context.MODE_PRIVATE)
    }
    private val ioExecutor = Executors.newSingleThreadExecutor { r ->
        Thread(r, "LumenfoldStorage").apply { isDaemon = true }
    }
    private val mainHandler = Handler(Looper.getMainLooper())

    fun getStringAsync(key: String, callback: (String?) -> Unit) {
        if (ioExecutor.isShutdown) {
            callback(null)
            return
        }
        try {
            ioExecutor.execute {
                val value = prefs.getString(key, null)
                mainHandler.post { callback(value) }
            }
        } catch (_: RejectedExecutionException) {
            callback(null)
        }
    }

    fun putStringAsync(key: String, value: String, callback: (Boolean) -> Unit) {
        if (ioExecutor.isShutdown) {
            callback(false)
            return
        }
        try {
            ioExecutor.execute {
                val ok = prefs.edit().putString(key, value).commit()
                mainHandler.post { callback(ok) }
            }
        } catch (_: RejectedExecutionException) {
            callback(false)
        }
    }

    fun removeAsync(key: String, callback: (Boolean) -> Unit) {
        if (ioExecutor.isShutdown) {
            callback(false)
            return
        }
        try {
            ioExecutor.execute {
                val ok = prefs.edit().remove(key).commit()
                mainHandler.post { callback(ok) }
            }
        } catch (_: RejectedExecutionException) {
            callback(false)
        }
    }

    fun shutdown() {
        ioExecutor.shutdown()
    }
}

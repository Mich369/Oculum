package com.mich.oculum

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.Log

/** Single-session state shared by the Activity and service on Android's main thread. */
internal class BackgroundDownloadSession {
    private var nextId = 0L
    private var pending: Long? = null
    private var running: Long? = null

    val isRunning: Boolean get() = running != null

    fun begin(): Long? {
        if (pending != null || running != null) return null
        return (++nextId).also { pending = it }
    }

    fun isPending(id: Long): Boolean = pending == id

    fun acknowledge(id: Long): Boolean {
        if (pending != id) return false
        pending = null
        running = id
        return true
    }

    fun stop(id: Long) {
        if (pending == id) pending = null
        if (running == id) running = null
    }

    fun clear() {
        pending = null
        running = null
    }
}

internal object BackgroundDownloadBridge {
    private const val START_TIMEOUT_MS = 3_000L
    private val handler = Handler(Looper.getMainLooper())
    private val session = BackgroundDownloadSession()
    private var startReply: ((Boolean) -> Unit)? = null
    private var startTimeout: Runnable? = null

    val isRunning: Boolean get() = session.isRunning

    fun begin(context: Context, visible: Boolean, reply: (Boolean) -> Unit) {
        if (session.isRunning) {
            reply(true)
            return
        }
        if (!visible) {
            reply(false)
            return
        }
        val id = session.begin()
        if (id == null) {
            reply(false)
            return
        }

        val app = context.applicationContext
        val intent = Intent(app, UpdateDownloadService::class.java)
            .putExtra(UpdateDownloadService.EXTRA_SESSION, id)
        startReply = reply
        startTimeout = Runnable {
            if (session.isPending(id)) {
                session.stop(id)
                stopService(app)
                finishStart(false)
            }
        }.also { handler.postDelayed(it, START_TIMEOUT_MS) }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                app.startForegroundService(intent)
            } else {
                app.startService(intent)
            }
        } catch (error: RuntimeException) {
            session.stop(id)
            Log.w("OculumUpdate", "Android could not start the update download service", error)
            finishStart(false)
        }
    }

    fun end(context: Context) {
        session.clear()
        stopService(context.applicationContext)
        finishStart(false)
    }

    fun isPending(id: Long): Boolean = session.isPending(id)

    fun promoted(id: Long): Boolean {
        if (!session.acknowledge(id)) return false
        finishStart(true)
        return true
    }

    fun stopped(id: Long) {
        val awaiting = session.isPending(id)
        session.stop(id)
        if (awaiting) finishStart(false)
    }

    private fun finishStart(ready: Boolean) {
        startTimeout?.let { handler.removeCallbacks(it) }
        startTimeout = null
        val reply = startReply
        startReply = null
        reply?.invoke(ready)
    }

    private fun stopService(context: Context) {
        try {
            context.stopService(Intent(context, UpdateDownloadService::class.java))
        } catch (error: RuntimeException) {
            Log.w("OculumUpdate", "Android could not stop the update download service", error)
        }
    }
}

/** Keeps an existing Flutter download visible while its Activity is in the background. */
class UpdateDownloadService : Service() {
    private var activeSession: Long? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val requested = intent?.getLongExtra(EXTRA_SESSION, 0L) ?: 0L
        if (requested <= 0) {
            if (activeSession == null) stopSelf(startId)
            return START_NOT_STICKY
        }
        // A stale start must never take over an existing foreground session.
        if (activeSession != null && !BackgroundDownloadBridge.isPending(requested)) {
            return START_NOT_STICKY
        }

        try {
            val notification = downloadNotification()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
            if (BackgroundDownloadBridge.promoted(requested)) {
                activeSession = requested
            } else {
                // Even a cancelled start is promoted first to satisfy Android's foreground-start deadline.
                finishDownload(startId)
            }
        } catch (error: RuntimeException) {
            Log.w("OculumUpdate", "Android could not promote the update download service", error)
            BackgroundDownloadBridge.stopped(requested)
            finishDownload(startId)
        }
        return START_NOT_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        finishDownload()
        super.onTaskRemoved(rootIntent)
    }

    override fun onTimeout(startId: Int, fgsType: Int) {
        // Android 15 grants only a short grace period after the dataSync budget expires.
        finishDownload()
    }

    override fun onDestroy() {
        activeSession?.let { BackgroundDownloadBridge.stopped(it) }
        activeSession = null
        super.onDestroy()
    }

    @Suppress("DEPRECATION") // Legacy notification builder below API 26.
    private fun downloadNotification(): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = checkNotNull(getSystemService(NotificationManager::class.java))
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL_ID, "Aggiornamenti Oculum", NotificationManager.IMPORTANCE_LOW)
            )
            Notification.Builder(this, CHANNEL_ID)
        } else {
            Notification.Builder(this).setPriority(Notification.PRIORITY_LOW)
        }
        val openApp = Intent(this, MainActivity::class.java)
            .setAction(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_LAUNCHER)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        builder.setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle("Aggiornamento Oculum")
            .setContentText("Download in corso. Tocca per tornare a Oculum.")
            .setContentIntent(PendingIntent.getActivity(
                this, 0, openApp, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            ))
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setProgress(0, 0, true)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }
        return builder.build()
    }

    private fun finishDownload(startId: Int? = null) {
        activeSession?.let { BackgroundDownloadBridge.stopped(it) }
        activeSession = null
        try {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } finally {
            if (startId == null) stopSelf() else stopSelf(startId)
        }
    }

    companion object {
        const val EXTRA_SESSION = "com.mich.oculum.UPDATE_DOWNLOAD_SESSION"
        private const val CHANNEL_ID = "oculum_update_download"
        private const val NOTIFICATION_ID = 3107
    }
}

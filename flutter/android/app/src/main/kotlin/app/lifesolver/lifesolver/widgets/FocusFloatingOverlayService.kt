package app.lifesolver.lifesolver.widgets

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.PixelFormat
import android.os.Build
import android.os.IBinder
import android.view.Gravity
import android.view.LayoutInflater
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.Chronometer
import android.widget.TextView
import app.lifesolver.lifesolver.MainActivity
import app.lifesolver.lifesolver.R
import kotlin.math.abs

/**
 * True system-wide draggable floating Focus mini-bar displayed over all Android apps
 * (Facebook, Alarm, Chrome, etc.). Uses native Chronometer + wall-clock endTimeMs so
 * it stays accurate and ultra-low-power even in Battery Saver / Doze mode.
 */
class FocusFloatingOverlayService : Service() {
    companion object {
        private const val CHANNEL_ID = "ls_focus_overlay"
        private const val NOTIF_ID = 4401
        private const val ACTION_SYNC = "app.lifesolver.overlay.SYNC"
        @Volatile var isRunning = false

        fun start(ctx: Context) {
            val intent = Intent(ctx, FocusFloatingOverlayService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                ctx.startForegroundService(intent)
            } else {
                ctx.startService(intent)
            }
        }

        fun syncIfRunning(ctx: Context) {
            if (!isRunning) return
            val intent = Intent(ctx, FocusFloatingOverlayService::class.java).apply {
                action = ACTION_SYNC
            }
            ctx.startService(intent)
        }

        fun stop(ctx: Context) {
            ctx.stopService(Intent(ctx, FocusFloatingOverlayService::class.java))
        }
    }

    private var windowManager: WindowManager? = null
    private var overlayView: View? = null
    private var layoutParams: WindowManager.LayoutParams? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        ensureNotificationChannel()
        startForeground(NOTIF_ID, buildNotification())
        attachOverlay()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        syncOverlayState()
        return START_STICKY
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val ch = NotificationChannel(
                CHANNEL_ID,
                "Focus Floating Timer",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Keeps the draggable Focus mini-bar alive over other apps"
            }
            nm.createNotificationChannel(ch)
        }
    }

    private fun buildNotification(): Notification {
        val openIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("widget_route", "/focus")
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setContentTitle("LifeSolver Focus Active")
            .setContentText("Floating timer is active across apps")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentIntent(openIntent)
            .setOngoing(true)
            .build()
    }

    private fun attachOverlay() {
        val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        windowManager = wm
        val view = LayoutInflater.from(this).inflate(R.layout.overlay_focus_minibar, null)
        overlayView = view

        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val p = WidgetStore.prefs(this)
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = p.getInt(WidgetStore.KEY_OVERLAY_X, 24)
            y = p.getInt(WidgetStore.KEY_OVERLAY_Y, 180)
        }
        layoutParams = params

        // Smooth drag anywhere on screen + tap to open Focus Mode
        var initX = 0
        var initY = 0
        var touchX = 0f
        var touchY = 0f
        var moved = false
        view.setOnTouchListener { _, event ->
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    initX = params.x
                    initY = params.y
                    touchX = event.rawX
                    touchY = event.rawY
                    moved = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (event.rawX - touchX).toInt()
                    val dy = (event.rawY - touchY).toInt()
                    if (abs(dx) > 6 || abs(dy) > 6) moved = true
                    params.x = initX + dx
                    params.y = initY + dy
                    try {
                        wm.updateViewLayout(view, params)
                    } catch (_: Exception) {}
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (moved) {
                        WidgetStore.prefs(this).edit()
                            .putInt(WidgetStore.KEY_OVERLAY_X, params.x)
                            .putInt(WidgetStore.KEY_OVERLAY_Y, params.y)
                            .apply()
                    } else {
                        val open = Intent(this, MainActivity::class.java).apply {
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                            putExtra("widget_route", "/focus")
                        }
                        startActivity(open)
                    }
                    true
                }
                else -> false
            }
        }

        view.findViewById<TextView>(R.id.overlay_btn_pause)?.setOnClickListener {
            if (WidgetStore.isFocusRunning(this)) {
                WidgetStore.pauseFocus(this)
            } else {
                WidgetStore.startOrResumeFocus(this)
            }
            syncOverlayState()
        }
        view.findViewById<TextView>(R.id.overlay_btn_stop)?.setOnClickListener {
            WidgetStore.stopAndSaveFocus(this)
            stopSelf()
        }
        view.findViewById<TextView>(R.id.overlay_btn_close)?.setOnClickListener {
            stopSelf()
        }

        try {
            wm.addView(view, params)
        } catch (_: Exception) {
            stopSelf()
            return
        }
        syncOverlayState()
    }

    private fun syncOverlayState() {
        val view = overlayView ?: return
        val chrono = view.findViewById<Chronometer>(R.id.overlay_chrono) ?: return
        val pauseBtn = view.findViewById<TextView>(R.id.overlay_btn_pause)
        val running = WidgetStore.isFocusRunning(this)
        chrono.isCountDown = true
        chrono.base = WidgetStore.getChronometerBase(this)
        if (running) {
            chrono.start()
        } else {
            chrono.stop()
        }
        pauseBtn?.text = if (running) "❚❚" else "▶"
    }

    override fun onDestroy() {
        isRunning = false
        val wm = windowManager
        val view = overlayView
        if (wm != null && view != null) {
            try {
                wm.removeView(view)
            } catch (_: Exception) {}
        }
        overlayView = null
        super.onDestroy()
    }
}

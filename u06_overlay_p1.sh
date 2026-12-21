#!/usr/bin/env bash
set -euo pipefail
mkdir -p app/src/main/java/com/example/gamepadmapper

cat << 'EOF' > app/src/main/java/com/example/gamepadmapper/OverlayService.kt
package com.example.gamepadmapper

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.content.pm.ServiceInfo
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.Looper
import android.os.Process
import android.os.SystemClock
import android.util.DisplayMetrics
import android.view.Gravity
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.SeekBar
import android.widget.TextView
import android.widget.Toast
import androidx.core.app.NotificationCompat
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import org.json.JSONObject
import rikka.shizuku.Shizuku
import java.util.UUID
import java.util.concurrent.CopyOnWriteArrayList
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

class OverlayService : Service() {

    enum class Mode { SETUP, PLAY }

    data class ControlState(
        val id: String,
        var type: String,
        var combo: MutableList<String>,
        var buttonMode: ButtonMode,
        var tapSpeedMs: Int,
        var xNorm: Float,
        var yNorm: Float,
        var radiusNorm: Float,
        var sensitivity: Int,
        var visibleInGame: Boolean,
        var opacity: Float,
        var showOnlyWhenPressed: Boolean
    ) {
        fun label(): String {
            if (type == "left_stick") return "L"
            if (type == "right_stick") return "R"
            return combo.joinToString("+")
        }

        fun toOverlayControl(): OverlayControl = OverlayControl(
            id = id,
            type = type,
            binding = combo.joinToString("+"),
            xNorm = xNorm,
            yNorm = yNorm,
            radiusNorm = radiusNorm,
            sensitivity = sensitivity,
            visibleInGame = visibleInGame,
            opacity = opacity,
            showOnlyWhenPressed = showOnlyWhenPressed,
            buttonMode = buttonMode.name,
            tapSpeedMs = tapSpeedMs
        )

        companion object {
            fun fromOverlayControl(c: OverlayControl): ControlState {
                var raw = c.binding
                var mode = c.modeEnum
                if (raw.startsWith("TURBO:")) {
                    raw = raw.removePrefix("TURBO:")
                    mode = ButtonMode.HOLD_TURBO
                }
                val list = raw.split("+").filter { it.isNotBlank() }.toMutableList()
                if (list.isEmpty()) list.add("A")
                return ControlState(
                    id = c.id,
                    type = c.type,
                    combo = list,
                    buttonMode = mode,
                    tapSpeedMs = c.tapSpeedMs.coerceIn(10, 300),
                    xNorm = c.xNorm,
                    yNorm = c.yNorm,
                    radiusNorm = c.radiusNorm,
                    sensitivity = c.sensitivity,
                    visibleInGame = c.visibleInGame,
                    opacity = c.opacity.coerceIn(0.05f, 1f),
                    showOnlyWhenPressed = c.showOnlyWhenPressed
                )
            }
        }
    }

    inner class WidgetView(
        val state: ControlState,
        val view: TextView,
        var params: WindowManager.LayoutParams,
        val pointerId: Int
    ) {
        @Volatile var isDown: Boolean = false
        @Volatile var turboActive: Boolean = false
        @Volatile var toggleAutoActive: Boolean = false
        @Volatile var wasComboActive: Boolean = false
        var turboRunnable: Runnable? = null
    }

    private val cardBg = Color.parseColor("#171B24")
    private val innerBg = Color.parseColor("#0B0E15")
    private val neonCyan = Color.parseColor("#00E5FF")
    private val neonGreen = Color.parseColor("#00E676")
    private val neonRed = Color.parseColor("#FF5252")
    private val textPrimary = Color.parseColor("#F1F5F9")
    private val textSecondary = Color.parseColor("#94A3B8")

    private lateinit var windowManager: WindowManager
    private lateinit var profileStore: ProfileStore
    private val mainHandler = Handler(Looper.getMainLooper())
    private val serviceScope = CoroutineScope(Dispatchers.Default + SupervisorJob())

    private lateinit var injectThread: HandlerThread
    private lateinit var injectHandler: Handler

    @Volatile private var currentProfile: AppProfile? = null
    @Volatile private var inputService: IInputService? = null
    private var userServiceArgs: Shizuku.UserServiceArgs? = null

    @Volatile private var mode: Mode = Mode.PLAY
    @Volatile private var buttonsHidden: Boolean = false
    private var profileLoaded: Boolean = false

    private val widgets = CopyOnWriteArrayList<WidgetView>()
    private var nextPointerId = 1

    @Volatile private var gamepadLx = 0f
    @Volatile private var gamepadLy = 0f
    @Volatile private var gamepadRx = 0f
    @Volatile private var gamepadRy = 0f

    private val keyTokens = mutableSetOf<String>()
    private val axisTokens = mutableSetOf<String>()

    private var capturingWidget: WidgetView? = null
    private val tempCombo = mutableListOf<String>()
    private var captureLabelView: TextView? = null
    private var captureTimeoutJob: Job? = null

    private var keyCatcherView: View? = null

    private var menuBubbleView: TextView? = null
    private var menuBubbleParams: WindowManager.LayoutParams? = null
    private var bubbleAdded: Boolean = false

    private var capsuleView: View? = null
    private var editPopupView: View? = null
    private var settingsPopupView: View? = null

    private var leftStickJob: Job? = null
    private var rightStickJob: Job? = null
    @Volatile private var leftStickActivePointer: Int? = null
    @Volatile private var rightStickActive: Boolean = false

    private val serviceConnection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
            inputService = IInputService.Stub.asInterface(binder)
            // Фикс: если геймпад уже был зажат до подключения — догоняем состояние
            mainHandler.post { refreshControlStates() }
        }

        override fun onServiceDisconnected(name: ComponentName?) {
            inputService = null
        }
    }

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
        profileStore = ProfileStore(this)

        injectThread = HandlerThread("InjectorThread", Process.THREAD_PRIORITY_URGENT_AUDIO)
        injectThread.start()
        injectHandler = Handler(injectThread.looper)

        createNotificationChannel()
        startForegroundWithType()

        bindInputUserService()
        addKeyCatcher()
        ensureBubbleView()

        applyMode()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_TOGGLE_VISIBILITY) {
            toggleButtonsHidden()
            return START_STICKY
        }

        val profileJson = intent?.getStringExtra("profile_json")
        val pkg = intent?.getStringExtra("package_name")
        val startInSetup = intent?.getBooleanExtra("start_in_setup", false) ?: false

        val incoming: AppProfile? = when {
            profileJson != null -> try {
                AppProfile.fromJson(JSONObject(profileJson))
            } catch (e: Exception) { null }
            pkg != null -> profileStore.getProfile(pkg) ?: ProfileFactory.emptyProfile(pkg, pkg)
            else -> null
        }

        if (incoming != null) {
            val incomingJson = incoming.toJson().toString()
            getSharedPreferences("overlay_state", MODE_PRIVATE).edit()
                .putString("last_profile_json", incomingJson).apply()

            val same = currentProfile?.toJson()?.toString() == incomingJson
            if (!profileLoaded || !same) {
                currentProfile = incoming
                loadProfileIntoEngine(incoming)
                if (!profileLoaded) {
                    startStickLoops()
                    profileLoaded = true
                }
            }
            setMode(if (startInSetup) Mode.SETUP else Mode.PLAY)
        } else if (!profileLoaded) {
            val saved = getSharedPreferences("overlay_state", MODE_PRIVATE)
                .getString("last_profile_json", null)
            val profile = saved?.let {
                try { AppProfile.fromJson(JSONObject(it)) } catch (e: Exception) { null }
            } ?: ProfileFactory.defaultProfile()
            currentProfile = profile
            loadProfileIntoEngine(profile)
            startStickLoops()
            profileLoaded = true
            setMode(if (profile.controls.isEmpty()) Mode.SETUP else Mode.PLAY)
        } else {
            applyMode()
        }

        return START_STICKY
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        closeEditPopup()
        closeSettingsPopup()

        val sw = screenW()
        val sh = screenH()

        widgets.forEach { w ->
            val size = widgetSizePx(w.state)
            val cx = (w.state.xNorm * sw).roundToInt()
            val cy = (w.state.yNorm * sh).roundToInt()
            w.params.width = size
            w.params.height = size
            w.params.x = (cx - size / 2).coerceIn(0, max(0, sw - size))
            w.params.y = (cy - size / 2).coerceIn(0, max(0, sh - size))
            runCatching { windowManager.updateViewLayout(w.view, w.params) }
        }

        if (bubbleAdded) {
            menuBubbleParams?.let { p ->
                val size = p.width
                p.x = p.x.coerceIn(0, max(0, sw - size))
                p.y = p.y.coerceIn(0, max(0, sh - size))
                menuBubbleView?.let { runCatching { windowManager.updateViewLayout(it, p) } }
            }
        }

        applyMode()
    }

    override fun onDestroy() {
        serviceScope.cancel()
        releaseAllInjectedAndStopTurbo()
        closeEditPopup()
        closeSettingsPopup()
        removeCapsule()
        removeBubble()

        widgets.forEach { runCatching { windowManager.removeView(it.view) } }
        widgets.clear()

        keyCatcherView?.let { runCatching { windowManager.removeView(it) } }
        keyCatcherView = null

        runCatching { stopForeground(STOP_FOREGROUND_REMOVE) }

        userServiceArgs?.let {
            runCatching { Shizuku.unbindUserService(it, serviceConnection, true) }
        }

        runCatching { injectThread.quitSafely() }
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun setUrgentPriority() {
        try { Process.setThreadPriority(Process.THREAD_PRIORITY_URGENT_AUDIO) } catch (_: Exception) {}
    }

    private fun postInject(action: () -> Unit) {
        injectHandler.post {
            setUrgentPriority()
            action()
        }
    }

    private inner class TurboTask(val w: WidgetView, val speedMs: Int) : Runnable {
        override fun run() {
            if (!w.turboActive) return
            setUrgentPriority()

            val sw = screenW().toFloat()
            val sh = screenH().toFloat()
            val cx = w.state.xNorm * sw
            val cy = w.state.yNorm * sh

            inputService?.pointerDown(w.pointerId, cx, cy)

            injectHandler.postDelayed({
                if (!w.turboActive) {
                    inputService?.pointerUp(w.pointerId)
                    return@postDelayed
                }
                setUrgentPriority()
                inputService?.pointerUp(w.pointerId)
                if (w.turboActive) {
                    injectHandler.postDelayed(this@TurboTask, (speedMs / 2).toLong())
                }
            }, (speedMs / 2).toLong())
        }
    }

    private fun startTurbo(w: WidgetView) {
        if (w.turboActive) return
        w.turboActive = true
        val speed = w.state.tapSpeedMs.coerceIn(10, 300)
        val task = TurboTask(w, speed)
        w.turboRunnable = task
        injectHandler.post(task)
    }

    private fun stopTurbo(w: WidgetView) {
        if (!w.turboActive) return
        w.turboActive = false
        w.turboRunnable = null
        postInject { inputService?.pointerUp(w.pointerId) }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Gamepad Mapper Pro",
                NotificationManager.IMPORTANCE_LOW
            )
            channel.description = "Плавающий маппер геймпада"
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }

    private fun buildNotification() = NotificationCompat.Builder(this, CHANNEL_ID)
        .setContentTitle("Gamepad Mapper Pro")
        .setContentText(
            when {
                buttonsHidden -> "Кнопки скрыты (нажмите, чтобы показать)"
                mode == Mode.PLAY -> "Оверлей активен · Игра"
                else -> "Оверлей активен · Настройка"
            }
        )
        .setSmallIcon(android.R.drawable.ic_menu_compass)
        .setOngoing(true)
        .setOnlyAlertOnce(true)
        .addAction(
            0,
            if (buttonsHidden) "Показать кнопки" else "Скрыть кнопки",
            toggleVisibilityPendingIntent()
        )
        .build()

    private fun toggleVisibilityPendingIntent(): PendingIntent {
        val intent = Intent(this, OverlayService::class.java).setAction(ACTION_TOGGLE_VISIBILITY)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getService(this, 100, intent, flags)
    }

    private fun startForegroundWithType() {
        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun updateNotification() {
        val nm = getSystemService(NotificationManager::class.java)
        nm.notify(NOTIFICATION_ID, buildNotification())
    }

    private fun toggleButtonsHidden() {
        buttonsHidden = !buttonsHidden
        currentProfile?.let { p ->
            val updated = p.copy(settings = p.settings.copy(globalShowButtons = !buttonsHidden))
            currentProfile = updated
            profileStore.saveProfile(updated)
        }
        updateWidgetAppearance()
        updateNotification()
        Toast.makeText(
            this,
            if (buttonsHidden) "Кнопки скрыты" else "Кнопки показаны",
            Toast.LENGTH_SHORT
        ).show()
    }

    private fun bindInputUserService() {
        val args = Shizuku.UserServiceArgs(
            ComponentName(packageName, InputUserService::class.java.name)
        )
            .daemon(false)
            .processNameSuffix("input_service")
            .debuggable(false)
            .version(2)
        userServiceArgs = args
        Shizuku.bindUserService(args, serviceConnection)
    }

    private inner class KeyCatcherView(context: Context) : View(context) {
        override fun dispatchKeyEvent(event: KeyEvent): Boolean {
            if (handleGamepadKey(event)) return true
            return super.dispatchKeyEvent(event)
        }
        override fun onGenericMotionEvent(event: MotionEvent): Boolean {
            if (handleGamepadMotion(event)) return true
            return super.onGenericMotionEvent(event)
        }
    }

    private fun addKeyCatcher() {
        val view = KeyCatcherView(this).apply {
            isFocusable = true
            isFocusableInTouchMode = true
            // Фикс HyperOS / Android 16: если фокус отобрала игра — возвращаем
            setOnFocusChangeListener { v, hasFocus ->
                if (!hasFocus) {
                    v.postDelayed({ runCatching { v.requestFocus() } }, 250)
                }
            }
        }
        val params = WindowManager.LayoutParams(
            1, 1,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = 0; y = 0
        }
        windowManager.addView(view, params)
        view.post { view.requestFocus() }
        keyCatcherView = view
    }
EOF

echo "✅ u06_overlay_p1.sh done"

#!/usr/bin/env bash
set -euo pipefail

mkdir -p app/src/main/java/com/example/gamepadmapper

# ============================================================
# Models.kt (с полями видимости и настройками турбо)
# ============================================================
cat << 'EOF' > app/src/main/java/com/example/gamepadmapper/Models.kt
package com.example.gamepadmapper

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

data class OverlayControl(
    val id: String = UUID.randomUUID().toString(),
    val type: String,              // "button", "left_stick", "right_stick"
    val binding: String,           // "A", "L1+A", "TURBO:A", "LEFT_STICK", ...
    val xNorm: Float = 0.5f,
    val yNorm: Float = 0.5f,
    val radiusNorm: Float = 0.075f,
    val sensitivity: Int = 5,
    val visibleInGame: Boolean = true,
    val opacity: Float = 1.0f,
    val showOnlyWhenPressed: Boolean = false
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("type", type)
        put("binding", binding)
        put("xNorm", xNorm.toDouble())
        put("yNorm", yNorm.toDouble())
        put("radiusNorm", radiusNorm.toDouble())
        put("sensitivity", sensitivity)
        put("visibleInGame", visibleInGame)
        put("opacity", opacity.toDouble())
        put("showOnlyWhenPressed", showOnlyWhenPressed)
    }

    companion object {
        fun fromJson(obj: JSONObject): OverlayControl = OverlayControl(
            id = obj.optString("id", UUID.randomUUID().toString()),
            type = obj.optString("type", "button"),
            binding = obj.optString("binding", "A"),
            xNorm = obj.optDouble("xNorm", 0.5).toFloat().coerceIn(0f, 1f),
            yNorm = obj.optDouble("yNorm", 0.5).toFloat().coerceIn(0f, 1f),
            radiusNorm = obj.optDouble("radiusNorm", 0.075).toFloat().coerceIn(0.03f, 0.25f),
            sensitivity = obj.optInt("sensitivity", 5).coerceIn(1, 20),
            visibleInGame = obj.optBoolean("visibleInGame", true),
            opacity = obj.optDouble("opacity", 1.0).toFloat().coerceIn(0.05f, 1f),
            showOnlyWhenPressed = obj.optBoolean("showOnlyWhenPressed", false)
        )
    }
}

data class ProfileSettings(
    val deadzone: Float = 0.15f,
    val cameraSensitivity: Int = 5,
    val rightStickMode: String = "SWIPE",
    val jitterEnabled: Boolean = true,
    val stealthMode: Boolean = true,
    val opacityInPlay: Float = 0.35f,
    val globalShowButtons: Boolean = true,
    val turboIntervalMs: Int = 90
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("deadzone", deadzone.toDouble())
        put("cameraSensitivity", cameraSensitivity)
        put("rightStickMode", rightStickMode)
        put("jitterEnabled", jitterEnabled)
        put("stealthMode", stealthMode)
        put("opacityInPlay", opacityInPlay.toDouble())
        put("globalShowButtons", globalShowButtons)
        put("turboIntervalMs", turboIntervalMs)
    }

    companion object {
        fun fromJson(obj: JSONObject): ProfileSettings = ProfileSettings(
            deadzone = obj.optDouble("deadzone", 0.15).toFloat().coerceIn(0f, 0.30f),
            cameraSensitivity = obj.optInt("cameraSensitivity", 5).coerceIn(1, 20),
            rightStickMode = obj.optString("rightStickMode", "SWIPE"),
            jitterEnabled = obj.optBoolean("jitterEnabled", true),
            stealthMode = obj.optBoolean("stealthMode", true),
            opacityInPlay = obj.optDouble("opacityInPlay", 0.35).toFloat().coerceIn(0.05f, 1f),
            globalShowButtons = obj.optBoolean("globalShowButtons", true),
            turboIntervalMs = obj.optInt("turboIntervalMs", 90).coerceIn(30, 300)
        )
    }
}

data class AppProfile(
    val packageName: String,
    val appName: String,
    val template: String = "SHOOTER",
    val settings: ProfileSettings = ProfileSettings(),
    val controls: List<OverlayControl> = emptyList()
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("packageName", packageName)
        put("appName", appName)
        put("template", template)
        put("settings", settings.toJson())
        val arr = JSONArray()
        controls.forEach { arr.put(it.toJson()) }
        put("controls", arr)
    }

    companion object {
        fun fromJson(obj: JSONObject): AppProfile {
            val settings = obj.optJSONObject("settings")?.let { ProfileSettings.fromJson(it) } ?: ProfileSettings()
            val arr = obj.optJSONArray("controls") ?: JSONArray()
            val list = ArrayList<OverlayControl>()
            for (i in 0 until arr.length()) {
                arr.optJSONObject(i)?.let { list.add(OverlayControl.fromJson(it)) }
            }
            return AppProfile(
                packageName = obj.optString("packageName", ""),
                appName = obj.optString("appName", "Unknown"),
                template = obj.optString("template", "SHOOTER"),
                settings = settings,
                controls = list
            )
        }
    }
}

object DefaultTemplates {

    fun templateDisplayName(template: String): String = when (template) {
        "SHOOTER" -> "Шутер (FPS/TPS)"
        "RACING" -> "Гонки"
        "2D" -> "2D / Платформер"
        else -> "Пользовательский"
    }

    fun createControls(template: String): List<OverlayControl> {
        return when (template) {
            "SHOOTER" -> listOf(
                OverlayControl(type = "left_stick", binding = "LEFT_STICK", xNorm = 0.18f, yNorm = 0.72f, radiusNorm = 0.11f, sensitivity = 5),
                OverlayControl(type = "right_stick", binding = "RIGHT_STICK", xNorm = 0.82f, yNorm = 0.72f, radiusNorm = 0.11f, sensitivity = 5),
                OverlayControl(type = "button", binding = "A", xNorm = 0.90f, yNorm = 0.32f, radiusNorm = 0.045f),
                OverlayControl(type = "button", binding = "B", xNorm = 0.80f, yNorm = 0.23f, radiusNorm = 0.045f),
                OverlayControl(type = "button", binding = "X", xNorm = 0.80f, yNorm = 0.41f, radiusNorm = 0.045f),
                OverlayControl(type = "button", binding = "Y", xNorm = 0.70f, yNorm = 0.32f, radiusNorm = 0.045f),
                OverlayControl(type = "button", binding = "L1", xNorm = 0.16f, yNorm = 0.17f, radiusNorm = 0.045f),
                OverlayControl(type = "button", binding = "R1", xNorm = 0.84f, yNorm = 0.17f, radiusNorm = 0.045f),
                OverlayControl(type = "button", binding = "L2", xNorm = 0.16f, yNorm = 0.07f, radiusNorm = 0.045f),
                OverlayControl(type = "button", binding = "R2", xNorm = 0.84f, yNorm = 0.07f, radiusNorm = 0.045f),
                OverlayControl(type = "button", binding = "D-UP", xNorm = 0.33f, yNorm = 0.17f, radiusNorm = 0.038f),
                OverlayControl(type = "button", binding = "D-DOWN", xNorm = 0.33f, yNorm = 0.29f, radiusNorm = 0.038f),
                OverlayControl(type = "button", binding = "D-LEFT", xNorm = 0.27f, yNorm = 0.23f, radiusNorm = 0.038f),
                OverlayControl(type = "button", binding = "D-RIGHT", xNorm = 0.39f, yNorm = 0.23f, radiusNorm = 0.038f),
                OverlayControl(type = "button", binding = "START", xNorm = 0.54f, yNorm = 0.08f, radiusNorm = 0.04f),
                OverlayControl(type = "button", binding = "SELECT", xNorm = 0.46f, yNorm = 0.08f, radiusNorm = 0.04f)
            )
            "RACING" -> listOf(
                OverlayControl(type = "left_stick", binding = "LEFT_STICK", xNorm = 0.17f, yNorm = 0.62f, radiusNorm = 0.12f, sensitivity = 5),
                OverlayControl(type = "button", binding = "L2", xNorm = 0.14f, yNorm = 0.24f, radiusNorm = 0.055f),
                OverlayControl(type = "button", binding = "R2", xNorm = 0.86f, yNorm = 0.24f, radiusNorm = 0.055f),
                OverlayControl(type = "button", binding = "A", xNorm = 0.86f, yNorm = 0.78f, radiusNorm = 0.05f),
                OverlayControl(type = "button", binding = "B", xNorm = 0.73f, yNorm = 0.86f, radiusNorm = 0.05f),
                OverlayControl(type = "button", binding = "X", xNorm = 0.73f, yNorm = 0.70f, radiusNorm = 0.05f),
                OverlayControl(type = "button", binding = "Y", xNorm = 0.60f, yNorm = 0.78f, radiusNorm = 0.05f),
                OverlayControl(type = "button", binding = "L1", xNorm = 0.26f, yNorm = 0.14f, radiusNorm = 0.045f),
                OverlayControl(type = "button", binding = "R1", xNorm = 0.74f, yNorm = 0.14f, radiusNorm = 0.045f),
                OverlayControl(type = "button", binding = "START", xNorm = 0.50f, yNorm = 0.08f, radiusNorm = 0.04f)
            )
            "2D" -> listOf(
                OverlayControl(type = "button", binding = "D-UP", xNorm = 0.18f, yNorm = 0.58f, radiusNorm = 0.045f),
                OverlayControl(type = "button", binding = "D-DOWN", xNorm = 0.18f, yNorm = 0.82f, radiusNorm = 0.045f),
                OverlayControl(type = "button", binding = "D-LEFT", xNorm = 0.08f, yNorm = 0.70f, radiusNorm = 0.045f),
                OverlayControl(type = "button", binding = "D-RIGHT", xNorm = 0.28f, yNorm = 0.70f, radiusNorm = 0.045f),
                OverlayControl(type = "button", binding = "A", xNorm = 0.90f, yNorm = 0.76f, radiusNorm = 0.05f),
                OverlayControl(type = "button", binding = "B", xNorm = 0.78f, yNorm = 0.64f, radiusNorm = 0.05f),
                OverlayControl(type = "button", binding = "X", xNorm = 0.78f, yNorm = 0.88f, radiusNorm = 0.05f),
                OverlayControl(type = "button", binding = "Y", xNorm = 0.66f, yNorm = 0.76f, radiusNorm = 0.05f),
                OverlayControl(type = "button", binding = "L1", xNorm = 0.14f, yNorm = 0.20f, radiusNorm = 0.045f),
                OverlayControl(type = "button", binding = "R1", xNorm = 0.86f, yNorm = 0.20f, radiusNorm = 0.045f),
                OverlayControl(type = "button", binding = "START", xNorm = 0.54f, yNorm = 0.08f, radiusNorm = 0.04f),
                OverlayControl(type = "button", binding = "SELECT", xNorm = 0.44f, yNorm = 0.08f, radiusNorm = 0.04f)
            )
            else -> emptyList()
        }
    }

    fun createProfile(packageName: String, appName: String, template: String): AppProfile {
        val settings = when (template) {
            "RACING" -> ProfileSettings(deadzone = 0.12f, cameraSensitivity = 4, jitterEnabled = true, stealthMode = true)
            "2D" -> ProfileSettings(deadzone = 0.20f, cameraSensitivity = 5, jitterEnabled = false, stealthMode = false)
            else -> ProfileSettings(deadzone = 0.15f, cameraSensitivity = 5, jitterEnabled = true, stealthMode = true)
        }
        return AppProfile(
            packageName = packageName,
            appName = appName,
            template = template,
            settings = settings,
            controls = createControls(template)
        )
    }
}

class ProfileStore(context: Context) {

    private val prefs = context.getSharedPreferences("mantis_mapper_store", Context.MODE_PRIVATE)

    fun getAllProfiles(): List<AppProfile> {
        val raw = prefs.getString("library_json", null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            val result = ArrayList<AppProfile>()
            for (i in 0 until arr.length()) {
                arr.optJSONObject(i)?.let { result.add(AppProfile.fromJson(it)) }
            }
            result
        } catch (e: Exception) {
            emptyList()
        }
    }

    fun saveAllProfiles(profiles: List<AppProfile>) {
        val arr = JSONArray()
        profiles.forEach { arr.put(it.toJson()) }
        prefs.edit().putString("library_json", arr.toString()).apply()
    }

    fun saveProfile(profile: AppProfile) {
        val list = getAllProfiles().toMutableList()
        val idx = list.indexOfFirst { it.packageName == profile.packageName }
        if (idx >= 0) list[idx] = profile else list.add(profile)
        saveAllProfiles(list)
    }

    fun getProfile(packageName: String): AppProfile? =
        getAllProfiles().firstOrNull { it.packageName == packageName }

    fun deleteProfile(packageName: String) {
        val list = getAllProfiles().filterNot { it.packageName == packageName }
        saveAllProfiles(list)
    }

    fun exportLibraryJson(): String {
        val arr = JSONArray()
        getAllProfiles().forEach { arr.put(it.toJson()) }
        val root = JSONObject().apply {
            put("app", "GamepadMapperPro")
            put("formatVersion", 1)
            put("profiles", arr)
        }
        return root.toString(2)
    }

    fun importLibraryJson(json: String): Int {
        val root = JSONObject(json)
        val arr = root.optJSONArray("profiles") ?: JSONArray()
        val current = getAllProfiles().toMutableMap()
        var imported = 0
        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            val p = AppProfile.fromJson(obj)
            if (p.packageName.isNotEmpty()) {
                current[p.packageName] = p
                imported++
            }
        }
        saveAllProfiles(current.values.toList())
        return imported
    }

    fun resetAll() {
        prefs.edit().remove("library_json").apply()
    }
}
EOF

# ============================================================
# OverlayService.kt (финальная версия с видимостью, фиксами и турбо)
# ============================================================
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
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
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
import android.widget.HorizontalScrollView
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

    data class ControlExt(
        val id: String,
        var type: String,
        var combo: MutableList<String>,
        var turbo: Boolean,
        var xNorm: Float,
        var yNorm: Float,
        var radiusNorm: Float,
        var sensitivity: Int,
        var visibleInGame: Boolean = true,
        var opacity: Float = 1.0f,
        var showOnlyWhenPressed: Boolean = false
    ) {
        fun toOverlayControl(): OverlayControl {
            val b = (if (turbo) "TURBO:" else "") + combo.joinToString("+")
            return OverlayControl(
                id = id,
                type = type,
                binding = b,
                xNorm = xNorm,
                yNorm = yNorm,
                radiusNorm = radiusNorm,
                sensitivity = sensitivity,
                visibleInGame = visibleInGame,
                opacity = opacity,
                showOnlyWhenPressed = showOnlyWhenPressed
            )
        }

        fun label(): String {
            val base = combo.joinToString("+")
            return if (turbo) "$base⚡" else base
        }

        companion object {
            fun fromOverlayControl(c: OverlayControl): ControlExt {
                val raw = c.binding
                val turbo = raw.startsWith("TURBO:")
                val clean = if (turbo) raw.removePrefix("TURBO:") else raw
                val list = clean.split("+").filter { it.isNotBlank() }.toMutableList()
                if (list.isEmpty()) list.add("A")
                return ControlExt(
                    id = c.id,
                    type = c.type,
                    combo = list,
                    turbo = turbo,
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
        val ext: ControlExt,
        val view: View,
        var params: WindowManager.LayoutParams,
        val pointerId: Int
    ) {
        @Volatile var isDown: Boolean = false
        var turboJob: Job? = null
    }

    private val cardBg = Color.parseColor("#171B24")
    private val innerBg = Color.parseColor("#0B0E15")
    private val neonCyan = Color.parseColor("#00E5FF")
    private val neonGreen = Color.parseColor("#00E676")
    private val neonRed = Color.parseColor("#FF5252")
    private val amber = Color.parseColor("#FFD740")
    private val textPrimary = Color.parseColor("#F1F5F9")
    private val textSecondary = Color.parseColor("#94A3B8")

    private lateinit var windowManager: WindowManager
    private lateinit var profileStore: ProfileStore
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile private var currentProfile: AppProfile? = null
    @Volatile private var inputService: IInputService? = null
    private var userServiceArgs: Shizuku.UserServiceArgs? = null

    @Volatile private var mode: Mode = Mode.SETUP
    @Volatile private var toolbarVisible: Boolean = false
    @Volatile private var buttonsHidden: Boolean = false
    private var profileLoaded: Boolean = false
    @Volatile private var virtualMouseActive: Boolean = false
    @Volatile private var cursorX: Float = 0f
    @Volatile private var cursorY: Float = 0f

    private val controls = CopyOnWriteArrayList<ControlExt>()
    private val widgets = CopyOnWriteArrayList<WidgetView>()
    private var nextPointerId = 1

    @Volatile private var gamepadLx = 0f
    @Volatile private var gamepadLy = 0f
    @Volatile private var gamepadRx = 0f
    @Volatile private var gamepadRy = 0f
    private var rawL2 = 0f
    private var rawR2 = 0f

    private val keyTokens = mutableSetOf<String>()
    private val axisTokens = mutableSetOf<String>()

    private var capturingWidget: WidgetView? = null
    private val tempCombo = mutableListOf<String>()
    private var captureLabelView: TextView? = null
    private var captureTimeoutJob: Job? = null

    private var keyCatcherView: View? = null
    private var menuButtonView: View? = null
    private var menuButtonParams: WindowManager.LayoutParams? = null
    private var toolbarView: View? = null
    private var cursorView: View? = null
    private var cursorParams: WindowManager.LayoutParams? = null
    private var editPopupView: View? = null
    private var settingsPopupView: View? = null

    private val serviceScope = CoroutineScope(Dispatchers.IO + SupervisorJob())
    private var leftStickJob: Job? = null
    private var rightStickJob: Job? = null
    @Volatile private var leftStickActivePointer: Int? = null
    @Volatile private var rightStickActive: Boolean = false
    private val activeInjectedPointers = mutableSetOf<Int>()

    private val serviceConnection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
            inputService = IInputService.Stub.asInterface(binder)
        }

        override fun onServiceDisconnected(name: ComponentName?) {
            inputService = null
        }
    }

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
        profileStore = ProfileStore(this)

        createNotificationChannel()
        startForegroundWithType()

        bindInputUserService()
        addKeyCatcher()
        addMenuButton()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action
        if (action == ACTION_TOGGLE_VISIBILITY) {
            toggleButtonsHidden()
            return START_STICKY
        }

        val profileJson = intent?.getStringExtra("profile_json")
        val pkg = intent?.getStringExtra("package_name")
        val openSetup = intent?.getBooleanExtra("start_in_setup", false) ?: false

        val incomingProfile: AppProfile? = when {
            profileJson != null -> try {
                AppProfile.fromJson(JSONObject(profileJson))
            } catch (e: Exception) {
                null
            }
            pkg != null -> profileStore.getProfile(pkg) ?: defaultProfile(pkg)
            else -> null
        }

        if (incomingProfile != null) {
            getSharedPreferences("overlay_state", MODE_PRIVATE).edit()
                .putString("last_profile_json", incomingProfile.toJson().toString())
                .apply()

            val isSame = currentProfile?.toJson()?.toString() == incomingProfile.toJson().toString()
            if (!profileLoaded || !isSame) {
                currentProfile = incomingProfile
                loadProfileIntoEngine(incomingProfile)
                if (!profileLoaded) {
                    startStickLoops()
                    profileLoaded = true
                }
            }

            val shouldSetup = openSetup ||
                incomingProfile.packageName == "com.example.default" ||
                incomingProfile.controls.isEmpty()

            mode = if (shouldSetup) Mode.SETUP else Mode.PLAY
            buttonsHidden = !incomingProfile.settings.globalShowButtons
            applyMode()
            if (mode == Mode.SETUP) showToolbar() else hideToolbar()
        } else if (!profileLoaded) {
            val saved = getSharedPreferences("overlay_state", MODE_PRIVATE)
                .getString("last_profile_json", null)
            val profile = saved?.let {
                try { AppProfile.fromJson(JSONObject(it)) } catch (e: Exception) { null }
            } ?: defaultProfile(null)
            currentProfile = profile
            loadProfileIntoEngine(profile)
            startStickLoops()
            profileLoaded = true
            mode = if (profile.controls.isEmpty()) Mode.SETUP else Mode.PLAY
            buttonsHidden = !profile.settings.globalShowButtons
            applyMode()
        }

        return START_STICKY
    }

    private fun defaultProfile(pkg: String?): AppProfile {
        return DefaultTemplates.createProfile(
            packageName = pkg ?: "com.example.default",
            appName = "По умолчанию",
            template = "SHOOTER"
        )
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        closeEditPopup()
        closeSettingsPopup()
        hideToolbar()

        val sw = screenW()
        val sh = screenH()

        widgets.forEach { w ->
            val size = widgetSizePx(w.ext)
            w.params.width = size
            w.params.height = size
            val cx = (w.ext.xNorm * sw).roundToInt()
            val cy = (w.ext.yNorm * sh).roundToInt()
            w.params.x = (cx - size / 2).coerceIn(0, max(0, sw - size))
            w.params.y = (cy - size / 2).coerceIn(0, max(0, sh - size))
            runCatching { windowManager.updateViewLayout(w.view, w.params) }
            updateWidgetLabel(w)
        }

        menuButtonParams?.let { p ->
            val size = p.width
            p.x = p.x.coerceIn(0, max(0, sw - size))
            p.y = p.y.coerceIn(0, max(0, sh - size))
            menuButtonView?.let { runCatching { windowManager.updateViewLayout(it, p) } }
        }

        if (virtualMouseActive) {
            cursorX = cursorX.coerceIn(0f, sw.toFloat())
            cursorY = cursorY.coerceIn(0f, sh.toFloat())
            updateCursorPosition()
        }

        if (mode == Mode.SETUP && profileLoaded) {
            showToolbar()
        }
    }

    override fun onDestroy() {
        serviceScope.cancel()
        releaseAllInjectedPointers()
        stopAllTurbo()
        closeEditPopup()
        closeSettingsPopup()
        hideToolbar()

        widgets.forEach { runCatching { windowManager.removeView(it.view) } }
        widgets.clear()
        controls.clear()

        menuButtonView?.let { runCatching { windowManager.removeView(it) } }
        menuButtonView = null
        keyCatcherView?.let { runCatching { windowManager.removeView(it) } }
        keyCatcherView = null
        cursorView?.let { runCatching { windowManager.removeView(it) } }
        cursorView = null

        runCatching { stopForeground(STOP_FOREGROUND_REMOVE) }
        userServiceArgs?.let {
            runCatching { Shizuku.unbindUserService(it, serviceConnection, true) }
        }
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    // ================= Notification =================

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
            if (buttonsHidden) "Кнопки скрыты (нажмите, чтобы показать)"
            else "Оверлей активен · режим: ${if (mode == Mode.PLAY) "Игра" else "Настройка"}"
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
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
            )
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

    // ================= Shizuku =================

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

    // ================= KeyCatcher =================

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
        }
        val params = WindowManager.LayoutParams(
            1, 1,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = 0
            y = 0
        }
        windowManager.addView(view, params)
        view.post { view.requestFocus() }
        keyCatcherView = view
    }

    // ================= Плавающая иконка =================

    private fun addMenuButton() {
        val btn = TextView(this).apply {
            text = "🎮"
            textSize = 20f
            gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            background = circleDrawable(
                Color.parseColor("#CC101520"),
                Color.parseColor("#CC00E5FF")
            )
        }
        val size = dp(56)
        val params = WindowManager.LayoutParams(
            size, size,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = dp(12)
            y = dp(180)
        }

        var startX = 0
        var startY = 0
        var touchX = 0f
        var touchY = 0f
        var moved = false

        btn.setOnTouchListener { v, event ->
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    startX = params.x
                    startY = params.y
                    touchX = event.rawX
                    touchY = event.rawY
                    moved = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - touchX
                    val dy = event.rawY - touchY
                    if (abs(dx) > dp(8) || abs(dy) > dp(8)) moved = true
                    params.x = (startX + dx.toInt()).coerceIn(0, max(0, screenW() - v.width))
                    params.y = (startY + dy.toInt()).coerceIn(0, max(0, screenH() - v.height))
                    windowManager.updateViewLayout(v, params)
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (!moved) {
                        if (mode == Mode.PLAY) {
                            mode = Mode.SETUP
                            applyMode()
                        }
                        if (toolbarVisible) hideToolbar() else showToolbar()
                    } else {
                        val sw = screenW()
                        val targetX = if (params.x + v.width / 2 < sw / 2) dp(8)
                        else sw - v.width - dp(8)
                        params.x = targetX
                        windowManager.updateViewLayout(v, params)
                    }
                    true
                }
                else -> false
            }
        }

        windowManager.addView(btn, params)
        menuButtonView = btn
        menuButtonParams = params
    }

    // ================= Toolbar =================

    private fun showToolbar() {
        hideToolbar()
        toolbarVisible = true

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(6), dp(4), dp(6), dp(4))
            background = roundedRectDrawable(
                Color.parseColor("#DD111622"),
                Color.parseColor("#AA00E5FF"),
                14
            )
        }

        val scroll = HorizontalScrollView(this).apply {
            horizontalScrollBarEnabled = false
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        scroll.addView(row)
        root.addView(scroll)

        fun addToolBtn(label: String, color: Int = neonCyan, onClick: () -> Unit) {
            val b = Button(this).apply {
                text = label
                textSize = 11f
                isAllCaps = false
                setTextColor(color)
                background = roundedRectDrawable(
                    Color.parseColor("#221B24"),
                    Color.parseColor("#4400E5FF"),
                    10
                )
                stateListAnimator = null
                minimumWidth = 0
                minimumHeight = 0
                setPadding(dp(7), 0, dp(7), 0)
                setOnClickListener { onClick() }
            }
            val lp = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                dp(34)
            ).apply { marginEnd = dp(5) }
            row.addView(b, lp)
        }

        addToolBtn("+Кнопка") { addNewButton() }
        addToolBtn("+L") { addNewStick("left_stick") }
        addToolBtn("+R") { addNewStick("right_stick") }
        addToolBtn("⚙") { showSettingsPopup() }
        addToolBtn("👁") { toggleButtonsHidden() }
        addToolBtn(if (mode == Mode.SETUP) "▶ Игра" else "✎") {
            mode = if (mode == Mode.SETUP) Mode.PLAY else Mode.SETUP
            if (mode == Mode.PLAY) {
                saveCurrentProfile(silent = true)
                applyMode()
                hideToolbar()
            } else {
                applyMode()
                showToolbar()
            }
        }

        // Кнопка сворачивания закреплена справа — всегда видна и не перекрывается
        val btnCollapse = Button(this).apply {
            text = "✓"
            textSize = 15f
            isAllCaps = false
            setTextColor(Color.parseColor("#0D0F14"))
            background = roundedRectDrawable(neonGreen, neonGreen, 10)
            stateListAnimator = null
            minimumWidth = 0
            minimumHeight = 0
            setPadding(0, 0, 0, 0)
            setOnClickListener {
                saveCurrentProfile(silent = true)
                mode = Mode.PLAY
                applyMode()
                hideToolbar()
            }
        }
        root.addView(btnCollapse, LinearLayout.LayoutParams(dp(44), dp(36)).apply {
            marginStart = dp(4)
        })

        val width = (screenW() - dp(16)).coerceAtLeast(dp(280))
        val params = WindowManager.LayoutParams(
            width,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
            y = dp(10)
        }

        windowManager.addView(root, params)
        toolbarView = root
    }

    private fun hideToolbar() {
        toolbarVisible = false
        toolbarView?.let { runCatching { windowManager.removeView(it) } }
        toolbarView = null
    }

    // ================= Загрузка / сохранение профиля =================

    private fun loadProfileIntoEngine(profile: AppProfile) {
        closeEditPopup()
        closeSettingsPopup()
        hideToolbar()
        releaseAllInjectedPointers()
        stopAllTurbo()

        widgets.forEach { runCatching { windowManager.removeView(it.view) } }
        widgets.clear()
        controls.clear()

        profile.controls.forEach { c ->
            val ext = ControlExt.fromOverlayControl(c)
            controls.add(ext)
            createWidgetView(ext)
        }

        buttonsHidden = !profile.settings.globalShowButtons
        updateWidgetAppearance()
        updateNotification()
    }

    private fun saveCurrentProfile(silent: Boolean = false) {
        val base = currentProfile ?: return
        val updated = base.copy(controls = controls.map { it.toOverlayControl() })
        currentProfile = updated
        profileStore.saveProfile(updated)
        if (!silent) {
            Toast.makeText(this, "Профиль сохранён", Toast.LENGTH_SHORT).show()
        }
    }

    private fun widgetSizePx(ext: ControlExt): Int {
        val sw = screenW()
        val raw = (ext.radiusNorm * 2f * sw).roundToInt()
        val minSize = if (ext.type == "button") dp(34) else dp(96)
        val maxSize = if (ext.type == "button") dp(110) else dp(170)
        return raw.coerceIn(minSize, maxSize)
    }

    private fun createWidgetView(ext: ControlExt) {
        val size = widgetSizePx(ext)
        val tv = TextView(this).apply {
            text = if (ext.type == "button") ext.label()
            else if (ext.type == "left_stick") "L"
            else "R"
            textSize = if (ext.type == "button") 11f else 22f
            gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            background = if (ext.type == "button") {
                circleDrawable(Color.parseColor("#CC161C28"), Color.parseColor("#CC00E5FF"))
            } else {
                circleDrawable(Color.parseColor("#66111628"), Color.parseColor("#AA00E5FF"))
            }
        }

        val sw = screenW()
        val sh = screenH()
        val cx = (ext.xNorm * sw).roundToInt()
        val cy = (ext.yNorm * sh).roundToInt()

        val params = WindowManager.LayoutParams(
            size, size,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = (cx - size / 2).coerceIn(0, max(0, sw - size))
            y = (cy - size / 2).coerceIn(0, max(0, sh - size))
        }

        val widget = WidgetView(ext, tv, params, nextPointerId++)
        attachWidgetTouch(widget)
        windowManager.addView(tv, params)
        widgets.add(widget)
    }

    private fun updateWidgetLabel(w: WidgetView) {
        if (w.view is TextView) {
            val tv = w.view as TextView
            tv.text = when (w.ext.type) {
                "button" -> w.ext.label()
                "left_stick" -> "L"
                else -> "R"
            }
        }
    }

    private fun addNewButton() {
        val ext = ControlExt(
            id = UUID.randomUUID().toString(),
            type = "button",
            combo = mutableListOf("A"),
            turbo = false,
            xNorm = 0.5f,
            yNorm = 0.55f,
            radiusNorm = 0.045f,
            sensitivity = 5,
            visibleInGame = true,
            opacity = 1.0f,
            showOnlyWhenPressed = false
        )
        controls.add(ext)
        createWidgetView(ext)
        applyMode()
        updateWidgetAppearance()
    }

    private fun addNewStick(type: String) {
        if (controls.any { it.type == type }) {
            Toast.makeText(
                this,
                if (type == "left_stick") "Левый стик уже есть" else "Правый стик уже есть",
                Toast.LENGTH_SHORT
            ).show()
            return
        }
        val ext = ControlExt(
            id = UUID.randomUUID().toString(),
            type = type,
            combo = mutableListOf(if (type == "left_stick") "LEFT_STICK" else "RIGHT_STICK"),
            turbo = false,
            xNorm = if (type == "left_stick") 0.18f else 0.82f,
            yNorm = 0.72f,
            radiusNorm = 0.11f,
            sensitivity = 5,
            visibleInGame = true,
            opacity = 1.0f,
            showOnlyWhenPressed = false
        )
        controls.add(ext)
        createWidgetView(ext)
        applyMode()
        updateWidgetAppearance()
    }

    // ================= Взаимодействие с виджетами =================

    private fun attachWidgetTouch(widget: WidgetView) {
        var startX = 0
        var startY = 0
        var touchX = 0f
        var touchY = 0f
        var downTime = 0L
        var moved = false

        widget.view.setOnTouchListener { v, event ->
            if (mode != Mode.SETUP) return@setOnTouchListener false

            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    startX = widget.params.x
                    startY = widget.params.y
                    touchX = event.rawX
                    touchY = event.rawY
                    downTime = SystemClock.uptimeMillis()
                    moved = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - touchX
                    val dy = event.rawY - touchY
                    if (abs(dx) > dp(8) || abs(dy) > dp(8)) moved = true
                    val sw = screenW()
                    val sh = screenH()
                    widget.params.x = (startX + dx.toInt()).coerceIn(0, max(0, sw - v.width))
                    widget.params.y = (startY + dy.toInt()).coerceIn(0, max(0, sh - v.height))
                    windowManager.updateViewLayout(v, widget.params)

                    widget.ext.xNorm = ((widget.params.x + v.width / 2f) / sw).coerceIn(0f, 1f)
                    widget.ext.yNorm = ((widget.params.y + v.height / 2f) / sh).coerceIn(0f, 1f)
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (!moved && SystemClock.uptimeMillis() - downTime < 450) {
                        openEditPopup(widget)
                    }
                    true
                }
                else -> false
            }
        }
    }

    // ================= Редактор виджета (с видимостью) =================

    private fun openEditPopup(widget: WidgetView) {
        closeEditPopup()
        closeSettingsPopup()

        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14), dp(12), dp(14), dp(12))
            background = roundedRectDrawable(cardBg, neonCyan, 16)
        }

        val title = TextView(this).apply {
            text = "Настройка: ${widget.ext.label()}"
            setTextColor(neonCyan)
            textSize = 13f
            setPadding(0, 0, 0, dp(8))
        }
        content.addView(title)

        val captureText = TextView(this).apply {
            text = "Текущая привязка: ${widget.ext.combo.joinToString("+")}"
            setTextColor(textPrimary)
            textSize = 12.5f
            setPadding(0, 0, 0, dp(8))
        }
        content.addView(captureText)
        captureLabelView = captureText

        val btnCapture = Button(this).apply {
            text = "Назначить кнопку / комбо"
            textSize = 12f
            isAllCaps = false
            setTextColor(Color.parseColor("#0D0F14"))
            background = roundedRectDrawable(neonCyan, neonCyan, 10)
            stateListAnimator = null
            setOnClickListener {
                capturingWidget = widget
                tempCombo.clear()
                captureText.text = "Нажмите 1 или 2 кнопки на геймпаде..."
            }
        }
        content.addView(btnCapture, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, dp(38)
        ).apply { bottomMargin = dp(8) })

        val btnApplyCapture = Button(this).apply {
            text = "Применить захваченное"
            textSize = 11.5f
            isAllCaps = false
            setTextColor(neonGreen)
            background = roundedRectDrawable(innerBg, neonGreen, 10)
            stateListAnimator = null
            setOnClickListener {
                if (tempCombo.isNotEmpty()) {
                    widget.ext.combo.clear()
                    widget.ext.combo.addAll(tempCombo)
                    widget.ext.turbo = false
                    updateWidgetLabel(widget)
                    captureText.text = "Новая привязка: ${widget.ext.combo.joinToString("+")}"
                    title.text = "Настройка: ${widget.ext.label()}"
                    capturingWidget = null
                    updateWidgetAppearance()
                }
            }
        }
        content.addView(btnApplyCapture, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, dp(36)
        ).apply { bottomMargin = dp(8) })

        val btnTurbo = Button(this).apply {
            text = if (widget.ext.turbo) "Турбо: ВКЛ (авто-тапы)" else "Турбо: ВЫКЛ"
            textSize = 12f
            isAllCaps = false
            setTextColor(amber)
            background = roundedRectDrawable(innerBg, amber, 10)
            stateListAnimator = null
            setOnClickListener {
                widget.ext.turbo = !widget.ext.turbo
                text = if (widget.ext.turbo) "Турбо: ВКЛ (авто-тапы)" else "Турбо: ВЫКЛ"
                updateWidgetLabel(widget)
                title.text = "Настройка: ${widget.ext.label()}"
            }
        }
        content.addView(btnTurbo, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, dp(36)
        ).apply { bottomMargin = dp(8) })

        // Видимость в игре
        val btnVisible = Button(this).apply {
            text = if (widget.ext.visibleInGame) "Видимость в игре: ВКЛ" else "Видимость в игре: ВЫКЛ"
            textSize = 12f
            isAllCaps = false
            setTextColor(neonGreen)
            background = roundedRectDrawable(innerBg, neonGreen, 10)
            stateListAnimator = null
            setOnClickListener {
                widget.ext.visibleInGame = !widget.ext.visibleInGame
                text = if (widget.ext.visibleInGame) "Видимость в игре: ВКЛ" else "Видимость в игре: ВЫКЛ"
                updateWidgetAppearance()
            }
        }
        content.addView(btnVisible, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, dp(36)
        ).apply { bottomMargin = dp(8) })

        // Прозрачность конкретного виджета
        val opLabel = TextView(this).apply {
            text = "Прозрачность виджета: ${(widget.ext.opacity * 100).roundToInt()}%"
            setTextColor(textPrimary)
            textSize = 12f
        }
        content.addView(opLabel)
        val opSeek = SeekBar(this).apply {
            max = 95
            progress = ((widget.ext.opacity * 100f - 5f).coerceIn(0f, 95f)).roundToInt()
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(sb: SeekBar?, p: Int, fromUser: Boolean) {
                    val pct = 5 + p
                    widget.ext.opacity = pct / 100f
                    opLabel.text = "Прозрачность виджета: $pct%"
                    updateWidgetAppearance()
                }
                override fun onStartTrackingTouch(sb: SeekBar?) {}
                override fun onStopTrackingTouch(sb: SeekBar?) {}
            })
        }
        content.addView(opSeek)

        // Показывать только при нажатии
        val btnOnlyPressed = Button(this).apply {
            text = if (widget.ext.showOnlyWhenPressed) "Только при нажатии: ВКЛ" else "Только при нажатии: ВЫКЛ"
            textSize = 12f
            isAllCaps = false
            setTextColor(neonCyan)
            background = roundedRectDrawable(innerBg, neonCyan, 10)
            stateListAnimator = null
            setOnClickListener {
                widget.ext.showOnlyWhenPressed = !widget.ext.showOnlyWhenPressed
                text = if (widget.ext.showOnlyWhenPressed) "Только при нажатии: ВКЛ" else "Только при нажатии: ВЫКЛ"
                updateWidgetAppearance()
            }
        }
        content.addView(btnOnlyPressed, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, dp(36)
        ).apply {
            topMargin = dp(6)
            bottomMargin = dp(8)
        })

        // Размер
        val sizeLabel = TextView(this).apply {
            text = "Размер: ${"%.1f".format(widget.ext.radiusNorm * 100f)}%"
            setTextColor(textPrimary)
            textSize = 12f
        }
        content.addView(sizeLabel)
        val sizeSeek = SeekBar(this).apply {
            max = 100
            progress = (((widget.ext.radiusNorm - 0.03f) / 0.12f) * 100f).roundToInt().coerceIn(0, 100)
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(sb: SeekBar?, p: Int, fromUser: Boolean) {
                    val newRad = 0.03f + (p / 100f) * 0.12f
                    widget.ext.radiusNorm = newRad
                    sizeLabel.text = "Размер: ${"%.1f".format(newRad * 100f)}%"
                    val newSize = widgetSizePx(widget.ext)
                    val sw = screenW()
                    val sh = screenH()
                    widget.params.width = newSize
                    widget.params.height = newSize
                    val cx = (widget.ext.xNorm * sw).roundToInt()
                    val cy = (widget.ext.yNorm * sh).roundToInt()
                    widget.params.x = (cx - newSize / 2).coerceIn(0, max(0, sw - newSize))
                    widget.params.y = (cy - newSize / 2).coerceIn(0, max(0, sh - newSize))
                    runCatching { windowManager.updateViewLayout(widget.view, widget.params) }
                }
                override fun onStartTrackingTouch(sb: SeekBar?) {}
                override fun onStopTrackingTouch(sb: SeekBar?) {}
            })
        }
        content.addView(sizeSeek)

        val bottomRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.END
            setPadding(0, dp(8), 0, 0)
        }
        val btnDelete = Button(this).apply {
            text = "Удалить"
            textSize = 11.5f
            isAllCaps = false
            setTextColor(neonRed)
            background = roundedRectDrawable(innerBg, Color.parseColor("#66FF5252"), 10)
            stateListAnimator = null
            setOnClickListener {
                closeEditPopup()
                deleteWidget(widget)
            }
        }
        val btnClose = Button(this).apply {
            text = "Готово"
            textSize = 11.5f
            isAllCaps = false
            setTextColor(neonCyan)
            background = roundedRectDrawable(innerBg, neonCyan, 10)
            stateListAnimator = null
            setOnClickListener {
                closeEditPopup()
                saveCurrentProfile(silent = true)
            }
        }
        bottomRow.addView(btnDelete, LinearLayout.LayoutParams(dp(90), dp(34)).apply {
            marginEnd = dp(8)
        })
        bottomRow.addView(btnClose, LinearLayout.LayoutParams(dp(90), dp(34)))
        content.addView(bottomRow)

        val scroll = ScrollView(this).apply {
            isFillViewport = true
            addView(content)
        }

        val sw = screenW()
        val sh = screenH()
        val popupW = dp(300)
        val popupH = min(dp(540), sh - dp(100))
        val cx = (widget.ext.xNorm * sw).roundToInt()
        val cy = (widget.ext.yNorm * sh).roundToInt()
        val px = if (cx + popupW + dp(16) < sw) cx + dp(20) else max(dp(8), cx - popupW - dp(12))
        val py = (cy - popupH / 2).coerceIn(dp(60), max(dp(60), sh - popupH - dp(20)))

        val params = WindowManager.LayoutParams(
            popupW,
            popupH,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = px
            y = py
        }

        windowManager.addView(scroll, params)
        editPopupView = scroll
    }

    private fun closeEditPopup() {
        capturingWidget = null
        tempCombo.clear()
        captureTimeoutJob?.cancel()
        editPopupView?.let { runCatching { windowManager.removeView(it) } }
        editPopupView = null
        captureLabelView = null
    }

    private fun deleteWidget(widget: WidgetView) {
        stopTurbo(widget)
        if (widget.isDown) {
            inputService?.pointerUp(widget.pointerId)
            activeInjectedPointers.remove(widget.pointerId)
            widget.isDown = false
        }
        widgets.remove(widget)
        controls.removeAll { it.id == widget.ext.id }
        runCatching { windowManager.removeView(widget.view) }
    }

    // ================= Настройки (глобальная видимость, прозрачность, deadzone, sens, турбо) =================

    private fun showSettingsPopup() {
        closeSettingsPopup()
        closeEditPopup()

        val profile = currentProfile ?: return
        val settings = profile.settings
        var globalShow = !buttonsHidden

        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(14), dp(16), dp(14))
            background = roundedRectDrawable(cardBg, neonCyan, 16)
        }

        content.addView(TextView(this).apply {
            text = "НАСТРОЙКИ ВИДИМОСТИ И КАМЕРЫ"
            setTextColor(neonCyan)
            textSize = 12f
            setPadding(0, 0, 0, dp(10))
        })

        // Глобальный показ кнопок
        var btnGlobal: Button? = null
        btnGlobal = Button(this).apply {
            text = if (globalShow) "Глобально показывать кнопки: ВКЛ" else "Глобально показывать кнопки: ВЫКЛ"
            textSize = 12f
            isAllCaps = false
            setTextColor(neonGreen)
            background = roundedRectDrawable(innerBg, neonGreen, 10)
            stateListAnimator = null
            setOnClickListener {
                globalShow = !globalShow
                buttonsHidden = !globalShow
                text = if (globalShow) "Глобально показывать кнопки: ВКЛ" else "Глобально показывать кнопки: ВЫКЛ"
                updateWidgetAppearance()
            }
        }
        content.addView(btnGlobal, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, dp(38)
        ).apply { bottomMargin = dp(8) })

        // Общая прозрачность 5–100%
        val opLabel = TextView(this).apply {
            text = "Общая прозрачность кнопок в игре: ${(settings.opacityInPlay * 100).roundToInt()}%"
            setTextColor(textPrimary)
            textSize = 12.5f
        }
        content.addView(opLabel)
        val opSeek = SeekBar(this).apply {
            max = 95
            progress = ((settings.opacityInPlay * 100f - 5f).coerceIn(0f, 95f)).roundToInt()
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(sb: SeekBar?, p: Int, fromUser: Boolean) {
                    opLabel.text = "Общая прозрачность кнопок в игре: ${5 + p}%"
                }
                override fun onStartTrackingTouch(sb: SeekBar?) {}
                override fun onStopTrackingTouch(sb: SeekBar?) {}
            })
        }
        content.addView(opSeek)

        // Пресеты прозрачности
        val presetRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, 0, 0, dp(6))
        }
        listOf(25, 50, 75, 100).forEach { pct ->
            val b = Button(this).apply {
                text = "$pct%"
                textSize = 10.5f
                isAllCaps = false
                setTextColor(neonCyan)
                background = roundedRectDrawable(innerBg, Color.parseColor("#4400E5FF"), 8)
                stateListAnimator = null
                minimumWidth = 0
                minimumHeight = 0
                setPadding(dp(4), 0, dp(4), 0)
                setOnClickListener {
                    opSeek.progress = (pct - 5).coerceIn(0, 95)
                }
            }
            presetRow.addView(b, LinearLayout.LayoutParams(0, dp(30), 1f).apply {
                marginEnd = dp(4)
            })
        }
        content.addView(presetRow)

        // Deadzone 0–30%
        val dzLabel = TextView(this).apply {
            text = "Мёртвая зона стиков: ${(settings.deadzone * 100).roundToInt()}%"
            setTextColor(textPrimary)
            textSize = 12.5f
        }
        content.addView(dzLabel)
        val dzSeek = SeekBar(this).apply {
            max = 30
            progress = (settings.deadzone * 100f).roundToInt().coerceIn(0, 30)
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(sb: SeekBar?, p: Int, fromUser: Boolean) {
                    dzLabel.text = "Мёртвая зона стиков: $p%"
                }
                override fun onStartTrackingTouch(sb: SeekBar?) {}
                override fun onStopTrackingTouch(sb: SeekBar?) {}
            })
        }
        content.addView(dzSeek)

        // Чувствительность правого стика 1–20
        val sensLabel = TextView(this).apply {
            text = "Чувствительность R-стика: ${settings.cameraSensitivity}"
            setTextColor(textPrimary)
            textSize = 12.5f
        }
        content.addView(sensLabel)
        val sensSeek = SeekBar(this).apply {
            max = 19
            progress = (settings.cameraSensitivity - 1).coerceIn(0, 19)
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(sb: SeekBar?, p: Int, fromUser: Boolean) {
                    sensLabel.text = "Чувствительность R-стика: ${p + 1}"
                }
                override fun onStartTrackingTouch(sb: SeekBar?) {}
                override fun onStopTrackingTouch(sb: SeekBar?) {}
            })
        }
        content.addView(sensSeek)

        // Турбо интервал 40–200 мс
        val turboLabel = TextView(this).apply {
            text = "Турбо интервал: ${settings.turboIntervalMs} мс"
            setTextColor(textPrimary)
            textSize = 12.5f
        }
        content.addView(turboLabel)
        val turboSeek = SeekBar(this).apply {
            max = 160
            progress = (settings.turboIntervalMs - 40).coerceIn(0, 160)
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(sb: SeekBar?, p: Int, fromUser: Boolean) {
                    turboLabel.text = "Турбо интервал: ${p + 40} мс"
                }
                override fun onStartTrackingTouch(sb: SeekBar?) {}
                override fun onStopTrackingTouch(sb: SeekBar?) {}
            })
        }
        content.addView(turboSeek)

        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.END
            setPadding(0, dp(10), 0, 0)
        }
        val btnCancel = Button(this).apply {
            text = "Отмена"
            textSize = 11.5f
            isAllCaps = false
            setTextColor(textSecondary)
            background = roundedRectDrawable(innerBg, textSecondary, 10)
            stateListAnimator = null
            setOnClickListener { closeSettingsPopup() }
        }
        val btnOk = Button(this).apply {
            text = "Применить"
            textSize = 11.5f
            isAllCaps = false
            setTextColor(Color.parseColor("#0D0F14"))
            background = roundedRectDrawable(neonCyan, neonCyan, 10)
            stateListAnimator = null
            setOnClickListener {
                val newGlobalShow = globalShow
                val newOpacity = (5 + opSeek.progress) / 100f
                val newDz = dzSeek.progress / 100f
                val newSens = sensSeek.progress + 1
                val newTurboMs = turboSeek.progress + 40

                val updatedSettings = settings.copy(
                    globalShowButtons = newGlobalShow,
                    opacityInPlay = newOpacity.coerceIn(0.05f, 1f),
                    deadzone = newDz.coerceIn(0f, 0.30f),
                    cameraSensitivity = newSens,
                    turboIntervalMs = newTurboMs.coerceIn(30, 300)
                )
                buttonsHidden = !newGlobalShow
                currentProfile = currentProfile?.copy(settings = updatedSettings)
                controls.filter { it.type == "right_stick" }.forEach { it.sensitivity = newSens }
                closeSettingsPopup()
                applyMode()
                updateWidgetAppearance()
                saveCurrentProfile(silent = true)
                Toast.makeText(this@OverlayService, "Настройки применены", Toast.LENGTH_SHORT).show()
            }
        }
        row.addView(btnCancel, LinearLayout.LayoutParams(dp(90), dp(34)).apply {
            marginEnd = dp(8)
        })
        row.addView(btnOk, LinearLayout.LayoutParams(dp(100), dp(34)))
        content.addView(row)

        val scroll = ScrollView(this).apply {
            isFillViewport = true
            addView(content)
        }

        val sh = screenH()
        val popupW = dp(310)
        val popupH = min(dp(560), sh - dp(80))

        val params = WindowManager.LayoutParams(
            popupW,
            popupH,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.CENTER
        }
        windowManager.addView(scroll, params)
        settingsPopupView = scroll
    }

    private fun closeSettingsPopup() {
        settingsPopupView?.let { runCatching { windowManager.removeView(it) } }
        settingsPopupView = null
    }

    // ================= Режим SETUP / PLAY =================

    private fun applyMode() {
        val play = (mode == Mode.PLAY)
        widgets.forEach { w ->
            w.params.flags = if (play) {
                w.params.flags or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE
            } else {
                w.params.flags and WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE.inv()
            }
            runCatching { windowManager.updateViewLayout(w.view, w.params) }
        }

        menuButtonParams?.let { mp ->
            val size = if (play) dp(26) else dp(56)
            mp.width = size
            mp.height = size
            menuButtonView?.let { v ->
                if (v is TextView) {
                    v.textSize = if (play) 11f else 20f
                    v.alpha = if (play) 0.28f else 0.92f
                }
                runCatching { windowManager.updateViewLayout(v, mp) }
            }
        }

        if (play) {
            hideToolbar()
            closeEditPopup()
            closeSettingsPopup()
            if (virtualMouseActive) {
                virtualMouseActive = false
                hideCursorView()
            }
            releaseAllInjectedPointers()
            stopAllTurbo()
        } else {
            if (virtualMouseActive) {
                virtualMouseActive = false
                hideCursorView()
            }
        }

        updateWidgetAppearance()
        updateNotification()
    }

    private fun updateWidgetAppearance() {
        val play = (mode == Mode.PLAY)
        val settings = currentProfile?.settings ?: ProfileSettings()
        widgets.forEach { w ->
            val alpha = if (!play) {
                1f
            } else {
                if (buttonsHidden || !settings.globalShowButtons) {
                    0.02f
                } else if (!w.ext.visibleInGame) {
                    0.0f
                } else {
                    val base = (settings.opacityInPlay * w.ext.opacity).coerceIn(0.02f, 1f)
                    if (w.ext.showOnlyWhenPressed) {
                        if (isWidgetActiveNow(w)) max(base, 0.85f).coerceAtMost(1f) else 0.08f
                    } else {
                        base
                    }
                }
            }
            w.view.alpha = alpha
        }
    }

    private fun requestUpdateWidgetAppearance() {
        mainHandler.post { updateWidgetAppearance() }
    }

    private fun isWidgetActiveNow(w: WidgetView): Boolean {
        return when (w.ext.type) {
            "button" -> w.isDown
            "left_stick" -> leftStickActivePointer == w.pointerId
            "right_stick" -> rightStickActive
            else -> false
        }
    }

    private fun releaseAllInjectedPointers() {
        activeInjectedPointers.toList().forEach { id ->
            inputService?.pointerUp(id)
        }
        activeInjectedPointers.clear()
        widgets.forEach { it.isDown = false }
        leftStickActivePointer = null
        rightStickActive = false
    }

    private fun stopAllTurbo() {
        widgets.forEach { stopTurbo(it) }
    }

    private fun stopTurbo(w: WidgetView) {
        w.turboJob?.cancel()
        w.turboJob = null
    }

    // ================= Ввод геймпада =================

    private fun handleGamepadKey(event: KeyEvent): Boolean {
        val token = keyCodeToToken(event.keyCode) ?: return false

        if (event.action == KeyEvent.ACTION_DOWN) {
            if (event.repeatCount > 0) return true

            if (capturingWidget != null) {
                captureToken(token)
                return true
            }

            if (token == "L3" || token == "R3") {
                if (mode == Mode.PLAY) toggleVirtualMouse()
                return true
            }

            if (virtualMouseActive && token == "A" && mode == Mode.PLAY) {
                val cx = cursorX.coerceIn(0f, screenW().toFloat())
                val cy = cursorY.coerceIn(0f, screenH().toFloat())
                inputService?.injectTap(cx, cy)
                return true
            }

            keyTokens.add(token)
            refreshControlStates()
            return true
        }

        if (event.action == KeyEvent.ACTION_UP) {
            keyTokens.remove(token)
            refreshControlStates()
            return true
        }
        return false
    }

    private fun handleGamepadMotion(event: MotionEvent): Boolean {
        val src = event.source
        if ((src and InputDevice.SOURCE_JOYSTICK) != InputDevice.SOURCE_JOYSTICK &&
            (src and InputDevice.SOURCE_GAMEPAD) != InputDevice.SOURCE_GAMEPAD) {
            return false
        }

        val dead = 0.05f
        val lx = if (abs(event.getAxisValue(MotionEvent.AXIS_X)) < dead) 0f else event.getAxisValue(MotionEvent.AXIS_X)
        val ly = if (abs(event.getAxisValue(MotionEvent.AXIS_Y)) < dead) 0f else event.getAxisValue(MotionEvent.AXIS_Y)
        val rx = if (abs(event.getAxisValue(MotionEvent.AXIS_Z)) < dead) 0f else event.getAxisValue(MotionEvent.AXIS_Z)
        val ry = if (abs(event.getAxisValue(MotionEvent.AXIS_RZ)) < dead) 0f else event.getAxisValue(MotionEvent.AXIS_RZ)
        val l2 = max(event.getAxisValue(MotionEvent.AXIS_LTRIGGER), event.getAxisValue(MotionEvent.AXIS_BRAKE))
        val r2 = max(event.getAxisValue(MotionEvent.AXIS_RTRIGGER), event.getAxisValue(MotionEvent.AXIS_GAS))
        val hatX = event.getAxisValue(MotionEvent.AXIS_HAT_X)
        val hatY = event.getAxisValue(MotionEvent.AXIS_HAT_Y)

        gamepadLx = lx
        gamepadLy = ly
        gamepadRx = rx
        gamepadRy = ry
        rawL2 = l2
        rawR2 = r2

        updateAxisToken("L2", l2 > 0.5f)
        updateAxisToken("R2", r2 > 0.5f)
        updateAxisToken("D-LEFT", hatX < -0.5f)
        updateAxisToken("D-RIGHT", hatX > 0.5f)
        updateAxisToken("D-UP", hatY < -0.5f)
        updateAxisToken("D-DOWN", hatY > 0.5f)

        if (capturingWidget != null) {
            if (l2 > 0.5f) captureToken("L2")
            if (r2 > 0.5f) captureToken("R2")
            if (hatX < -0.5f) captureToken("D-LEFT")
            if (hatX > 0.5f) captureToken("D-RIGHT")
            if (hatY < -0.5f) captureToken("D-UP")
            if (hatY > 0.5f) captureToken("D-DOWN")
        }

        refreshControlStates()
        return true
    }

    private fun updateAxisToken(token: String, pressed: Boolean) {
        if (pressed) axisTokens.add(token) else axisTokens.remove(token)
    }

    private fun isTokenPressed(token: String): Boolean =
        token in keyTokens || token in axisTokens

    private fun keyCodeToToken(keyCode: Int): String? = when (keyCode) {
        KeyEvent.KEYCODE_BUTTON_A -> "A"
        KeyEvent.KEYCODE_BUTTON_B -> "B"
        KeyEvent.KEYCODE_BUTTON_X -> "X"
        KeyEvent.KEYCODE_BUTTON_Y -> "Y"
        KeyEvent.KEYCODE_BUTTON_L1 -> "L1"
        KeyEvent.KEYCODE_BUTTON_R1 -> "R1"
        KeyEvent.KEYCODE_BUTTON_L2 -> "L2"
        KeyEvent.KEYCODE_BUTTON_R2 -> "R2"
        KeyEvent.KEYCODE_BUTTON_THUMBL -> "L3"
        KeyEvent.KEYCODE_BUTTON_THUMBR -> "R3"
        KeyEvent.KEYCODE_BUTTON_START -> "START"
        KeyEvent.KEYCODE_BUTTON_SELECT -> "SELECT"
        KeyEvent.KEYCODE_DPAD_UP -> "D-UP"
        KeyEvent.KEYCODE_DPAD_DOWN -> "D-DOWN"
        KeyEvent.KEYCODE_DPAD_LEFT -> "D-LEFT"
        KeyEvent.KEYCODE_DPAD_RIGHT -> "D-RIGHT"
        else -> null
    }

    private fun captureToken(token: String) {
        val w = capturingWidget ?: return
        if (tempCombo.contains(token)) return
        tempCombo.add(token)
        if (tempCombo.size > 2) {
            tempCombo.removeAt(0)
        }
        captureLabelView?.text = "Захвачено: ${tempCombo.joinToString("+")} (нажмите «Применить»)"
        if (tempCombo.size == 2) {
            captureTimeoutJob?.cancel()
            captureTimeoutJob = serviceScope.launch {
                delay(700)
                launch(Dispatchers.Main) {
                    if (capturingWidget == w && tempCombo.isNotEmpty()) {
                        w.ext.combo.clear()
                        w.ext.combo.addAll(tempCombo)
                        updateWidgetLabel(w)
                        captureLabelView?.text = "Привязка: ${w.ext.combo.joinToString("+")}"
                        capturingWidget = null
                    }
                }
            }
        }
    }

    // ================= Виртуальный курсор =================

    private fun toggleVirtualMouse() {
        virtualMouseActive = !virtualMouseActive
        if (virtualMouseActive) {
            cursorX = screenW() / 2f
            cursorY = screenH() / 2f
            showCursorView()
            Toast.makeText(
                this,
                "Виртуальный курсор ВКЛ (L-стик — движение, A — клик)",
                Toast.LENGTH_SHORT
            ).show()
        } else {
            hideCursorView()
            Toast.makeText(this, "Виртуальный курсор ВЫКЛ", Toast.LENGTH_SHORT).show()
        }
    }

    private fun showCursorView() {
        if (cursorView != null) return
        val size = dp(42)
        val cv = TextView(this).apply {
            text = "✛"
            textSize = 20f
            gravity = Gravity.CENTER
            setTextColor(neonCyan)
            background = circleDrawable(Color.parseColor("#44111628"), neonCyan)
        }
        val params = WindowManager.LayoutParams(
            size, size,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = (cursorX - size / 2).roundToInt().coerceIn(0, max(0, screenW() - size))
            y = (cursorY - size / 2).roundToInt().coerceIn(0, max(0, screenH() - size))
        }
        windowManager.addView(cv, params)
        cursorView = cv
        cursorParams = params
    }

    private fun updateCursorPosition() {
        val cv = cursorView ?: return
        val p = cursorParams ?: return
        p.x = (cursorX - cv.width / 2).roundToInt().coerceIn(0, max(0, screenW() - cv.width))
        p.y = (cursorY - cv.height / 2).roundToInt().coerceIn(0, max(0, screenH() - cv.height))
        runCatching { windowManager.updateViewLayout(cv, p) }
    }

    private fun hideCursorView() {
        cursorView?.let { runCatching { windowManager.removeView(it) } }
        cursorView = null
        cursorParams = null
    }

    // ================= Кнопки и турбо =================

    private fun refreshControlStates() {
        if (mode != Mode.PLAY || capturingWidget != null) return

        widgets.forEach { w ->
            if (w.ext.type != "button") return@forEach
            val active = w.ext.combo.isNotEmpty() && w.ext.combo.all { isTokenPressed(it) }

            if (active && !w.isDown) {
                setWidgetDown(w, true)
            } else if (!active && w.isDown) {
                setWidgetDown(w, false)
            }
        }
    }

    private fun setWidgetDown(w: WidgetView, down: Boolean) {
        if (down) {
            w.isDown = true
            val sw = screenW()
            val sh = screenH()
            val cx = w.ext.xNorm * sw
            val cy = w.ext.yNorm * sh

            if (w.ext.turbo) {
                w.turboJob?.cancel()
                val intervalMs = (currentProfile?.settings?.turboIntervalMs ?: 90).coerceIn(30, 300)
                w.turboJob = serviceScope.launch {
                    while (isActive && w.isDown) {
                        val id = w.pointerId
                        inputService?.pointerDown(id, cx, cy)
                        activeInjectedPointers.add(id)
                        delay(intervalMs.toLong() / 2)
                        inputService?.pointerUp(id)
                        activeInjectedPointers.remove(id)
                        delay(intervalMs.toLong() / 2)
                    }
                }
            } else {
                inputService?.pointerDown(w.pointerId, cx, cy)
                activeInjectedPointers.add(w.pointerId)
            }
        } else {
            w.isDown = false
            stopTurbo(w)
            inputService?.pointerUp(w.pointerId)
            activeInjectedPointers.remove(w.pointerId)
        }
        requestUpdateWidgetAppearance()
    }

    // ================= Стики и курсор (60 Гц) =================

    private fun startStickLoops() {
        leftStickJob?.cancel()
        rightStickJob?.cancel()

        leftStickJob = serviceScope.launch {
            while (isActive) {
                updateLeftStickAndCursor()
                delay(16)
            }
        }
        rightStickJob = serviceScope.launch {
            while (isActive) {
                updateRightStick()
            }
        }
    }

    private fun deadzoneValue(): Float =
        currentProfile?.settings?.deadzone ?: 0.15f

    private fun updateLeftStickAndCursor() {
        if (mode != Mode.PLAY) {
            releaseLeftStickPointer()
            return
        }

        val dz = deadzoneValue()
        val lx = if (abs(gamepadLx) < dz) 0f else gamepadLx
        val ly = if (abs(gamepadLy) < dz) 0f else gamepadLy

        if (virtualMouseActive) {
            if (lx != 0f || ly != 0f) {
                val speed = 20f
                cursorX = (cursorX + lx * speed).coerceIn(0f, screenW().toFloat())
                cursorY = (cursorY + ly * speed).coerceIn(0f, screenH().toFloat())
                mainHandler.post { updateCursorPosition() }
            }
            releaseLeftStickPointer()
            return
        }

        val widget = widgets.firstOrNull { it.ext.type == "left_stick" }
        if (widget == null) {
            releaseLeftStickPointer()
            return
        }
        val sw = screenW().toFloat()
        val sh = screenH().toFloat()
        val cx = widget.ext.xNorm * sw
        val cy = widget.ext.yNorm * sh
        val radius = max(dp(48).toFloat(), widget.ext.radiusNorm * sw * 1.15f)

        if (lx != 0f || ly != 0f) {
            val px = cx + lx * radius
            val py = cy + ly * radius
            if (leftStickActivePointer == null) {
                leftStickActivePointer = widget.pointerId
                inputService?.pointerDown(widget.pointerId, px, py)
                activeInjectedPointers.add(widget.pointerId)
                requestUpdateWidgetAppearance()
            } else {
                inputService?.pointerMove(widget.pointerId, px, py)
            }
        } else {
            releaseLeftStickPointer()
        }
    }

    private fun releaseLeftStickPointer() {
        val id = leftStickActivePointer ?: return
        inputService?.pointerUp(id)
        activeInjectedPointers.remove(id)
        leftStickActivePointer = null
        requestUpdateWidgetAppearance()
    }

    private suspend fun updateRightStick() {
        if (mode != Mode.PLAY || virtualMouseActive) {
            if (rightStickActive) {
                rightStickActive = false
                requestUpdateWidgetAppearance()
            }
            delay(16)
            return
        }

        val widget = widgets.firstOrNull { it.ext.type == "right_stick" }
        if (widget == null) {
            if (rightStickActive) {
                rightStickActive = false
                requestUpdateWidgetAppearance()
            }
            delay(16)
            return
        }

        val dz = deadzoneValue()
        val rx = if (abs(gamepadRx) < dz) 0f else gamepadRx
        val ry = if (abs(gamepadRy) < dz) 0f else gamepadRy
        if (rx == 0f && ry == 0f) {
            if (rightStickActive) {
                rightStickActive = false
                requestUpdateWidgetAppearance()
            }
            delay(16)
            return
        }

        val settings = currentProfile?.settings ?: ProfileSettings()
        val sensitivity = widget.ext.sensitivity.coerceIn(1, 20)
        val dist = sensitivity * 24f

        val sw = screenW().toFloat()
        val sh = screenH().toFloat()
        val cx = widget.ext.xNorm * sw
        val cy = widget.ext.yNorm * sh

        val jitterScale = if (settings.jitterEnabled) 1f else 0f
        val jx = ((Math.random() - 0.5) * 8.0 * jitterScale).toFloat()
        val jy = ((Math.random() - 0.5) * 8.0 * jitterScale).toFloat()
        val endX = cx + rx * dist + jx
        val endY = cy + ry * dist + jy

        rightStickActive = true
        requestUpdateWidgetAppearance()

        inputService?.pointerDown(widget.pointerId, cx, cy)
        activeInjectedPointers.add(widget.pointerId)

        try {
            val steps = 3
            val c1x = cx + (endX - cx) * 0.33f
            val c1y = cy + (endY - cy) * 0.33f + ((Math.random() - 0.5) * 14.0 * jitterScale).toFloat()
            val c2x = cx + (endX - cx) * 0.66f
            val c2y = cy + (endY - cy) * 0.66f + ((Math.random() - 0.5) * 14.0 * jitterScale).toFloat()

            for (i in 1..steps) {
                val t = i.toFloat() / steps
                val mt = 1f - t
                val px = mt * mt * mt * cx + 3 * mt * mt * t * c1x + 3 * mt * t * t * c2x + t * t * t * endX
                val py = mt * mt * mt * cy + 3 * mt * mt * t * c1y + 3 * mt * t * t * c2y + t * t * t * endY
                inputService?.pointerMove(widget.pointerId, px, py)
                delay((4..10).random().toLong())
            }
        } finally {
            inputService?.pointerUp(widget.pointerId)
            activeInjectedPointers.remove(widget.pointerId)
            rightStickActive = false
            requestUpdateWidgetAppearance()
        }

        delay((6..16).random().toLong())
    }

    // ================= Утилиты =================

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).roundToInt()

    @Suppress("DEPRECATION")
    private fun screenSize(): Pair<Int, Int> {
        val dm = DisplayMetrics()
        val wm = getSystemService(WINDOW_SERVICE) as WindowManager
        wm.defaultDisplay.getRealMetrics(dm)
        return dm.widthPixels to dm.heightPixels
    }

    private fun screenW(): Int = screenSize().first

    private fun screenH(): Int = screenSize().second

    private fun circleDrawable(fill: Int, stroke: Int): GradientDrawable =
        GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(fill)
            setStroke(dp(2), stroke)
        }

    private fun roundedRectDrawable(fill: Int, stroke: Int, radiusDp: Int): GradientDrawable =
        GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dp(radiusDp).toFloat()
            setColor(fill)
            setStroke(dp(1), stroke)
        }

    companion object {
        private const val CHANNEL_ID = "gamepad_mapper_overlay_channel"
        private const val NOTIFICATION_ID = 42
        private const val ACTION_TOGGLE_VISIBILITY = "com.example.gamepadmapper.ACTION_TOGGLE_VISIBILITY"
    }
}
EOF

echo "✅ update_visibility.sh: Models.kt и OverlayService.kt обновлены."
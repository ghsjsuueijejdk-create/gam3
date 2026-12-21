#!/usr/bin/env bash
set -euo pipefail
mkdir -p app/src/main/java/com/example/gamepadmapper
rm -f app/src/main/java/com/example/gamepadmapper/OverlayModels.kt app/src/main/java/com/example/gamepadmapper/Models.kt

cat << 'EOF' > app/src/main/java/com/example/gamepadmapper/OverlayModels.kt
package com.example.gamepadmapper

import android.view.View

enum class ControlType { BUTTON, STICK }

data class OverlayControl(
    val id: String,
    val type: ControlType,
    var x: Float,
    var y: Float,
    var size: Float,
    var binding: String,
    var deadzone: Float = 0.15f,
    var sensitivity: Float = 1.0f,
    var view: View? = null
)
EOF

cat << 'EOF' > app/src/main/java/com/example/gamepadmapper/OverlayService.kt
package com.example.gamepadmapper

import android.app.*
import android.content.*
import android.content.pm.PackageManager
import android.graphics.*
import android.graphics.drawable.GradientDrawable
import android.os.*
import android.view.*
import android.widget.*
import rikka.shizuku.Shizuku
import kotlin.math.abs
import kotlin.math.hypot

class OverlayService : Service() {

    private lateinit var wm: WindowManager
    private val mainHandler = Handler(Looper.getMainLooper())
    private var toolbarView: View? = null
    private var bubbleView: View? = null
    private var settingsView: View? = null

    private var editMode = true
    private val controls = mutableListOf<OverlayControl>()
    private var selectedControl: OverlayControl? = null

    private var inputService: IInputService? = null
    private var shizukuBound = false

    private val pressedTokens = mutableSetOf<String>()
    private val axisValues = mutableMapOf<String, Float>()
    private val activeKeyPointers = mutableMapOf<String, Int>()
    private var nextPointerId = 10

    private val stickStates = mutableMapOf<String, StickState>()
    private data class StickState(var active: Boolean = false, var pointerId: Int = -1, var curX: Float = 0f, var curY: Float = 0f)

    private var stickTickerRunning = false
    private val stickTicker = object : Runnable {
        override fun run() {
            if (!stickTickerRunning) return
            updateAllSticks()
            mainHandler.postDelayed(this, 16L)
        }
    }

    private val gamepadCallback = object : IGamepadCallback.Stub() {
        override fun onKeyEvent(token: String, pressed: Boolean) {
            mainHandler.post {
                if (pressed) pressedTokens.add(token) else pressedTokens.remove(token)
                handleGamepadKey(token, pressed)
                refreshControlStates()
            }
        }
        override fun onAxisEvent(axis: String, value: Float) {
            mainHandler.post {
                axisValues[axis] = value
                handleGamepadAxis(axis, value)
                refreshControlStates()
            }
        }
        override fun onGamepadConnection(connected: Boolean, name: String) {}
    }

    private val userServiceArgs by lazy {
        Shizuku.UserServiceArgs(ComponentName(packageName, InputUserService::class.java.name))
            .daemon(false).processNameSuffix("input").debuggable(false).version(1)
    }

    private val serviceConnection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, service: IBinder?) {
            inputService = IInputService.Stub.asInterface(service)
            shizukuBound = true
            try { inputService?.setGamepadCallback(gamepadCallback); inputService?.startGamepadMonitor() } catch (e: Exception) {}
        }
        override fun onServiceDisconnected(name: ComponentName?) { inputService = null; shizukuBound = false }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        wm = getSystemService(WINDOW_SERVICE) as WindowManager
        startForegroundNotification(); bindShizuku(); loadPreset(); createToolbar(); rebuildControls(); startStickTicker()
    }

    override fun onDestroy() {
        stickTickerRunning = false; mainHandler.removeCallbacks(stickTicker)
        releaseAllActiveTouches(); removeAllViews(); unbindShizuku(); super.onDestroy()
    }

    private fun startForegroundNotification() {
        val chId = "gamepad_overlay_ch"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).createNotificationChannel(
                NotificationChannel(chId, "Gamepad Overlay", NotificationManager.IMPORTANCE_LOW)
            )
        }
        val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) Notification.Builder(this, chId) else @Suppress("DEPRECATION") Notification.Builder(this)
        startForeground(101, b.setContentTitle("Gamepad Mapper").setContentText("Оверлей активен").setSmallIcon(android.R.drawable.ic_media_play).build())
    }

    private fun bindShizuku() {
        try {
            if (Shizuku.pingBinder() && Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED) {
                Shizuku.bindUserService(userServiceArgs, serviceConnection)
            }
        } catch (e: Exception) {}
    }

    private fun unbindShizuku() {
        try {
            if (shizukuBound) {
                inputService?.setGamepadCallback(null)
                Shizuku.unbindUserService(userServiceArgs, serviceConnection, true)
            }
        } catch (e: Exception) {}
    }

    private fun overlayType(): Int = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY else @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_PHONE
    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()
    private fun startStickTicker() { if (!stickTickerRunning) { stickTickerRunning = true; mainHandler.post(stickTicker) } }
    private fun allocatePointerId(): Int { val id = nextPointerId++; if (nextPointerId > 28) nextPointerId = 10; return id }
EOF
cat << 'EOF' >> app/src/main/java/com/example/gamepadmapper/OverlayService.kt

    private fun handleGamepadKey(token: String, pressed: Boolean) {
        if (editMode) return
        val svc = inputService ?: return
        val matching = controls.filter { it.type == ControlType.BUTTON && it.binding.equals(token, ignoreCase = true) }
        if (pressed) {
            for (c in matching) {
                val key = "${c.id}:$token"
                if (activeKeyPointers.containsKey(key)) continue
                val pid = allocatePointerId()
                activeKeyPointers[key] = pid
                try { svc.pointerDown(pid, c.x + c.size / 2f, c.y + c.size / 2f) } catch (e: Exception) {}
            }
        } else {
            for (c in matching) {
                val pid = activeKeyPointers.remove("${c.id}:$token") ?: continue
                try { svc.pointerUp(pid) } catch (e: Exception) {}
            }
        }
    }

    private fun handleGamepadAxis(axis: String, value: Float) {
        if (editMode) return
        if (axis == "HATX") { handleGamepadKey("D-LEFT", value < -0.5f); handleGamepadKey("D-RIGHT", value > 0.5f); return }
        if (axis == "HATY") { handleGamepadKey("D-UP", value < -0.5f); handleGamepadKey("D-DOWN", value > 0.5f); return }
        if (axis == "L2" || axis == "R2") {
            val pressed = value > 0.35f
            if (pressed && pressedTokens.add(axis)) handleGamepadKey(axis, true)
            else if (!pressed && pressedTokens.remove(axis)) handleGamepadKey(axis, false)
        }
    }

    private fun updateAllSticks() {
        if (editMode) return
        val svc = inputService ?: return
        for (c in controls.filter { it.type == ControlType.STICK }) {
            val isRight = c.binding.equals("RS", true) || c.binding.equals("R", true)
            val rawX = axisValues[if (isRight) "RX" else "LX"] ?: 0f
            val rawY = axisValues[if (isRight) "RY" else "LY"] ?: 0f
            val dz = c.deadzone.coerceIn(0f, 0.8f)
            val mag = hypot(rawX.toDouble(), rawY.toDouble()).toFloat()
            val st = stickStates.getOrPut(c.id) { StickState() }
            val cx = c.x + c.size / 2f
            val cy = c.y + c.size / 2f
            val rad = (c.size / 2f) * c.sensitivity.coerceIn(0.2f, 2.5f)
            if (mag > dz) {
                val sc = ((mag - dz) / (1f - dz)).coerceIn(0f, 1f)
                val tx = cx + (rawX / mag) * sc * rad
                val ty = cy + (rawY / mag) * sc * rad
                if (!st.active) {
                    st.active = true; st.pointerId = allocatePointerId(); st.curX = tx; st.curY = ty
                    try { svc.pointerDown(st.pointerId, tx, ty) } catch (e: Exception) {}
                } else if (abs(tx - st.curX) > 0.5f || abs(ty - st.curY) > 0.5f) {
                    st.curX = tx; st.curY = ty
                    try { svc.pointerMove(st.pointerId, tx, ty) } catch (e: Exception) {}
                }
            } else if (st.active) {
                val pid = st.pointerId; st.active = false; st.pointerId = -1
                try { svc.pointerUp(pid) } catch (e: Exception) {}
            }
        }
    }

    private fun releaseAllActiveTouches() {
        val svc = inputService
        for (e in activeKeyPointers) { try { svc?.pointerUp(e.value) } catch (ex: Exception) {} }
        activeKeyPointers.clear()
        for (e in stickStates) {
            if (e.value.active && e.value.pointerId >= 0) { try { svc?.pointerUp(e.value.pointerId) } catch (ex: Exception) {} }
            e.value.active = false; e.value.pointerId = -1
        }
        pressedTokens.clear()
    }

    private fun createToolbar() {
        removeToolbar()
        val bar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL; setPadding(dp(12), dp(6), dp(12), dp(6))
            background = GradientDrawable().apply { setColor(Color.parseColor("#E6141A24")); cornerRadius = dp(24).toFloat(); setStroke(dp(1), Color.parseColor("#33FFFFFF")) }
        }
        bar.addView(makePillButton("+Кнопка", Color.WHITE) { addControl(ControlType.BUTTON, "A") })
        bar.addView(makePillButton("+L", Color.WHITE) { addControl(ControlType.STICK, "LS") })
        bar.addView(makePillButton("+R", Color.WHITE) { addControl(ControlType.STICK, "RS") })
        bar.addView(makePillButton("⚙", Color.parseColor("#4FC3F7")) { toggleSettings() })
        bar.addView(makePillButton(if (editMode) "✓" else "✎", Color.parseColor("#4ADE80")) {
            editMode = !editMode
            if (!editMode) { closeSettings(); selectedControl = null } else releaseAllActiveTouches()
            savePreset(); createToolbar(); rebuildControls()
            Toast.makeText(this, if (editMode) "Режим настройки" else "Режим игры", Toast.LENGTH_SHORT).show()
        })
        bar.addView(makePillButton("—", Color.parseColor("#FBBF24")) { minimizeToolbar() })
        val lp = WindowManager.LayoutParams(-2, -2, overlayType(), 8 or 32 or 256, PixelFormat.TRANSLUCENT).apply { gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL; y = dp(18) }
        enableDrag(bar, lp); wm.addView(bar, lp); toolbarView = bar
    }

    private fun makePillButton(label: String, tc: Int, onClick: () -> Unit): TextView = TextView(this).apply {
        text = label; setTextColor(tc); textSize = 14f; typeface = Typeface.DEFAULT_BOLD; gravity = Gravity.CENTER
        minWidth = dp(44); minHeight = dp(40); setPadding(dp(10), dp(6), dp(10), dp(6)); setOnClickListener { onClick() }
    }

    private fun enableDrag(view: View, lp: WindowManager.LayoutParams) {
        var ix = 0; var iy = 0; var tx = 0f; var ty = 0f; var drag = false
        view.setOnTouchListener { _, ev ->
            when (ev.action) {
                MotionEvent.ACTION_DOWN -> { ix = lp.x; iy = lp.y; tx = ev.rawX; ty = ev.rawY; drag = false; false }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (ev.rawX - tx).toInt(); val dy = (ev.rawY - ty).toInt()
                    if (abs(dx) > 8 || abs(dy) > 8) drag = true
                    if (drag) { lp.x = ix + dx; lp.y = iy + dy; try { wm.updateViewLayout(view, lp) } catch (e: Exception) {}; true } else false
                }
                MotionEvent.ACTION_UP -> drag
                else -> false
            }
        }
    }

    private fun minimizeToolbar() {
        removeToolbar(); closeSettings()
        if (editMode) { editMode = false; savePreset(); rebuildControls() }
        val bubble = TextView(this).apply {
            text = "🎮"; textSize = 18f; gravity = Gravity.CENTER
            background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(Color.parseColor("#CC141A24")); setStroke(dp(1), Color.parseColor("#66FFFFFF")) }
            setOnClickListener { removeBubble(); createToolbar() }
        }
        val lp = WindowManager.LayoutParams(dp(46), dp(46), overlayType(), 8 or 32 or 256, PixelFormat.TRANSLUCENT).apply { gravity = Gravity.TOP or Gravity.START; x = dp(16); y = dp(80) }
        enableDrag(bubble, lp); wm.addView(bubble, lp); bubbleView = bubble
    }
EOF
cat << 'EOF' >> app/src/main/java/com/example/gamepadmapper/OverlayService.kt

    private fun addControl(type: ControlType, defBind: String) {
        val dm = resources.displayMetrics
        val sz = if (type == ControlType.STICK) dp(120) else dp(64)
        val c = OverlayControl("ctrl_${System.currentTimeMillis()}_${controls.size}", type, (dm.widthPixels - sz) / 2f, (dm.heightPixels - sz) / 2f, sz.toFloat(), defBind)
        controls.add(c); selectedControl = c; savePreset(); rebuildControls()
    }

    private fun rebuildControls() {
        for (c in controls) { c.view?.let { try { wm.removeView(it) } catch (e: Exception) {} }; c.view = null }
        for (c in controls) {
            val box = FrameLayout(this)
            val lbl = TextView(this).apply { text = c.binding; setTextColor(Color.WHITE); textSize = if (c.type == ControlType.STICK) 15f else 13f; typeface = Typeface.DEFAULT_BOLD; gravity = Gravity.CENTER }
            box.addView(lbl, FrameLayout.LayoutParams(-1, -1))
            val flags = if (editMode) (8 or 32 or 256) else (8 or 16 or 256)
            val lp = WindowManager.LayoutParams(c.size.toInt(), c.size.toInt(), overlayType(), flags, PixelFormat.TRANSLUCENT).apply { gravity = Gravity.TOP or Gravity.START; x = c.x.toInt(); y = c.y.toInt() }
            if (editMode) attachEditor(box, c, lp)
            wm.addView(box, lp); c.view = box
        }
        refreshControlStates()
    }

    private fun refreshControlStates() {
        for (c in controls) {
            val v = c.view ?: continue
            val sel = editMode && selectedControl?.id == c.id
            val act = if (c.type == ControlType.BUTTON) pressedTokens.any { it.equals(c.binding, true) } else stickStates[c.id]?.active == true
            val fill = when { act -> "#884ADE80"; editMode -> "#661E293B"; else -> "#331E293B" }
            val stroke = when { sel -> "#FF38BDF8"; act -> "#FF4ADE80"; editMode -> "#CCFFFFFF"; else -> "#66FFFFFF" }
            v.background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(Color.parseColor(fill)); setStroke(dp(if (sel) 3 else 2), Color.parseColor(stroke)) }
            ((v as? FrameLayout)?.getChildAt(0) as? TextView)?.text = c.binding
        }
    }

    private fun attachEditor(v: View, c: OverlayControl, lp: WindowManager.LayoutParams) {
        var ix = 0; var iy = 0; var tx = 0f; var ty = 0f; var moved = false
        v.setOnTouchListener { _, ev ->
            when (ev.action) {
                MotionEvent.ACTION_DOWN -> { selectedControl = c; refreshControlStates(); ix = lp.x; iy = lp.y; tx = ev.rawX; ty = ev.rawY; moved = false; true }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (ev.rawX - tx).toInt(); val dy = (ev.rawY - ty).toInt()
                    if (abs(dx) > 4 || abs(dy) > 4) moved = true
                    lp.x = ix + dx; lp.y = iy + dy; c.x = lp.x.toFloat(); c.y = lp.y.toFloat()
                    try { wm.updateViewLayout(v, lp) } catch (e: Exception) {}; true
                }
                MotionEvent.ACTION_UP -> { if (!moved) openConfig(c); savePreset(); true }
                else -> false
            }
        }
    }

    private fun openConfig(c: OverlayControl) {
        closeSettings()
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; setPadding(dp(16), dp(14), dp(16), dp(14))
            background = GradientDrawable().apply { setColor(Color.parseColor("#F0111827")); cornerRadius = dp(16).toFloat(); setStroke(dp(1), Color.parseColor("#44FFFFFF")) }
        }
        box.addView(TextView(this).apply { text = "Настройка: ${c.binding}"; setTextColor(Color.WHITE); textSize = 15f; typeface = Typeface.DEFAULT_BOLD })
        val keys = if (c.type == ControlType.STICK) listOf("LS", "RS") else listOf("A", "B", "X", "Y", "L1", "R1", "L2", "R2", "L3", "R3", "D-UP", "D-DOWN", "D-LEFT", "D-RIGHT", "START", "SELECT")
        for (chunk in keys.chunked(8)) {
            val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; setPadding(0, dp(6), 0, 0) }
            for (k in chunk) row.addView(makeChip(k, k == c.binding) { c.binding = k; savePreset(); refreshControlStates(); openConfig(c) })
            box.addView(row)
        }
        val szRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; setPadding(0, dp(6), 0, 0) }
        szRow.addView(makeChip("Размер −", false) { c.size = (c.size - dp(10)).coerceAtLeast(dp(36).toFloat()); savePreset(); rebuildControls() })
        szRow.addView(makeChip("Размер +", false) { c.size = (c.size + dp(10)).coerceAtMost(dp(240).toFloat()); savePreset(); rebuildControls() })
        if (c.type == ControlType.STICK) {
            szRow.addView(makeChip("Чувств. −", false) { c.sensitivity = (c.sensitivity - 0.15f).coerceAtLeast(0.3f); savePreset() })
            szRow.addView(makeChip("Чувств. +", false) { c.sensitivity = (c.sensitivity + 0.15f).coerceAtMost(2.5f); savePreset() })
        }
        box.addView(szRow)
        val actRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; setPadding(0, dp(8), 0, 0) }
        actRow.addView(makeChip("Удалить", false, Color.parseColor("#EF4444")) { c.view?.let { try { wm.removeView(it) } catch (e: Exception) {} }; controls.remove(c); savePreset(); closeSettings() })
        actRow.addView(makeChip("Закрыть", false, Color.parseColor("#38BDF8")) { closeSettings() })
        box.addView(actRow)
        val lp = WindowManager.LayoutParams(-2, -2, overlayType(), 8 or 256, PixelFormat.TRANSLUCENT).apply { gravity = Gravity.CENTER }
        wm.addView(box, lp); settingsView = box
    }

    private fun toggleSettings() {
        if (settingsView != null) { closeSettings(); return }
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; setPadding(dp(16), dp(14), dp(16), dp(14))
            background = GradientDrawable().apply { setColor(Color.parseColor("#F0111827")); cornerRadius = dp(16).toFloat(); setStroke(dp(1), Color.parseColor("#44FFFFFF")) }
        }
        box.addView(TextView(this).apply { text = "Меню (Shizuku: ${if (shizukuBound) "ОК" else "НЕТ"})"; setTextColor(Color.WHITE); textSize = 15f; typeface = Typeface.DEFAULT_BOLD })
        val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; setPadding(0, dp(10), 0, 0) }
        row.addView(makeChip("Очистить всё", false) { for (c in controls) c.view?.let { try { wm.removeView(it) } catch (e: Exception) {} }; controls.clear(); savePreset(); closeSettings() })
        row.addView(makeChip("Выключить", false, Color.parseColor("#EF4444")) { stopSelf() })
        row.addView(makeChip("Закрыть", false) { closeSettings() })
        box.addView(row)
        val lp = WindowManager.LayoutParams(-2, -2, overlayType(), 8 or 256, PixelFormat.TRANSLUCENT).apply { gravity = Gravity.CENTER }
        wm.addView(box, lp); settingsView = box
    }

    private fun makeChip(label: String, active: Boolean, col: Int = Color.WHITE, onClick: () -> Unit): TextView = TextView(this).apply {
        text = label; setTextColor(if (active) Color.BLACK else col); textSize = 12f; typeface = Typeface.DEFAULT_BOLD; setPadding(dp(10), dp(6), dp(10), dp(6))
        background = GradientDrawable().apply { setColor(if (active) Color.parseColor("#4ADE80") else Color.parseColor("#26FFFFFF")); cornerRadius = dp(8).toFloat() }
        layoutParams = LinearLayout.LayoutParams(-2, -2).apply { setMargins(0, 0, dp(6), 0) }
        setOnClickListener { onClick() }
    }

    private fun savePreset() {
        val raw = controls.joinToString(";") { "${it.id}|${it.type.name}|${it.x}|${it.y}|${it.size}|${it.binding}|${it.deadzone}|${it.sensitivity}" }
        getSharedPreferences("mapper_preset", MODE_PRIVATE).edit().putString("controls", raw).apply()
    }

    private fun loadPreset() {
        controls.clear()
        val raw = getSharedPreferences("mapper_preset", MODE_PRIVATE).getString("controls", "") ?: ""
        for (item in raw.split(";")) {
            val p = item.split("|")
            if (p.size >= 8) try { controls.add(OverlayControl(p.get(0), ControlType.valueOf(p.get(1)), p.get(2).toFloat(), p.get(3).toFloat(), p.get(4).toFloat(), p.get(5), p.get(6).toFloat(), p.get(7).toFloat())) } catch (e: Exception) {}
        }
    }

    private fun removeToolbar() { toolbarView?.let { try { wm.removeView(it) } catch (e: Exception) {} }; toolbarView = null }
    private fun removeBubble() { bubbleView?.let { try { wm.removeView(it) } catch (e: Exception) {} }; bubbleView = null }
    private fun closeSettings() { settingsView?.let { try { wm.removeView(it) } catch (e: Exception) {} }; settingsView = null }
    private fun removeAllViews() { removeToolbar(); removeBubble(); closeSettings(); for (c in controls) { c.view?.let { try { wm.removeView(it) } catch (e: Exception) {} }; c.view = null } }
}
EOF

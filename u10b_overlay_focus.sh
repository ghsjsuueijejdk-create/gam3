#!/usr/bin/env bash
set -euo pipefail

python3 - << 'PYEOF'
from pathlib import Path
import sys

p = Path("app/src/main/java/com/example/gamepadmapper/OverlayService.kt")
t = p.read_text(encoding="utf-8")

t = t.replace("    private var keyCatcherView: View? = null\n", "")
t = t.replace("        bindInputUserService()\n        addKeyCatcher()\n        ensureBubbleView()\n",
              "        bindInputUserService()\n        ensureBubbleView()\n")
t = t.replace("        keyCatcherView?.let { runCatching { windowManager.removeView(it) } }\n        keyCatcherView = null\n\n", "")

start = t.find("    private inner class KeyCatcherView")
end = t.find("    private fun ensureBubbleView()")
if start == -1 or end == -1 or end <= start:
    print("ERROR: KeyCatcher block not found"); sys.exit(1)

new_block = '''    private val gamepadCallback = object : IGamepadCallback.Stub() {
        override fun onKeyEvent(token: String?, pressed: Boolean) {
            if (token == null) return
            try { onGamepadKeyToken(token, pressed) } catch (_: Exception) {}
        }
        override fun onAxisEvent(axis: String?, value: Float) {
            if (axis == null) return
            try { onGamepadAxisEvent(axis, value) } catch (_: Exception) {}
        }
        override fun onGamepadConnection(connected: Boolean, name: String?) {}
    }

    private fun onGamepadKeyToken(token: String, pressed: Boolean) {
        if (pressed) {
            if (capturingWidget != null) {
                mainHandler.post { captureToken(token) }
                return
            }
            keyTokens.add(token)
        } else {
            keyTokens.remove(token)
        }
        refreshControlStates()
    }

    private fun onGamepadAxisEvent(axis: String, value: Float) {
        when (axis) {
            "LX" -> gamepadLx = value
            "LY" -> gamepadLy = value
            "RX" -> gamepadRx = value
            "RY" -> gamepadRy = value
            "L2" -> {
                val was = "L2" in axisTokens
                updateAxisToken("L2", value > 0.5f)
                if (!was && value > 0.5f && capturingWidget != null) mainHandler.post { captureToken("L2") }
            }
            "R2" -> {
                val was = "R2" in axisTokens
                updateAxisToken("R2", value > 0.5f)
                if (!was && value > 0.5f && capturingWidget != null) mainHandler.post { captureToken("R2") }
            }
            "HATX" -> {
                val wasL = "D-LEFT" in axisTokens
                val wasR = "D-RIGHT" in axisTokens
                updateAxisToken("D-LEFT", value < -0.5f)
                updateAxisToken("D-RIGHT", value > 0.5f)
                if (capturingWidget != null) {
                    if (!wasL && value < -0.5f) mainHandler.post { captureToken("D-LEFT") }
                    if (!wasR && value > 0.5f) mainHandler.post { captureToken("D-RIGHT") }
                }
            }
            "HATY" -> {
                val wasU = "D-UP" in axisTokens
                val wasD = "D-DOWN" in axisTokens
                updateAxisToken("D-UP", value < -0.5f)
                updateAxisToken("D-DOWN", value > 0.5f)
                if (capturingWidget != null) {
                    if (!wasU && value < -0.5f) mainHandler.post { captureToken("D-UP") }
                    if (!wasD && value > 0.5f) mainHandler.post { captureToken("D-DOWN") }
                }
            }
        }
        refreshControlStates()
    }

'''
t = t[:start] + new_block + t[end:]

old_conn = '''        override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
            inputService = IInputService.Stub.asInterface(binder)
            // Фикс: если геймпад уже был зажат до подключения — догоняем состояние
            mainHandler.post { refreshControlStates() }
        }'''
new_conn = '''        override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
            inputService = IInputService.Stub.asInterface(binder)
            try {
                inputService?.setGamepadCallback(gamepadCallback)
                inputService?.startGamepadMonitor()
            } catch (_: Exception) {}
            mainHandler.post { refreshControlStates() }
        }'''
if old_conn in t:
    t = t.replace(old_conn, new_conn)
else:
    old_conn2 = '''        override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
            inputService = IInputService.Stub.asInterface(binder)
            mainHandler.post { refreshControlStates() }
        }'''
    if old_conn2 in t:
        t = t.replace(old_conn2, new_conn)
    else:
        print("ERROR: serviceConnection block not found"); sys.exit(1)

cap_old = t.find("    private inner class CapsuleLayout")
start2 = cap_old if cap_old != -1 else t.find("    private fun showCapsule() {")
end2 = t.find("    private fun removeCapsule() {")
if start2 == -1 or end2 == -1 or end2 <= start2:
    print("ERROR: showCapsule block not found"); sys.exit(1)

capsule_block = '''    private inner class CapsuleLayout(context: Context) : LinearLayout(context) {
        private var downRawX = 0f
        private var downRawY = 0f
        private var lastRawX = 0f
        private var lastRawY = 0f
        private var dragging = false
        private val touchSlop = android.view.ViewConfiguration.get(context).scaledTouchSlop
        var onDrag: ((dx: Float, dy: Float) -> Unit)? = null

        override fun onInterceptTouchEvent(ev: MotionEvent): Boolean {
            when (ev.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    downRawX = ev.rawX; downRawY = ev.rawY; lastRawX = ev.rawX; lastRawY = ev.rawY; dragging = false
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = ev.rawX - downRawX; val dy = ev.rawY - downRawY
                    if (!dragging && (abs(dx) > touchSlop || abs(dy) > touchSlop)) {
                        dragging = true; lastRawX = ev.rawX; lastRawY = ev.rawY; return true
                    }
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> dragging = false
            }
            return super.onInterceptTouchEvent(ev)
        }

        override fun onTouchEvent(event: MotionEvent): Boolean {
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> { lastRawX = event.rawX; lastRawY = event.rawY; return true }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - lastRawX; val dy = event.rawY - lastRawY
                    lastRawX = event.rawX; lastRawY = event.rawY
                    onDrag?.invoke(dx, dy); return true
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> return true
            }
            return super.onTouchEvent(event)
        }
    }

    private fun showCapsule() {
        if (capsuleView != null) return
        val root = CapsuleLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(8), dp(6), dp(8), dp(6))
            background = roundedRectDrawable(Color.parseColor("#E6141820"), Color.parseColor("#7700E5FF"), 26)
        }

        fun addBtn(label: String, color: Int, onClick: () -> Unit) {
            val tv = TextView(this).apply {
                text = label
                textSize = 13f
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(color)
                gravity = Gravity.CENTER
                setPadding(dp(8), 0, dp(8), 0)
                background = roundedRectDrawable(Color.parseColor("#33212B3D"), Color.parseColor("#5500E5FF"), 14)
                setOnClickListener { onClick() }
            }
            val isIcon = label.length <= 2 && label != "+L" && label != "+R"
            val lp = LinearLayout.LayoutParams(if (isIcon) dp(44) else ViewGroup.LayoutParams.WRAP_CONTENT, dp(44)).apply {
                marginEnd = dp(4)
            }
            root.addView(tv, lp)
        }

        addBtn("+Кнопка", textPrimary) { addNewButton() }
        addBtn("+L", textPrimary) { addNewStick("left_stick") }
        addBtn("+R", textPrimary) { addNewStick("right_stick") }
        addBtn("⚙", neonCyan) { showSettingsPopup() }
        addBtn("✓", neonGreen) {
            saveCurrentProfile(silent = true)
            setMode(Mode.PLAY)
            Toast.makeText(this, "Раскладка сохранена", Toast.LENGTH_SHORT).show()
        }
        addBtn("—", neonCyan) { setMode(Mode.PLAY) }

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = dp(8)
            y = dp(16)
        }

        root.onDrag = { dx, dy ->
            params.x = (params.x + dx.toInt()).coerceIn(0, max(0, screenW() - root.width))
            params.y = (params.y + dy.toInt()).coerceIn(0, max(0, screenH() - root.height))
            runCatching { windowManager.updateViewLayout(root, params) }
        }

        windowManager.addView(root, params)
        capsuleView = root
        root.post {
            params.x = ((screenW() - root.width) / 2).coerceAtLeast(0)
            runCatching { windowManager.updateViewLayout(root, params) }
        }
    }

'''
t = t[:start2] + capsule_block + t[end2:]
p.write_text(t, encoding="utf-8")
print("u10b: OverlayService patched OK")
PYEOF

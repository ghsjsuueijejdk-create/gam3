#!/usr/bin/env bash
set -euo pipefail
mkdir -p app/src/main/aidl/com/example/gamepadmapper app/src/main/java/com/example/gamepadmapper

cat << 'EOF' > app/src/main/aidl/com/example/gamepadmapper/IGamepadCallback.aidl
package com.example.gamepadmapper;

interface IGamepadCallback {
    void onKeyEvent(String token, boolean pressed);
    void onAxisEvent(String axis, float value);
    void onGamepadConnection(boolean connected, String name);
}
EOF
cat << 'EOF' > app/src/main/aidl/com/example/gamepadmapper/IInputService.aidl
package com.example.gamepadmapper;

import com.example.gamepadmapper.IGamepadCallback;


interface IInputService {
    void injectTap(float x, float y) = 1;
    void pointerDown(int pointerId, float x, float y) = 2;
    void pointerMove(int pointerId, float x, float y) = 3;
    void pointerUp(int pointerId) = 4;
    void setGamepadCallback(IGamepadCallback callback) = 5;
    void startGamepadMonitor() = 6;
    void destroy() = 16777114;
}
EOF

cat << 'EOF' > app/src/main/java/com/example/gamepadmapper/InputUserService.kt
package com.example.gamepadmapper

import android.os.SystemClock
import android.view.InputDevice
import android.view.InputEvent
import android.view.MotionEvent
import java.io.BufferedReader
import java.io.InputStreamReader
import java.lang.reflect.Method
import java.util.concurrent.ConcurrentHashMap

class InputUserService : IInputService.Stub() {

    private val activePointers = ConcurrentHashMap<Int, MotionEvent.PointerCoords>()
    private var downTime = 0L

    private val inputManager: Any by lazy {
        val clazz = Class.forName("android.hardware.input.InputManager")
        val getInstance = clazz.getDeclaredMethod("getInstance")
        getInstance.isAccessible = true
        getInstance.invoke(null)
    }

    private val injectInputEventMethod: Method by lazy {
        val clazz = Class.forName("android.hardware.input.InputManager")
        val method = clazz.getDeclaredMethod("injectInputEvent", InputEvent::class.java, Int::class.javaPrimitiveType)
        method.isAccessible = true
        method
    }

    private val injectModeAsync: Int = 0

    @Volatile private var gamepadCallback: IGamepadCallback? = null
    @Volatile private var monitorStarted = false
    private val axisRange = ConcurrentHashMap<String, Pair<Int, Int>>()

    override fun setGamepadCallback(callback: IGamepadCallback?) {
        gamepadCallback = callback
    }

    override fun startGamepadMonitor() {
        if (monitorStarted) return
        monitorStarted = true
        Thread {
            try {
                readAxisRanges()
                runGetEventLoop()
            } catch (_: Exception) {}
        }.apply {
            name = "GamepadMonitor"
            isDaemon = true
            start()
        }
    }

    private fun readAxisRanges() {
        try {
            val p = ProcessBuilder("/system/bin/getevent", "-lp").redirectErrorStream(true).start()
            var dev = ""
            var isPad = false
            BufferedReader(InputStreamReader(p.inputStream)).useLines { lines ->
                for (raw in lines) {
                    val line = raw.trim()
                    if (raw.startsWith("add device")) {
                        dev = raw.substringAfterLast(" ").trim()
                        isPad = false
                    }
                    if (line.startsWith("name:")) {
                        val l = line.lowercase()
                        isPad = l.contains("pad") || l.contains("controller") || l.contains("xbox") ||
                            l.contains("dual") || l.contains("joystick") || l.contains("8bit") || l.contains("game")
                    }
                    if (isPad && line.contains("ABS_") && line.contains("min") && line.contains("max")) {
                        val code = Regex("ABS_[A-Z0-9_]+").find(line)?.value ?: continue
                        val minV = Regex("min\\s+(-?\\d+)").find(line)?.groupValues?.get(1)?.toIntOrNull() ?: continue
                        val maxV = Regex("max\\s+(-?\\d+)").find(line)?.groupValues?.get(1)?.toIntOrNull() ?: continue
                        axisRange["$dev|$code"] = minV to maxV
                    }
                }
            }
            p.waitFor()
        } catch (_: Exception) {}
    }

    private fun runGetEventLoop() {
        try {
            val p = ProcessBuilder("/system/bin/getevent", "-l").redirectErrorStream(true).start()
            BufferedReader(InputStreamReader(p.inputStream)).useLines { lines ->
                for (raw in lines) parseLine(raw)
            }
        } catch (_: Exception) {}
    }

    private fun parseLine(raw: String) {
        val idx = raw.indexOf(':')
        if (idx < 0) return
        val dev = raw.substring(0, idx).trim()
        val parts = raw.substring(idx + 1).trim().split(Regex("\\s+"))
        if (parts.size < 2) return
        val type = parts[0]
        val code = parts[1]
        val valStr = parts.getOrNull(2) ?: ""

        when (type) {
            "EV_KEY" -> {
                val token = keyToToken(code) ?: return
                val pressed = when (valStr) {
                    "DOWN", "1", "00000001" -> true
                    "UP", "0", "00000000" -> false
                    else -> return
                }
                try { gamepadCallback?.onKeyEvent(token, pressed) } catch (_: Exception) {}
            }
            "EV_ABS" -> {
                val v = parseNum(valStr) ?: return
                when (code) {
                    "ABS_X" -> sendStick("LX", dev, code, v)
                    "ABS_Y" -> sendStick("LY", dev, code, v)
                    "ABS_Z" -> sendStick("RX", dev, code, v)
                    "ABS_RZ" -> sendStick("RY", dev, code, v)
                    "ABS_GAS", "ABS_RTRIGGER" -> sendTrigger("R2", dev, code, v)
                    "ABS_BRAKE", "ABS_LTRIGGER" -> sendTrigger("L2", dev, code, v)
                    "ABS_HAT0X" -> sendAxis("HATX", v.toFloat())
                    "ABS_HAT0Y" -> sendAxis("HATY", v.toFloat())
                }
            }
        }
    }

    private fun parseNum(s: String): Int? = try {
        if (s.startsWith("-")) s.toInt() else s.toLong(16).toInt()
    } catch (_: Exception) { null }

    private fun sendStick(axis: String, dev: String, code: String, raw: Int) {
        val r = axisRange["$dev|$code"]
        val norm = if (r != null && r.second > r.first) {
            (2f * (raw - r.first) / (r.second - r.first) - 1f).coerceIn(-1f, 1f)
        } else when {
            raw == 0 -> 0f
            raw in 0..255 -> (raw - 128) / 128f
            raw in -127..127 -> raw / 127f
            else -> (raw / 32767f).coerceIn(-1f, 1f)
        }
        sendAxis(axis, norm)
    }

    private fun sendTrigger(axis: String, dev: String, code: String, raw: Int) {
        val r = axisRange["$dev|$code"]
        val norm = if (r != null && r.second > r.first) {
            ((raw - r.first).toFloat() / (r.second - r.first)).coerceIn(0f, 1f)
        } else when {
            raw in 0..255 -> raw / 255f
            raw in 0..32767 -> raw / 32767f
            else -> 0f
        }
        sendAxis(axis, norm)
    }

    private fun sendAxis(axis: String, value: Float) {
        try { gamepadCallback?.onAxisEvent(axis, value) } catch (_: Exception) {}
    }

    private fun keyToToken(code: String): String? = when (code) {
        "BTN_SOUTH", "BTN_A" -> "A"
        "BTN_EAST", "BTN_B" -> "B"
        "BTN_WEST", "BTN_X" -> "X"
        "BTN_NORTH", "BTN_Y" -> "Y"
        "BTN_TL" -> "L1"
        "BTN_TR" -> "R1"
        "BTN_TL2" -> "L2"
        "BTN_TR2" -> "R2"
        "BTN_THUMBL" -> "L3"
        "BTN_THUMBR" -> "R3"
        "BTN_START" -> "START"
        "BTN_SELECT" -> "SELECT"
        "BTN_DPAD_UP", "KEY_UP" -> "D-UP"
        "BTN_DPAD_DOWN", "KEY_DOWN" -> "D-DOWN"
        "BTN_DPAD_LEFT", "KEY_LEFT" -> "D-LEFT"
        "BTN_DPAD_RIGHT", "KEY_RIGHT" -> "D-RIGHT"
        else -> null
    }

    override fun injectTap(x: Float, y: Float) {
        val t = SystemClock.uptimeMillis()
        val down = MotionEvent.obtain(t, SystemClock.uptimeMillis(), MotionEvent.ACTION_DOWN, x, y, 0).apply {
            source = InputDevice.SOURCE_TOUCHSCREEN
        }
        injectEvent(down); down.recycle()
        SystemClock.sleep(30)
        val up = MotionEvent.obtain(t, SystemClock.uptimeMillis(), MotionEvent.ACTION_UP, x, y, 0).apply {
            source = InputDevice.SOURCE_TOUCHSCREEN
        }
        injectEvent(up); up.recycle()
    }

    @Synchronized
    override fun pointerDown(pointerId: Int, x: Float, y: Float) {
        val now = SystemClock.uptimeMillis()
        val wasEmpty = activePointers.isEmpty()
        if (wasEmpty) downTime = now
        activePointers[pointerId] = MotionEvent.PointerCoords().apply {
            this.x = x; this.y = y; pressure = 1f; size = 1f
        }
        val action = if (wasEmpty) MotionEvent.ACTION_DOWN else {
            val sorted = activePointers.keys.sorted()
            MotionEvent.ACTION_POINTER_DOWN or (sorted.indexOf(pointerId).coerceAtLeast(0) shl MotionEvent.ACTION_POINTER_INDEX_SHIFT)
        }
        val ev = buildEvent(action, now); injectEvent(ev); ev.recycle()
    }

    @Synchronized
    override fun pointerMove(pointerId: Int, x: Float, y: Float) {
        val coords = activePointers[pointerId] ?: return
        coords.x = x; coords.y = y
        val ev = buildEvent(MotionEvent.ACTION_MOVE, SystemClock.uptimeMillis())
        injectEvent(ev); ev.recycle()
    }

    @Synchronized
    override fun pointerUp(pointerId: Int) {
        if (!activePointers.containsKey(pointerId)) return
        val action = if (activePointers.size == 1) MotionEvent.ACTION_UP else {
            val sorted = activePointers.keys.sorted()
            MotionEvent.ACTION_POINTER_UP or (sorted.indexOf(pointerId).coerceAtLeast(0) shl MotionEvent.ACTION_POINTER_INDEX_SHIFT)
        }
        val ev = buildEvent(action, SystemClock.uptimeMillis())
        injectEvent(ev); ev.recycle()
        activePointers.remove(pointerId)
    }

    private fun buildEvent(action: Int, eventTime: Long): MotionEvent {
        val sorted = activePointers.keys.sorted()
        val count = sorted.size
        val props = Array(count) { i -> MotionEvent.PointerProperties().apply { id = sorted[i]; toolType = MotionEvent.TOOL_TYPE_FINGER } }
        val coords = Array(count) { i -> activePointers[sorted[i]]!! }
        return MotionEvent.obtain(downTime, eventTime, action, count, props, coords, 0, 0, 1f, 1f, 0, 0, InputDevice.SOURCE_TOUCHSCREEN, 0)
    }

    private fun injectEvent(event: InputEvent) {
        try { injectInputEventMethod.invoke(inputManager, event, injectModeAsync) } catch (_: Exception) {}
    }

    override fun destroy() { activePointers.clear() }
}
EOF

echo "✅ u10a_gamepad_input.sh done"

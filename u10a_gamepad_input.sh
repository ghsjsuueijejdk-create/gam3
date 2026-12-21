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
            while (monitorStarted) {
                try {
                    readAxisRanges()
                    runGetEventLoop()
                } catch (_: Exception) {}
                try { Thread.sleep(1500) } catch (_: Exception) {}
            }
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
                    if (line.startsWith("add device")) {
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
            p.waitFor()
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
            "EV_KEY", "0001" -> {
                val token = keyToToken(code) ?: return
                val pressed = when (valStr) {
                    "DOWN", "1", "00000001" -> true
                    "UP", "0", "00000000" -> false
                    else -> return
                }
                try { gamepadCallback?.onKeyEvent(token, pressed) } catch (_: Exception) {}
            }
            "EV_ABS", "0003" -> {
                val v = parseNum(valStr) ?: return
                when (code) {
                    "ABS_X", "0000" -> sendStick("LX", dev, "ABS_X", v)
                    "ABS_Y", "0001" -> sendStick("LY", dev, "ABS_Y", v)
                    "ABS_Z", "0002" -> sendStick("RX", dev, "ABS_Z", v)
                    "ABS_RZ", "0005" -> sendStick("RY", dev, "ABS_RZ", v)
                    "ABS_GAS", "ABS_RTRIGGER", "0009" -> sendTrigger("R2", dev, code, v)
                    "ABS_BRAKE", "ABS_LTRIGGER", "000a" -> sendTrigger("L2", dev, code, v)
                    "ABS_HAT0X", "0010" -> sendAxis("HATX", v.toFloat())
                    "ABS_HAT0Y", "0011" -> sendAxis("HATY", v.toFloat())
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
        "BTN_SOUTH", "BTN_A", "BTN_GAMEPAD", "0130" -> "A"
        "BTN_EAST", "BTN_B", "0131" -> "B"
        "BTN_WEST", "BTN_X", "0133" -> "X"
        "BTN_NORTH", "BTN_Y", "0134" -> "Y"
        "BTN_TL", "0136" -> "L1"
        "BTN_TR", "0137" -> "R1"
        "BTN_TL2", "0138" -> "L2"
        "BTN_TR2", "0139" -> "R2"
        "BTN_THUMBL", "013d" -> "L3"
        "BTN_THUMBR", "013e" -> "R3"
        "BTN_START", "013b" -> "START"
        "BTN_SELECT", "013a" -> "SELECT"
        "BTN_DPAD_UP", "KEY_UP", "0220", "0067" -> "D-UP"
        "BTN_DPAD_DOWN", "KEY_DOWN", "0221", "006c" -> "D-DOWN"
        "BTN_DPAD_LEFT", "KEY_LEFT", "0222", "0069" -> "D-LEFT"
        "BTN_DPAD_RIGHT", "KEY_RIGHT", "0223", "006a" -> "D-RIGHT"
        else -> code.takeIf { it.startsWith("BTN_") || it.startsWith("KEY_") }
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

#!/usr/bin/env bash
set -euo pipefail
mkdir -p app/src/main/java/com/example/gamepadmapper

cat << 'EOF' > app/src/main/java/com/example/gamepadmapper/OverlayService.kt
package com.example.gamepadmapper

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.ComponentName
import android.content.Intent
import android.content.ServiceConnection
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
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
    private var toolbarMinimized = false
    private val controls = mutableListOf<OverlayControl>()
    private var selectedControl: OverlayControl? = null

    private var inputService: IInputService? = null
    private var shizukuBound = false

    private val pressedTokens = mutableSetOf<String>()
    private val axisValues = mutableMapOf<String, Float>()
    private val activeKeyPointers = mutableMapOf<String, Int>()
    private var nextPointerId = 10

    private val stickStates = mutableMapOf<String, StickState>()
    private data class StickState(
        var active: Boolean = false,
        var pointerId: Int = -1,
        var curX: Float = 0f,
        var curY: Float = 0f,
        var lastMoveTime: Long = 0L
    )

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
            .daemon(false)
            .processNameSuffix("input")
            .debuggable(false)
            .version(1)
    }

    private val serviceConnection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, service: IBinder?) {
            inputService = IInputService.Stub.asInterface(service)
            shizukuBound = true
            try {
                inputService?.setGamepadCallback(gamepadCallback)
                inputService?.startGamepadMonitor()
            } catch (_: Exception) {}
        }
        override fun onServiceDisconnected(name: ComponentName?) {
            inputService = null
            shizukuBound = false
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        wm = getSystemService(WINDOW_SERVICE) as WindowManager
        startForegroundNotification()
        bindShizuku()
        loadPreset()
        createToolbar()
        rebuildControls()
        startStickTicker()
    }

    override fun onDestroy() {
        stickTickerRunning = false
        mainHandler.removeCallbacks(stickTicker)
        releaseAllActiveTouches()
        removeAllViews()
        unbindShizuku()
        super.onDestroy()
    }

    private fun startForegroundNotification() {
        val chId = "gamepad_overlay_ch"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(chId, "Gamepad Overlay", NotificationManager.IMPORTANCE_LOW)
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).createNotificationChannel(ch)
        }
        val notif = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, chId)
        } else {
            @Suppress("DEPRECATION") Notification.Builder(this)
        }.setContentTitle("Gamepad Mapper активен")
            .setContentText("Оверлей работает")
            .setSmallIcon(android.R.drawable.ic_media_play)
            .build()
        startForeground(101, notif)
    }

    private fun bindShizuku() {
        try {
            if (Shizuku.pingBinder() && Shizuku.checkSelfPermission() == android.content.pm.PackageManager.PERMISSION_GRANTED) {
                Shizuku.bindUserService(userServiceArgs, serviceConnection)
            }
        } catch (_: Exception) {}
    }

    private fun unbindShizuku() {
        try {
            if (shizukuBound) {
                inputService?.setGamepadCallback(null)
                Shizuku.unbindUserService(userServiceArgs, serviceConnection, true)
            }
        } catch (_: Exception) {}
    }

    private fun overlayType(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        else @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_PHONE

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    private fun startStickTicker() {
        if (stickTickerRunning) return
        stickTickerRunning = true
        mainHandler.post(stickTicker)
    }

    private fun handleGamepadKey(token: String, pressed: Boolean) {
        if (editMode) return
        val svc = inputService ?: return
        val matching = controls.filter { it.type == ControlType.BUTTON && it.binding.equals(token, ignoreCase = true) }
        if (matching.isEmpty()) return

        if (pressed) {
            for (c in matching) {
                val key = "${c.id}:$token"
                if (activeKeyPointers.containsKey(key)) continue
                val pid = allocatePointerId()
                activeKeyPointers[key] = pid
                val sx = c.x + c.size / 2f
                val sy = c.y + c.size / 2f
                try { svc.pointerDown(pid, sx, sy) } catch (_: Exception) {}
            }
        } else {
            for (c in matching) {
                val key = "${c.id}:$token"
                val pid = activeKeyPointers.remove(key) ?: continue
                try { svc.pointerUp(pid) } catch (_: Exception) {}
            }
        }
    }

    private fun handleGamepadAxis(axis: String, value: Float) {
        if (editMode) return
        val svc = inputService ?: return

        if (axis == "HATX") {
            handleGamepadKey("D-LEFT", value < -0.5f)
            handleGamepadKey("D-RIGHT", value > 0.5f)
            return
        }
        if (axis == "HATY") {
            handleGamepadKey("D-UP", value < -0.5f)
            handleGamepadKey("D-DOWN", value > 0.5f)
            return
        }

        if (axis == "L2" || axis == "R2") {
            val pressed = value > 0.35f
            val wasPressed = pressedTokens.contains(axis)
            if (pressed && !wasPressed) {
                pressedTokens.add(axis)
                handleGamepadKey(axis, true)
            } else if (!pressed && wasPressed) {
                pressedTokens.remove(axis)
                handleGamepadKey(axis, false)
            }
        }
    }

    private fun updateAllSticks() {
        if (editMode) return
        val svc = inputService ?: return
        val sticks = controls.filter { it.type == ControlType.STICK }
        for (c in sticks) {
            val isRight = c.binding.equals("RS", ignoreCase = true) || c.binding.equals("R", ignoreCase = true)
            val rawX = axisValues[if (isRight) "RX" else "LX"] ?: 0f
            val rawY = axisValues[if (isRight) "RY" else "LY"] ?: 0f
            val dz = c.deadzone.coerceIn(0f, 0.8f)
            val mag = hypot(rawX.toDouble(), rawY.toDouble()).toFloat()

            val st = stickStates.getOrPut(c.id) { StickState() }
            val centerX = c.x + c.size / 2f
            val centerY = c.y + c.size / 2f
            val radius = (c.size / 2f) * c.sensitivity.coerceIn(0.2f, 2.5f)

            if (mag > dz) {
                val scaled = ((mag - dz) / (1f - dz)).coerceIn(0f, 1f)
                val nx = (rawX / mag) * scaled
                val ny = (rawY / mag) * scaled
                val tx = centerX + nx * radius
                val ty = centerY + ny * radius

                if (!st.active) {
                    st.active = true
                    st.pointerId = allocatePointerId()
                    st.curX = tx
                    st.curY = ty
                    try { svc.pointerDown(st.pointerId, tx, ty) } catch (_: Exception) {}
                } else {
                    if (abs(tx - st.curX) > 0.5f || abs(ty - st.curY) > 0.5f) {
                        st.curX = tx
                        st.curY = ty
                        try { svc.pointerMove(st.pointerId, tx, ty) } catch (_: Exception) {}
                    }
                }
            } else if (st.active) {
                val pid = st.pointerId

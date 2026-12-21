#!/usr/bin/env bash
set -euo pipefail
mkdir -p app/src/main/java/com/example/gamepadmapper

cat << 'EOF' > app/src/main/java/com/example/gamepadmapper/InputUserService.kt
package com.example.gamepadmapper

import android.os.SystemClock
import android.view.InputDevice
import android.view.InputEvent
import android.view.MotionEvent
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

    // InputManager.INJECT_INPUT_EVENT_MODE_ASYNC = 0 — zero-latency
    private val injectModeAsync: Int = 0

    override fun injectTap(x: Float, y: Float) {
        val downTimeLocal = SystemClock.uptimeMillis()
        val down = MotionEvent.obtain(downTimeLocal, SystemClock.uptimeMillis(), MotionEvent.ACTION_DOWN, x, y, 0).apply {
            source = InputDevice.SOURCE_TOUCHSCREEN
        }
        injectEvent(down); down.recycle()
        SystemClock.sleep(30)
        val up = MotionEvent.obtain(downTimeLocal, SystemClock.uptimeMillis(), MotionEvent.ACTION_UP, x, y, 0).apply {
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
        try { injectInputEventMethod.invoke(inputManager, event, injectModeAsync) } catch (e: Exception) { e.printStackTrace() }
    }

    override fun destroy() { activePointers.clear() }
}
EOF

echo "✅ u03_input.sh done"

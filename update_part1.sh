#!/usr/bin/env bash
set -euo pipefail

mkdir -p app/src/main/java/com/example/gamepadmapper

# ============================================================
# 1. InputUserService.kt (Zero-Latency: injectModeAsync = 0)
# ============================================================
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
        val method = clazz.getDeclaredMethod(
            "injectInputEvent",
            InputEvent::class.java,
            Int::class.javaPrimitiveType
        )
        method.isAccessible = true
        method
    }

    // InputManager.INJECT_INPUT_EVENT_MODE_ASYNC = 0 (было 2 = WAIT_FOR_FINISH)
    private val injectModeAsync: Int = 0

    override fun injectTap(x: Float, y: Float) {
        val downTimeLocal = SystemClock.uptimeMillis()
        val down = MotionEvent.obtain(
            downTimeLocal,
            SystemClock.uptimeMillis(),
            MotionEvent.ACTION_DOWN,
            x, y, 0
        ).apply {
            source = InputDevice.SOURCE_TOUCHSCREEN
        }
        injectEvent(down); down.recycle()

        SystemClock.sleep(30)

        val up = MotionEvent.obtain(
            downTimeLocal,
            SystemClock.uptimeMillis(),
            MotionEvent.ACTION_UP,
            x, y, 0
        ).apply {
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

        val action = if (wasEmpty) {
            MotionEvent.ACTION_DOWN
        } else {
            val sorted = activePointers.keys.sorted()
            val idx = sorted.indexOf(pointerId).coerceAtLeast(0)
            MotionEvent.ACTION_POINTER_DOWN or (idx shl MotionEvent.ACTION_POINTER_INDEX_SHIFT)
        }

        val ev = buildEvent(action, now)
        injectEvent(ev); ev.recycle()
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

        val action = if (activePointers.size == 1) {
            MotionEvent.ACTION_UP
        } else {
            val sorted = activePointers.keys.sorted()
            val idx = sorted.indexOf(pointerId).coerceAtLeast(0)
            MotionEvent.ACTION_POINTER_UP or (idx shl MotionEvent.ACTION_POINTER_INDEX_SHIFT)
        }

        val ev = buildEvent(action, SystemClock.uptimeMillis())
        injectEvent(ev); ev.recycle()
        activePointers.remove(pointerId)
    }

    private fun buildEvent(action: Int, eventTime: Long): MotionEvent {
        val sorted = activePointers.keys.sorted()
        val count = sorted.size
        val props = Array(count) { i ->
            MotionEvent.PointerProperties().apply {
                id = sorted[i]; toolType = MotionEvent.TOOL_TYPE_FINGER
            }
        }
        val coords = Array(count) { i -> activePointers[sorted[i]]!! }

        return MotionEvent.obtain(
            downTime, eventTime, action, count, props, coords,
            0, 0, 1f, 1f, 0, 0,
            InputDevice.SOURCE_TOUCHSCREEN, 0
        )
    }

    private fun injectEvent(event: InputEvent) {
        try {
            injectInputEventMethod.invoke(inputManager, event, injectModeAsync)
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    override fun destroy() { activePointers.clear() }
}
EOF

# ============================================================
# 2. Models.kt (v1.2: ButtonMode, tapSpeedMs, без шаблонов)
# ============================================================
cat << 'EOF' > app/src/main/java/com/example/gamepadmapper/Models.kt
package com.example.gamepadmapper

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

enum class ButtonMode { NORMAL, HOLD_TURBO, TOGGLE_AUTO }

data class OverlayControl(
    val id: String = UUID.randomUUID().toString(),
    val type: String,
    val binding: String,
    val xNorm: Float = 0.5f,
    val yNorm: Float = 0.5f,
    val radiusNorm: Float = 0.075f,
    val sensitivity: Int = 5,
    val visibleInGame: Boolean = true,
    val opacity: Float = 1.0f,
    val showOnlyWhenPressed: Boolean = false,
    val buttonMode: String = ButtonMode.NORMAL.name,
    val tapSpeedMs: Int = 50
) {
    val modeEnum: ButtonMode
        get() = try { ButtonMode.valueOf(buttonMode) } catch (e: Exception) { ButtonMode.NORMAL }

    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id); put("type", type); put("binding", binding)
        put("xNorm", xNorm.toDouble()); put("yNorm", yNorm.toDouble())
        put("radiusNorm", radiusNorm.toDouble()); put("sensitivity", sensitivity)
        put("visibleInGame", visibleInGame); put("opacity", opacity.toDouble())
        put("showOnlyWhenPressed", showOnlyWhenPressed)
        put("buttonMode", buttonMode); put("tapSpeedMs", tapSpeedMs)
    }

    companion object {
        fun fromJson(obj: JSONObject): OverlayControl {
            val raw = obj.optString("buttonMode", ButtonMode.NORMAL.name)
            val safe = try { ButtonMode.valueOf(raw).name } catch (e: Exception) { ButtonMode.NORMAL.name }
            return OverlayControl(
                id = obj.optString("id", UUID.randomUUID().toString()),
                type = obj.optString("type", "button"),
                binding = obj.optString("binding", "A"),
                xNorm = obj.optDouble("xNorm", 0.5).toFloat().coerceIn(0f, 1f),
                yNorm = obj.optDouble("yNorm", 0.5).toFloat().coerceIn(0f, 1f),
                radiusNorm = obj.optDouble("radiusNorm", 0.075).toFloat().coerceIn(0.03f, 0.25f),
                sensitivity = obj.optInt("sensitivity", 5).coerceIn(1, 20),
                visibleInGame = obj.optBoolean("visibleInGame", true),
                opacity = obj.optDouble("opacity", 1.0).toFloat().coerceIn(0.05f, 1f),
                showOnlyWhenPressed = obj.optBoolean("showOnlyWhenPressed", false),
                buttonMode = safe,
                tapSpeedMs = obj.optInt("tapSpeedMs", 50).coerceIn(10, 300)
            )
        }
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
        put("deadzone", deadzone.toDouble()); put("cameraSensitivity", cameraSensitivity)
        put("rightStickMode", rightStickMode); put("jitterEnabled", jitterEnabled)
        put("stealthMode", stealthMode); put("opacityInPlay", opacityInPlay.toDouble())
        put("globalShowButtons", globalShowButtons); put("turboIntervalMs", turboIntervalMs)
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
    val settings: ProfileSettings = ProfileSettings(),
    val controls: List<OverlayControl> = emptyList()
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("packageName", packageName); put("appName", appName)
        put("settings", settings.toJson())
        val arr = JSONArray(); controls.forEach { arr.put(it.toJson()) }; put("controls", arr)
    }

    companion object {
        fun fromJson(obj: JSONObject): AppProfile {
            val s = obj.optJSONObject("settings")?.let { ProfileSettings.fromJson(it) } ?: ProfileSettings()
            val arr = obj.optJSONArray("controls") ?: JSONArray()
            val list = ArrayList<OverlayControl>()
            for (i in 0 until arr.length()) arr.optJSONObject(i)?.let { list.add(OverlayControl.fromJson(it)) }
            return AppProfile(obj.optString("packageName", ""), obj.optString("appName", "Unknown"), s, list)
        }
    }
}

object ProfileFactory {
    fun emptyProfile(packageName: String, appName: String): AppProfile =
        AppProfile(packageName, appName, ProfileSettings(), emptyList())
    fun defaultProfile(): AppProfile = emptyProfile("com.example.default", "По умолчанию")
}

class ProfileStore(context: Context) {
    private val prefs = context.getSharedPreferences("mantis_mapper_store", Context.MODE_PRIVATE)

    fun getAllProfiles(): List<AppProfile> {
        val raw = prefs.getString("library_json", null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw); val result = ArrayList<AppProfile>()
            for (i in 0 until arr.length()) arr.optJSONObject(i)?.let { result.add(AppProfile.fromJson(it)) }
            result
        } catch (e: Exception) { emptyList() }
    }

    fun saveAllProfiles(profiles: List<AppProfile>) {
        val arr = JSONArray(); profiles.forEach { arr.put(it.toJson()) }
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
        saveAllProfiles(getAllProfiles().filterNot { it.packageName == packageName })
    }

    fun exportLibraryJson(): String {
        val arr = JSONArray(); getAllProfiles().forEach { arr.put(it.toJson()) }
        return JSONObject().apply {
            put("app", "GamepadMapperPro"); put("formatVersion", 2); put("profiles", arr)
        }.toString(2)
    }

    fun importLibraryJson(json: String): Int {
        val root = JSONObject(json)
        val arr = root.optJSONArray("profiles") ?: JSONArray()
        val current = getAllProfiles().associateBy { it.packageName }.toMutableMap()
        var imported = 0
        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            val p = AppProfile.fromJson(obj)
            if (p.packageName.isNotEmpty()) { current[p.packageName] = p; imported++ }
        }
        saveAllProfiles(current.values.toList())
        return imported
    }

    fun resetAll() { prefs.edit().remove("library_json").apply() }
}
EOF

echo "✅ update_part1.sh: InputUserService.kt и Models.kt обновлены."

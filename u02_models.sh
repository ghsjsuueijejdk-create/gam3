#!/usr/bin/env bash
set -euo pipefail
mkdir -p app/src/main/java/com/example/gamepadmapper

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
    val modeEnum: ButtonMode get() = try { ButtonMode.valueOf(buttonMode) } catch (e: Exception) { ButtonMode.NORMAL }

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

echo "✅ u02_models.sh done"

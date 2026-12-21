#!/usr/bin/env bash
set -euo pipefail

# ============================================================
# Gamepad Mapper Pro — setup_part1.sh
# Совместимо с Models.kt и OverlayService.kt (update_visibility.sh)
# ============================================================

mkdir -p app/src/main/aidl/com/example/gamepadmapper
mkdir -p app/src/main/java/com/example/gamepadmapper
mkdir -p app/src/main/res/drawable
mkdir -p app/src/main/res/mipmap-anydpi-v26
mkdir -p app/src/main/res/values
mkdir -p .github/workflows

# ------------------------------------------------------------
# 1. settings.gradle.kts
# ------------------------------------------------------------
cat << 'EOF' > settings.gradle.kts
pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}
rootProject.name = "GamepadMapper"
include(":app")
EOF

# ------------------------------------------------------------
# 2. build.gradle.kts (root)
# ------------------------------------------------------------
cat << 'EOF' > build.gradle.kts
plugins {
    id("com.android.application") version "8.2.2" apply false
    id("org.jetbrains.kotlin.android") version "1.9.22" apply false
}
EOF

# ------------------------------------------------------------
# 3. gradle.properties
# ------------------------------------------------------------
cat << 'EOF' > gradle.properties
org.gradle.jvmargs=-Xmx2048m -Dfile.encoding=UTF-8
android.useAndroidX=true
kotlin.code.style=official
android.nonTransitiveRClass=true
EOF

# ------------------------------------------------------------
# 4. app/build.gradle.kts
# ------------------------------------------------------------
cat << 'EOF' > app/build.gradle.kts
plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "com.example.gamepadmapper"
    compileSdk = 34

    defaultConfig {
        applicationId = "com.example.gamepadmapper"
        minSdk = 26
        targetSdk = 34
        versionCode = 6
        versionName = "1.1-pro"
    }

    buildTypes {
        release {
            isMinifyEnabled = false
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    buildFeatures {
        aidl = true
        viewBinding = true
    }
}

dependencies {
    implementation("androidx.core:core-ktx:1.12.0")
    implementation("androidx.appcompat:appcompat:1.6.1")
    implementation("com.google.android.material:material:1.11.0")
    implementation("androidx.activity:activity-ktx:1.7.2")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.7.3")

    implementation("dev.rikka.shizuku:api:13.1.5")
    implementation("dev.rikka.shizuku:provider:13.1.5")
}
EOF

# ------------------------------------------------------------
# 5. AndroidManifest.xml
# ------------------------------------------------------------
cat << 'EOF' > app/src/main/AndroidManifest.xml
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <uses-permission android:name="android.permission.SYSTEM_ALERT_WINDOW" />
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_SPECIAL_USE" />
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
    <uses-permission android:name="android.permission.QUERY_ALL_PACKAGES" />

    <queries>
        <intent>
            <action android:name="android.intent.action.MAIN" />
            <category android:name="android.intent.category.LAUNCHER" />
        </intent>
    </queries>

    <application
        android:allowBackup="true"
        android:icon="@mipmap/ic_launcher"
        android:roundIcon="@mipmap/ic_launcher_round"
        android:label="@string/app_name"
        android:supportsRtl="true"
        android:theme="@style/Theme.GamepadMapper">

        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:configChanges="orientation|screenSize|keyboardHidden">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>

        <provider
            android:name="rikka.shizuku.ShizukuProvider"
            android:authorities="${applicationId}.shizuku"
            android:enabled="true"
            android:exported="true"
            android:multiprocess="false"
            android:permission="android.permission.INTERACT_ACROSS_USERS_FULL" />

        <service
            android:name=".OverlayService"
            android:exported="false"
            android:foregroundServiceType="specialUse">
            <property
                android:name="android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE"
                android:value="gamepad_mapper_overlay" />
        </service>

    </application>
</manifest>
EOF

# ------------------------------------------------------------
# 6. Ресурсы: strings.xml и themes.xml
# ------------------------------------------------------------
cat << 'EOF' > app/src/main/res/values/strings.xml
<resources>
    <string name="app_name">Gamepad Mapper Pro</string>
</resources>
EOF

cat << 'EOF' > app/src/main/res/values/themes.xml
<resources>
    <style name="Theme.GamepadMapper" parent="Theme.MaterialComponents.DayNight.NoActionBar">
        <item name="colorPrimary">#00E5FF</item>
        <item name="colorPrimaryVariant">#00B8D4</item>
        <item name="colorOnPrimary">#0D0F14</item>
        <item name="colorSecondary">#00E5FF</item>
        <item name="colorSecondaryVariant">#00B8D4</item>
        <item name="colorOnSecondary">#0D0F14</item>
        <item name="android:windowBackground">#0D0F14</item>
        <item name="android:statusBarColor">#0D0F14</item>
        <item name="android:navigationBarColor">#0D0F14</item>
    </style>
</resources>
EOF

# ------------------------------------------------------------
# 7. Adaptive Icon (неоновый геймпад)
# ------------------------------------------------------------
cat << 'EOF' > app/src/main/res/drawable/ic_launcher_background.xml
<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:aapt="http://schemas.android.com/aapt"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <path android:pathData="M0,0h108v108h-108z">
        <aapt:attr name="android:fillColor">
            <gradient
                android:startX="0"
                android:startY="0"
                android:endX="108"
                android:endY="108"
                android:type="linear">
                <item android:offset="0.0" android:color="#FF1A2234" />
                <item android:offset="1.0" android:color="#FF090B10" />
            </gradient>
        </aapt:attr>
    </path>
    <path
        android:pathData="M54,54m-42,0a42,42 0,1 1,84 0a42,42 0,1 1,-84 0"
        android:strokeWidth="1.2"
        android:strokeColor="#5500E5FF"
        android:fillColor="#00000000" />
    <path
        android:pathData="M54,54m-35,0a35,35 0,1 1,70 0a35,35 0,1 1,-70 0"
        android:strokeWidth="0.8"
        android:strokeColor="#3300E5FF"
        android:fillColor="#00000000" />
</vector>
EOF

cat << 'EOF' > app/src/main/res/drawable/ic_launcher_foreground.xml
<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">

    <!-- Свечение под корпусом -->
    <path
        android:pathData="M36,43 C31,43 27.5,46.5 26.5,51.5 L24,65 C23,70.5 26.5,75 31.5,75 C35,75 38,72.5 40,69.5 L43,65 L65,65 L68,69.5 C70,72.5 73,75 76.5,75 C81.5,75 85,70.5 84,65 L81.5,51.5 C80.5,46.5 77,43 72,43 Z"
        android:fillColor="#00000000"
        android:strokeWidth="4.5"
        android:strokeColor="#3300E5FF" />

    <!-- Корпус -->
    <path
        android:pathData="M36,43 C31,43 27.5,46.5 26.5,51.5 L24,65 C23,70.5 26.5,75 31.5,75 C35,75 38,72.5 40,69.5 L43,65 L65,65 L68,69.5 C70,72.5 73,75 76.5,75 C81.5,75 85,70.5 84,65 L81.5,51.5 C80.5,46.5 77,43 72,43 Z"
        android:fillColor="#FF162033"
        android:strokeWidth="2.0"
        android:strokeColor="#FF00E5FF" />

    <!-- D-Pad -->
    <path
        android:pathData="M33,53.5 h6 v1.6 h-2.2 v4 h-1.6 v-4 h-2.2 z"
        android:fillColor="#FF00E5FF" />

    <!-- Левый стик -->
    <path
        android:pathData="M46,60m-4.2,0a4.2,4.2 0,1 1,8.4 0a4.2,4.2 0,1 1,-8.4 0"
        android:fillColor="#FF0D111A"
        android:strokeWidth="1.5"
        android:strokeColor="#FF00E5FF" />
    <path
        android:pathData="M46,60m-1.8,0a1.8,1.8 0,1 1,3.6 0a1.8,1.8 0,1 1,-3.6 0"
        android:fillColor="#FF00E5FF" />

    <!-- Правый стик -->
    <path
        android:pathData="M62,60m-4.2,0a4.2,4.2 0,1 1,8.4 0a4.2,4.2 0,1 1,-8.4 0"
        android:fillColor="#FF0D111A"
        android:strokeWidth="1.5"
        android:strokeColor="#FF00E5FF" />
    <path
        android:pathData="M62,60m-1.8,0a1.8,1.8 0,1 1,3.6 0a1.8,1.8 0,1 1,-3.6 0"
        android:fillColor="#FF00E5FF" />

    <!-- ABXY -->
    <path
        android:pathData="M73,48.5m-2.4,0a2.4,2.4 0,1 1,4.8 0a2.4,2.4 0,1 1,-4.8 0"
        android:fillColor="#FFFFD740" />
    <path
        android:pathData="M69,53.5m-2.4,0a2.4,2.4 0,1 1,4.8 0a2.4,2.4 0,1 1,-4.8 0"
        android:fillColor="#FF448AFF" />
    <path
        android:pathData="M77,53.5m-2.4,0a2.4,2.4 0,1 1,4.8 0a2.4,2.4 0,1 1,-4.8 0"
        android:fillColor="#FFFF5252" />
    <path
        android:pathData="M73,58.5m-2.4,0a2.4,2.4 0,1 1,4.8 0a2.4,2.4 0,1 1,-4.8 0"
        android:fillColor="#FF00E676" />

    <!-- START / SELECT -->
    <path
        android:pathData="M50,47.5 h3 v1.4 h-3 z"
        android:fillColor="#FF00E5FF" />
    <path
        android:pathData="M55,47.5 h3 v1.4 h-3 z"
        android:fillColor="#FF00E5FF" />
</vector>
EOF

cat << 'EOF' > app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
</adaptive-icon>
EOF

cat << 'EOF' > app/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
</adaptive-icon>
EOF

# ------------------------------------------------------------
# 8. IInputService.aidl
# ------------------------------------------------------------
cat << 'EOF' > app/src/main/aidl/com/example/gamepadmapper/IInputService.aidl
package com.example.gamepadmapper;

interface IInputService {
    void injectTap(float x, float y) = 1;
    void pointerDown(int pointerId, float x, float y) = 2;
    void pointerMove(int pointerId, float x, float y) = 3;
    void pointerUp(int pointerId) = 4;

    // 16777114 — спец-транзакция Shizuku для очистки UserService.
    // AIDL требует явных ID у всех методов, если хотя бы один задан явно.
    void destroy() = 16777114;
}
EOF

# ------------------------------------------------------------
# 9. InputUserService.kt
# ------------------------------------------------------------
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

    override fun injectTap(x: Float, y: Float) {
        val t = SystemClock.uptimeMillis()
        val down = MotionEvent.obtain(t, t, MotionEvent.ACTION_DOWN, x, y, 0).apply {
            source = InputDevice.SOURCE_TOUCHSCREEN
        }
        injectEvent(down)
        down.recycle()
        SystemClock.sleep(50)
        val up = MotionEvent.obtain(t, SystemClock.uptimeMillis(), MotionEvent.ACTION_UP, x, y, 0).apply {
            source = InputDevice.SOURCE_TOUCHSCREEN
        }
        injectEvent(up)
        up.recycle()
    }

    @Synchronized
    override fun pointerDown(pointerId: Int, x: Float, y: Float) {
        val wasEmpty = activePointers.isEmpty()
        if (wasEmpty) downTime = SystemClock.uptimeMillis()

        val coords = MotionEvent.PointerCoords().apply {
            this.x = x
            this.y = y
            pressure = 1f
            size = 1f
        }
        activePointers[pointerId] = coords

        val action = if (wasEmpty) {
            MotionEvent.ACTION_DOWN
        } else {
            val sortedKeys = activePointers.keys.sorted()
            val idx = sortedKeys.indexOf(pointerId).coerceAtLeast(0)
            MotionEvent.ACTION_POINTER_DOWN or (idx shl MotionEvent.ACTION_POINTER_INDEX_SHIFT)
        }

        val event = buildEvent(action)
        injectEvent(event)
        event.recycle()
    }

    @Synchronized
    override fun pointerMove(pointerId: Int, x: Float, y: Float) {
        val coords = activePointers[pointerId] ?: return
        coords.x = x
        coords.y = y

        val event = buildEvent(MotionEvent.ACTION_MOVE)
        injectEvent(event)
        event.recycle()
    }

    @Synchronized
    override fun pointerUp(pointerId: Int) {
        if (!activePointers.containsKey(pointerId)) return

        val action = if (activePointers.size == 1) {
            MotionEvent.ACTION_UP
        } else {
            val sortedKeys = activePointers.keys.sorted()
            val idx = sortedKeys.indexOf(pointerId).coerceAtLeast(0)
            MotionEvent.ACTION_POINTER_UP or (idx shl MotionEvent.ACTION_POINTER_INDEX_SHIFT)
        }

        val event = buildEvent(action)
        injectEvent(event)
        event.recycle()

        activePointers.remove(pointerId)
    }

    private fun buildEvent(action: Int): MotionEvent {
        val sortedKeys = activePointers.keys.sorted()
        val count = sortedKeys.size

        val props = Array(count) { i ->
            MotionEvent.PointerProperties().apply {
                id = sortedKeys[i]
                toolType = MotionEvent.TOOL_TYPE_FINGER
            }
        }
        val coords = Array(count) { i ->
            activePointers[sortedKeys[i]]!!
        }

        return MotionEvent.obtain(
            downTime,
            SystemClock.uptimeMillis(),
            action,
            count,
            props,
            coords,
            0, 0, 1f, 1f, 0, 0,
            InputDevice.SOURCE_TOUCHSCREEN,
            0
        )
    }

    private fun injectEvent(event: InputEvent) {
        try {
            injectInputEventMethod.invoke(inputManager, event, 0)
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    override fun destroy() {
        activePointers.clear()
    }
}
EOF

# ------------------------------------------------------------
# 10. MainActivity.kt (Mantis / Panda Pro стиль)
# ------------------------------------------------------------
cat << 'EOF' > app/src/main/java/com/example/gamepadmapper/MainActivity.kt
package com.example.gamepadmapper

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ResolveInfo
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.hardware.input.InputManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.text.Editable
import android.text.InputType
import android.text.TextWatcher
import android.view.Gravity
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.BaseAdapter
import android.widget.Button
import android.widget.EditText
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ListView
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AlertDialog
import androidx.appcompat.app.AppCompatActivity
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import rikka.shizuku.Shizuku
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

class MainActivity : AppCompatActivity(), Shizuku.OnRequestPermissionResultListener {

    private val bgDark = Color.parseColor("#0D0F14")
    private val cardBg = Color.parseColor("#171B24")
    private val cardStroke = Color.parseColor("#242C3D")
    private val innerBg = Color.parseColor("#0B0E15")
    private val neonCyan = Color.parseColor("#00E5FF")
    private val neonGreen = Color.parseColor("#00E676")
    private val neonRed = Color.parseColor("#FF5252")
    private val amber = Color.parseColor("#FFD740")
    private val textPrimary = Color.parseColor("#F1F5F9")
    private val textSecondary = Color.parseColor("#94A3B8")

    private lateinit var profileStore: ProfileStore
    private lateinit var inputManager: InputManager

    private lateinit var tvShizukuStatus: TextView
    private lateinit var tvOverlayStatus: TextView
    private lateinit var tvGamepadStatus: TextView
    private lateinit var btnShizuku: Button
    private lateinit var btnOverlayPerm: Button
    private lateinit var gamesContainer: LinearLayout
    private lateinit var testerView: GamepadTesterView

    private val requestCodeShizuku = 1001
    private val requestCodeNotifications = 1002

    private val pressedKeys = mutableSetOf<String>()
    private var lx = 0f
    private var ly = 0f
    private var rx = 0f
    private var ry = 0f
    private var l2 = 0f
    private var r2 = 0f

    private val createDocLauncher = registerForActivityResult(
        ActivityResultContracts.CreateDocument("application/json")
    ) { uri ->
        uri?.let { writeExportToUri(it) }
    }

    private val openDocLauncher = registerForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri ->
        uri?.let { readImportFromUri(it) }
    }

    private val deviceListener = object : InputManager.InputDeviceListener {
        override fun onInputDeviceAdded(deviceId: Int) = updateStatusCard()
        override fun onInputDeviceRemoved(deviceId: Int) = updateStatusCard()
        override fun onInputDeviceChanged(deviceId: Int) = updateStatusCard()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = bgDark
        window.navigationBarColor = bgDark

        profileStore = ProfileStore(this)
        inputManager = getSystemService(Context.INPUT_SERVICE) as InputManager

        Shizuku.addRequestPermissionResultListener(this)
        inputManager.registerInputDeviceListener(deviceListener, Handler(Looper.getMainLooper()))

        requestNotificationsIfNeeded()
        buildUi()
        refreshLibrary()
        updateStatusCard()
    }

    override fun onResume() {
        super.onResume()
        updateStatusCard()
    }

    override fun onDestroy() {
        Shizuku.removeRequestPermissionResultListener(this)
        runCatching { inputManager.unregisterInputDeviceListener(deviceListener) }
        super.onDestroy()
    }

    private fun requestNotificationsIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED) {
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    requestCodeNotifications
                )
            }
        }
    }

    // ---------- UI ----------

    private fun buildUi() {
        val scroll = ScrollView(this).apply {
            setBackgroundColor(bgDark)
            isFillViewport = true
        }
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(16), dp(16), dp(28))
        }
        scroll.addView(root)

        // Header
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(4), dp(4), dp(4), dp(14))
        }
        val titleBox = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        titleBox.addView(TextView(this).apply {
            text = "GAMEPAD MAPPER"
            setTextColor(textPrimary)
            textSize = 20f
            typeface = Typeface.DEFAULT_BOLD
            letterSpacing = 0.08f
        })
        titleBox.addView(TextView(this).apply {
            text = "Panda / Mantis Touch Engine · Shizuku"
            setTextColor(neonCyan)
            textSize = 11f
        })
        header.addView(titleBox)

        val badge = TextView(this).apply {
            text = "PRO"
            setTextColor(bgDark)
            textSize = 11f
            typeface = Typeface.DEFAULT_BOLD
            setPadding(dp(10), dp(4), dp(10), dp(4))
            background = roundedBg(neonCyan, neonCyan, 12)
        }
        header.addView(badge)
        root.addView(header)

        // Status Card
        val statusCard = makeCard()
        statusCard.addView(makeSectionTitle("СОСТОЯНИЕ СИСТЕМЫ"))

        tvShizukuStatus = makeStatusLine("Shizuku: проверка...")
        statusCard.addView(tvShizukuStatus)
        tvOverlayStatus = makeStatusLine("Оверлей: проверка...")
        statusCard.addView(tvOverlayStatus)
        tvGamepadStatus = makeStatusLine("Геймпад: поиск...")
        statusCard.addView(tvGamepadStatus)

        val permRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, dp(10), 0, dp(4))
        }
        btnShizuku = makeActionButton("Доступ Shizuku", outline = true)
        btnOverlayPerm = makeActionButton("Оверлей", outline = true)
        permRow.addView(btnShizuku, LinearLayout.LayoutParams(0, dp(42), 1f).apply {
            marginEnd = dp(8)
        })
        permRow.addView(btnOverlayPerm, LinearLayout.LayoutParams(0, dp(42), 1f))
        statusCard.addView(permRow)

        btnShizuku.setOnClickListener { requestShizukuPermission() }
        btnOverlayPerm.setOnClickListener { requestOverlayPermission() }

        val ctrlRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, dp(6), 0, 0)
        }
        val btnStart = makeActionButton("▶ ЗАПУСТИТЬ ОВЕРЛЕЙ", outline = false)
        val btnStop = makeActionButton("■ СТОП", outline = true)
        ctrlRow.addView(btnStart, LinearLayout.LayoutParams(0, dp(46), 1.6f).apply {
            marginEnd = dp(8)
        })
        ctrlRow.addView(btnStop, LinearLayout.LayoutParams(0, dp(46), 1f))
        statusCard.addView(ctrlRow)

        btnStart.setOnClickListener { startOverlayForSetup() }
        btnStop.setOnClickListener {
            stopService(Intent(this, OverlayService::class.java))
            Toast.makeText(this, "Оверлей остановлен", Toast.LENGTH_SHORT).show()
        }

        root.addView(statusCard, cardParams())

        // Gamepad Tester
        val testerCard = makeCard()
        testerCard.addView(makeSectionTitle("ТЕСТЕР ГЕЙМПАДА (REAL-TIME)"))
        testerCard.addView(TextView(this).apply {
            text = "Подключите Bluetooth/USB геймпад и нажимайте кнопки, триггеры и стики"
            setTextColor(textSecondary)
            textSize = 11f
            setPadding(0, 0, 0, dp(8))
        })
        testerView = GamepadTesterView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                dp(190)
            )
        }
        testerCard.addView(testerView)
        root.addView(testerCard, cardParams())

        // Games Library
        val libraryCard = makeCard()
        val libHeader = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, 0, 0, dp(10))
        }
        libHeader.addView(makeSectionTitle("БИБЛИОТЕКА ИГР"), LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        val btnAddGame = makeActionButton("+ ДОБАВИТЬ ИГРУ", outline = false)
        btnAddGame.textSize = 12f
        libHeader.addView(btnAddGame, LinearLayout.LayoutParams(dp(168), dp(38)))
        btnAddGame.setOnClickListener { showInstalledGamesPicker() }
        libraryCard.addView(libHeader)

        gamesContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        libraryCard.addView(gamesContainer)
        root.addView(libraryCard, cardParams())

        // Export / Import / Reset
        val toolsCard = makeCard()
        toolsCard.addView(makeSectionTitle("РАСКЛАДКИ И ПРОФИЛИ"))
        toolsCard.addView(TextView(this).apply {
            text = "Делитесь готовыми настройками кнопок и стиков через JSON-файлы"
            setTextColor(textSecondary)
            textSize = 11f
            setPadding(0, 0, 0, dp(10))
        })
        val toolRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
        }
        val btnExport = makeActionButton("ЭКСПОРТ JSON", outline = true)
        val btnImport = makeActionButton("ИМПОРТ JSON", outline = true)
        val btnReset = makeActionButton("СБРОС", outline = true)
        btnReset.setTextColor(neonRed)
        btnReset.background = roundedBg(Color.parseColor("#171B24"), Color.parseColor("#55FF5252"), 12)

        toolRow.addView(btnExport, LinearLayout.LayoutParams(0, dp(42), 1f).apply { marginEnd = dp(6) })
        toolRow.addView(btnImport, LinearLayout.LayoutParams(0, dp(42), 1f).apply { marginEnd = dp(6) })
        toolRow.addView(btnReset, LinearLayout.LayoutParams(0, dp(42), 0.8f))
        toolsCard.addView(toolRow)

        btnExport.setOnClickListener {
            if (profileStore.getAllProfiles().isEmpty()) {
                Toast.makeText(this, "Библиотека пуста — сначала добавьте игру", Toast.LENGTH_SHORT).show()
            } else {
                createDocLauncher.launch("gamepad_profiles.json")
            }
        }
        btnImport.setOnClickListener {
            openDocLauncher.launch(arrayOf("application/json", "*/*"))
        }
        btnReset.setOnClickListener {
            AlertDialog.Builder(this)
                .setTitle("Сбросить раскладки?")
                .setMessage("Все добавленные игры и привязки кнопок будут удалены.")
                .setPositiveButton("Сбросить") { _, _ ->
                    profileStore.resetAll()
                    refreshLibrary()
                    Toast.makeText(this, "Библиотека очищена", Toast.LENGTH_SHORT).show()
                }
                .setNegativeButton("Отмена", null)
                .show()
        }
        root.addView(toolsCard, cardParams())

        setContentView(scroll)
    }

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    private fun roundedBg(fill: Int, stroke: Int, radiusDp: Int): GradientDrawable =
        GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dp(radiusDp).toFloat()
            setColor(fill)
            setStroke(dp(1), stroke)
        }

    private fun cardParams(): LinearLayout.LayoutParams =
        LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.WRAP_CONTENT
        ).apply {
            bottomMargin = dp(14)
        }

    private fun makeCard(): LinearLayout = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        setPadding(dp(14), dp(14), dp(14), dp(14))
        background = roundedBg(cardBg, cardStroke, 16)
        elevation = dp(2).toFloat()
    }

    private fun makeSectionTitle(text: String): TextView = TextView(this).apply {
        this.text = text
        setTextColor(neonCyan)
        textSize = 12f
        typeface = Typeface.DEFAULT_BOLD
        letterSpacing = 0.08f
        setPadding(0, 0, 0, dp(8))
    }

    private fun makeStatusLine(text: String): TextView = TextView(this).apply {
        this.text = text
        setTextColor(textPrimary)
        textSize = 13.5f
        setPadding(0, dp(2), 0, dp(2))
    }

    private fun makeActionButton(label: String, outline: Boolean): Button = Button(this).apply {
        text = label
        textSize = 12f
        isAllCaps = false
        typeface = Typeface.DEFAULT_BOLD
        setTextColor(if (outline) neonCyan else bgDark)
        background = if (outline) {
            roundedBg(cardBg, neonCyan, 12)
        } else {
            roundedBg(neonCyan, neonCyan, 12)
        }
        stateListAnimator = null
        minimumHeight = 0
        minimumWidth = 0
        setPadding(dp(8), 0, dp(8), 0)
    }

    // ---------- Status & Permissions ----------

    private fun isShizukuInstalled(): Boolean = try {
        packageManager.getPackageInfo("moe.shizuku.privileged.api", 0)
        true
    } catch (e: Exception) {
        try {
            packageManager.getPackageInfo("moe.shizuku.manager", 0)
            true
        } catch (e2: Exception) {
            false
        }
    }

    private fun updateStatusCard() {
        if (!::tvShizukuStatus.isInitialized) return

        val installed = isShizukuInstalled()
        val running = try { Shizuku.pingBinder() } catch (e: Exception) { false }
        val granted = try {
            running && Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED
        } catch (e: Exception) { false }

        tvShizukuStatus.text = when {
            !installed -> "Shizuku: Не установлен"
            !running -> "Shizuku: Остановлен"
            granted -> "Shizuku: Активен ✓"
            else -> "Shizuku: Нет разрешения"
        }
        tvShizukuStatus.setTextColor(if (granted) neonGreen else amber)
        btnShizuku.isEnabled = installed && running && !granted

        val overlay = Settings.canDrawOverlays(this)
        tvOverlayStatus.text = if (overlay) "Оверлей: Разрешён ✓" else "Оверлей: Запрещён"
        tvOverlayStatus.setTextColor(if (overlay) neonGreen else amber)
        btnOverlayPerm.isEnabled = !overlay

        val padName = findConnectedGamepadName()
        if (padName != null) {
            tvGamepadStatus.text = "Геймпад: Подключен ($padName) ✓"
            tvGamepadStatus.setTextColor(neonGreen)
        } else {
            tvGamepadStatus.text = "Геймпад: Не найден"
            tvGamepadStatus.setTextColor(textSecondary)
        }
        updateTesterView()
    }

    private fun findConnectedGamepadName(): String? {
        val ids = InputDevice.getDeviceIds()
        for (id in ids) {
            val dev = InputDevice.getDevice(id) ?: continue
            val src = dev.sources
            if ((src and InputDevice.SOURCE_GAMEPAD) == InputDevice.SOURCE_GAMEPAD ||
                (src and InputDevice.SOURCE_JOYSTICK) == InputDevice.SOURCE_JOYSTICK) {
                return dev.name
            }
        }
        return null
    }

    private fun requestShizukuPermission() {
        if (!Shizuku.pingBinder()) {
            Toast.makeText(this, "Запустите Shizuku", Toast.LENGTH_SHORT).show()
            return
        }
        if (Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED) {
            updateStatusCard()
            return
        }
        Shizuku.requestPermission(requestCodeShizuku)
    }

    private fun requestOverlayPermission() {
        if (Settings.canDrawOverlays(this)) {
            updateStatusCard()
            return
        }
        startActivity(Intent(
            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
            Uri.parse("package:$packageName")
        ))
    }

    override fun onRequestPermissionResult(requestCode: Int, grantResult: Int) {
        if (requestCode == requestCodeShizuku) {
            updateStatusCard()
            Toast.makeText(
                this,
                if (grantResult == PackageManager.PERMISSION_GRANTED) "Доступ Shizuku выдан" else "Доступ отклонён",
                Toast.LENGTH_SHORT
            ).show()
        }
    }

    // ---------- Games Library ----------

    private fun refreshLibrary() {
        gamesContainer.removeAllViews()
        val profiles = profileStore.getAllProfiles()

        if (profiles.isEmpty()) {
            gamesContainer.addView(TextView(this).apply {
                text = "Пока нет добавленных игр.\nНажмите «+ ДОБАВИТЬ ИГРУ», выберите игру и шаблон (Шутер / Гонки / 2D)."
                setTextColor(textSecondary)
                textSize = 12.5f
                setPadding(dp(4), dp(8), dp(4), dp(8))
            })
            return
        }

        profiles.forEach { profile ->
            gamesContainer.addView(buildGameCard(profile))
        }
    }

    private fun buildGameCard(profile: AppProfile): View {
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(10), dp(10), dp(10), dp(10))
            background = roundedBg(innerBg, cardStroke, 12)
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            ).apply { bottomMargin = dp(10) }
        }

        val topRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }

        val iconView = ImageView(this).apply {
            layoutParams = LinearLayout.LayoutParams(dp(42), dp(42))
            try {
                setImageDrawable(packageManager.getApplicationIcon(profile.packageName))
            } catch (e: Exception) {
                setBackgroundColor(cardBg)
            }
        }
        topRow.addView(iconView)

        val textCol = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(10), 0, dp(6), 0)
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        textCol.addView(TextView(this).apply {
            text = profile.appName
            setTextColor(textPrimary)
            textSize = 14.5f
            typeface = Typeface.DEFAULT_BOLD
            maxLines = 1
        })
        textCol.addView(TextView(this).apply {
            text = "${DefaultTemplates.templateDisplayName(profile.template)} · ${profile.controls.size} эл. · DZ ${"%.2f".format(profile.settings.deadzone)}"
            setTextColor(textSecondary)
            textSize = 11f
        })
        topRow.addView(textCol)

        val btnPlay = makeActionButton("ИГРАТЬ", outline = false)
        btnPlay.textSize = 11f
        btnPlay.setOnClickListener { launchGameWithOverlay(profile) }
        topRow.addView(btnPlay, LinearLayout.LayoutParams(dp(74), dp(36)))

        card.addView(topRow)

        val bottomRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, dp(8), 0, 0)
        }
        val btnSetup = makeActionButton("Настроить", outline = true)
        btnSetup.textSize = 11f
        btnSetup.setOnClickListener { startOverlayForSetup(profile) }

        val btnTemplate = makeActionButton("Шаблон", outline = true)
        btnTemplate.textSize = 11f
        btnTemplate.setOnClickListener { showTemplateDialog(profile) }

        val btnRemove = makeActionButton("Удалить", outline = true)
        btnRemove.textSize = 11f
        btnRemove.setTextColor(neonRed)
        btnRemove.background = roundedBg(innerBg, Color.parseColor("#55FF5252"), 12)
        btnRemove.setOnClickListener {
            profileStore.deleteProfile(profile.packageName)
            refreshLibrary()
        }

        bottomRow.addView(btnSetup, LinearLayout.LayoutParams(0, dp(34), 1f).apply { marginEnd = dp(6) })
        bottomRow.addView(btnTemplate, LinearLayout.LayoutParams(0, dp(34), 1f).apply { marginEnd = dp(6) })
        bottomRow.addView(btnRemove, LinearLayout.LayoutParams(0, dp(34), 1f))
        card.addView(bottomRow)

        card.setOnClickListener { launchGameWithOverlay(profile) }
        return card
    }

    private fun showTemplateDialog(profile: AppProfile) {
        val templates = listOf("SHOOTER", "RACING", "2D", "CUSTOM")
        val labels = templates.map { DefaultTemplates.templateDisplayName(it) }.toTypedArray()
        val currentIdx = templates.indexOf(profile.template).coerceAtLeast(0)

        AlertDialog.Builder(this)
            .setTitle("Шаблон для «${profile.appName}»")
            .setSingleChoiceItems(labels, currentIdx) { dialog, which ->
                val chosen = templates[which]
                val updated = profile.copy(
                    template = chosen,
                    controls = DefaultTemplates.createControls(chosen)
                )
                profileStore.saveProfile(updated)
                refreshLibrary()
                dialog.dismiss()
            }
            .setNegativeButton("Отмена", null)
            .show()
    }

    private fun showInstalledGamesPicker() {
        val mainIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val resolveInfos: List<ResolveInfo> = packageManager.queryIntentActivities(mainIntent, 0)
        val installed = resolveInfos
            .mapNotNull { ri ->
                val pkg = ri.activityInfo?.packageName ?: return@mapNotNull null
                if (pkg == packageName) return@mapNotNull null
                val label = try {
                    ri.loadLabel(packageManager).toString()
                } catch (e: Exception) {
                    pkg
                }
                Triple(pkg, label, ri)
            }
            .distinctBy { it.first }
            .sortedBy { it.second.lowercase() }

        if (installed.isEmpty()) {
            Toast.makeText(this, "Установленные приложения не найдены", Toast.LENGTH_SHORT).show()
            return
        }

        val dialogRoot = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(12), dp(16), dp(8))
            setBackgroundColor(cardBg)
        }

        val search = EditText(this).apply {
            hint = "Поиск игры..."
            setHintTextColor(textSecondary)
            setTextColor(textPrimary)
            setBackgroundColor(innerBg)
            setPadding(dp(12), dp(10), dp(12), dp(10))
            inputType = InputType.TYPE_CLASS_TEXT
        }
        dialogRoot.addView(search)

        val listView = ListView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                dp(360)
            )
            divider = null
            dividerHeight = dp(6)
        }
        dialogRoot.addView(listView)

        var filtered = installed
        val adapter = object : BaseAdapter() {
            override fun getCount(): Int = filtered.size
            override fun getItem(position: Int): Any = filtered[position]
            override fun getItemId(position: Int): Long = position.toLong()
            override fun getView(position: Int, convertView: View?, parent: ViewGroup?): View {
                val (pkg, label, ri) = filtered[position]
                val row = LinearLayout(this@MainActivity).apply {
                    orientation = LinearLayout.HORIZONTAL
                    gravity = Gravity.CENTER_VERTICAL
                    setPadding(dp(10), dp(8), dp(10), dp(8))
                    background = roundedBg(innerBg, cardStroke, 10)
                }
                val iv = ImageView(this@MainActivity).apply {
                    layoutParams = LinearLayout.LayoutParams(dp(38), dp(38))
                    try { setImageDrawable(ri.loadIcon(packageManager)) } catch (e: Exception) {}
                }
                row.addView(iv)
                val lp = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply {
                    marginStart = dp(10)
                }
                val nameCol = LinearLayout(this@MainActivity).apply {
                    orientation = LinearLayout.VERTICAL
                    layoutParams = lp
                }
                nameCol.addView(TextView(this@MainActivity).apply {
                    text = label
                    setTextColor(textPrimary)
                    textSize = 14f
                    typeface = Typeface.DEFAULT_BOLD
                })
                nameCol.addView(TextView(this@MainActivity).apply {
                    text = pkg
                    setTextColor(textSecondary)
                    textSize = 10.5f
                })
                row.addView(nameCol)
                return row
            }
        }
        listView.adapter = adapter

        search.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {
                val q = s?.toString()?.trim()?.lowercase() ?: ""
                filtered = if (q.isEmpty()) installed else installed.filter {
                    it.first.lowercase().contains(q) || it.second.lowercase().contains(q)
                }
                adapter.notifyDataSetChanged()
            }
            override fun afterTextChanged(s: Editable?) {}
        })

        val dialog = AlertDialog.Builder(this)
            .setView(dialogRoot)
            .setNegativeButton("Закрыть", null)
            .create()

        listView.setOnItemClickListener { _, _, position, _ ->
            val (pkg, label, _) = filtered[position]
            dialog.dismiss()
            showPickTemplateForNewGame(pkg, label)
        }

        dialog.show()
    }

    private fun showPickTemplateForNewGame(pkg: String, label: String) {
        val templates = listOf("SHOOTER", "RACING", "2D", "CUSTOM")
        val labels = templates.map { DefaultTemplates.templateDisplayName(it) }.toTypedArray()

        AlertDialog.Builder(this)
            .setTitle("Шаблон для «$label»")
            .setItems(labels) { _, which ->
                val chosen = templates[which]
                val profile = DefaultTemplates.createProfile(pkg, label, chosen)
                profileStore.saveProfile(profile)
                refreshLibrary()
                Toast.makeText(
                    this,
                    "Добавлено: $label (${DefaultTemplates.templateDisplayName(chosen)})",
                    Toast.LENGTH_SHORT
                ).show()
            }
            .setNegativeButton("Отмена", null)
            .show()
    }

    // ---------- Overlay & Launch ----------

    private fun startOverlayForSetup(profile: AppProfile? = null) {
        if (!ensurePermissionsForOverlay()) return
        val target = profile
            ?: profileStore.getAllProfiles().firstOrNull()
            ?: DefaultTemplates.createProfile("com.example.default", "По умолчанию", "SHOOTER")
        val intent = Intent(this, OverlayService::class.java).apply {
            putExtra("profile_json", target.toJson().toString())
            putExtra("package_name", target.packageName)
            putExtra("start_in_setup", true)
        }
        startForegroundService(intent)
        Toast.makeText(this, "Оверлей в режиме настройки: ${target.appName}", Toast.LENGTH_SHORT).show()
    }

    private fun launchGameWithOverlay(profile: AppProfile) {
        if (!ensurePermissionsForOverlay()) return

        val intent = Intent(this, OverlayService::class.java).apply {
            putExtra("profile_json", profile.toJson().toString())
            putExtra("package_name", profile.packageName)
            putExtra("start_in_setup", false)
        }
        startForegroundService(intent)

        val launchIntent = packageManager.getLaunchIntentForPackage(profile.packageName)
        if (launchIntent != null) {
            launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(launchIntent)
        } else {
            Toast.makeText(this, "Не удалось запустить ${profile.appName}", Toast.LENGTH_SHORT).show()
        }
    }

    private fun ensurePermissionsForOverlay(): Boolean {
        if (!Settings.canDrawOverlays(this)) {
            Toast.makeText(this, "Разрешите показ поверх других окон", Toast.LENGTH_SHORT).show()
            requestOverlayPermission()
            return false
        }
        val shizukuOk = try {
            Shizuku.pingBinder() && Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED
        } catch (e: Exception) { false }

        if (!shizukuOk) {
            Toast.makeText(this, "Нужен активный Shizuku и разрешение", Toast.LENGTH_SHORT).show()
            if (Shizuku.pingBinder()) requestShizukuPermission()
            return false
        }
        return true
    }

    // ---------- JSON Export / Import ----------

    private fun writeExportToUri(uri: Uri) {
        try {
            val json = profileStore.exportLibraryJson()
            contentResolver.openOutputStream(uri)?.use { out ->
                out.write(json.toByteArray(Charsets.UTF_8))
            }
            Toast.makeText(this, "Экспортировано в JSON", Toast.LENGTH_SHORT).show()
        } catch (e: Exception) {
            Toast.makeText(this, "Ошибка экспорта: ${e.message}", Toast.LENGTH_LONG).show()
        }
    }

    private fun readImportFromUri(uri: Uri) {
        try {
            val json = contentResolver.openInputStream(uri)?.use {
                it.readBytes().toString(Charsets.UTF_8)
            } ?: return
            val count = profileStore.importLibraryJson(json)
            refreshLibrary()
            Toast.makeText(this, "Импортировано профилей: $count", Toast.LENGTH_SHORT).show()
        } catch (e: Exception) {
            Toast.makeText(this, "Ошибка импорта: ${e.message}", Toast.LENGTH_LONG).show()
        }
    }

    // ---------- Gamepad Tester Events ----------

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val binding = keyCodeToTesterLabel(event.keyCode)
        if (binding != null) {
            if (event.action == KeyEvent.ACTION_DOWN) {
                pressedKeys.add(binding)
            } else if (event.action == KeyEvent.ACTION_UP) {
                pressedKeys.remove(binding)
            }
            updateTesterView()
        }
        return super.dispatchKeyEvent(event)
    }

    override fun onGenericMotionEvent(event: MotionEvent): Boolean {
        if ((event.source and InputDevice.SOURCE_JOYSTICK) == InputDevice.SOURCE_JOYSTICK ||
            (event.source and InputDevice.SOURCE_GAMEPAD) == InputDevice.SOURCE_GAMEPAD) {

            lx = event.getAxisValue(MotionEvent.AXIS_X)
            ly = event.getAxisValue(MotionEvent.AXIS_Y)
            rx = event.getAxisValue(MotionEvent.AXIS_Z)
            ry = event.getAxisValue(MotionEvent.AXIS_RZ)
            l2 = max(event.getAxisValue(MotionEvent.AXIS_LTRIGGER), event.getAxisValue(MotionEvent.AXIS_BRAKE))
            r2 = max(event.getAxisValue(MotionEvent.AXIS_RTRIGGER), event.getAxisValue(MotionEvent.AXIS_GAS))

            val hatX = event.getAxisValue(MotionEvent.AXIS_HAT_X)
            val hatY = event.getAxisValue(MotionEvent.AXIS_HAT_Y)

            setKeyVisual("D-LEFT", hatX < -0.5f)
            setKeyVisual("D-RIGHT", hatX > 0.5f)
            setKeyVisual("D-UP", hatY < -0.5f)
            setKeyVisual("D-DOWN", hatY > 0.5f)

            updateTesterView()
            return true
        }
        return super.onGenericMotionEvent(event)
    }

    private fun setKeyVisual(label: String, active: Boolean) {
        if (active) pressedKeys.add(label) else pressedKeys.remove(label)
    }

    private fun keyCodeToTesterLabel(keyCode: Int): String? = when (keyCode) {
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

    private fun updateTesterView() {
        if (!::testerView.isInitialized) return
        val connected = findConnectedGamepadName() != null
        testerView.updateState(connected, lx, ly, rx, ry, l2, r2, pressedKeys.toSet())
    }

    // ---------- Custom Gamepad Tester View ----------

    private inner class GamepadTesterView(context: Context) : View(context) {

        private var connected = false
        private var sLx = 0f
        private var sLy = 0f
        private var sRx = 0f
        private var sRy = 0f
        private var sL2 = 0f
        private var sR2 = 0f
        private var activeButtons: Set<String> = emptySet()

        private val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG)
        private val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = dp(2).toFloat()
        }
        private val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textAlign = Paint.Align.CENTER
            typeface = Typeface.DEFAULT_BOLD
        }

        fun updateState(
            isConnected: Boolean,
            lxVal: Float, lyVal: Float,
            rxVal: Float, ryVal: Float,
            l2Val: Float, r2Val: Float,
            buttons: Set<String>
        ) {
            connected = isConnected
            sLx = lxVal
            sLy = lyVal
            sRx = rxVal
            sRy = ryVal
            sL2 = l2Val.coerceIn(0f, 1f)
            sR2 = r2Val.coerceIn(0f, 1f)
            activeButtons = buttons
            invalidate()
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val w = width.toFloat()
            val h = height.toFloat()

            fillPaint.style = Paint.Style.FILL
            fillPaint.color = innerBg
            canvas.drawRoundRect(RectF(0f, 0f, w, h), dp(12).toFloat(), dp(12).toFloat(), fillPaint)

            if (!connected) {
                textPaint.color = textSecondary
                textPaint.textSize = dp(13).toFloat()
                canvas.drawText("Геймпад не подключен", w / 2f, h / 2f + dp(4), textPaint)
                return
            }

            val deadzone = 0.14f
            val visLx = if (abs(sLx) > deadzone) sLx else 0f
            val visLy = if (abs(sLy) > deadzone) sLy else 0f
            val visRx = if (abs(sRx) > deadzone) sRx else 0f
            val visRy = if (abs(sRy) > deadzone) sRy else 0f

            drawTriggerBar(canvas, dp(16).toFloat(), dp(16).toFloat(), w * 0.28f, dp(8).toFloat(), "L2", sL2)
            drawTriggerBar(canvas, w - dp(16).toFloat() - w * 0.28f, dp(16).toFloat(), w * 0.28f, dp(8).toFloat(), "R2", sR2)

            drawSmallPill(canvas, w * 0.50f, dp(20).toFloat(), "SELECT", activeButtons.contains("SELECT"))
            drawSmallPill(canvas, w * 0.50f, dp(38).toFloat(), "START", activeButtons.contains("START"))

            drawSmallPill(canvas, w * 0.22f, h * 0.36f, "L1", activeButtons.contains("L1"))
            drawSmallPill(canvas, w * 0.78f, h * 0.36f, "R1", activeButtons.contains("R1"))

            val leftCx = w * 0.17f
            val leftCy = h * 0.66f
            val stickR = min(w * 0.11f, h * 0.24f)
            drawStick(canvas, leftCx, leftCy, stickR, visLx, visLy, activeButtons.contains("L3"))

            val rightCx = w * 0.83f
            val rightCy = h * 0.66f
            drawStick(canvas, rightCx, rightCy, stickR, visRx, visRy, activeButtons.contains("R3"))

            val dpCx = w * 0.40f
            val dpCy = h * 0.66f
            val arm = dp(14).toFloat()
            drawDpadButton(canvas, dpCx, dpCy - arm, "D-UP", activeButtons.contains("D-UP"))
            drawDpadButton(canvas, dpCx, dpCy + arm, "D-DOWN", activeButtons.contains("D-DOWN"))
            drawDpadButton(canvas, dpCx - arm, dpCy, "D-LEFT", activeButtons.contains("D-LEFT"))
            drawDpadButton(canvas, dpCx + arm, dpCy, "D-RIGHT", activeButtons.contains("D-RIGHT"))

            val abCx = w * 0.62f
            val abCy = h * 0.66f
            val abArm = dp(16).toFloat()
            drawAbxyButton(canvas, abCx, abCy - abArm, "Y", amber, activeButtons.contains("Y"))
            drawAbxyButton(canvas, abCx - abArm, abCy, "X", Color.parseColor("#448AFF"), activeButtons.contains("X"))
            drawAbxyButton(canvas, abCx + abArm, abCy, "B", Color.parseColor("#FF5252"), activeButtons.contains("B"))
            drawAbxyButton(canvas, abCx, abCy + abArm, "A", neonGreen, activeButtons.contains("A"))
        }

        private fun drawTriggerBar(canvas: Canvas, x: Float, y: Float, w: Float, h: Float, label: String, value: Float) {
            val bgRect = RectF(x, y, x + w, y + h)
            fillPaint.style = Paint.Style.FILL
            fillPaint.color = cardBg
            canvas.drawRoundRect(bgRect, h / 2f, h / 2f, fillPaint)

            if (value > 0.05f) {
                val fgRect = RectF(x, y, x + w * value.coerceIn(0f, 1f), y + h)
                fillPaint.color = neonCyan
                canvas.drawRoundRect(fgRect, h / 2f, h / 2f, fillPaint)
            }

            textPaint.color = textPrimary
            textPaint.textSize = dp(10).toFloat()
            canvas.drawText("$label ${(value * 100).toInt()}%", x + w / 2f, y - dp(4), textPaint)
        }

        private fun drawSmallPill(canvas: Canvas, cx: Float, cy: Float, label: String, active: Boolean) {
            textPaint.color = if (active) bgDark else textSecondary
            textPaint.textSize = dp(9).toFloat()
            val pw = dp(34).toFloat()
            val ph = dp(16).toFloat()
            val rect = RectF(cx - pw / 2, cy - ph / 2, cx + pw / 2, cy + ph / 2)
            fillPaint.style = Paint.Style.FILL
            fillPaint.color = if (active) neonCyan else cardBg
            canvas.drawRoundRect(rect, ph / 2f, ph / 2f, fillPaint)
            canvas.drawText(label, cx, cy + dp(3), textPaint)
        }

        private fun drawStick(canvas: Canvas, cx: Float, cy: Float, radius: Float, dx: Float, dy: Float, active: Boolean) {
            fillPaint.style = Paint.Style.FILL
            fillPaint.color = cardBg
            canvas.drawCircle(cx, cy, radius, fillPaint)

            strokePaint.color = if (active) neonCyan else Color.parseColor("#334155")
            strokePaint.strokeWidth = dp(2).toFloat()
            canvas.drawCircle(cx, cy, radius, strokePaint)

            val kx = cx + dx * radius * 0.58f
            val ky = cy + dy * radius * 0.58f
            val knobR = radius * 0.42f
            fillPaint.color = if (active) neonCyan else Color.parseColor("#1E293B")
            canvas.drawCircle(kx, ky, knobR, fillPaint)
            strokePaint.color = neonCyan
            canvas.drawCircle(kx, ky, knobR, strokePaint)
        }

        private fun drawDpadButton(canvas: Canvas, cx: Float, cy: Float, label: String, active: Boolean) {
            val size = dp(24).toFloat()
            val rect = RectF(cx - size / 2, cy - size / 2, cx + size / 2, cy + size / 2)
            fillPaint.style = Paint.Style.FILL
            fillPaint.color = if (active) neonCyan else cardBg
            canvas.drawRoundRect(rect, dp(5).toFloat(), dp(5).toFloat(), fillPaint)

            textPaint.color = if (active) bgDark else textSecondary
            textPaint.textSize = dp(8).toFloat()
            val short = label.replace("D-", "")
            canvas.drawText(short, cx, cy + dp(3), textPaint)
        }

        private fun drawAbxyButton(canvas: Canvas, cx: Float, cy: Float, label: String, color: Int, active: Boolean) {
            val r = dp(13).toFloat()
            fillPaint.style = Paint.Style.FILL
            fillPaint.color = if (active) color else cardBg
            canvas.drawCircle(cx, cy, r, fillPaint)

            strokePaint.color = color
            strokePaint.strokeWidth = dp(2).toFloat()
            canvas.drawCircle(cx, cy, r, strokePaint)

            textPaint.color = if (active) bgDark else color
            textPaint.textSize = dp(11).toFloat()
            canvas.drawText(label, cx, cy + dp(4), textPaint)
        }
    }
}
EOF

echo "✅ setup_part1.sh: конфиги, AIDL, InputUserService, иконки и MainActivity созданы."
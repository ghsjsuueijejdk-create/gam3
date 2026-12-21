#!/usr/bin/env bash
set -euo pipefail

mkdir -p app/src/main/java/com/example/gamepadmapper

cat << 'EOF' > app/src/main/java/com/example/gamepadmapper/MainActivity.kt
package com.example.gamepadmapper

import android.Manifest
import android.app.Dialog
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ResolveInfo
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.drawable.ColorDrawable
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
    private val mainHandler = Handler(Looper.getMainLooper())

    private lateinit var pillShizuku: TextView
    private lateinit var pillOverlay: TextView
    private lateinit var pillGamepad: TextView
    private lateinit var permRow: LinearLayout
    private lateinit var btnShizukuPerm: Button
    private lateinit var btnOverlayPerm: Button
    private lateinit var gamesContainer: LinearLayout

    private var testerDialog: GamepadTesterDialog? = null

    private val requestCodeShizuku = 1001
    private val requestCodeNotifications = 1002

    private val pressed = mutableSetOf<String>()
    private var lx = 0f; private var ly = 0f; private var rx = 0f; private var ry = 0f
    private var l2 = 0f; private var r2 = 0f

    private val createDocLauncher = registerForActivityResult(
        ActivityResultContracts.CreateDocument("application/json")
    ) { uri -> uri?.let { writeExportToUri(it) } }

    private val openDocLauncher = registerForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri -> uri?.let { readImportFromUri(it) } }

    private val deviceListener = object : InputManager.InputDeviceListener {
        override fun onInputDeviceAdded(deviceId: Int) = updateStatusCard()
        override fun onInputDeviceRemoved(deviceId: Int) = updateStatusCard()
        override fun onInputDeviceChanged(deviceId: Int) = updateStatusCard()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        profileStore = ProfileStore(this)
        inputManager = getSystemService(Context.INPUT_SERVICE) as InputManager
        Shizuku.addRequestPermissionResultListener(this)
        inputManager.registerInputDeviceListener(deviceListener, mainHandler)
        requestNotificationsIfNeeded()
        buildUi()
        refreshLibrary()
        updateStatusCard()
    }

    override fun onResume() { super.onResume(); updateStatusCard() }

    override fun onDestroy() {
        Shizuku.removeRequestPermissionResultListener(this)
        runCatching { inputManager.unregisterInputDeviceListener(deviceListener) }
        testerDialog?.dismiss()
        testerDialog = null
        super.onDestroy()
    }

    private fun requestNotificationsIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.POST_NOTIFICATIONS), requestCodeNotifications)
        }
    }

    private fun buildUi() {
        val scroll = ScrollView(this).apply { setBackgroundColor(bgDark); isFillViewport = true }
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(14), dp(16), dp(28))
        }
        scroll.addView(root)

        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(4), dp(2), dp(4), dp(12))
        }
        val titleBox = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        titleBox.addView(TextView(this).apply {
            text = "GAMEPAD MAPPER"
            setTextColor(textPrimary); textSize = 19f
            typeface = Typeface.DEFAULT_BOLD; letterSpacing = 0.08f
        })
        titleBox.addView(TextView(this).apply {
            text = "Mantis-style Touch Engine · Shizuku"
            setTextColor(neonCyan); textSize = 10.5f
        })
        header.addView(titleBox)

        val btnTest = makeHeaderButton("🎮 Тест")
        btnTest.setOnClickListener { showGamepadTesterDialog() }
        header.addView(btnTest, LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, dp(34)).apply { marginEnd = dp(6) })

        val btnSettings = makeHeaderButton("⚙")
        btnSettings.textSize = 16f
        btnSettings.setOnClickListener { showSettingsDialog() }
        header.addView(btnSettings, LinearLayout.LayoutParams(dp(42), dp(34)))
        root.addView(header)

        val statusCard = makeCard()
        statusCard.addView(makeSectionTitle("СОСТОЯНИЕ"))

        val pillsRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; setPadding(0, 0, 0, dp(10)) }
        pillShizuku = makeStatusPill("Shizuku")
        pillOverlay = makeStatusPill("Оверлей")
        pillGamepad = makeStatusPill("Геймпад")
        pillsRow.addView(pillShizuku, LinearLayout.LayoutParams(0, dp(30), 1f).apply { marginEnd = dp(6) })
        pillsRow.addView(pillOverlay, LinearLayout.LayoutParams(0, dp(30), 1f).apply { marginEnd = dp(6) })
        pillsRow.addView(pillGamepad, LinearLayout.LayoutParams(0, dp(30), 1f))
        statusCard.addView(pillsRow)

        val actionRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        val btnStartOverlay = makeActionButton("▶ ЗАПУСТИТЬ ОВЕРЛЕЙ", outline = false)
        val btnStopOverlay = makeActionButton("■ СТОП", outline = true)
        actionRow.addView(btnStartOverlay, LinearLayout.LayoutParams(0, dp(42), 1.6f).apply { marginEnd = dp(8) })
        actionRow.addView(btnStopOverlay, LinearLayout.LayoutParams(0, dp(42), 1f))
        statusCard.addView(actionRow)

        btnStartOverlay.setOnClickListener { startOverlayForSetup() }
        btnStopOverlay.setOnClickListener {
            stopService(Intent(this, OverlayService::class.java))
            Toast.makeText(this, "Оверлей остановлен", Toast.LENGTH_SHORT).show()
        }

        permRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; setPadding(0, dp(8), 0, 0) }
        btnShizukuPerm = makeActionButton("Доступ Shizuku", outline = true)
        btnOverlayPerm = makeActionButton("Оверлей", outline = true)
        btnShizukuPerm.setOnClickListener { requestShizukuPermission() }
        btnOverlayPerm.setOnClickListener { requestOverlayPermission() }
        permRow.addView(btnShizukuPerm, LinearLayout.LayoutParams(0, dp(38), 1f).apply { marginEnd = dp(8) })
        permRow.addView(btnOverlayPerm, LinearLayout.LayoutParams(0, dp(38), 1f))
        statusCard.addView(permRow)

        root.addView(statusCard, cardParams())

        val libraryCard = makeCard()
        val libHeader = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, 0, 0, dp(10))
        }
        libHeader.addView(makeSectionTitle("БИБЛИОТЕКА ИГР"), LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        val btnAddGame = makeActionButton("+ ДОБАВИТЬ ИГРУ", outline = false)
        btnAddGame.textSize = 11.5f
        libHeader.addView(btnAddGame, LinearLayout.LayoutParams(dp(158), dp(36)))
        btnAddGame.setOnClickListener { showInstalledGamesPicker() }
        libraryCard.addView(libHeader)

        gamesContainer = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        libraryCard.addView(gamesContainer)
        root.addView(libraryCard, cardParams())
        setContentView(scroll)
    }

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    private fun roundedBg(fill: Int, stroke: Int, radiusDp: Int): GradientDrawable =
        GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dp(radiusDp).toFloat()
            setColor(fill); setStroke(dp(1), stroke)
        }

    private fun cardParams(): LinearLayout.LayoutParams =
        LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply { bottomMargin = dp(14) }

    private fun makeCard(): LinearLayout = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        setPadding(dp(14), dp(14), dp(14), dp(14))
        background = roundedBg(cardBg, cardStroke, 16)
        elevation = dp(2).toFloat()
    }

    private fun makeSectionTitle(text: String): TextView = TextView(this).apply {
        this.text = text; setTextColor(neonCyan); textSize = 12f
        typeface = Typeface.DEFAULT_BOLD; letterSpacing = 0.08f; setPadding(0, 0, 0, dp(8))
    }

    private fun makeStatusPill(text: String): TextView = TextView(this).apply {
        this.text = text; textSize = 11f; gravity = Gravity.CENTER
        typeface = Typeface.DEFAULT_BOLD; setTextColor(textSecondary)
        background = roundedBg(innerBg, cardStroke, 10)
    }

    private fun makeActionButton(label: String, outline: Boolean): Button = Button(this).apply {
        text = label; textSize = 12f; isAllCaps = false; typeface = Typeface.DEFAULT_BOLD
        setTextColor(if (outline) neonCyan else bgDark)
        background = if (outline) roundedBg(cardBg, neonCyan, 12) else roundedBg(neonCyan, neonCyan, 12)
        stateListAnimator = null; minimumHeight = 0; minimumWidth = 0
        setPadding(dp(8), 0, dp(8), 0)
    }

    private fun makeHeaderButton(label: String): Button = Button(this).apply {
        text = label; textSize = 12f; isAllCaps = false; typeface = Typeface.DEFAULT_BOLD
        setTextColor(neonCyan); background = roundedBg(innerBg, cardStroke, 10)
        stateListAnimator = null; minimumHeight = 0; minimumWidth = 0
        setPadding(dp(8), 0, dp(8), 0)
    }

    private fun isShizukuInstalled(): Boolean = try {
        packageManager.getPackageInfo("moe.shizuku.privileged.api", 0); true
    } catch (e: Exception) {
        try { packageManager.getPackageInfo("moe.shizuku.manager", 0); true } catch (e2: Exception) { false }
    }

    private fun updateStatusCard() {
        if (!::pillShizuku.isInitialized) return
        val installed = isShizukuInstalled()
        val running = try { Shizuku.pingBinder() } catch (e: Exception) { false }
        val granted = try { running && Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED } catch (e: Exception) { false }

        pillShizuku.text = when { !installed || !running -> "Shizuku ✕"; granted -> "Shizuku ✓"; else -> "Shizuku !" }
        pillShizuku.setTextColor(if (granted) neonGreen else amber)

        val overlay = Settings.canDrawOverlays(this)
        pillOverlay.text = if (overlay) "Оверлей ✓" else "Оверлей ✕"
        pillOverlay.setTextColor(if (overlay) neonGreen else amber)

        val padName = findConnectedGamepadName()
        pillGamepad.text = if (padName != null) "Геймпад ✓" else "Геймпад —"
        pillGamepad.setTextColor(if (padName != null) neonGreen else textSecondary)

        val needShizukuPerm = installed && running && !granted
        btnShizukuPerm.visibility = if (needShizukuPerm) View.VISIBLE else View.GONE
        btnOverlayPerm.visibility = if (!overlay) View.VISIBLE else View.GONE
        permRow.visibility = if (needShizukuPerm || !overlay) View.VISIBLE else View.GONE
    }

    private fun findConnectedGamepadName(): String? {
        for (id in InputDevice.getDeviceIds()) {
            val dev = InputDevice.getDevice(id) ?: continue
            val src = dev.sources
            if ((src and InputDevice.SOURCE_GAMEPAD) == InputDevice.SOURCE_GAMEPAD ||
                (src and InputDevice.SOURCE_JOYSTICK) == InputDevice.SOURCE_JOYSTICK) return dev.name
        }
        return null
    }

    private fun requestShizukuPermission() {
        if (!Shizuku.pingBinder()) { Toast.makeText(this, "Запустите Shizuku", Toast.LENGTH_SHORT).show(); return }
        if (Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED) { updateStatusCard(); return }
        Shizuku.requestPermission(requestCodeShizuku)
    }

    private fun requestOverlayPermission() {
        if (Settings.canDrawOverlays(this)) { updateStatusCard(); return }
        startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")))
    }

    override fun onRequestPermissionResult(requestCode: Int, grantResult: Int) {
        if (requestCode == requestCodeShizuku) {
            updateStatusCard()
            Toast.makeText(this, if (grantResult == PackageManager.PERMISSION_GRANTED) "Доступ Shizuku выдан" else "Доступ отклонён", Toast.LENGTH_SHORT).show()
        }
    }

    private fun refreshLibrary() {
        gamesContainer.removeAllViews()
        val profiles = profileStore.getAllProfiles()
        if (profiles.isEmpty()) {
            gamesContainer.addView(TextView(this).apply {
                text = "Пока нет добавленных игр.\nНажмите «+ ДОБАВИТЬ ИГРУ», выберите игру — после запуска вы сможете расставить кнопки и стики в оверлее."
                setTextColor(textSecondary); textSize = 12.5f; setPadding(dp(4), dp(8), dp(4), dp(8))
            })
            return
        }
        profiles.forEach { gamesContainer.addView(buildGameCard(it)) }
    }

    private fun buildGameCard(profile: AppProfile): View {
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(10), dp(10), dp(8), dp(10))
            background = roundedBg(innerBg, cardStroke, 12)
            layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply { bottomMargin = dp(10) }
        }
        val iconView = ImageView(this).apply {
            layoutParams = LinearLayout.LayoutParams(dp(44), dp(44))
            try { setImageDrawable(packageManager.getApplicationIcon(profile.packageName)) } catch (e: Exception) { setBackgroundColor(cardBg) }
        }
        card.addView(iconView)

        val textCol = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; setPadding(dp(10), 0, dp(6), 0)
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        textCol.addView(TextView(this).apply {
            text = profile.appName; setTextColor(textPrimary); textSize = 14.5f
            typeface = Typeface.DEFAULT_BOLD; maxLines = 1
        })
        textCol.addView(TextView(this).apply {
            text = "${profile.controls.size} эл. · DZ ${"%.2f".format(profile.settings.deadzone)}"
            setTextColor(textSecondary); textSize = 11f
        })
        card.addView(textCol)

        val btnPlay = makeActionButton("ИГРАТЬ", outline = false)
        btnPlay.textSize = 11f
        btnPlay.setOnClickListener { launchGameWithOverlay(profile) }
        card.addView(btnPlay, LinearLayout.LayoutParams(dp(74), dp(34)).apply { marginEnd = dp(4) })

        val btnDelete = TextView(this).apply {
            text = "🗑"; textSize = 17f; gravity = Gravity.CENTER; setTextColor(neonRed)
            setPadding(dp(4), 0, dp(4), 0)
            setOnClickListener { confirmDeleteProfile(profile) }
        }
        card.addView(btnDelete, LinearLayout.LayoutParams(dp(38), dp(38)))
        card.setOnClickListener { launchGameWithOverlay(profile) }
        return card
    }

    private fun confirmDeleteProfile(profile: AppProfile) {
        AlertDialog.Builder(this).setTitle("Удалить игру?").setMessage(profile.appName)
            .setPositiveButton("Удалить") { _, _ ->
                profileStore.deleteProfile(profile.packageName); refreshLibrary()
                Toast.makeText(this, "Удалено", Toast.LENGTH_SHORT).show()
            }.setNegativeButton("Отмена", null).show()
    }

    private fun showInstalledGamesPicker() {
        val mainIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val resolveInfos: List<ResolveInfo> = packageManager.queryIntentActivities(mainIntent, 0)
        val installed = resolveInfos.mapNotNull { ri ->
            val pkg = ri.activityInfo?.packageName ?: return@mapNotNull null
            if (pkg == packageName) return@mapNotNull null
            val label = try { ri.loadLabel(packageManager).toString() } catch (e: Exception) { pkg }
            Triple(pkg, label, ri)
        }.distinctBy { it.first }.sortedBy { it.second.lowercase() }

        if (installed.isEmpty()) { Toast.makeText(this, "Установленные приложения не найдены", Toast.LENGTH_SHORT).show(); return }

        val dialogRoot = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; setPadding(dp(16), dp(12), dp(16), dp(8)); setBackgroundColor(cardBg)
        }
        val search = EditText(this).apply {
            hint = "Поиск игры..."; setHintTextColor(textSecondary); setTextColor(textPrimary)
            setBackgroundColor(innerBg); setPadding(dp(12), dp(10), dp(12), dp(10))
            inputType = InputType.TYPE_CLASS_TEXT
        }
        dialogRoot.addView(search)

        val listView = ListView(this).apply {
            layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(360))
            divider = null; dividerHeight = dp(6)
        }
        dialogRoot.addView(listView)

        var filtered = installed
        val adapter = object : BaseAdapter() {
            override fun getCount() = filtered.size
            override fun getItem(position: Int) = filtered[position]
            override fun getItemId(position: Int) = position.toLong()
            override fun getView(position: Int, convertView: View?, parent: ViewGroup?): View {
                val (pkg, label, ri) = filtered[position]
                val row = LinearLayout(this@MainActivity).apply {
                    orientation = Lin

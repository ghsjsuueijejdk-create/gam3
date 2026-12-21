#!/usr/bin/env bash
set -euo pipefail

cat << 'EOF' >> app/src/main/java/com/example/gamepadmapper/MainActivity.kt

    private fun refreshLibrary() {
        gamesContainer.removeAllViews()
        val profiles = profileStore.getAllProfiles()

        if (profiles.isEmpty()) {
            gamesContainer.addView(TextView(this).apply {
                text = "Пока нет добавленных игр.\nНажмите «+ ДОБАВИТЬ ИГРУ», выберите игру — после запуска вы сможете расставить кнопки и стики в оверлее."
                setTextColor(textSecondary)
                textSize = 12.5f
                setPadding(dp(4), dp(8), dp(4), dp(8))
            })
            return
        }

        profiles.forEach { profile -> gamesContainer.addView(buildGameCard(profile)) }
    }

    private fun buildGameCard(profile: AppProfile): View {
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(10), dp(10), dp(8), dp(10))
            background = roundedBg(innerBg, cardStroke, 12)
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            ).apply { bottomMargin = dp(10) }
        }

        val iconView = ImageView(this).apply {
            layoutParams = LinearLayout.LayoutParams(dp(44), dp(44))
            try { setImageDrawable(packageManager.getApplicationIcon(profile.packageName)) }
            catch (e: Exception) { setBackgroundColor(cardBg) }
        }
        card.addView(iconView)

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
            text = "${profile.controls.size} эл. · DZ ${"%.2f".format(profile.settings.deadzone)}"
            setTextColor(textSecondary)
            textSize = 11f
        })
        card.addView(textCol)

        val btnPlay = makeActionButton("ИГРАТЬ", outline = false)
        btnPlay.textSize = 11f
        btnPlay.setOnClickListener { launchGameWithOverlay(profile) }
        card.addView(btnPlay, LinearLayout.LayoutParams(dp(74), dp(34)).apply { marginEnd = dp(4) })

        val btnDelete = TextView(this).apply {
            text = "🗑"
            textSize = 17f
            gravity = Gravity.CENTER
            setTextColor(neonRed)
            setPadding(dp(4), 0, dp(4), 0)
            setOnClickListener { confirmDeleteProfile(profile) }
        }
        card.addView(btnDelete, LinearLayout.LayoutParams(dp(38), dp(38)))

        card.setOnClickListener { launchGameWithOverlay(profile) }
        return card
    }

    private fun confirmDeleteProfile(profile: AppProfile) {
        AlertDialog.Builder(this)
            .setTitle("Удалить игру?")
            .setMessage(profile.appName)
            .setPositiveButton("Удалить") { _, _ ->
                profileStore.deleteProfile(profile.packageName)
                refreshLibrary()
                Toast.makeText(this, "Удалено", Toast.LENGTH_SHORT).show()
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
                val label = try { ri.loadLabel(packageManager).toString() } catch (e: Exception) { pkg }
                Triple(pkg, label, ri)
            }
            .distinctBy { it.first }
            .sortedBy { it.second.lowercase() }

        if (installed.isEmpty()) {
            Toast.makeText(this, "Установленные приложения не найдены", Toast.LENGTH_SHORT).show(); return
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
            val profile = ProfileFactory.emptyProfile(pkg, label)
            profileStore.saveProfile(profile)
            refreshLibrary()
            Toast.makeText(
                this,
                "Добавлено: $label. Нажмите «ИГРАТЬ» и настройте кнопки в оверлее.",
                Toast.LENGTH_LONG
            ).show()
        }

        dialog.show()
    }

    private fun startOverlayForSetup() {
        if (!ensurePermissionsForOverlay()) return
        val target = profileStore.getAllProfiles().firstOrNull() ?: ProfileFactory.defaultProfile()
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

        val launchIntent = packageManager.getLaunchIntentForPackage(profile.packageName)
        if (launchIntent == null) {
            Toast.makeText(this, "Не удалось запустить ${profile.appName}", Toast.LENGTH_SHORT).show(); return
        }

        launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED)
        startActivity(launchIntent)

        mainHandler.postDelayed({
            try {
                val intent = Intent(this, OverlayService::class.java).apply {
                    putExtra("profile_json", profile.toJson().toString())
                    putExtra("package_name", profile.packageName)
                    putExtra("start_in_setup", false)
                }
                startForegroundService(intent)
            } catch (e: Exception) {
                Toast.makeText(this, "Не удалось запустить оверлей: ${e.message}", Toast.LENGTH_LONG).show()
            }
        }, 450)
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

    private fun showSettingsDialog() {
        val items = arrayOf("Экспорт JSON", "Импорт JSON", "Сброс библиотеки")
        AlertDialog.Builder(this)
            .setTitle("Настройки")
            .setItems(items) { _, which ->
                when (which) {
                    0 -> exportProfiles()
                    1 -> openDocLauncher.launch(arrayOf("application/json", "*/*"))
                    2 -> confirmResetLibrary()
                }
            }
            .setNegativeButton("Закрыть", null)
            .show()
    }

    private fun exportProfiles() {
        if (profileStore.getAllProfiles().isEmpty()) {
            Toast.makeText(this, "Библиотека пуста — сначала добавьте игру", Toast.LENGTH_SHORT).show()
        } else {
            createDocLauncher.launch("gamepad_profiles.json")
        }
    }

    private fun confirmResetLibrary() {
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

    private fun showGamepadTesterDialog() {
        testerDialog?.dismiss()
        val dialog = GamepadTesterDialog()
        testerDialog = dialog
        dialog.show()
    }

    private fun keyCodeToToken(keyCode: Int): String? = when (keyCode) {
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

    private inner class GamepadTesterDialog : Dialog(this@MainActivity) {

        private val testerView = GamepadTesterView(this@MainActivity)
        private val tvStatus = TextView(this@MainActivity)
        private val pressed = mutableSetOf<String>()
        private var lx = 0f
        private var ly = 0f
        private var rx = 0f
        private var ry = 0f
        private var l2 = 0f
        private var r2 = 0f

        private val pollHandler = Handler(Looper.getMainLooper())
        private val pollRunnable = object : Runnable {
            override fun run() {
                refresh()
                pollHandler.postDelayed(this, 400)
            }
        }

        init {
            val root = LinearLayout(this@MainActivity).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(dp(16), dp(14), dp(16), dp(14))
                background = roundedBg(cardBg, neonCyan, 16)
            }

            root.addView(TextView(this@MainActivity).apply {
                text = "ТЕСТ ГЕЙМПАДА"
                setTextColor(neonCyan)
                textSize = 12f
                typeface = Typeface.DEFAULT_BOLD
                letterSpacing = 0.08f
            })

            tvStatus.apply {
                setTextColor(textSecondary)
                textSize = 11.5f
                setPadding(0, dp(4), 0, dp(8))
            }
            root.addView(tvStatus)

            testerView.layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                dp(320)
            )
            root.addView(testerView)

            root.addView(TextView(this@MainActivity).apply {
                text = "Нажимайте кнопки, триггеры L2/R2 и двигайте стики — всё отображается в реальном времени."
                setTextColor(textSecondary)
                textSize = 11f
                setPadding(0, dp(8), 0, dp(10))
            })

            val closeBtn = makeActionButton("Закрыть", outline = true)
            closeBtn.setOnClickListener { dismiss() }
            root.addView(closeBtn, LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(40)
            ))

            setContentView(root)
            window?.setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
            refresh()
        }

        override fun show() {
            super.show()
            val width = (resources.displayMetrics.widthPixels * 0.92f).toInt()
            window?.setLayout(width, ViewGroup.LayoutParams.WRAP_CONTENT)
            pollHandler.post(pollRunnable)
        }

        override fun dismiss() {
            pollHandler.removeCallbacks(pollRunnable)
            super.dismiss()
        }

        override fun dispatchKeyEvent(event: KeyEvent): Boolean {
            val token = keyCodeToToken(event.keyCode)
            if (token != null) {
                if (event.action == KeyEvent.ACTION_DOWN) pressed.add(token)
                else if (event.action == KeyEvent.ACTION_UP) pressed.remove(token)
                refresh()
                return true
            }
            return super.dispatchKeyEvent(event)
        }

        override fun onGenericMotionEvent(event: MotionEvent): Boolean {
            val src = event.source
            if ((src and InputDevice.SOURCE_JOYSTICK) == InputDevice.SOURCE_JOYSTICK ||
                (src and InputDevice.SOURCE_GAMEPAD) == InputDevice.SOURCE_GAMEPAD) {

                lx = event.getAxisValue(MotionEvent.AXIS_X)
                ly = event.getAxisValue(MotionEvent.AXIS_Y)
                rx = event.getAxisValue(MotionEvent.AXIS_Z)
                ry = event.getAxisValue(MotionEvent.AXIS_RZ)
                l2 = max(
                    event.getAxisValue(MotionEvent.AXIS_LTRIGGER),
                    event.getAxisValue(MotionEvent.AXIS_BRAKE)
                )
                r2 = max(
                    event.getAxisValue(MotionEvent.AXIS_RTRIGGER),
                    event.getAxisValue(MotionEvent.AXIS_GAS)
                )

                val hatX = event.getAxisValue(MotionEvent.AXIS_HAT_X)
                val hatY = event.getAxisValue(MotionEvent.AXIS_HAT_Y)

                updateVisualToken("D-LEFT", hatX < -0.5f)
                updateVisualToken("D-RIGHT", hatX > 0.5f)
                updateVisualToken("D-UP", hatY < -0.5f)
                updateVisualToken("D-DOWN", hatY > 0.5f)

                refresh()
                return true
            }
            return super.onGenericMotionEvent(event)
        }

        private fun updateVisualToken(token: String, active: Boolean) {
            if (active) pressed.add(token) else pressed.remove(token)
        }

        private fun refresh() {
            val connected = findConnectedGamepadName() != null
            tvStatus.text = if (connected) "Геймпад подключен ✓" else "Геймпад не найден"
            tvStatus.setTextColor(if (connected) neonGreen else amber)
            testerView.updateState(connected, lx, ly, rx, ry, l2, r2, pressed.toSet())
        }
    }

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
            sLx = lxVal; sLy = lyVal; sRx = rxVal; sRy = ryVal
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

echo "✅ u04_main_p2.sh done"

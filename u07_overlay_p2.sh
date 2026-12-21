#!/usr/bin/env bash
set -euo pipefail

cat << 'EOF' >> app/src/main/java/com/example/gamepadmapper/OverlayService.kt

    private fun ensureBubbleView() {
        if (menuBubbleView != null) return
        val size = dp(56)
        val tv = TextView(this).apply {
            text = "🎮"
            textSize = 22f
            gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            background = circleDrawable(
                Color.parseColor("#CC101520"),
                Color.parseColor("#FF00E5FF")
            )
        }
        val params = WindowManager.LayoutParams(
            size, size,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = dp(12)
            y = dp(180)
        }

        var startX = 0
        var startY = 0
        var touchX = 0f
        var touchY = 0f
        var moved = false

        tv.setOnTouchListener { v, event ->
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    startX = params.x
                    startY = params.y
                    touchX = event.rawX
                    touchY = event.rawY
                    moved = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - touchX
                    val dy = event.rawY - touchY
                    if (abs(dx) > dp(8) || abs(dy) > dp(8)) moved = true
                    params.x = (startX + dx.toInt()).coerceIn(0, max(0, screenW() - v.width))
                    params.y = (startY + dy.toInt()).coerceIn(0, max(0, screenH() - v.height))
                    windowManager.updateViewLayout(v, params)
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (!moved) {
                        openSetupCapsule()
                    } else {
                        val sw = screenW()
                        val targetX = if (params.x + v.width / 2 < sw / 2) dp(8) else sw - v.width - dp(8)
                        params.x = targetX
                        windowManager.updateViewLayout(v, params)
                    }
                    true
                }
                else -> false
            }
        }

        menuBubbleView = tv
        menuBubbleParams = params
    }

    private fun showBubble() {
        ensureBubbleView()
        val v = menuBubbleView ?: return
        val p = menuBubbleParams ?: return
        if (!bubbleAdded) {
            v.alpha = 0.85f
            runCatching { windowManager.addView(v, p) }
            bubbleAdded = true
        }
    }

    private fun removeBubble() {
        if (!bubbleAdded) return
        menuBubbleView?.let { runCatching { windowManager.removeView(it) } }
        bubbleAdded = false
    }

    private fun openSetupCapsule() {
        if (mode == Mode.SETUP) return
        setMode(Mode.SETUP)
    }

    private fun showCapsule() {
        if (capsuleView != null) return

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(8), dp(4), dp(8), dp(4))
            background = roundedRectDrawable(
                Color.parseColor("#E6141820"),
                Color.parseColor("#3300E5FF"),
                28
            )
        }

        fun addCapsuleBtn(label: String, color: Int, onClick: () -> Unit) {
            val tv = TextView(this).apply {
                text = label
                textSize = 11.5f
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(color)
                gravity = Gravity.CENTER
                setPadding(dp(6), 0, dp(6), 0)
                setOnClickListener { onClick() }
            }
            val lp = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                dp(36)
            ).apply { marginEnd = dp(2) }
            root.addView(tv, lp)
        }

        addCapsuleBtn("+Кнопка", textPrimary) { addNewButton() }
        addCapsuleBtn("+L", textPrimary) { addNewStick("left_stick") }
        addCapsuleBtn("+R", textPrimary) { addNewStick("right_stick") }
        addCapsuleBtn("⚙", neonCyan) { showSettingsPopup() }
        addCapsuleBtn("✓", neonGreen) {
            saveCurrentProfile(silent = true)
            setMode(Mode.PLAY)
            Toast.makeText(this, "Раскладка сохранена", Toast.LENGTH_SHORT).show()
        }
        addCapsuleBtn("✕", neonRed) { stopSelf() }

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
            y = dp(12)
        }

        windowManager.addView(root, params)
        capsuleView = root
    }

    private fun removeCapsule() {
        capsuleView?.let { runCatching { windowManager.removeView(it) } }
        capsuleView = null
    }

    private fun setMode(newMode: Mode) {
        val changed = mode != newMode
        mode = newMode
        if (changed) {
            closeEditPopup()
            closeSettingsPopup()
            releaseAllInjectedAndStopTurbo()
        }
        applyMode()
    }

    private fun applyMode() {
        val play = (mode == Mode.PLAY)

        widgets.forEach { w ->
            w.params.flags = if (play) {
                w.params.flags or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE
            } else {
                w.params.flags and WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE.inv()
            }
            runCatching { windowManager.updateViewLayout(w.view, w.params) }
        }

        updateWidgetAppearance()
        syncChrome()
        updateNotification()
    }

    private fun syncChrome() {
        if (mode == Mode.PLAY) {
            removeCapsule()
            showBubble()
        } else {
            removeBubble()
            showCapsule()
        }
    }

    private fun updateWidgetAppearance() {
        val play = (mode == Mode.PLAY)
        val settings = currentProfile?.settings ?: ProfileSettings()

        widgets.forEach { w ->
            val alpha = if (!play) 1f else {
                when {
                    buttonsHidden || !settings.globalShowButtons -> 0.02f
                    !w.state.visibleInGame -> 0f
                    else -> {
                        val base = (settings.opacityInPlay * w.state.opacity).coerceIn(0.02f, 1f)
                        if (w.state.showOnlyWhenPressed) {
                            if (isWidgetActive(w)) max(base, 0.85f).coerceAtMost(1f) else 0.08f
                        } else base
                    }
                }
            }
            w.view.alpha = alpha
        }
    }

    private fun requestUpdateWidgetAppearance() {
        mainHandler.post { updateWidgetAppearance() }
    }

    private fun isWidgetActive(w: WidgetView): Boolean = when (w.state.type) {
        "button" -> w.isDown || w.turboActive
        "left_stick" -> leftStickActivePointer == w.pointerId
        "right_stick" -> rightStickActive
        else -> false
    }

    private fun releaseAllInjectedAndStopTurbo() {
        widgets.forEach { w ->
            stopTurbo(w)
            postInject { inputService?.pointerUp(w.pointerId) }
            w.isDown = false
            w.wasComboActive = false
            w.toggleAutoActive = false
        }
        leftStickActivePointer?.let { id ->
            postInject { inputService?.pointerUp(id) }
            leftStickActivePointer = null
        }
        rightStickActive = false
        requestUpdateWidgetAppearance()
    }

    private fun loadProfileIntoEngine(profile: AppProfile) {
        closeEditPopup()
        closeSettingsPopup()
        releaseAllInjectedAndStopTurbo()

        widgets.forEach { runCatching { windowManager.removeView(it.view) } }
        widgets.clear()

        profile.controls.forEach { c ->
            val state = ControlState.fromOverlayControl(c)
            createWidgetView(state)
        }

        buttonsHidden = !profile.settings.globalShowButtons
        updateWidgetAppearance()
        updateNotification()
    }

    private fun saveCurrentProfile(silent: Boolean = false) {
        val base = currentProfile ?: return
        val updated = base.copy(controls = widgets.map { it.state.toOverlayControl() })
        currentProfile = updated
        profileStore.saveProfile(updated)
        getSharedPreferences("overlay_state", MODE_PRIVATE).edit()
            .putString("last_profile_json", updated.toJson().toString()).apply()
        if (!silent) Toast.makeText(this, "Профиль сохранён", Toast.LENGTH_SHORT).show()
    }

    private fun widgetSizePx(state: ControlState): Int {
        val ref = min(screenW(), screenH()).toFloat()
        val raw = (state.radiusNorm * 2f * ref).roundToInt()
        val minSize = if (state.type == "button") dp(36) else dp(96)
        val maxSize = if (state.type == "button") dp(120) else dp(180)
        return raw.coerceIn(minSize, maxSize)
    }

    private fun createWidgetView(state: ControlState) {
        val size = widgetSizePx(state)
        val tv = TextView(this).apply {
            text = state.label()
            textSize = if (state.type == "button") 11f else 22f
            gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            background = if (state.type == "button") {
                circleDrawable(Color.parseColor("#CC161C28"), Color.parseColor("#CC00E5FF"))
            } else {
                circleDrawable(Color.parseColor("#66111628"), Color.parseColor("#AA00E5FF"))
            }
        }

        val sw = screenW()
        val sh = screenH()
        val cx = (state.xNorm * sw).roundToInt()
        val cy = (state.yNorm * sh).roundToInt()

        val params = WindowManager.LayoutParams(
            size, size,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = (cx - size / 2).coerceIn(0, max(0, sw - size))
            y = (cy - size / 2).coerceIn(0, max(0, sh - size))
        }

        val widget = WidgetView(state, tv, params, nextPointerId++)
        attachWidgetTouch(widget)
        windowManager.addView(tv, params)
        widgets.add(widget)
    }

    private fun updateWidgetLabel(w: WidgetView) {
        w.view.text = w.state.label()
    }

    private fun addNewButton() {
        val state = ControlState(
            id = UUID.randomUUID().toString(),
            type = "button",
            combo = mutableListOf("A"),
            buttonMode = ButtonMode.NORMAL,
            tapSpeedMs = 50,
            xNorm = 0.5f,
            yNorm = 0.55f,
            radiusNorm = 0.045f,
            sensitivity = 5,
            visibleInGame = true,
            opacity = 1f,
            showOnlyWhenPressed = false
        )
        createWidgetView(state)
        updateWidgetAppearance()
    }

    private fun addNewStick(type: String) {
        if (widgets.any { it.state.type == type }) {
            Toast.makeText(
                this,
                if (type == "left_stick") "Левый стик уже есть" else "Правый стик уже есть",
                Toast.LENGTH_SHORT
            ).show()
            return
        }
        val state = ControlState(
            id = UUID.randomUUID().toString(),
            type = type,
            combo = mutableListOf(if (type == "left_stick") "LEFT_STICK" else "RIGHT_STICK"),
            buttonMode = ButtonMode.NORMAL,
            tapSpeedMs = 50,
            xNorm = if (type == "left_stick") 0.18f else 0.82f,
            yNorm = 0.72f,
            radiusNorm = 0.11f,
            sensitivity = currentProfile?.settings?.cameraSensitivity ?: 5,
            visibleInGame = true,
            opacity = 1f,
            showOnlyWhenPressed = false
        )
        createWidgetView(state)
        updateWidgetAppearance()
    }

    private fun attachWidgetTouch(widget: WidgetView) {
        var startX = 0
        var startY = 0
        var touchX = 0f
        var touchY = 0f
        var downTime = 0L
        var moved = false

        widget.view.setOnTouchListener { v, event ->
            if (mode != Mode.SETUP) return@setOnTouchListener false

            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    startX = widget.params.x
                    startY = widget.params.y
                    touchX = event.rawX
                    touchY = event.rawY
                    downTime = SystemClock.uptimeMillis()
                    moved = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - touchX
                    val dy = event.rawY - touchY
                    if (abs(dx) > dp(8) || abs(dy) > dp(8)) moved = true
                    val sw = screenW()
                    val sh = screenH()
                    widget.params.x = (startX + dx.toInt()).coerceIn(0, max(0, sw - v.width))
                    widget.params.y = (startY + dy.toInt()).coerceIn(0, max(0, sh - v.height))
                    windowManager.updateViewLayout(v, widget.params)

                    widget.state.xNorm = ((widget.params.x + v.width / 2f) / sw).coerceIn(0f, 1f)
                    widget.state.yNorm = ((widget.params.y + v.height / 2f) / sh).coerceIn(0f, 1f)
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (!moved && SystemClock.uptimeMillis() - downTime < 500) {
                        openEditPopup(widget)
                    }
                    true
                }
                else -> false
            }
        }
    }

    private fun openEditPopup(widget: WidgetView) {
        closeEditPopup()
        closeSettingsPopup()
        capturingWidget = null
        tempCombo.clear()

        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14), dp(12), dp(14), dp(12))
            background = roundedRectDrawable(cardBg, neonCyan, 16)
        }

        val titleView = TextView(this).apply {
            text = "Настройка: ${widget.state.label()}"
            setTextColor(neonCyan)
            textSize = 13f
            typeface = Typeface.DEFAULT_BOLD
            setPadding(0, 0, 0, dp(8))
        }
        content.addView(titleView)

        if (widget.state.type == "button") {
            val captureText = TextView(this).apply {
                text = "Текущая привязка: ${widget.state.combo.joinToString("+")}"
                setTextColor(textPrimary)
                textSize = 12.5f
                setPadding(0, 0, 0, dp(8))
            }
            content.addView(captureText)
            captureLabelView = captureText

            val btnCapture = Button(this).apply {
                text = "Назначить кнопку / комбо"
                textSize = 12f
                isAllCaps = false
                setTextColor(Color.parseColor("#0D0F14"))
                background = roundedRectDrawable(neonCyan, neonCyan, 10)
                stateListAnimator = null
                setOnClickListener {
                    capturingWidget = widget
                    tempCombo.clear()
                    captureTimeoutJob?.cancel()
                    captureText.text = "Нажмите 1 или 2 кнопки на геймпаде..."
                }
            }
            content.addView(btnCapture, LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(38)
            ).apply { bottomMargin = dp(8) })

            val btnApplyCapture = Button(this).apply {
                text = "Применить захваченное"
                textSize = 11.5f
                isAllCaps = false
                setTextColor(neonGreen)
                background = roundedRectDrawable(innerBg, neonGreen, 10)
                stateListAnimator = null
                setOnClickListener {
                    if (capturingWidget == widget && tempCombo.isNotEmpty()) {
                        applyCapturedCombo(widget)
                        captureText.text = "Новая привязка: ${widget.state.combo.joinToString("+")}"
                        titleView.text = "Настройка: ${widget.state.label()}"
                    }
                }
            }
            content.addView(btnApplyCapture, LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(36)
            ).apply { bottomMargin = dp(8) })

            val modeBtn = Button(this).apply {
                text = "Режим: ${modeDisplay(widget.state.buttonMode)}"
                textSize = 12f
                isAllCaps = false
                setTextColor(neonCyan)
                background = roundedRectDrawable(innerBg, neonCyan, 10)
                stateListAnimator = null
                setOnClickListener {
                    val next = when (widget.state.buttonMode) {
                        ButtonMode.NORMAL -> ButtonMode.HOLD_TURBO
                        ButtonMode.HOLD_TURBO -> ButtonMode.TOGGLE_AUTO
                        ButtonMode.TOGGLE_AUTO -> ButtonMode.NORMAL
                    }
                    widget.state.buttonMode = next
                    text = "Режим: ${modeDisplay(next)}"
                }
            }
            content.addView(modeBtn, LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(38)
            ).apply { bottomMargin = dp(8) })

            val speedLabel = TextView(this).apply {
                text = "Скорость тапов: ${widget.state.tapSpeedMs} мс"
                setTextColor(textPrimary)
                textSize = 12f
            }
            content.addView(speedLabel)

            val speedSeek = SeekBar(this).apply {
                max = 290
                progress = (widget.state.tapSpeedMs - 10).coerceIn(0, 290)
                setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                    override fun onProgressChanged(sb: SeekBar?, p: Int, fromUser: Boolean) {
                        val v = p + 10
                        widget.state.tapSpeedMs = v
                        speedLabel.text = "Скорость тапов: $v мс"
                    }
                    override fun onStartTrackingTouch(sb: SeekBar?) {}
                    override fun onStopTrackingTouch(sb: SeekBar?) {}
                })
            }
            content.addView(speedSeek)
        }

        val sizeLabel = TextView(this).apply {
            text = "Размер: ${"%.1f".format(widget.state.radiusNorm * 100f)}%"
            setTextColor(textPrimary)
            textSize = 12f
            setPadding(0, dp(6), 0, 0)
        }
        content.addView(sizeLabel)

        val sizeSeek = SeekBar(this).apply {
            max = 100
            progress = (((widget.state.radiusNorm - 0.03f) / 0.12f) * 100f).roundToInt().coerceIn(0, 100)
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(sb: SeekBar?, p: Int, fromUser: Boolean) {
                    val newRad = 0.03f + (p / 100f) * 0.12f
                    widget.state.radiusNorm = newRad
                    sizeLabel.text = "Размер: ${"%.1f".format(newRad * 100f)}%"
                    resizeWidget(widget)
                }
                override fun onStartTrackingTouch(sb: SeekBar?) {}
                override fun onStopTrackingTouch(sb: SeekBar?) {}
            })
        }
            content.addView(sizeSeek)

        val opLabel = TextView(this).apply {
            text = "Прозрачность: ${(widget.state.opacity * 100).roundToInt()}%"
            setTextColor(textPrimary)
            textSize = 12f
        }
        content.addView(opLabel)

        val opSeek = SeekBar(this).apply {
            max = 95
            progress = ((widget.state.opacity * 100f - 5f).coerceIn(0f, 95f)).roundToInt()
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(sb: SeekBar?, p: Int, fromUser: Boolean) {
                    val pct = 5 + p
                    widget.state.opacity = pct / 100f
                    opLabel.text = "Прозрачность: $pct%"
                    updateWidgetAppearance()
                }
                override fun onStartTrackingTouch(sb: SeekBar?) {}
                override fun onStopTrackingTouch(sb: SeekBar?) {}
            })
        }
        content.addView(opSeek)

        val bottomRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.END
            setPadding(0, dp(8), 0, 0)
        }

        val btnDelete = Button(this).apply {
            text = "Удалить"
            textSize = 11.5f
            isAllCaps = false
            setTextColor(neonRed)
            background = roundedRectDrawable(innerBg, Color.parseColor("#66FF5252"), 10)
            stateListAnimator = null
            setOnClickListener {
                closeEditPopup()
                deleteWidget(widget)
            }
        }

        val btnDone = Button(this).apply {
            text = "Готово"
            textSize = 11.5f
            isAllCaps = false
            setTextColor(neonCyan)
            background = roundedRectDrawable(innerBg, neonCyan, 10)
            stateListAnimator = null
            setOnClickListener {
                saveCurrentProfile(silent = true)
                closeEditPopup()
            }
        }

        bottomRow.addView(btnDelete, LinearLayout.LayoutParams(dp(90), dp(34)).apply { marginEnd = dp(8) })
        bottomRow.addView(btnDone, LinearLayout.LayoutParams(dp(90), dp(34)))
        content.addView(bottomRow)

        val scroll = ScrollView(this).apply {
            isFillViewport = true
            addView(content)
        }

        val sw = screenW()
        val sh = screenH()
        val popupW = dp(310)
        val popupH = min(dp(540), sh - dp(100))
        val cx = (widget.state.xNorm * sw).roundToInt()
        val cy = (widget.state.yNorm * sh).roundToInt()
        val px = if (cx + popupW + dp(16) < sw) cx + dp(20) else max(dp(8), cx - popupW - dp(12))
        val py = (cy - popupH / 2).coerceIn(dp(60), max(dp(60), sh - popupH - dp(20)))

        val params = WindowManager.LayoutParams(
            popupW, popupH,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = px; y = py
        }

        windowManager.addView(scroll, params)
        editPopupView = scroll
    }

    private fun modeDisplay(m: ButtonMode): String = when (m) {
        ButtonMode.NORMAL -> "Обычный"
        ButtonMode.HOLD_TURBO -> "Турбо при удержании"
        ButtonMode.TOGGLE_AUTO -> "Автоклик по нажатию"
    }

    private fun resizeWidget(widget: WidgetView) {
        val size = widgetSizePx(widget.state)
        val sw = screenW()
        val sh = screenH()
        val cx = (widget.state.xNorm * sw).roundToInt()
        val cy = (widget.state.yNorm * sh).roundToInt()
        widget.params.width = size
        widget.params.height = size
        widget.params.x = (cx - size / 2).coerceIn(0, max(0, sw - size))
        widget.params.y = (cy - size / 2).coerceIn(0, max(0, sh - size))
        runCatching { windowManager.updateViewLayout(widget.view, widget.params) }
    }

    private fun closeEditPopup() {
        capturingWidget = null
        tempCombo.clear()
        captureTimeoutJob?.cancel()
        editPopupView?.let { runCatching { windowManager.removeView(it) } }
        editPopupView = null
        captureLabelView = null
    }

    private fun deleteWidget(widget: WidgetView) {
        stopTurbo(widget)
        postInject { inputService?.pointerUp(widget.pointerId) }
        if (leftStickActivePointer == widget.pointerId) leftStickActivePointer = null
        widgets.remove(widget)
        runCatching { windowManager.removeView(widget.view) }
        updateWidgetAppearance()
    }

    private fun applyCapturedCombo(w: WidgetView) {
        if (tempCombo.isEmpty()) return
        w.state.combo.clear()
        w.state.combo.addAll(tempCombo)
        updateWidgetLabel(w)
        capturingWidget = null
        tempCombo.clear()
        captureTimeoutJob?.cancel()
    }
EOF

echo "✅ u07_overlay_p2.sh done"

#!/usr/bin/env bash
set -euo pipefail

cat << 'EOF' >> app/src/main/java/com/example/gamepadmapper/OverlayService.kt

    private fun showSettingsPopup() {
        closeSettingsPopup()
        closeEditPopup()

        val profile = currentProfile ?: return
        val settings = profile.settings

        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(14), dp(16), dp(14))
            background = roundedRectDrawable(cardBg, neonCyan, 16)
        }

        content.addView(TextView(this).apply {
            text = "НАСТРОЙКИ ОВЕРЛЕЯ"
            setTextColor(neonCyan)
            textSize = 12f
            typeface = Typeface.DEFAULT_BOLD
            letterSpacing = 0.08f
            setPadding(0, 0, 0, dp(10))
        })

        val opLabel = TextView(this).apply {
            text = "Прозрачность кнопок в игре: ${(settings.opacityInPlay * 100).roundToInt()}%"
            setTextColor(textPrimary)
            textSize = 12.5f
        }
        content.addView(opLabel)
        val opSeek = SeekBar(this).apply {
            max = 95
            progress = ((settings.opacityInPlay * 100f - 5f).coerceIn(0f, 95f)).roundToInt()
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(sb: SeekBar?, p: Int, fromUser: Boolean) {
                    opLabel.text = "Прозрачность кнопок в игре: ${5 + p}%"
                }
                override fun onStartTrackingTouch(sb: SeekBar?) {}
                override fun onStopTrackingTouch(sb: SeekBar?) {}
            })
        }
        content.addView(opSeek)

        val dzLabel = TextView(this).apply {
            text = "Мёртвая зона стиков: ${(settings.deadzone * 100).roundToInt()}%"
            setTextColor(textPrimary)
            textSize = 12.5f
        }
        content.addView(dzLabel)
        val dzSeek = SeekBar(this).apply {
            max = 30
            progress = (settings.deadzone * 100f).roundToInt().coerceIn(0, 30)
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(sb: SeekBar?, p: Int, fromUser: Boolean) {
                    dzLabel.text = "Мёртвая зона стиков: $p%"
                }
                override fun onStartTrackingTouch(sb: SeekBar?) {}
                override fun onStopTrackingTouch(sb: SeekBar?) {}
            })
        }
        content.addView(dzSeek)

        val sensLabel = TextView(this).apply {
            text = "Чувствительность R-стика: ${settings.cameraSensitivity}"
            setTextColor(textPrimary)
            textSize = 12.5f
        }
        content.addView(sensLabel)
        val sensSeek = SeekBar(this).apply {
            max = 19
            progress = (settings.cameraSensitivity - 1).coerceIn(0, 19)
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(sb: SeekBar?, p: Int, fromUser: Boolean) {
                    sensLabel.text = "Чувствительность R-стика: ${p + 1}"
                }
                override fun onStartTrackingTouch(sb: SeekBar?) {}
                override fun onStopTrackingTouch(sb: SeekBar?) {}
            })
        }
        content.addView(sensSeek)

        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.END
            setPadding(0, dp(10), 0, 0)
        }

        val btnCancel = Button(this).apply {
            text = "Отмена"
            textSize = 11.5f
            isAllCaps = false
            setTextColor(textSecondary)
            background = roundedRectDrawable(innerBg, textSecondary, 10)
            stateListAnimator = null
            setOnClickListener { closeSettingsPopup() }
        }

        val btnApply = Button(this).apply {
            text = "Применить"
            textSize = 11.5f
            isAllCaps = false
            setTextColor(Color.parseColor("#0D0F14"))
            background = roundedRectDrawable(neonCyan, neonCyan, 10)
            stateListAnimator = null
            setOnClickListener {
                val newOpacity = (5 + opSeek.progress) / 100f
                val newDz = dzSeek.progress / 100f
                val newSens = sensSeek.progress + 1
                val updatedSettings = settings.copy(
                    opacityInPlay = newOpacity.coerceIn(0.05f, 1f),
                    deadzone = newDz.coerceIn(0f, 0.30f),
                    cameraSensitivity = newSens
                )
                currentProfile = currentProfile?.copy(settings = updatedSettings)
                widgets.filter { it.state.type == "right_stick" }.forEach { it.state.sensitivity = newSens }
                closeSettingsPopup()
                updateWidgetAppearance()
                saveCurrentProfile(silent = true)
                Toast.makeText(this@OverlayService, "Настройки применены", Toast.LENGTH_SHORT).show()
            }
        }

        row.addView(btnCancel, LinearLayout.LayoutParams(dp(90), dp(34)).apply { marginEnd = dp(8) })
        row.addView(btnApply, LinearLayout.LayoutParams(dp(100), dp(34)))
        content.addView(row)

        val scroll = ScrollView(this).apply {
            isFillViewport = true
            addView(content)
        }

        val sh = screenH()
        val popupW = dp(310)
        val popupH = min(dp(460), sh - dp(100))

        val params = WindowManager.LayoutParams(
            popupW, popupH,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply { gravity = Gravity.CENTER }

        windowManager.addView(scroll, params)
        settingsPopupView = scroll
    }

    private fun closeSettingsPopup() {
        settingsPopupView?.let { runCatching { windowManager.removeView(it) } }
        settingsPopupView = null
    }

    private fun handleGamepadKey(event: KeyEvent): Boolean {
        val token = keyCodeToToken(event.keyCode) ?: return false

        if (event.action == KeyEvent.ACTION_DOWN) {
            if (event.repeatCount > 0) return true
            if (capturingWidget != null) {
                captureToken(token)
                return true
            }
            keyTokens.add(token)
            refreshControlStates()
            return true
        }

        if (event.action == KeyEvent.ACTION_UP) {
            keyTokens.remove(token)
            refreshControlStates()
            return true
        }
        return false
    }

    private fun handleGamepadMotion(event: MotionEvent): Boolean {
        val src = event.source
        if ((src and InputDevice.SOURCE_JOYSTICK) != InputDevice.SOURCE_JOYSTICK &&
            (src and InputDevice.SOURCE_GAMEPAD) != InputDevice.SOURCE_GAMEPAD) return false

        val dead = 0.05f
        val lx = if (abs(event.getAxisValue(MotionEvent.AXIS_X)) < dead) 0f
        else event.getAxisValue(MotionEvent.AXIS_X)
        val ly = if (abs(event.getAxisValue(MotionEvent.AXIS_Y)) < dead) 0f
        else event.getAxisValue(MotionEvent.AXIS_Y)
        val rx = if (abs(event.getAxisValue(MotionEvent.AXIS_Z)) < dead) 0f
        else event.getAxisValue(MotionEvent.AXIS_Z)
        val ry = if (abs(event.getAxisValue(MotionEvent.AXIS_RZ)) < dead) 0f
        else event.getAxisValue(MotionEvent.AXIS_RZ)

        gamepadLx = lx; gamepadLy = ly; gamepadRx = rx; gamepadRy = ry

        val l2 = max(
            event.getAxisValue(MotionEvent.AXIS_LTRIGGER),
            event.getAxisValue(MotionEvent.AXIS_BRAKE)
        )
        val r2 = max(
            event.getAxisValue(MotionEvent.AXIS_RTRIGGER),
            event.getAxisValue(MotionEvent.AXIS_GAS)
        )
        val hatX = event.getAxisValue(MotionEvent.AXIS_HAT_X)
        val hatY = event.getAxisValue(MotionEvent.AXIS_HAT_Y)

        updateAxisToken("L2", l2 > 0.5f)
        updateAxisToken("R2", r2 > 0.5f)
        updateAxisToken("D-LEFT", hatX < -0.5f)
        updateAxisToken("D-RIGHT", hatX > 0.5f)
        updateAxisToken("D-UP", hatY < -0.5f)
        updateAxisToken("D-DOWN", hatY > 0.5f)

        if (capturingWidget != null) {
            if (l2 > 0.5f) captureToken("L2")
            if (r2 > 0.5f) captureToken("R2")
            if (hatX < -0.5f) captureToken("D-LEFT")
            if (hatX > 0.5f) captureToken("D-RIGHT")
            if (hatY < -0.5f) captureToken("D-UP")
            if (hatY > 0.5f) captureToken("D-DOWN")
        }

        refreshControlStates()
        return true
    }

    private fun updateAxisToken(token: String, pressed: Boolean) {
        if (pressed) axisTokens.add(token) else axisTokens.remove(token)
    }

    private fun isTokenPressed(token: String): Boolean =
        token in keyTokens || token in axisTokens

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

    private fun captureToken(token: String) {
        val w = capturingWidget ?: return
        if (tempCombo.contains(token)) return
        if (tempCombo.size >= 2) return

        tempCombo.add(token)
        captureLabelView?.text = "Захвачено: ${tempCombo.joinToString("+")} (нажмите «Применить»)"

        if (tempCombo.size == 2) {
            captureTimeoutJob?.cancel()
            captureTimeoutJob = serviceScope.launch {
                delay(600)
                mainHandler.post {
                    if (capturingWidget == w) applyCapturedCombo(w)
                }
            }
        }
    }

    private fun refreshControlStates() {
        if (mode != Mode.PLAY || capturingWidget != null) return

        var changed = false

        widgets.forEach { w ->
            if (w.state.type != "button") return@forEach

            val comboActive = w.state.combo.isNotEmpty() && w.state.combo.all { isTokenPressed(it) }

            when (w.state.buttonMode) {
                ButtonMode.NORMAL -> {
                    if (comboActive && !w.isDown) {
                        w.isDown = true
                        val sw = screenW().toFloat()
                        val sh = screenH().toFloat()
                        val cx = w.state.xNorm * sw
                        val cy = w.state.yNorm * sh
                        postInject { inputService?.pointerDown(w.pointerId, cx, cy) }
                        changed = true
                    } else if (!comboActive && w.isDown) {
                        w.isDown = false
                        postInject { inputService?.pointerUp(w.pointerId) }
                        changed = true
                    }
                }

                ButtonMode.HOLD_TURBO -> {
                    if (comboActive && !w.wasComboActive) {
                        w.wasComboActive = true
                        w.isDown = true
                        startTurbo(w)
                        changed = true
                    } else if (!comboActive && w.wasComboActive) {
                        w.wasComboActive = false
                        w.isDown = false
                        stopTurbo(w)
                        changed = true
                    }
                }

                ButtonMode.TOGGLE_AUTO -> {
                    if (comboActive && !w.wasComboActive) {
                        w.wasComboActive = true
                        w.toggleAutoActive = !w.toggleAutoActive
                        if (w.toggleAutoActive) {
                            w.isDown = true
                            startTurbo(w)
                        } else {
                            w.isDown = false
                            stopTurbo(w)
                        }
                        changed = true
                    } else if (!comboActive && w.wasComboActive) {
                        w.wasComboActive = false
                    }
                }
            }
        }

        if (changed) requestUpdateWidgetAppearance()
    }

    private fun startStickLoops() {
        leftStickJob?.cancel()
        rightStickJob?.cancel()

        leftStickJob = serviceScope.launch {
            while (isActive) {
                updateLeftStick()
                delay(16)
            }
        }

        rightStickJob = serviceScope.launch {
            while (isActive) updateRightStick()
        }
    }

    private fun deadzoneValue(): Float = currentProfile?.settings?.deadzone ?: 0.15f

    private fun updateLeftStick() {
        if (mode != Mode.PLAY) { releaseLeftStick(); return }
        val widget = widgets.firstOrNull { it.state.type == "left_stick" }
        if (widget == null) { releaseLeftStick(); return }

        val dz = deadzoneValue()
        val lx = if (abs(gamepadLx) < dz) 0f else gamepadLx
        val ly = if (abs(gamepadLy) < dz) 0f else gamepadLy

        if (lx == 0f && ly == 0f) { releaseLeftStick(); return }

        val sw = screenW().toFloat()
        val sh = screenH().toFloat()
        val cx = widget.state.xNorm * sw
        val cy = widget.state.yNorm * sh
        val radius = max(dp(48).toFloat(), widget.state.radiusNorm * min(sw, sh) * 1.15f)

        val px = cx + lx * radius
        val py = cy + ly * radius

        if (leftStickActivePointer == null) {
            leftStickActivePointer = widget.pointerId
            postInject { inputService?.pointerDown(widget.pointerId, px, py) }
            requestUpdateWidgetAppearance()
        } else {
            postInject { inputService?.pointerMove(widget.pointerId, px, py) }
        }
    }

    private fun releaseLeftStick() {
        val id = leftStickActivePointer ?: return
        postInject { inputService?.pointerUp(id) }
        leftStickActivePointer = null
        requestUpdateWidgetAppearance()
    }

    private suspend fun updateRightStick() {
        if (mode != Mode.PLAY) {
            if (rightStickActive) { rightStickActive = false; requestUpdateWidgetAppearance() }
            delay(16); return
        }

        val widget = widgets.firstOrNull { it.state.type == "right_stick" }
        if (widget == null) {
            if (rightStickActive) { rightStickActive = false; requestUpdateWidgetAppearance() }
            delay(16); return
        }

        val dz = deadzoneValue()
        val rx = if (abs(gamepadRx) < dz) 0f else gamepadRx
        val ry = if (abs(gamepadRy) < dz) 0f else gamepadRy

        if (rx == 0f && ry == 0f) {
            if (rightStickActive) { rightStickActive = false; requestUpdateWidgetAppearance() }
            delay(16); return
        }

        val settings = currentProfile?.settings ?: ProfileSettings()
        val sensitivity = widget.state.sensitivity.coerceIn(1, 20)
        val dist = sensitivity * 24f

        val sw = screenW().toFloat()
        val sh = screenH().toFloat()
        val cx = widget.state.xNorm * sw
        val cy = widget.state.yNorm * sh

        val jitterScale = if (settings.jitterEnabled) 1f else 0f
        val jx = ((Math.random() - 0.5) * 8.0 * jitterScale).toFloat()
        val jy = ((Math.random() - 0.5) * 8.0 * jitterScale).toFloat()
        val endX = cx + rx * dist + jx
        val endY = cy + ry * dist + jy

        rightStickActive = true
        requestUpdateWidgetAppearance()

        postInject { inputService?.pointerDown(widget.pointerId, cx, cy) }

        try {
            val steps = 3
            val c1x = cx + (endX - cx) * 0.33f
            val c1y = cy + (endY - cy) * 0.33f + ((Math.random() - 0.5) * 14.0 * jitterScale).toFloat()
            val c2x = cx + (endX - cx) * 0.66f
            val c2y = cy + (endY - cy) * 0.66f + ((Math.random() - 0.5) * 14.0 * jitterScale).toFloat()

            for (i in 1..steps) {
                val t = i.toFloat() / steps
                val mt = 1f - t
                val px = mt * mt * mt * cx + 3 * mt * mt * t * c1x + 3 * mt * t * t * c2x + t * t * t * endX
                val py = mt * mt * mt * cy + 3 * mt * mt * t * c1y + 3 * mt * t * t * c2y + t * t * t * endY
                postInject { inputService?.pointerMove(widget.pointerId, px, py) }
                delay((4..10).random().toLong())
            }
        } finally {
            postInject { inputService?.pointerUp(widget.pointerId) }
            rightStickActive = false
            requestUpdateWidgetAppearance()
        }

        delay((6..16).random().toLong())
    }

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).roundToInt()

    @Suppress("DEPRECATION")
    private fun screenSize(): Pair<Int, Int> {
        val dm = DisplayMetrics()
        windowManager.defaultDisplay.getRealMetrics(dm)
        return dm.widthPixels to dm.heightPixels
    }

    private fun screenW(): Int = screenSize().first
    private fun screenH(): Int = screenSize().second

    private fun circleDrawable(fill: Int, stroke: Int): GradientDrawable =
        GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(fill)
            setStroke(dp(2), stroke)
        }

    private fun roundedRectDrawable(fill: Int, stroke: Int, radiusDp: Int): GradientDrawable =
        GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dp(radiusDp).toFloat()
            setColor(fill)
            setStroke(dp(1), stroke)
        }

    companion object {
        private const val CHANNEL_ID = "gamepad_mapper_overlay_channel"
        private const val NOTIFICATION_ID = 42
        private const val ACTION_TOGGLE_VISIBILITY = "com.example.gamepadmapper.ACTION_TOGGLE_VISIBILITY"
    }
}
EOF

echo "✅ u08_overlay_p3.sh done"

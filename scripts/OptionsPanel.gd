## OptionsPanel.gd
## Reusable settings overlay (audio volumes + fullscreen). Instanced by the main
## menu and the pause menu. Reads/writes the Settings autoload live.

class_name OptionsPanel
extends CanvasLayer

signal closed


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS   # responsive even while paused
	_build()


func _build() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.78)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(380, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.07, 0.09, 0.15, 0.99)
	st.set_corner_radius_all(14)
	st.set_border_width_all(2)
	st.border_color = Color(0.4, 0.6, 1.0, 0.5)
	st.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", st)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(vb)

	var title := Label.new()
	title.text = "OPÇÕES"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("#ffe566"))
	vb.add_child(title)

	_add_slider(vb, "Volume Mestre", Settings.master_vol, Settings.set_master)
	_add_slider(vb, "Música",        Settings.music_vol,  Settings.set_music)
	_add_slider(vb, "Efeitos",       Settings.sfx_vol,    Settings.set_sfx)

	var fs := CheckButton.new()
	fs.text = "Tela cheia"
	fs.button_pressed = Settings.fullscreen
	fs.toggled.connect(func(on): Settings.set_fullscreen(on))
	vb.add_child(fs)

	_add_quality_selector(vb)
	_add_daylength_selector(vb)
	_add_difficulty_selector(vb)

	var back := Button.new()
	back.text = "VOLTAR"
	back.custom_minimum_size = Vector2(220, 44)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.add_theme_font_size_override("font_size", 17)
	var nrm := StyleBoxFlat.new()
	nrm.bg_color = Color(0.10, 0.12, 0.20, 0.90)
	nrm.set_corner_radius_all(6)
	nrm.set_border_width_all(1)
	nrm.border_color = Color(0.4, 0.6, 1.0, 0.4)
	var hov := nrm.duplicate() as StyleBoxFlat
	hov.bg_color = Color(0.18, 0.26, 0.46, 0.97)
	hov.set_border_width_all(2)
	hov.border_color = Color("#88bbff")
	back.add_theme_stylebox_override("normal", nrm)
	back.add_theme_stylebox_override("hover", hov)
	back.add_theme_stylebox_override("pressed", hov)
	back.add_theme_stylebox_override("focus", hov)
	back.pressed.connect(func(): closed.emit(); queue_free())
	vb.add_child(back)


## Graphics-quality picker: four mutually-exclusive buttons (ButtonGroup), reflecting
## and setting Settings.graphics_quality live.
func _add_quality_selector(parent: VBoxContainer) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var lbl := Label.new()
	lbl.text = "Qualidade gráfica"
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color("#cfe0f0"))
	row.add_child(lbl)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	row.add_child(hb)

	var labels := { "low": "Baixo", "medium": "Médio", "high": "Alto", "extreme": "Extremo" }
	var bg := ButtonGroup.new()
	for tier in Settings.QUALITY_TIERS:
		var b := Button.new()
		b.text = str(labels.get(tier, tier))
		b.toggle_mode = true
		b.button_group = bg
		b.button_pressed = (Settings.graphics_quality == tier)
		b.custom_minimum_size = Vector2(74, 32)
		b.pressed.connect(Settings.set_graphics_quality.bind(tier))
		hb.add_child(b)
	parent.add_child(row)


## Day-length picker: three mutually-exclusive buttons setting Settings.day_length_mult
## (Normal / Longo / Muito longo → 1×/1.5×/2× the day-night cycle).
func _add_daylength_selector(parent: VBoxContainer) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var lbl := Label.new()
	lbl.text = "Duração do dia"
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color("#cfe0f0"))
	row.add_child(lbl)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	row.add_child(hb)

	var opts := [["Normal", 1.0], ["Longo", 1.5], ["Muito longo", 2.0]]
	var bg := ButtonGroup.new()
	for opt: Array in opts:
		var b := Button.new()
		b.text = str(opt[0])
		b.toggle_mode = true
		b.button_group = bg
		b.button_pressed = is_equal_approx(Settings.day_length_mult, float(opt[1]))
		b.custom_minimum_size = Vector2(96, 32)
		b.pressed.connect(Settings.set_day_length_mult.bind(float(opt[1])))
		hb.add_child(b)
	parent.add_child(row)


## Difficulty picker: three mutually-exclusive buttons setting Settings.difficulty
## via set_difficulty (Tranquilo / Normal / Difícil → 0/1/2). Player damage taken and
## enemy spawn rate scale with this. Mirrors _add_daylength_selector's style.
func _add_difficulty_selector(parent: VBoxContainer) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var lbl := Label.new()
	lbl.text = "Dificuldade"
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color("#cfe0f0"))
	row.add_child(lbl)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	row.add_child(hb)

	var opts := [["Tranquilo", 0], ["Normal", 1], ["Difícil", 2]]
	var bg := ButtonGroup.new()
	for opt: Array in opts:
		var lvl: int = int(opt[1])
		var b := Button.new()
		b.text = str(opt[0])
		b.toggle_mode = true
		b.button_group = bg
		b.button_pressed = (Settings.difficulty == lvl)
		b.custom_minimum_size = Vector2(96, 32)
		b.pressed.connect(Settings.set_difficulty.bind(lvl))
		hb.add_child(b)
	parent.add_child(row)


func _add_slider(parent: VBoxContainer, label_text: String, value: float, setter: Callable) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color("#cfe0f0"))
	row.add_child(lbl)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(320, 18)
	row.add_child(slider)

	var refresh := func(v): lbl.text = "%s   %d%%" % [label_text, int(round(v * 100.0))]
	refresh.call(value)
	slider.value_changed.connect(func(v):
		setter.call(v)
		refresh.call(v))
	parent.add_child(row)

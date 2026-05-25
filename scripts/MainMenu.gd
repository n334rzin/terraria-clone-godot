## MainMenu.gd
## Title screen for "O Eco de Core-9": a deep, nocturnal Core-9 sky, an HDR cyan
## title that blooms via the menu's WorldEnvironment glow, an Aetherium-styled
## button stack, drifting embers/dust, and a character-customization panel with a
## live preview of the chosen palette. Only visuals/layout are themed here — every
## button action and scene-flow signal is preserved.

class_name MainMenu
extends CanvasLayer

# Preloaded (not the global class name) so headless parse runs resolve it before
# the class-name cache is warm.
const HERO_RONIN := preload("res://scripts/HeroRonin.gd")

signal start_requested(seed: int)
signal continue_requested

var _seed_field : LineEdit
var _sky        : SkyView
var _menu_t     : float = 0.2
var _custom_root : Control
var _cust_preview : TextureRect
var _slot_value_labels : Dictionary = {}


func _ready() -> void:
	layer = 20
	_setup_glow()
	_setup_sky()

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Deep Core-9 vignette: cold teal-black creeping up from the bottom and a soft
	# darkening from the top, so the HDR title floats in a moody void.
	var grad := Gradient.new()
	grad.set_color(0, Color(0.01, 0.04, 0.06, 0.55))   # top: faint cold haze
	grad.add_point(0.45, Color(0.0, 0.02, 0.04, 0.10)) # midscreen breathes
	grad.set_color(1, Color(0.01, 0.03, 0.07, 0.92))   # bottom: deep abyssal teal
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0, 1)
	var fade := TextureRect.new()
	fade.texture = gt
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)

	_build_main_panel(root)
	_build_custom_panel(root)
	_setup_particles(root)


# ── Background ─────────────────────────────────────────────────────────────────

func _setup_glow() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled       = true
	env.glow_intensity     = 1.15
	env.glow_strength      = 1.1
	env.glow_bloom         = 0.28
	env.glow_blend_mode    = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 0.95
	# A faint cold tint so the whole screen reads as the Core-9 night.
	env.adjustment_enabled    = true
	env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _setup_sky() -> void:
	_sky = SkyView.new()
	add_child(_sky)


func _setup_particles(root: Control) -> void:
	# Drifting embers / dust rising slowly out of the Core-9 dark.
	var p := CPUParticles2D.new()
	p.position = Vector2(640, 780)
	p.amount = 70
	p.lifetime = 11.0
	p.preprocess = 8.0                       # already adrift when the menu opens
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(720, 12)
	p.direction = Vector2(0, -1)
	p.spread = 18.0
	p.gravity = Vector2(0, -5)
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 16.0
	# Lazy horizontal sway so motes weave instead of rising dead-straight.
	p.tangential_accel_min = -7.0
	p.tangential_accel_max = 7.0
	p.scale_amount_min = 0.8
	p.scale_amount_max = 2.6
	p.damping_min = 0.2
	p.damping_max = 1.0
	# (ember fade is baked into the colour ramp below)
	# Warm HDR embers with a cool Aetherium dust undertone → all bloom via glow.
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.8, 1.1, 0.45, 0.0))   # ember orange, fading in
	ramp.add_point(0.45, Color(1.2, 1.0, 0.7, 0.9)) # warm ash
	ramp.set_color(1, Color(0.5, 0.9, 1.3, 0.0))    # cyan Aetherium spark, fading out
	p.color_ramp = ramp
	p.color = Color(1.5, 1.25, 0.7, 0.8)
	root.add_child(p)


func _process(dt: float) -> void:
	# Core-9 never sees a real dawn: hold the sky in a slow, dim nocturnal drift so
	# the abandoned colony reads as cold and lifeless. `day_light` only breathes
	# between deep-night and a faint dusk glow (~0.05–0.22).
	_menu_t = fmod(_menu_t + dt / 95.0, 1.0)
	var day_light := 0.13 + 0.09 * (0.5 - 0.5 * cos(_menu_t * TAU))
	if _sky:
		_sky.update_visual(day_light, 0.0, _menu_t)


# ── Main panel ─────────────────────────────────────────────────────────────────

func _build_main_panel(root: Control) -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(340, 0)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	center.add_child(vbox)

	# Tiny over-title eyebrow — the colony's name, faint and clinical.
	var eyebrow := Label.new()
	eyebrow.text = "AETHEL CORP · COLÔNIA CORE-9"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_override("font", _menu_font())
	eyebrow.add_theme_font_size_override("font_size", 22)
	eyebrow.add_theme_color_override("font_color", Color(0.45, 0.78, 0.95, 0.72))
	eyebrow.add_theme_constant_override("outline_size", 0)
	vbox.add_child(eyebrow)

	# Main title. VT323 at large size, pushed to HDR cyan-white so the existing
	# WorldEnvironment glow blooms it like signage flickering in the dark.
	var title := Label.new()
	title.text = "O ECO DE CORE-9"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", _menu_font())
	title.add_theme_font_size_override("font_size", 84)
	title.add_theme_color_override("font_color", Color(1.35, 1.85, 2.1))   # HDR cyan-white → bloom
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color(0.03, 0.10, 0.16, 0.95))
	# Cyan Aetherium drop-shadow for depth without washing out the bloom.
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.add_theme_constant_override("shadow_outline_size", 8)
	title.add_theme_color_override("font_shadow_color", Color(0.10, 0.55, 0.78, 0.55))
	vbox.add_child(title)

	# Thin Aetherium accent rule under the title.
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(300, 2)
	rule.color = Color(0.5, 0.88, 1.0, 0.9)   # #7fe0ff-ish, faintly HDR
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(rule)

	# Tagline — the hook for the corrupted machine-planet.
	var sub := Label.new()
	sub.text = "O planeta ainda respira. E ele lembra de você."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", _menu_font())
	sub.add_theme_font_size_override("font_size", 26)
	sub.add_theme_color_override("font_color", Color("#7fe0ff"))
	vbox.add_child(sub)

	var sp := Control.new(); sp.custom_minimum_size = Vector2(0, 30); vbox.add_child(sp)

	_seed_field = LineEdit.new()
	_seed_field.placeholder_text = "Semente (vazio = aleatório)"
	_seed_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seed_field.custom_minimum_size = Vector2(260, 40)
	_seed_field.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_seed_field.add_theme_font_override("font", _menu_font())
	_seed_field.add_theme_font_size_override("font_size", 22)
	_seed_field.add_theme_color_override("font_color", Color(0.82, 0.93, 1.0))
	_seed_field.add_theme_color_override("font_placeholder_color", Color(0.45, 0.62, 0.72, 0.6))
	_seed_field.add_theme_color_override("caret_color", Color("#7fe0ff"))
	var seed_style := StyleBoxFlat.new()
	seed_style.bg_color = Color(0.04, 0.07, 0.11, 0.85)
	seed_style.set_corner_radius_all(4)
	seed_style.set_border_width_all(1)
	seed_style.border_color = Color(0.30, 0.62, 0.80, 0.45)
	seed_style.set_content_margin_all(6)
	var seed_focus := seed_style.duplicate() as StyleBoxFlat
	seed_focus.border_color = Color("#7fe0ff")
	seed_focus.set_border_width_all(2)
	_seed_field.add_theme_stylebox_override("normal", seed_style)
	_seed_field.add_theme_stylebox_override("focus", seed_focus)
	vbox.add_child(_seed_field)
	# New worlds are random (no seed picker) until the player beats the game; then the
	# field unlocks so they can replay specific seeds. Hidden controls are skipped by
	# the VBox layout, so this leaves no empty gap.
	_seed_field.visible = Settings.game_beaten

	var start_btn := _menu_button("INICIAR JOGO")
	start_btn.pressed.connect(_on_start_pressed)
	vbox.add_child(start_btn)

	if SaveSystem.has_save():
		vbox.add_child(_build_continue_card())

	var custom := _menu_button("PERSONALIZAR")
	custom.pressed.connect(func(): _custom_root.visible = true)
	vbox.add_child(custom)

	var opts := _menu_button("OPÇÕES")
	opts.pressed.connect(func(): add_child(OptionsPanel.new()))
	vbox.add_child(opts)


func _menu_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 50)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override("font", _menu_font())
	b.add_theme_font_size_override("font_size", 26)
	# Idle: dark slab with a quiet cyan rim and a thin Aetherium bar on the left.
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.05, 0.09, 0.14, 0.82)
	normal.set_corner_radius_all(4)
	normal.set_border_width_all(1)
	normal.border_color = Color(0.30, 0.62, 0.80, 0.40)
	normal.border_width_left = 3
	normal.set_content_margin_all(6)
	# Hover/focus: the slab lights up with charged Aetherium cyan.
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.09, 0.20, 0.30, 0.95)
	hover.set_border_width_all(1)
	hover.border_width_left = 4
	hover.border_color = Color("#7fe0ff")
	# Text colors: cool steel idle → bright HDR cyan on hover (blooms via glow).
	b.add_theme_color_override("font_color", Color(0.70, 0.86, 0.98))
	b.add_theme_color_override("font_hover_color", Color(1.25, 1.7, 1.95))
	b.add_theme_color_override("font_pressed_color", Color(1.1, 1.5, 1.75))
	b.add_theme_color_override("font_focus_color", Color(1.25, 1.7, 1.95))
	b.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.10, 0.9))
	b.add_theme_constant_override("outline_size", 4)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", hover)
	return b


## "Continue" presented as a save CARD (Terraria's Select World/Character shows rich
## metadata) — so the player sees what they're resuming: level, max depth, bosses
## down, play time and last-saved date. Clicking anywhere on the card continues.
func _build_continue_card() -> Button:
	var info := SaveSystem.info()
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(300, 76)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.05, 0.10, 0.15, 0.86)
	normal.set_corner_radius_all(5)
	normal.set_border_width_all(1)
	normal.border_color = Color(0.30, 0.62, 0.80, 0.45)
	normal.border_width_left = 3
	normal.set_content_margin_all(8)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.09, 0.21, 0.31, 0.96)
	hover.border_width_left = 4
	hover.border_color = Color("#7fe0ff")
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", hover)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.add_theme_constant_override("separation", 1)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vb)

	var head := Label.new()
	head.text = "▸ CONTINUAR EXPEDIÇÃO"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_override("font", _menu_font())
	head.add_theme_font_size_override("font_size", 24)
	head.add_theme_color_override("font_color", Color(1.1, 1.55, 1.8))
	head.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.10, 0.9))
	head.add_theme_constant_override("outline_size", 4)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(head)

	var meta := Label.new()
	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meta.add_theme_font_override("font", _menu_font())
	meta.add_theme_font_size_override("font_size", 15)
	meta.add_theme_color_override("font_color", Color(0.62, 0.78, 0.9, 0.88))
	meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if info.is_empty():
		meta.text = "Retomar o último jogo salvo"
	else:
		var hard: String = "  ·  ⚠ DIFÍCIL" if bool(info.get("hardmode", false)) else ""
		meta.text = "Nível %d  ·  Prof. %d  ·  %d/3 chefes%s\n%s  ·  salvo %s" % [
			int(info["level"]), int(info["max_depth"]), int(info["boss_count"]), hard,
			_fmt_playtime(float(info["play_time"])), _fmt_date(int(info["modified_unix"]))]
	vb.add_child(meta)

	btn.pressed.connect(func(): continue_requested.emit(); queue_free())
	return btn


## "2h 14min" / "37min" — compact play-time readout (float-divide to dodge the
## integer-division warning this project treats as an error).
func _fmt_playtime(secs: float) -> String:
	var h := floori(secs / 3600.0)
	var m := floori(secs / 60.0) % 60
	if h > 0:
		return "%dh %dmin" % [h, m]
	return "%dmin" % m


func _fmt_date(unix: int) -> String:
	if unix <= 0:
		return "—"
	var d := Time.get_datetime_dict_from_unix_time(unix)
	return "%02d/%02d/%04d" % [int(d["day"]), int(d["month"]), int(d["year"])]


## VT323 menu font. Prefers the already-loaded UITheme body font (which is VT323),
## then loads the bundled .ttf directly, then falls back to a SystemFont so the
## menu can never fail to build.
func _menu_font() -> Font:
	if UITheme and UITheme.body_font is Font:
		return UITheme.body_font
	var path := "res://assets/fonts/VT323-Regular.ttf"
	if ResourceLoader.exists(path):
		var f = load(path)
		if f is Font:
			return f
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])
	return sys


# ── Customization panel ────────────────────────────────────────────────────────

func _build_custom_panel(root: Control) -> void:
	_custom_root = Control.new()
	_custom_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_custom_root.visible = false
	root.add_child(_custom_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.8)
	_custom_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_custom_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	# Opaque background — the default theme panel is translucent, which let the
	# menu title and buttons bleed through behind the customization UI.
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.07, 0.09, 0.15, 0.99)
	panel_style.set_corner_radius_all(14)
	panel_style.set_border_width_all(2)
	panel_style.border_color = Color(0.4, 0.6, 1.0, 0.5)
	panel_style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(vb)

	var t := Label.new()
	t.text = "PERSONALIZAR"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 22)
	t.add_theme_color_override("font_color", Color("#ffe566"))
	vb.add_child(t)

	# Fixed-size framed preview. EXPAND_IGNORE_SIZE stops the rect from growing to
	# the (large) composed texture's natural size and blowing out the panel layout.
	var preview_frame := PanelContainer.new()
	preview_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pf_style := StyleBoxFlat.new()
	pf_style.bg_color = Color(0.06, 0.08, 0.14, 0.9)
	pf_style.set_corner_radius_all(10)
	pf_style.set_border_width_all(1)
	pf_style.border_color = Color(0.4, 0.6, 1.0, 0.35)
	pf_style.set_content_margin_all(6)
	preview_frame.add_theme_stylebox_override("panel", pf_style)
	vb.add_child(preview_frame)

	_cust_preview = TextureRect.new()
	_cust_preview.custom_minimum_size = Vector2(190, 215)
	_cust_preview.expand_mode    = TextureRect.EXPAND_IGNORE_SIZE
	_cust_preview.stretch_mode   = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cust_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview_frame.add_child(_cust_preview)

	# One ◀ slot ▶ row per body part, two columns so all 8 parts fit.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("v_separation", 4)
	grid.add_theme_constant_override("h_separation", 10)
	vb.add_child(grid)
	for slot in Appearance.SLOTS:
		grid.add_child(_slot_row(slot))

	var rnd := _menu_button("🎲  ALEATÓRIO")
	rnd.custom_minimum_size = Vector2(220, 40)
	rnd.pressed.connect(func(): Appearance.randomize_all())
	vb.add_child(rnd)

	var done := _menu_button("PRONTO")
	done.custom_minimum_size = Vector2(220, 40)
	done.pressed.connect(func(): _custom_root.visible = false)
	vb.add_child(done)

	if not Appearance.changed.is_connected(_update_custom_preview):
		Appearance.changed.connect(_update_custom_preview)
	_update_custom_preview()


func _slot_row(slot: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	var prev := _menu_button("◀")
	prev.custom_minimum_size = Vector2(44, 34)
	prev.pressed.connect(func(): Appearance.cycle(slot, -1))
	row.add_child(prev)
	var lbl := Label.new()
	lbl.custom_minimum_size = Vector2(126, 0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	row.add_child(lbl)
	_slot_value_labels[slot] = lbl
	var nxt := _menu_button("▶")
	nxt.custom_minimum_size = Vector2(44, 34)
	nxt.pressed.connect(func(): Appearance.cycle(slot, 1))
	row.add_child(nxt)
	return row


func _update_custom_preview(_u = null) -> void:
	_cust_preview.texture = HERO_RONIN.texture(Appearance.sel)
	for slot in _slot_value_labels:
		var total: int = int(HERO_RONIN.COUNTS[slot])
		_slot_value_labels[slot].text = "%s  %d/%d" % [Appearance.SLOT_LABELS[slot], int(Appearance.sel[slot]) + 1, total]


func _on_start_pressed() -> void:
	var text := _seed_field.text.strip_edges()
	var seed_val : int
	if text.is_empty():
		seed_val = randi()
	elif text.is_valid_int():
		seed_val = text.to_int()
	else:
		seed_val = text.hash()
	start_requested.emit(seed_val)
	queue_free()

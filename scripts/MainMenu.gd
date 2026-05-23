## MainMenu.gd
## Cinematic main menu: a living sky backdrop with drifting day/night cycle,
## a glowing title (HDR → blooms via the menu's WorldEnvironment), styled
## buttons, ambient particles, and a character-customization panel with a live
## preview of the chosen palette.

class_name MainMenu
extends CanvasLayer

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

	# Bottom gradient so text stays legible over the sky
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0))
	grad.set_color(1, Color(0.02, 0.03, 0.08, 0.85))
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
	env.glow_intensity     = 1.0
	env.glow_bloom         = 0.2
	env.glow_blend_mode    = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _setup_sky() -> void:
	_sky = SkyView.new()
	add_child(_sky)


func _setup_particles(root: Control) -> void:
	var p := CPUParticles2D.new()
	p.position = Vector2(640, 760)
	p.amount = 40
	p.lifetime = 6.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(700, 10)
	p.direction = Vector2(0, -1)
	p.gravity = Vector2(0, -8)
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 22.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.5
	p.color = Color(1.4, 1.2, 0.6, 0.7)   # HDR motes → bloom
	root.add_child(p)


func _process(dt: float) -> void:
	# Slow living sky cycle (~70 s/day)
	_menu_t = fmod(_menu_t + dt / 70.0, 1.0)
	var day_light := 0.5 - 0.5 * cos(_menu_t * TAU)
	if _sky:
		_sky.update_visual(day_light, 0.0, _menu_t)


# ── Main panel ─────────────────────────────────────────────────────────────────

func _build_main_panel(root: Control) -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(300, 0)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	center.add_child(vbox)

	var title := Label.new()
	title.text = "TerraVoxel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UITheme.display_font)   # chunky Press Start 2P
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(1.7, 1.45, 0.55))  # HDR gold → bloom
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0, 0.9))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Sandbox 2D — Godot Forward+ Edition"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color("#a8c8ff"))
	vbox.add_child(sub)

	var sp := Control.new(); sp.custom_minimum_size = Vector2(0, 24); vbox.add_child(sp)

	_seed_field = LineEdit.new()
	_seed_field.placeholder_text = "Seed (vazio = aleatório)"
	_seed_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seed_field.custom_minimum_size = Vector2(240, 36)
	_seed_field.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(_seed_field)

	var start_btn := _menu_button("INICIAR JOGO")
	start_btn.pressed.connect(_on_start_pressed)
	vbox.add_child(start_btn)

	if SaveSystem.has_save():
		var cont := _menu_button("CONTINUAR")
		cont.pressed.connect(func(): continue_requested.emit(); queue_free())
		vbox.add_child(cont)

	var custom := _menu_button("PERSONALIZAR")
	custom.pressed.connect(func(): _custom_root.visible = true)
	vbox.add_child(custom)

	var opts := _menu_button("OPÇÕES")
	opts.pressed.connect(func(): add_child(OptionsPanel.new()))
	vbox.add_child(opts)


func _menu_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(240, 46)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 18)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.10, 0.12, 0.20, 0.85)
	normal.set_corner_radius_all(6)
	normal.set_border_width_all(1)
	normal.border_color = Color(0.4, 0.6, 1.0, 0.4)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.18, 0.26, 0.46, 0.95)
	hover.set_border_width_all(2)
	hover.border_color = Color("#88bbff")
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", hover)
	return b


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
	panel.custom_minimum_size = Vector2(360, 0)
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

	# One ◀ slot ▶ row per body part
	var grid := GridContainer.new()
	grid.columns = 1
	grid.add_theme_constant_override("v_separation", 4)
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
	lbl.custom_minimum_size = Vector2(150, 0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 15)
	row.add_child(lbl)
	_slot_value_labels[slot] = lbl
	var nxt := _menu_button("▶")
	nxt.custom_minimum_size = Vector2(44, 34)
	nxt.pressed.connect(func(): Appearance.cycle(slot, 1))
	row.add_child(nxt)
	return row


func _update_custom_preview(_u = null) -> void:
	var parts := CharacterComposer.compose(Appearance.sel)
	if parts.has("idle"):
		_cust_preview.texture = parts["idle"]
	for slot in _slot_value_labels:
		var total: int = int(CharacterComposer.COUNTS[slot])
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

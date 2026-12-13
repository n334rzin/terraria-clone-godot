## O Eco de Core-9 · Horizon
## Keep title artwork at its native aspect ratio. UI remains independent of the
## animated dust, navigation and transition layers.
class_name MainMenu
extends CanvasLayer

signal start_requested(seed: int)
signal continue_requested
signal quit_requested

const UI := preload("res://scripts/FrontUI.gd")
const HERO := preload("res://scripts/HeroRonin.gd")
const COVER := preload("res://assets/Core9.png")
const THEME := preload("res://assets/Horizonte.ogg")

var _seed_field: LineEdit
var _custom_root: Control
var _cust_preview: TextureRect
var _slot_value_labels := {}
var _page: Control
var _nav: VBoxContainer
var _dust: Control
var _song: AudioStreamPlayer
var _timer := 0.0
var _options: CanvasLayer
var _busy := false
var _confirm: Control
var _back_focus: Button
var _preview_time := 0.0
var _preview_frames := {}
var _pose := "idle"

func _ready() -> void:
	layer = 20
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var cover := TextureRect.new()
	cover.texture = COVER
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(cover)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0,0.22,0.43,0.65,1.0])
	ramp.colors = PackedColorArray([Color("#04122445"),Color("#05152a80"),Color("#05132612"),Color("#05132600"),Color("#05132600")])
	var tex := GradientTexture2D.new()
	tex.gradient = ramp
	tex.width = 512
	tex.height = 1
	var shade := TextureRect.new()
	shade.texture = tex
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	_dust = Control.new()
	_dust.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_dust)
	_dust.draw.connect(_paint_air)
	_page = Control.new()
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_page)
	var rail := VBoxContainer.new()
	rail.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	rail.grow_vertical = Control.GROW_DIRECTION_BOTH
	rail.add_theme_constant_override("separation", 0)
	rail.custom_minimum_size = Vector2(400,0)
	_page.add_child(rail)
	rail.position.x = 72
	var cap := UI.label("O   E C O   D E", 30, UI.ICE)
	cap.custom_minimum_size = Vector2(0,42)
	rail.add_child(cap)
	var word := Control.new()
	word.custom_minimum_size = Vector2(392,114)
	word.draw.connect(UI.logo.bind(word))
	rail.add_child(word)
	_nav = VBoxContainer.new()
	_nav.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_nav.add_theme_constant_override("separation", 7)
	rail.add_child(_nav)
	var info := SaveSystem.info()
	if not info.is_empty():
		var seconds := int(info.play_time)
		var progress := "Nível %d   /   %d m   /   %02dh%02d" % [int(info.level),Progression.depth_meters(int(info.max_depth)),floori(seconds/3600.0),floori(seconds/60.0)%60]
		_nav_item("Continuar", "resume", _depart.bind(true), progress)
	_nav_item("Nova expedição", "start", _on_start_pressed)
	_seed_field = LineEdit.new()
	_seed_field.placeholder_text = "Semente aleatória"
	_seed_field.visible = Settings.game_beaten
	_seed_field.add_theme_font_size_override("font_size",22)
	_seed_field.custom_minimum_size.y = 38
	_seed_field.max_length = 36
	_seed_field.add_theme_stylebox_override("normal",UI.box(UI.INK,Color("#476478"),6))
	_seed_field.add_theme_stylebox_override("focus",UI.box(UI.INK,UI.ICE,6))
	_seed_field.text_submitted.connect(func(_v): _on_start_pressed())
	_nav.add_child(_seed_field)
	_nav_item("Personalizar","person",_open_customizer_for_capture)
	_nav_item("Opções","options",_open_options)
	_nav_item("Sair","exit",func(): quit_requested.emit())
	_build_custom_panel(root)
	_song = AudioStreamPlayer.new()
	_song.bus = "Music"
	_song.stream = THEME
	_song.volume_db = -40.0
	add_child(_song)
	_song.play()
	create_tween().tween_property(_song,"volume_db",-4.0,1.15)
	var focus := _nav.get_child(0) as Button
	focus.grab_focus()
	var enter := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	rail.modulate.a = 0.0
	enter.tween_property(rail,"modulate:a",1.0,0.38)
	enter.tween_property(rail,"position:x",72.0,0.46).from(52.0)

func _paint_air() -> void:
	var s := _dust.size
	for i in range(86):
		var phase := fmod(i*0.618+_timer*(0.013+0.003*(i%6)),1.0)
		var x := fposmod(float(i)*0.7883+0.055*phase+0.01*sin(i+_timer*0.53),1.0)
		var pos := Vector2(x,1.04-phase*0.78)*s
		var alpha := sin(phase*PI)*(0.38+0.32*sin(i*0.832+_timer*1.9))
		var clr := UI.ICE if i%3==0 else UI.SUN
		clr.a = alpha
		var side := 1+i%3
		_dust.draw_rect(Rect2(pos.round(),Vector2(side*2,side)),clr)
		if side==3:
			clr.a *= 0.12
			_dust.draw_circle(pos,6.0,clr)
	# Distant gliders ride the updraft over the colony.
	for i in range(5):
		var f := fmod(_timer/49.0+0.13+i*0.019,1.0)
		var p := Vector2(0.39+f*0.5,0.49+sin(f*7.1)*0.035+0.019*cos(i*2.2))*s
		var wing := roundi(sin(_timer*4.1+i*1.8)*2)
		var color := Color(0.05,0.105,0.2,0.78*sin(f*PI))
		for signum in [-1,1]:
			_dust.draw_line(p.round(),p.round()+Vector2(signum*4,wing-1),color,1.6)
			_dust.draw_line(p.round()+Vector2(signum*4,wing-1),p.round()+Vector2(signum*6,wing),color,1.3)

func _process(delta: float) -> void:
	_timer += delta
	_dust.queue_redraw()
	if _custom_root.visible and not _preview_frames.is_empty():
		_preview_time += delta
		var frame := int(_preview_time*12.0) % HERO.CLIPS.walk.size()
		var idle_t := fmod(_preview_time,3.4)
		var pose_id: String = "blink" if idle_t > 3.29 else ("breathe" if sin(idle_t*3.7) > 0.0 else "idle")
		if _pose == "run":
			pose_id = HERO.CLIPS.walk[frame]
		_cust_preview.texture = _preview_frames[pose_id]

func _nav_item(title: String, symbol: String, action: Callable, meta: String="") -> void:
	var row := Button.new()
	# Keep the button text accessible while rendering the two-line treatment.
	row.text = title
	row.custom_minimum_size = Vector2(324,54 if meta.is_empty() else 75)
	row.flat = true
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for name in ["normal","hover","pressed","focus"]:
		row.add_theme_stylebox_override(name,StyleBoxEmpty.new())
	for name in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_outline_color"]:
		row.add_theme_color_override(name,Color.TRANSPARENT)
	row.add_theme_constant_override("outline_size",0)
	row.draw.connect(func():
		var hot := row.has_focus() or row.is_hovered()
		var h := row.size.y
		var w := row.size.x
		var ink := UI.INK if hot else UI.PALE
		var fill := (Color("#ffdf99") if row.button_pressed else UI.SUN) if hot else Color("#07192cb0")
		row.draw_colored_polygon(PackedVector2Array([Vector2(0,0),Vector2(w-12,0),Vector2(w,12),Vector2(w,h-10),Vector2(w-10,h),Vector2(0,h)]),fill)
		row.draw_rect(Rect2(0,0,3,h),UI.TEXT if hot else Color("#366474"))
		UI.glyph(row,symbol,Vector2(21,roundf(h/2.0)-9),ink if hot else UI.ICE)
		row.draw_string(UITheme.body_font,Vector2(56,35),title,HORIZONTAL_ALIGNMENT_LEFT,-1,30,ink)
		if not meta.is_empty():
			row.draw_string(UITheme.body_font,Vector2(56,58),meta,HORIZONTAL_ALIGNMENT_LEFT,-1,20,ink if hot else UI.ICE)
		if hot:
			var p := Vector2(w-26,h/2.0)
			row.draw_polyline(PackedVector2Array([p+Vector2(-5,-6),p+Vector2(1,0),p+Vector2(-5,6)]),ink,3))
	row.mouse_entered.connect(func():
		if not row.has_focus():
			row.grab_focus()
			AudioManager.play_sfx("ui"))
	row.pressed.connect(func():
		if not _busy:
			AudioManager.play_sfx("ui")
			_back_focus = row
			action.call())
	_nav.add_child(row)

func _open_options() -> void:
	if is_instance_valid(_options):
		return
	_options = OptionsPanel.new()
	_page.hide()
	_options.closed.connect(_restore)
	add_child(_options)

func _restore() -> void:
	_custom_root.hide()
	_page.show()
	if is_instance_valid(_back_focus):
		_back_focus.grab_focus()
	else:
		_nav.get_child(0).grab_focus()

func _open_customizer_for_capture() -> void:
	_page.hide()
	_custom_root.show()
	_custom_root.find_child("Done",true,false).grab_focus()

func _build_custom_panel(parent: Control) -> void:
	_custom_root = Control.new()
	_custom_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(_custom_root)
	_custom_root.hide()
	var vb := UI.centered(_custom_root,640,16)
	vb.add_child(UI.label("Personalizar explorador",38,UI.TEXT,true))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation",24)
	vb.add_child(columns)
	var left := VBoxContainer.new()
	columns.add_child(left)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel",UI.box(Color("#0e3040"),Color("#25596a"),8))
	left.add_child(frame)
	_cust_preview = TextureRect.new()
	_cust_preview.custom_minimum_size = Vector2(216,264)
	_cust_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cust_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cust_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_child(_cust_preview)
	var preview := UI.button("Ver em movimento",_toggle_preview,Vector2(222,44))
	left.add_child(preview)
	preview.pressed.connect(func(): preview.text = "Ver em movimento" if _pose == "idle" else "Ver em repouso")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("v_separation",6)
	grid.add_theme_constant_override("h_separation",8)
	columns.add_child(grid)
	for slot in Appearance.SLOTS:
		grid.add_child(UI.button("<", Appearance.cycle.bind(slot,-1),Vector2(44,35)))
		var label := UI.label("",22,UI.PALE,true)
		label.custom_minimum_size = Vector2(270,0)
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(label)
		_slot_value_labels[slot] = label
		grid.add_child(UI.button(">", Appearance.cycle.bind(slot,1),Vector2(44,35)))
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation",12)
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(footer)
	footer.add_child(UI.button("Aleatório",Appearance.randomize_all))
	var done := UI.button("Pronto",_restore)
	done.name = "Done"
	footer.add_child(done)
	Appearance.changed.connect(_update_custom_preview)
	_update_custom_preview()

func _toggle_preview() -> void:
	_pose = "run" if _pose == "idle" else "idle"
	_preview_time = 0.0

func _update_custom_preview() -> void:
	_cust_preview.texture = HERO.texture(Appearance.sel)
	_preview_frames = HERO.compose(Appearance.sel)
	for slot in _slot_value_labels:
		var total: int = int(HERO.COUNTS[slot])
		_slot_value_labels[slot].text = "%s   %d / %d" % [Appearance.SLOT_LABELS[slot], int(Appearance.sel[slot])+1,total]

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or _busy:
		return
	if is_instance_valid(_confirm):
		_cancel_new()
	elif _custom_root.visible:
		_restore()
	else:
		return
	get_viewport().set_input_as_handled()

func _on_start_pressed() -> void:
	if _busy or is_instance_valid(_confirm):
		return
	if not SaveSystem.has_save():
		_depart(false)
		return
	_page.hide()
	_confirm = Control.new()
	_confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_confirm)
	var column := UI.centered(_confirm,452,14)
	column.add_child(UI.label("Nova expedição?",34,UI.SUN,true))
	column.add_child(UI.label("Ao salvar no novo mundo, você substituirá\na expedição atual.",24,UI.PALE,true))
	var cancel := UI.button("Voltar",_cancel_new)
	column.add_child(cancel)
	column.add_child(UI.button("Começar novo mundo",_depart.bind(false)))
	cancel.grab_focus()

func _cancel_new() -> void:
	_confirm.queue_free()
	_confirm = null
	_restore()

func _depart(resume: bool) -> void:
	if _busy:
		return
	_busy = true
	var wipe := ColorRect.new()
	wipe.color = Color("#050f1d")
	wipe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wipe.modulate.a = 0.0
	add_child(wipe)
	var caption := UI.label("Retomando expedição..." if resume else "Gerando a colônia...",28,UI.ICE,true)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wipe.add_child(caption)
	var transition := create_tween().set_parallel()
	transition.tween_property(_song,"volume_db",-55.0,0.28)
	transition.tween_property(wipe,"modulate:a",1.0,0.26)
	await transition.finished
	stop_theme()
	await RenderingServer.frame_post_draw
	var value := _seed_field.text.strip_edges()
	if resume:
		continue_requested.emit()
	else:
		var world_seed := randi() if value.is_empty() else (value.to_int() if value.is_valid_int() else value.hash())
		start_requested.emit(world_seed)
	queue_free()

func stop_theme() -> void:
	if is_instance_valid(_song):
		_song.stop()
		_song.stream = null

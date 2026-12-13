class_name OptionsPanel
extends CanvasLayer

signal closed
const UI := preload("res://scripts/FrontUI.gd")

func _ready() -> void:
	layer = 32
	process_mode = Node.PROCESS_MODE_ALWAYS
	var vb := UI.centered(self,610,10)
	vb.add_child(UI.label("Opções",38,UI.TEXT,true))
	vb.add_child(UI.label("SOM",20,UI.ICE))
	_slider(vb,"Volume geral",Settings.master_vol,Settings.set_master)
	_slider(vb,"Música",Settings.music_vol,Settings.set_music)
	_slider(vb,"Efeitos",Settings.sfx_vol,Settings.set_sfx)
	vb.add_child(UI.label("IMAGEM E CÂMERA",20,UI.ICE))
	_choices(vb,"Qualidade",["Baixa","Média","Alta","Extrema"],Settings.QUALITY_TIERS.find(Settings.graphics_quality),func(k): Settings.set_graphics_quality(Settings.QUALITY_TIERS[k]))
	_choices(vb,"Tela",["Janela","Tela cheia"],int(Settings.fullscreen),func(k): Settings.set_fullscreen(k==1))
	_slider(vb,"Zoom",Settings.camera_zoom,Settings.set_zoom,1.4,2.4)
	_slider(vb,"Tremor de câmera",Settings.shake_amount,Settings.set_shake)
	vb.add_child(UI.label("EXPEDIÇÃO",20,UI.ICE))
	_choices(vb,"Duração do dia",["Normal","Longo","Muito longo"],[1.0,1.5,2.0].find(Settings.day_length_mult),func(k): Settings.set_day_length_mult([1.0,1.5,2.0][k]))
	_choices(vb,"Dificuldade",["Tranquila","Normal","Difícil"],Settings.difficulty,Settings.set_difficulty)
	var back := UI.button("Voltar",_close)
	vb.add_child(back)
	back.grab_focus()

func _close() -> void:
	if not is_queued_for_deletion():
		closed.emit()
		queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()

func _line(parent: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	var l := UI.label(text,23,UI.PALE)
	l.custom_minimum_size.x = 188
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(row)
	row.add_child(l)
	return row

func _slider(parent: Control, caption: String, value: float, change: Callable, lo:=0.0, hi:=1.0) -> void:
	var row := _line(parent,caption)
	var slide := HSlider.new()
	slide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slide.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slide.min_value = lo
	slide.max_value = hi
	slide.step = 0.05
	slide.value = value
	slide.add_theme_stylebox_override("slider",UI.box(Color("#2b4657"),Color.TRANSPARENT,3,0))
	slide.add_theme_stylebox_override("grabber_area",UI.box(UI.ICE,Color.TRANSPARENT,3,0))
	slide.add_theme_stylebox_override("grabber_area_highlight",UI.box(UI.SUN,Color.TRANSPARENT,3,0))
	row.add_child(slide)
	var meter := UI.label("%d%%"%roundi(value*100),22,UI.TEXT)
	meter.custom_minimum_size.x = 56
	meter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(meter)
	slide.value_changed.connect(func(v):
		meter.text = "%d%%"%roundi(v*100)
		change.call(v))

func _choices(parent: Control, caption: String, choices: Array, active: int, change: Callable) -> void:
	var row := _line(parent,caption)
	var group := ButtonGroup.new()
	for idx in range(choices.size()):
		var opt := UI.button(choices[idx],change.bind(idx),Vector2(85,34))
		_style_toggle(opt)
		opt.toggle_mode = true
		opt.button_group = group
		opt.set_pressed_no_signal(idx==active)
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(opt)

func _style_toggle(opt: Button) -> void:
	opt.add_theme_font_size_override("font_size",21)
	opt.add_theme_color_override("font_focus_color",UI.INK)
	opt.focus_entered.connect(func():
		opt.add_theme_color_override("font_focus_color",UI.INK if opt.button_pressed else UI.TEXT))
	opt.toggled.connect(func(on):
		opt.add_theme_color_override("font_focus_color",UI.INK if on else UI.TEXT))

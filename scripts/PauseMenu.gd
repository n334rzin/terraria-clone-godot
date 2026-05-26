## PauseMenu.gd
## ESC toggles a pause overlay (Resume / Save / Main menu). Pauses the scene
## tree; this layer keeps processing so its buttons stay responsive.

class_name PauseMenu
extends CanvasLayer

var _world : World
var _root  : Control
var _howto : Control   # on-demand "how to play" overlay (toggled by the button)


func setup(world: World) -> void:
	_world = world


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_toggle()
		get_viewport().set_input_as_handled()


func _toggle() -> void:
	var show := not _root.visible
	_root.visible = show
	get_tree().paused = show
	if show: Events.game_paused.emit()
	else:    Events.game_resumed.emit()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.6)
	_root.add_child(dim)

	# Framed panel centred on screen so the menu reads as a deliberate card.
	var frame := PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_CENTER)
	var fst := StyleBoxFlat.new()
	fst.bg_color = Color(0.07, 0.09, 0.15, 0.96)
	fst.set_corner_radius_all(14)
	fst.set_border_width_all(2)
	fst.border_color = Color(0.4, 0.6, 1.0, 0.5)
	fst.set_content_margin_all(24)
	fst.shadow_color = Color(0, 0, 0, 0.5)
	fst.shadow_size = 10
	frame.add_theme_stylebox_override("panel", fst)
	_root.add_child(frame)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(240, 0)
	box.add_theme_constant_override("separation", 12)
	frame.add_child(box)

	var title := Label.new()
	title.text = "PAUSADO"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("#ffe566"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	box.add_child(_button("Continuar", _on_resume))
	box.add_child(_button("Salvar Jogo", _on_save))
	box.add_child(_button("Como Jogar", _on_howto))
	box.add_child(_button("Opções", _on_options))
	box.add_child(_button("Menu Principal", _on_menu))

	var sep := Control.new(); sep.custom_minimum_size = Vector2(0, 8); box.add_child(sep)
	var ctrl := Label.new()
	ctrl.text = "[A/D] Mover   [Espaço] Pular   [Shift] Esquiva\n[Clique Esq.] Minerar/Atacar   [Clique Dir.] Colocar\n[E] Inventário   [Q] Usar   [F] Interagir (baú/cama)\n[↑/↓] Escada e nado   [M] Mapa   [G] Montaria   [Esc] Pausar"
	ctrl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ctrl.autowrap_mode = TextServer.AUTOWRAP_OFF
	ctrl.add_theme_font_size_override("font_size", 12)
	ctrl.add_theme_color_override("font_color", Color("#9fb3cc"))
	box.add_child(ctrl)


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, 44)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 17)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.10, 0.12, 0.20, 0.90)
	normal.set_corner_radius_all(6)
	normal.set_border_width_all(1)
	normal.border_color = Color(0.4, 0.6, 1.0, 0.4)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.18, 0.26, 0.46, 0.97)
	hover.set_border_width_all(2)
	hover.border_color = Color("#88bbff")
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", hover)
	b.pressed.connect(cb)
	return b


func _on_resume() -> void:
	_toggle()


func _on_save() -> void:
	if _world:
		_world.save_game()


func _on_options() -> void:
	add_child(OptionsPanel.new())


## Toggle the full "COMO JOGAR" card over the pause menu — reopens the first-run
## tutorial on demand (the same content, available any time from here).
func _on_howto() -> void:
	if _howto != null and is_instance_valid(_howto):
		_howto.queue_free()
		_howto = null
		return
	_howto = Control.new()
	_howto.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_howto)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.80)
	_howto.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_howto.add_child(center)
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.08, 0.14, 0.98)
	st.set_corner_radius_all(12)
	st.set_border_width_all(2)
	st.border_color = Color(0.4, 0.6, 1.0, 0.5)
	st.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", st)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	var t := Label.new()
	t.text = "COMO JOGAR"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 22)
	t.add_theme_color_override("font_color", Color("#ffe566"))
	vb.add_child(t)
	var body := Label.new()
	body.text = "[A/D] ou [←/→] Mover     [Espaço] Pular     [Shift] Esquiva\n[Clique Esq.] Minerar / Atacar     [Clique Dir.] Colocar\n[E] Inventário e Criação     [Q] Usar item     [F] Interagir (falar / baú / cama / coletor)\n[↑ / ↓] Subir escada e nadar (↑ sobe · ↓ desce)     [M] Mapa     [G] Montaria     [Esc] Pausar\n\nFOME & SEDE: coma para encher a fome; beba na água ou pelo cantil para a sede —\na vida só regenera com você alimentado. Quedas altas machucam; cuidado com jacarés na água.\nCAMA: define onde você renasce e dorme até o amanhecer. Coletor de chuva reabastece o cantil.\nAjuste a DIFICULDADE nas Opções. A montaria fica mais forte e bonita a cada nível.\n\nObjetivo: cave fundo rumo ao núcleo de Core-9, forje equipamento melhor,\nderrote os três chefes que guardam a descida e alcance o Elevador de Massa."
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", 13)
	body.add_theme_color_override("font_color", Color("#cfe0f0"))
	vb.add_child(body)
	var close := _button("Fechar", _on_howto)
	close.custom_minimum_size = Vector2(160, 38)
	vb.add_child(close)


func _on_menu() -> void:
	get_tree().paused = false
	Events.quit_to_menu.emit()

class_name PauseMenu
extends CanvasLayer

const UI := preload("res://scripts/FrontUI.gd")
var _world: World
var _root: Control
var _howto: Control
var _settings: CanvasLayer
var _resume: Button
var _status: Label
var _overview: Label
var _guide_button: Button
var _menu_prompt: Control

func setup(world: World) -> void:
	_world = world

func _ready() -> void:
	layer = 26
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.hide()
	var box := UI.centered(_root,350,10)
	box.add_child(UI.label("Pausa",42,UI.TEXT,true))
	_overview = UI.label("",22,UI.ICE,true)
	box.add_child(_overview)
	_resume = UI.button("Continuar",_toggle)
	box.add_child(_resume)
	box.add_child(UI.button("Salvar jogo",_on_save))
	_guide_button = UI.button("Como jogar",_on_howto)
	box.add_child(_guide_button)
	box.add_child(UI.button("Opções",_on_options))
	box.add_child(UI.button("Menu principal",_confirm_menu))
	_status = UI.label("",20,UI.SUN,true)
	box.add_child(_status)

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or is_instance_valid(_settings):
		return
	if is_instance_valid(_howto):
		_on_howto()
	elif is_instance_valid(_menu_prompt):
		_cancel_menu()
	elif _root.visible or (not get_tree().paused and not Events.is_modal_open() and not _world.get_player().is_dead):
		_toggle()
	else:
		return
	get_viewport().set_input_as_handled()

func _toggle() -> void:
	_root.visible = not _root.visible
	get_tree().paused = _root.visible
	if _root.visible:
		_status.text = "Esc   /   Retomar expedição"
		_overview.text = "%d min   /   %d blocos minerados" % [floori(Progression.elapsed/60.0),Progression.blocks_mined]
		_resume.grab_focus()
		Events.game_paused.emit()
	else:
		Events.game_resumed.emit()

func _on_save() -> void:
	_status.text = "Expedição salva" if _world.save_game() else "Falha ao salvar. Tente novamente."

func _on_options() -> void:
	if is_instance_valid(_settings):
		return
	_settings = OptionsPanel.new()
	_root.hide()
	_settings.closed.connect(func(): _root.show(); _resume.grab_focus())
	add_child(_settings)

func _on_howto() -> void:
	if is_instance_valid(_howto):
		_howto.queue_free()
		_howto = null
		_root.show()
		_guide_button.grab_focus()
		return
	_root.hide()
	_howto = Control.new()
	_howto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_howto)
	var vb := UI.centered(_howto,730,10)
	vb.add_child(UI.label("Como jogar",38,UI.TEXT,true))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",22)
	grid.add_theme_constant_override("v_separation",8)
	vb.add_child(grid)
	for pair in [
		["A / D","Mover"],["Espaço","Pular"],
		["Shift","Esquivar"],["Cima / baixo","Nadar ou subir"],
		["Botão esquerdo","Minerar ou atacar"],["Botão direito","Colocar bloco"],
		["E","Mochila e criação"],["Q","Usar item"],
		["F","Interagir"],["G","Montaria"],
		["M","Mapa"],["Esc","Pausar ou voltar"]]:
		grid.add_child(UI.label(pair[0],23,UI.ICE))
		var desc := UI.label(pair[1],23,UI.PALE)
		desc.custom_minimum_size.x = 200
		grid.add_child(desc)
	for p in [
		["Primeiros passos","Aproxime-se do guia e pressione F. Selecione a picareta com 1 e segure o botão esquerdo sobre a terra. Use o machado para cortar madeira."],
		["Sobrevivência","Coma para regenerar a vida e entre na água para beber. Reabasteça o cantil no coletor de chuva. Use uma cama para definir onde renascer."],
		["Rumo ao Núcleo","Siga as missões, melhore seu equipamento e procure os guardiões nas profundezas. A dificuldade pode ser alterada nas opções."]]:
		vb.add_child(UI.label(p[0],23,UI.SUN))
		var body := UI.label(p[1],22,UI.PALE)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(body)
	var close := UI.button("Voltar",_on_howto)
	vb.add_child(close)
	close.grab_focus()

func _confirm_menu() -> void:
	_root.hide()
	_menu_prompt = Control.new()
	_menu_prompt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_menu_prompt)
	var vb := UI.centered(_menu_prompt,420)
	vb.add_child(UI.label("Voltar ao menu?",32,UI.TEXT,true))
	var msg := UI.label("Salve para manter as últimas mudanças.",22,UI.PALE,true)
	vb.add_child(msg)
	var leave := UI.button("Salvar e sair",func():
		if _world.save_game():
			_on_menu()
		else:
			msg.text = "Não foi possível salvar a expedição.")
	vb.add_child(leave)
	vb.add_child(UI.button("Sair sem salvar",_on_menu))
	vb.add_child(UI.button("Cancelar",_cancel_menu))
	leave.grab_focus()

func _cancel_menu() -> void:
	_menu_prompt.queue_free()
	_menu_prompt = null
	_root.show()
	_resume.grab_focus()

func _on_menu() -> void:
	get_tree().paused = false
	Events.quit_to_menu.emit()

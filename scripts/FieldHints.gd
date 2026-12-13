## Compact, input-aware first-run hints. Never swallow a player input.
extends CanvasLayer

const UI := preload("res://scripts/FrontUI.gd")
const STEPS := [
	["A / D", "Ande até a colônia", ["move_left","move_right"]],
	["ESPAÇO", "Salte sobre os desníveis", ["jump"]],
	["F", "Converse com o guia quando estiver perto", ["interact"]],
	["BOTÃO ESQUERDO", "Segure para minerar um bloco", ["mine"]],
	["E", "Abra a mochila para fabricar itens", ["inventory"]],
	["ESC", "Consulte os controles em Como jogar", ["ui_cancel"]]
]
var _index := 0
var _age := -3.7
var _card: PanelContainer
var _key: Label
var _message: Label

func _ready() -> void:
	layer = 9
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.offset_top = 26
	_card.add_theme_stylebox_override("panel",UI.box(Color("#091828ec"),Color("#417080"),10,1))
	add_child(_card)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation",14)
	_card.add_child(h)
	_key = UI.label("",22,UI.SUN)
	_message = UI.label("",22,UI.TEXT)
	h.add_child(_key)
	h.add_child(_message)
	_card.modulate.a = 0

func _process(dt: float) -> void:
	if _index >= STEPS.size():
		queue_free()
		return
	var step: Array = STEPS[_index]
	_age += dt
	if _age<0:
		return
	_card.visible = not Events.is_modal_open() and not get_tree().has_group("bosses")
	if not _card.visible:
		_age -= dt
		return
	_key.text = step[0]
	_message.text = step[1]
	_card.modulate.a = clampf(minf(_age*4.5,(6.0-_age)*3.0),0,1)
	for action in step[2]:
		if Input.is_action_pressed(action) and _age>0.38:
			_age = maxf(5.72,_age)
	if _age>=6:
		_age = -0.16
		_index += 1

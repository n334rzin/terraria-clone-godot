## Main.gd
## Root scene script — orchestrates the whole game lifecycle:
##   Menu → World → Game Over → Menu (loop)
##
## This script builds everything in code so we only need one .tscn file
## (scenes/Main.tscn) as the Godot entry point.

extends Node

var _world    : World
var _menu     : MainMenu
var _gameover : GameOverUI


func _ready() -> void:
	_show_menu()


# ── Menu ──────────────────────────────────────────────────────────────────────

func _show_menu() -> void:
	_menu = MainMenu.new()
	_menu.start_requested.connect(_on_start_requested)
	_menu.continue_requested.connect(_on_continue_requested)
	add_child(_menu)
	if not Events.quit_to_menu.is_connected(_on_back_to_menu):
		Events.quit_to_menu.connect(_on_back_to_menu)


func _on_start_requested(seed_val: int) -> void:
	_menu = null   # already queue_free()d itself

	# World (owns its own HUD, inventory, drops)
	_world = World.new()
	add_child(_world)
	_world.start(seed_val)

	# Game over listener
	if not Events.game_over.is_connected(_on_game_over):
		Events.game_over.connect(_on_game_over)
	if not Events.game_won.is_connected(_on_game_won):
		Events.game_won.connect(_on_game_won)


func _on_continue_requested() -> void:
	_menu = null
	var data := SaveSystem.load_data()
	if data.is_empty():
		_show_menu()
		return
	_world = World.new()
	add_child(_world)
	_world.start(int(data.get("seed", 0)))
	_world.apply_save(data)
	if not Events.game_over.is_connected(_on_game_over):
		Events.game_over.connect(_on_game_over)


# ── Game Over ─────────────────────────────────────────────────────────────────

func _on_game_over() -> void:
	# Disconnect so it doesn't fire twice
	if Events.game_over.is_connected(_on_game_over):
		Events.game_over.disconnect(_on_game_over)

	_gameover = GameOverUI.new()
	_gameover.respawn_requested.connect(_on_respawn)
	_gameover.menu_requested.connect(_on_back_to_menu)
	add_child(_gameover)


func _on_respawn() -> void:
	if _gameover:
		_gameover.queue_free()
		_gameover = null
	if _world:
		_world.respawn_player()
	Events.game_over.connect(_on_game_over)


func _on_game_won() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.04, 0.12, 0.92)
	layer.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.position = Vector2(-200, -120)
	box.custom_minimum_size = Vector2(400, 0)
	box.add_theme_constant_override("separation", 16)
	layer.add_child(box)
	var title := Label.new()
	title.text = "VOCÊ VENCEU!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color("#ffee88"))
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Você purificou o Núcleo e salvou o mundo.\nTempo: %s  •  Mortes: %d" % [
		"%d:%02d" % [int(Progression.play_time) / 60, int(Progression.play_time) % 60],
		Progression.death_count]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color("#aaccdd"))
	box.add_child(sub)
	var btn := Button.new()
	btn.text = "MENU PRINCIPAL"
	btn.custom_minimum_size = Vector2(220, 48)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(func():
		layer.queue_free()
		_on_back_to_menu())
	box.add_child(btn)
	SaveSystem.delete()


func _on_back_to_menu() -> void:
	if _gameover:
		_gameover.queue_free()
		_gameover = null
	if _world:
		_world.queue_free()
		_world = null
	if Events.game_over.is_connected(_on_game_over):
		Events.game_over.disconnect(_on_game_over)
	if Events.game_won.is_connected(_on_game_won):
		Events.game_won.disconnect(_on_game_won)
	Progression.stop_run()
	_show_menu()

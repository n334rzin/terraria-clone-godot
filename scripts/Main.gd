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
	# Dev capture harness — lets the assistant SEE the game without a human:
	#   godot --path . --resolution 1280x720 -- shot <menu|world> [frames] [seed]
	# Renders for real (run WITHOUT --headless), waits for actual drawn frames,
	# saves user://shots/<scene>.png, then quits.
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0] == "shot":
		_run_capture(args)
		return
	if args.size() > 0 and args[0] == "play":
		_run_play(args)
		return
	if args.size() > 0 and args[0] == "qa":
		_run_qa(args)
		return
	if args.size() > 0 and args[0] == "gallery":
		_run_gallery(args)
		return
	_show_menu()


## Entity gallery — spawns one of every enemy on a flat lit platform so the
## assistant can review all creature art at once. Run WITHOUT --headless: -- gallery
func _run_gallery(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 777
	_on_start_requested(seed_v)
	Progression.play_time = 90.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var em = _world._enemies
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	await _settle(30)
	# Spawn one of each on the natural surface, spread out around the player.
	# (No carving — mass set_block floods block-break debris particles.)
	var kinds := ["slime", "zombie", "bat", "crystal_spider", "cyber_infiltrator",
		"fire_demon", "scrap_sentinel", "caster"]
	for i in range(kinds.size()):
		var bx := px - 14 + i * 4
		em._spawn(kinds[i], bx, gen.get_surface_row(bx) - 2)
	# Freeze creatures in place for a clean portrait (no charging the player).
	await _settle(10)
	for e in get_tree().get_nodes_in_group("enemies"):
		e.set_physics_process(false)
	if _world._camera:
		_world._camera.zoom = Vector2(1.7, 1.7)
	await _settle(30)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/gallery.png")
	print("GALLERY done abs=%s" % ProjectSettings.globalize_path(dir + "/gallery.png"))
	get_tree().quit()


## QA tour — teleports through every major state (surface day/night, cave,
## underworld, each boss) and saves a screenshot of each, so the assistant can
## survey the whole game for bugs/ugliness. Run WITHOUT --headless: -- qa [seed]
func _run_qa(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 777
	_on_start_requested(seed_v)
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var vp := get_viewport()
	var dir := "user://shots/qa"
	DirAccess.make_dir_recursive_absolute(dir)
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	player.hp = 100000   # survive contact damage during the tour

	Progression.play_time = 90.0
	await _settle(70); _qa_save(vp, dir, "01_surface_day")

	Progression.play_time = 0.0
	await _settle(50); _qa_save(vp, dir, "02_surface_night")

	Progression.play_time = 90.0
	await _tp_carve(player, cm, gen.get_surface_row(px) + 70, px)
	await _settle(55); player.hp = 100000; _qa_save(vp, dir, "03_cave")

	await _tp_carve(player, cm, int(WorldGenerator.WORLD_HEIGHT * 0.84), px)
	await _settle(55); player.hp = 100000; _qa_save(vp, dir, "04_underworld")

	player.global_position = Vector2(px * bs + 8, (gen.get_surface_row(px) - 3) * bs)
	await _settle(50)
	for bid in ["probe", "golem", "eye"]:
		for b in get_tree().get_nodes_in_group("bosses"):
			b.queue_free()
		await _settle(6)
		player.hp = 100000
		_world._enemies.spawn_boss(bid)
		await _settle(50)
		_qa_save(vp, dir, "05_boss_" + bid)

	print("QA done abs=%s" % ProjectSettings.globalize_path(dir))
	get_tree().quit()


func _settle(frames: int) -> void:
	for _i in range(frames):
		await RenderingServer.frame_post_draw


func _qa_save(vp: Viewport, dir: String, name: String) -> void:
	vp.get_texture().get_image().save_png("%s/%s.png" % [dir, name])


## Teleports the player to (px, by), then carves a small air pocket so the
## camera frames the surroundings instead of solid rock.
func _tp_carve(player, cm, by: int, px: int) -> void:
	var bs := Blocks.BLOCK_SIZE
	player.global_position = Vector2(px * bs + 8, by * bs)
	await _settle(22)   # let chunks generate around the new spot
	# Carve a tight pocket (just room to stand) so the surrounding stone walls
	# stay close and are lit by the carry-light — representative of real caving.
	for dy in range(-2, 2):
		for dx in range(-1, 2):
			cm.set_block(px + dx, by + dy, Blocks.AIR)
	player.global_position = Vector2(px * bs + 8, by * bs)
	player.velocity = Vector2.ZERO


## Auto-plays a short scripted demo (walk / jump / mine / sword swing) while
## saving a numbered frame sequence, so the assistant can "watch" the game in
## motion. Run WITHOUT --headless:  godot --path . -- play [seconds] [seed]
func _run_play(args: Array) -> void:
	var dur    : float = float(args[1]) if args.size() > 1 else 5.0
	var seed_v : int   = int(args[2]) if args.size() > 2 else 777
	_on_start_requested(seed_v)
	Progression.play_time = 90.0
	var player = _world.get_player()
	var inv = player.inventory
	if _world._camera:
		_world._camera.zoom = Vector2(3.6, 3.6)   # close-up so animations are legible
	var vp := get_viewport()
	var dir := "user://shots/play"
	DirAccess.make_dir_recursive_absolute(dir)
	# Aim the cursor just below-right of screen centre so mining hits a nearby block.
	Input.warp_mouse(vp.get_visible_rect().size * 0.5 + Vector2(20, 40))

	var start := Time.get_ticks_msec()
	var fi := 0
	var saved := 0
	while true:
		await RenderingServer.frame_post_draw
		var e := float(Time.get_ticks_msec() - start) / 1000.0
		if e >= dur:
			break
		_drive_demo(inv, e)
		fi += 1
		if fi % 12 == 0:
			vp.get_texture().get_image().save_png("%s/%02d.png" % [dir, saved])
			saved += 1
	for a in ["move_right", "mine", "jump"]:
		if Input.is_action_pressed(a):
			Input.action_release(a)
	print("PLAY done frames=%d saved=%d abs=%s" % [fi, saved, ProjectSettings.globalize_path(dir)])
	get_tree().quit()


func _drive_demo(inv, e: float) -> void:
	# Timeline: walk+mine → jump → sword swings → idle.
	if e < 2.0:
		inv.set_selected(0)              # pickaxe: walk right while mining
		_press("move_right"); _press("mine")
	elif e < 2.3:
		_release("mine"); _press("jump")
	elif e < 2.5:
		_release("jump")
	elif e < 4.2:
		_release("move_right"); inv.set_selected(2)   # sword: swing in place
		_press("mine")
	else:
		_release("mine")


func _press(a: String) -> void:
	if not Input.is_action_pressed(a):
		Input.action_press(a)


func _release(a: String) -> void:
	if Input.is_action_pressed(a):
		Input.action_release(a)


func _run_capture(args: Array) -> void:
	var scene  : String = args[1] if args.size() > 1 else "menu"
	var frames : int    = int(args[2]) if args.size() > 2 else 90
	var seed_v : int    = int(args[3]) if args.size() > 3 else 12345

	if scene == "world":
		_on_start_requested(seed_v)
		Progression.play_time = 90.0   # midday, so terrain colours are lit
	else:
		_show_menu()

	# Wait for genuinely rendered frames (this signal only fires when the GPU
	# actually draws — so if nothing renders, we hang and the launcher times out,
	# which itself tells us the environment can't render).
	for _i in range(frames):
		await RenderingServer.frame_post_draw

	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var img := get_viewport().get_texture().get_image()
	var path := dir + "/" + scene + ".png"
	var err := img.save_png(path)
	print("CAPTURE %s -> %s (err=%d) abs=%s" % [scene, path, err, ProjectSettings.globalize_path(path)])
	get_tree().quit()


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

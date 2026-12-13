## From the project root, after importing once:
## godot --headless --fixed-fps 60 --script res://scripts/TestMotion.gd
## No world scene or save writes. Terrain, inventory and input are temporary,
## confined to the test process. Run with the default 60 Hz physics tick.
extends SceneTree

var checks := 0
var failures := 0
var player
var cm
var blocks
var mined := []
var poses := {}
var floor_y := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _check(value: bool, what: String) -> void:
	checks += 1
	print("PASS " if value else "FAIL ", what)
	if not value:
		failures += 1


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame
		var clip = player._sprite.animation
		if not poses.has(clip):
			poses[clip] = {}
		poses[clip][player._sprite.frame] = true


func _solid(pos: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	var collider := CollisionShape2D.new()
	collider.shape = RectangleShape2D.new()
	collider.shape.size = size
	body.position = pos + size * 0.5
	body.add_child(collider)
	root.add_child(body)


# Populate just the few cells the real ChunkManager asks for during movement.
func _paint(x: int, y: int, block: int) -> void:
	var s: int = cm.CHUNK_SIZE
	var coord := Vector2i(floori(float(x) / s), floori(float(y) / s))
	if not cm._data.has(coord):
		var cells := PackedByteArray()
		cells.resize(s * s)
		cm._data[coord] = cells
	cm._data[coord][(y - coord.y * s) * s + x - coord.x * s] = block


func _fill(block: int) -> void:
	for x in range(4, 18):
		for y in range(8, 16):
			_paint(x, y, block)


func _run() -> void:
	# Deferred loads let the project's autoloads initialise before their users.
	# Fixed-step runs can finish before the dummy audio mixer has processed
	# the footsteps. Silence this test instance only, leaving settings intact.
	var audio := root.get_node("AudioManager")
	audio.set_process(false)
	audio._sfx.clear()
	for child in audio.get_children():
		if child is AudioStreamPlayer:
			child.stop()
	blocks = root.get_node("Blocks")
	var inv = load("res://scripts/Inventory.gd").new()
	var gen = load("res://scripts/WorldGenerator.gd").new(777)
	cm = load("res://scripts/ChunkManager.gd").new(gen)
	for x in 100:
		_paint(x, 16, blocks.STONE)
	_solid(Vector2(0, 256), Vector2(1600, 16))
	player = load("res://scripts/Player.gd").new()
	player.set_inventory(inv)
	player.set_chunk_manager(cm)
	player.set_equipment(load("res://scripts/Equipment.gd").new(inv))
	player.position = Vector2(120, 210)
	root.add_child(player)
	inv.add_item("pickaxe", 1)
	await _ticks(36)
	_check(player.is_on_floor() and player._sprite.animation == "idle", "standing at rest")
	floor_y = player.position.y
	await _locomotion()
	await _jump_and_dash()
	await _water_and_ladders()
	_mining()
	await _steps()
	print("MOTION: %s / %s" % [checks - failures, checks])
	player.queue_free()
	cm.free()
	await process_frame
	quit(1 if failures > 0 else 0)


func _locomotion() -> void:
	Input.action_press("move_right")
	await _ticks(34)
	_check(poses.get("walk", {}).size() == 8 and player.velocity.x > 150, "all eight stride phases")
	player._attack_t = player.SWING_DUR
	await _ticks(12)
	_check(poses.get("moving_attack", {}).size() >= 5, "feet keep moving during a swing")
	Input.action_release("move_right")
	await _ticks(8)
	Input.action_press("move_right")
	await _ticks(10)
	Input.action_release("move_right")
	Input.action_press("move_left")
	await _ticks(6)
	_check(poses.has("brake") and player.velocity.x < 0 and player._sprite.flip_h, "brake and turn")
	Input.action_release("move_left")
	await _ticks(10)
	_check(player._held.scale.x < 0.0 and player._held.visible, "mirrored tool")


func _jump_and_dash() -> void:
	Input.action_press("jump")
	await _ticks(27)
	_check(floor_y - player.position.y > 65 and player._sprite.animation == "jump", "full jump")
	Input.action_release("jump")
	await _ticks(34)
	_check(player.is_on_floor() and poses.get("landing", {}).size() == 2, "soft landing and recovery")
	Input.action_press("jump")
	await _ticks(1)
	Input.action_release("jump")
	await _ticks(10)
	_check(floor_y - player.position.y < 30 and floor_y - player.position.y > 11, "tap jump")
	await _ticks(30)

	# A quick press released just before the landing should give a short hop.
	player.respawn(Vector2(player.position.x, floor_y - 36.0))
	await _ticks(17)
	_check(not player.is_on_floor() and player._coyote_timer == 0.0, "outside coyote window")
	Input.action_press("jump")
	await _ticks(1)
	Input.action_release("jump")
	await _ticks(12)
	var height := floor_y - float(player.position.y)
	_check(height > 6 and height < 26, "buffered tap jump (%.2f px)" % height)
	await _ticks(32)

	player._facing = 1
	Input.action_press("dash")
	await _ticks(6)
	Input.action_release("dash")
	_check(player._sprite.animation == "dash" and player._echoes.size() > 1 and player._sprite.visible, "dash echoes")
	await _ticks(23)
	_check(player._echoes.is_empty(), "dash echoes expire")
	await _ticks(20)
	Input.action_press("dash")
	await _ticks(1)
	Input.action_release("dash")
	await _ticks(4)
	_check(player._dash_t > 0.0, "near-ready buffered dash")
	player.respawn(Vector2(128, 220))
	_check(player._echoes.is_empty() and player._dash_t == 0.0, "respawn clears trails")
	await _ticks(20)


func _water_and_ladders() -> void:
	_fill(blocks.WATER)
	Input.action_press("jump")
	await _ticks(35)
	var rising: bool = player.position.y < floor_y - 40 and player.velocity.y < -80
	_check(player._sprite.animation == "swim" and rising, "swim up from floor")
	Input.action_release("jump")
	Input.action_press("ui_down")
	await _ticks(24)
	_check(player.velocity.y > 70.0, "swim down")
	Input.action_release("ui_down")
	_fill(blocks.LADDER)
	Input.action_press("jump")
	await _ticks(27)
	_check(player.velocity.y < -80 and poses.get("climb", {}).size() == 4, "four climbing poses")
	Input.action_release("jump")
	await _ticks(4)
	_check(absf(player.velocity.y) < 0.1, "hang on ladder")
	_fill(blocks.AIR)


func _mining() -> void:
	root.get_node("Events").mining_progress.connect(func(target, frac): mined.append([target, frac]))
	player._emit_mining(Vector2i(3, 7), 0.996)
	player._emit_mining(Vector2i(4, 7), 0.997)
	player._emit_mining(Vector2i(4, 7), 1.0)
	player._emit_mining(Vector2i(4, 7), 1.0)
	_check(mined.size() == 3 and mined[2][1] == 1.0, "mining target and endpoint guard")


func _steps() -> void:
	for i in 10:
		var col := i + 13
		for j in range(i + 1):
			_paint(col, 15 - j, blocks.STONE)
		_solid(Vector2(col * 16, (15 - i) * 16), Vector2(16, (i + 1) * 16))
	player.respawn(Vector2(128, 225))
	await _ticks(18)
	Input.action_press("move_right")
	var min_y: float = player.position.y
	for i in 145:
		await physics_frame
		min_y = minf(min_y, player.position.y)
	Input.action_release("move_right")
	_check(min_y < floor_y - 155 and player.position.x > 380, "ten one-tile steps")
	# From the reverse direction the last pillar is too high to step onto.
	await _ticks(40)
	Input.action_press("move_left")
	await _ticks(75)
	Input.action_release("move_left")
	_check(player.position.x >= 367 and player.position.x < 369 and player.is_on_wall(), "tall wall blocks climb")

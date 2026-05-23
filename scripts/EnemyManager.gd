## EnemyManager.gd
## Spawns enemies just off-screen around the player and despawns far ones.
## Rules:
##   • Near the surface  → slimes, only at night.
##   • Underground       → bats, any time.
## Bosses (later sprint) will bypass these caps.

class_name EnemyManager
extends Node2D

const MAX_ENEMIES    := 4       # fewer at once — they should trickle in
const SPAWN_INTERVAL := 9.0      # slower cadence
const GRACE_PERIOD   := 32.0     # no spawns right after the world loads (calmer intro)
const DESPAWN_BLOCKS := 46       # despawn beyond this many blocks from player
const DAY_DURATION   := 180.0

var chunk_manager
var player
var generator : WorldGenerator
var drop_manager

var _timer : float = GRACE_PERIOD   # start with a grace period (no instant spawn)


func setup(cm, plyr, gen: WorldGenerator, dm) -> void:
	chunk_manager = cm
	player        = plyr
	generator     = gen
	drop_manager  = dm


func _process(dt: float) -> void:
	if player == null or player.is_dead:
		return
	_timer -= dt
	if _timer <= 0.0:
		_timer = SPAWN_INTERVAL
		_try_spawn()
	_despawn_far()


func _enemy_count() -> int:
	return get_tree().get_nodes_in_group("enemies").size()


func _is_night() -> bool:
	var t := fmod(Progression.play_time / DAY_DURATION, 1.0)
	var day_light := 0.5 - 0.5 * cos(t * TAU)
	return day_light < 0.35


func _try_spawn() -> void:
	# Hardmode allows a couple more enemies on screen at once for extra pressure.
	var cap := MAX_ENEMIES + (3 if Progression.hardmode else 0)
	if _enemy_count() >= cap:
		return

	var pbx := floori(player.global_position.x / Blocks.BLOCK_SIZE)
	var pby := floori(player.global_position.y / Blocks.BLOCK_SIZE)
	var dir := 1 if randf() < 0.5 else -1
	var bx  := pbx + dir * randi_range(20, 28)
	if bx < 2 or bx >= WorldGenerator.WORLD_WIDTH - 2:
		return

	var surf := generator.get_surface_row(bx)
	var below := pby - surf
	var underworld_row := int(WorldGenerator.WORLD_HEIGHT * 0.82)

	# --- ADDED: Bosses & Hardmode wave ---
	# In hardmode, surface roster gains tougher monsters (and they can appear by
	# day), and underground/cave pools mix in heavier variants. HP/damage scaling
	# itself lives in Enemy._configure (applied to every spawn).
	var hard := Progression.hardmode

	if below < 10:
		# Surface: night only, unless hardmode (then occasional daytime raids).
		if not _is_night() and not (hard and randf() < 0.5):
			return
		if chunk_manager.get_block(bx, surf - 1) == Blocks.AIR:
			var surf_pool: Array = ["slime", "zombie"]
			if hard:
				surf_pool = ["zombie", "crystal_spider", "cyber_infiltrator", "caster", "fire_demon"]
			_spawn(surf_pool[randi() % surf_pool.size()], bx, surf - 1)
	else:
		# Underground: find an air pocket near the player's depth
		var by := pby + randi_range(-4, 4)
		if chunk_manager.get_block(bx, by) != Blocks.AIR:
			return
		var kind: String
		if by >= underworld_row:
			kind = ["fire_demon", "scrap_sentinel"][randi() % 2]
		elif hard:
			# Cave pool in hardmode skews toward the dangerous variants.
			kind = ["crystal_spider", "cyber_infiltrator", "caster", "fire_demon", "scrap_sentinel"][randi() % 5]
		else:
			kind = ["bat", "crystal_spider", "cyber_infiltrator", "caster"][randi() % 4]
		_spawn(kind, bx, by)


func _spawn(kind: String, bx: int, by: int) -> void:
	var e := Enemy.new()
	var pos := Vector2(bx * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5,
					   by * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5)
	e.setup(self, kind, pos)
	add_child(e)


## Spawn a boss above the player (called by the summon item).
func spawn_boss(boss_id: String) -> void:
	var b := Boss.new()
	b.setup(self, boss_id, player.global_position + Vector2(0, -64))
	add_child(b)


func _despawn_far() -> void:
	var limit := DESPAWN_BLOCKS * Blocks.BLOCK_SIZE
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(player.global_position) > limit:
			e.queue_free()

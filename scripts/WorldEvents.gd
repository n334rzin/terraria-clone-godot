## WorldEvents.gd
## Dynamic events that keep the world alive:
##   • Night Horde  — chance to spawn a wave of enemies when night falls.
##   • Meteor Strike — periodically a meteor hits the surface near the player,
##     leaving a hellstone crater and dropping hellstone.

class_name WorldEvents
extends Node

const DAY_DURATION := 180.0
const METEOR_MIN := 100.0
const METEOR_MAX := 170.0

var chunk_manager
var player
var generator : WorldGenerator
var enemy_manager
var drop_manager

var _was_night : bool = false
var _meteor_t  : float = 0.0


func setup(cm, plyr, gen: WorldGenerator, em, dm) -> void:
	chunk_manager = cm
	player        = plyr
	generator     = gen
	enemy_manager = em
	drop_manager  = dm


func _ready() -> void:
	_meteor_t = randf_range(60.0, 120.0)


func _is_night() -> bool:
	var t := fmod(Progression.play_time / DAY_DURATION, 1.0)
	return (0.5 - 0.5 * cos(t * TAU)) < 0.30


func _process(dt: float) -> void:
	if player == null or player.is_dead:
		return
	var night := _is_night()
	if night and not _was_night:
		_try_horde()
	_was_night = night

	_meteor_t -= dt
	if _meteor_t <= 0.0:
		_meteor_t = randf_range(METEOR_MIN, METEOR_MAX)
		_strike_meteor()


func _try_horde() -> void:
	if randf() > 0.4:
		return
	Events.toast.emit("Algo se move na escuridão...", Color("#ff6688"))
	var pbx := floori(player.global_position.x / Blocks.BLOCK_SIZE)
	var count := randi_range(2, 3)
	for i in range(count):
		# Respect the global cap so hordes trickle in rather than swarm.
		if enemy_manager._enemy_count() >= EnemyManager.MAX_ENEMIES:
			return
		var bx := pbx + randi_range(-22, 22)
		var surf := generator.get_surface_row(bx)
		if chunk_manager.get_block(bx, surf - 1) == Blocks.AIR:
			enemy_manager._spawn(["slime", "zombie"][randi() % 2], bx, surf - 1)


func _strike_meteor() -> void:
	var pbx := floori(player.global_position.x / Blocks.BLOCK_SIZE)
	var bx := pbx + randi_range(-14, 14) * (1 if randf() < 0.5 else -1)
	bx = clampi(bx, 4, WorldGenerator.WORLD_WIDTH - 4)
	var surf := generator.get_surface_row(bx)

	# Carve/fill a small crater of hellstone
	for dy in range(-2, 3):
		for dx in range(-3, 4):
			if dx * dx + dy * dy <= 7:
				var by := surf + dy
				if dy < 0:
					chunk_manager.set_block(bx + dx, by, Blocks.AIR)
				else:
					chunk_manager.set_block(bx + dx, by, Blocks.HELLSTONE)

	var impact := Vector2(bx * Blocks.BLOCK_SIZE, surf * Blocks.BLOCK_SIZE)
	if drop_manager:
		drop_manager.spawn("hellstone", randi_range(2, 4), impact)
		drop_manager.spawn("ash", randi_range(1, 3), impact)
	Events.toast.emit("☄ Um meteoro caiu!", Color("#ffaa44"))
	Events.camera_shake.emit(9.0)

	# Hurt the player if caught in the blast
	if player.global_position.distance_to(impact) < 5 * Blocks.BLOCK_SIZE:
		player.take_damage(25)

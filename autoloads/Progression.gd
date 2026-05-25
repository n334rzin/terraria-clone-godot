## Progression.gd — Autoload singleton
## Tracks persistent game-session stats: play time, bosses, depth, etc.
## Renamed from "GameState" to avoid shadowing Godot's built-in enum.
extends Node

var play_time   : float = 0.0   # seconds elapsed in current run
var death_count : int   = 0
var boss_count  : int   = 0     # bosses defeated
var max_depth   : int   = 0     # deepest block row reached
var blocks_mined: int   = 0
var world_seed  : int   = 0
var reputation  : int   = 50    # 0–100, affects NPC prices
# --- ADDED: Bosses & Hardmode wave ---
# Set true (and persisted) once the endgame flesh-wall boss dies. Drives new
# ore generation, stronger enemy variants, and gates top-tier crafting.
var hardmode    : bool  = false

# Crafting stations the player has stood near at least once. Once unlocked, that station's
# recipes can be crafted from ANYWHERE (you don't have to run back to the furnace) — you
# just need to have discovered/built it once.
var unlocked_stations : Dictionary = {}

var _running := false


func unlock_station(name: String) -> void:
	if name != "" and not unlocked_stations.has(name):
		unlocked_stations[name] = true


func station_unlocked(name: String) -> bool:
	return unlocked_stations.has(name)


func start_run(seed: int) -> void:
	world_seed   = seed
	play_time    = 0.0
	death_count  = 0
	boss_count   = 0
	max_depth    = 0
	blocks_mined = 0
	reputation   = 50
	hardmode     = false
	unlocked_stations = {}
	_running     = true


## Called when the endgame flesh-wall boss dies. Idempotent; persists via saves.
func enter_hardmode() -> void:
	if hardmode:
		return
	hardmode = true
	Events.hardmode_started.emit()


func add_reputation(delta: int) -> void:
	reputation = clampi(reputation + delta, 0, 100)
	Events.reputation_changed.emit(reputation)


## Price multiplier based on reputation tier.
func price_multiplier() -> float:
	if reputation < 26:  return 1.5
	if reputation < 51:  return 1.0
	if reputation < 76:  return 0.9
	return 0.75


func stop_run() -> void:
	_running = false


func _process(delta: float) -> void:
	if _running:
		play_time += delta


func record_death() -> void:
	death_count += 1


func record_block_mined() -> void:
	blocks_mined += 1


func record_boss_killed() -> void:
	boss_count += 1


func update_depth(block_row: int) -> void:
	if block_row > max_depth:
		max_depth = block_row


## Returns a dict suitable for the game-over / stats screen.
func get_stats() -> Dictionary:
	return {
		"play_time":    play_time,
		"death_count":  death_count,
		"boss_count":   boss_count,
		"max_depth":    max_depth,
		"blocks_mined": blocks_mined,
	}

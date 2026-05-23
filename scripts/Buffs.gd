## Buffs.gd
## Timed buffs/debuffs on the player. Ticks each frame: regen heals, burn hurts,
## and movement/defense/mining multipliers are exposed for the stat system.

class_name Buffs
extends Node

# id → { duration, color, move, defense, mine, hp_per_sec }
const DEFS := {
	"regen":          { "duration": 10.0, "color": Color("#ff88aa"), "hp_per_sec":  4.0 },
	"alchemy_regen":  { "duration": 12.0, "color": Color("#ff88cc"), "hp_per_sec":  5.0 },
	"burn":           { "duration":  4.0, "color": Color("#ff5522"), "hp_per_sec": -3.0 },
	"slow":           { "duration":  3.0, "color": Color("#88ccff"), "move": 0.4 },
	"alchemy_swift":  { "duration": 20.0, "color": Color("#44ffcc"), "move": 1.30 },
	"alchemy_shield": { "duration": 30.0, "color": Color("#4488ff"), "defense": 8.0 },
	"mine_haste":     { "duration": 25.0, "color": Color("#aaff44"), "mine": 1.40 },
	# --- ADDED: Combat & Classes wave --- class/combat buffs.
	# ranged_mult / magic_mult scale the matching weapon damage; lifeforce raises max HP %.
	"archery":        { "duration": 40.0, "color": Color("#caff66"), "ranged_mult": 1.20 },
	"magic_power":    { "duration": 40.0, "color": Color("#aa66ff"), "magic_mult": 1.20 },
	"ironskin":       { "duration": 40.0, "color": Color("#cccccc"), "defense": 6.0 },
	"lifeforce":      { "duration": 60.0, "color": Color("#ff5577"), "maxhp_mult": 0.20 },
	# Cozy campfire aura — refreshed each frame while standing near a campfire.
	"cozy_fire":      { "duration":  2.0, "color": Color("#ff8844"), "hp_per_sec":  3.0 },
}

var _active : Dictionary = {}   # id → time_left
var _player
var _hp_accum : float = 0.0     # fractional HP carried between ticks


func setup(player) -> void:
	_player = player


func apply(id: String) -> void:
	if not DEFS.has(id):
		return
	_active[id] = float(DEFS[id]["duration"])
	_emit()


func has(id: String) -> bool:
	return _active.has(id)


func clear_all() -> void:
	_active.clear()
	_emit()


func _process(dt: float) -> void:
	if _active.is_empty():
		return

	# Net HP rate this frame (regen positive, burn negative), accumulated so
	# fractional per-frame amounts aren't lost to integer rounding.
	var net_rate := 0.0
	var expired := []
	for id in _active:
		_active[id] -= dt
		net_rate += float(DEFS[id].get("hp_per_sec", 0.0))
		if _active[id] <= 0.0:
			expired.append(id)

	if net_rate != 0.0 and _player and not _player.is_dead:
		_hp_accum += net_rate * dt
		if _hp_accum >= 1.0:
			_player.heal(int(_hp_accum))
			_hp_accum -= int(_hp_accum)
		elif _hp_accum <= -1.0:
			_player.take_damage_raw(int(-_hp_accum))
			_hp_accum -= int(_hp_accum)   # remove integer part (accum is negative)

	for id in expired:
		_active.erase(id)
	if expired.size() > 0 and _active.is_empty():
		_hp_accum = 0.0
	_emit()


# ── Stat contributions ────────────────────────────────────────────────────────

func move_mult() -> float:
	var m := 1.0
	for id in _active:
		m *= float(DEFS[id].get("move", 1.0))
	return m


func mine_mult() -> float:
	var m := 1.0
	for id in _active:
		m *= float(DEFS[id].get("mine", 1.0))
	return m


func defense_bonus() -> float:
	var d := 0.0
	for id in _active:
		d += float(DEFS[id].get("defense", 0.0))
	return d


# --- ADDED: Combat & Classes wave --- damage multipliers per attack class.
func ranged_mult() -> float:
	var m := 1.0
	for id in _active:
		m *= float(DEFS[id].get("ranged_mult", 1.0))
	return m


func magic_mult() -> float:
	var m := 1.0
	for id in _active:
		m *= float(DEFS[id].get("magic_mult", 1.0))
	return m


## Additive max-HP multiplier (e.g. 0.20 = +20%), summed across active buffs.
func maxhp_mult() -> float:
	var m := 0.0
	for id in _active:
		m += float(DEFS[id].get("maxhp_mult", 0.0))
	return m


func _emit() -> void:
	var list := []
	for id in _active:
		list.append({
			"id": id,
			"time_left": _active[id],
			"duration": float(DEFS[id]["duration"]),
			"color": DEFS[id].get("color", Color.WHITE),
		})
	Events.buffs_changed.emit(list)

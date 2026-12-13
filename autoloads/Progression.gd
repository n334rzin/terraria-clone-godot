## Progression.gd — Autoload singleton
## Tracks persistent game-session stats: play time, bosses, depth, etc.
## Renamed from "GameState" to avoid shadowing Godot's built-in enum.
extends Node

var elapsed := 0.0  # real play time, independent of daylight settings and sleep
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

# --- ADDED: Repeatable Bounties wave ---
# One active bounty per shop NPC type. Keyed by npc_type ("merchant", "engineer", …),
# each value is a small Dictionary describing the mission + the snapshot we measure
# progress against:
#   { "kind": "kill"|"collect"|"depth",
#     "target": String,   # enemy kind / item id (unused for depth)
#     "amount": int,      # N to kill/collect, OR meters for depth
#     "base": int,        # kill-count / depth-row baseline captured when the bounty rolled
#     "reward": int }     # coins paid on claim
# Persistence rides on NPCManager.get_state()/apply_state() (World.gd already saves that
# block), since World.gd — which owns the save file — must stay untouched.
var bounties : Dictionary = {}

# Lifetime kills attributed to bounty-eligible monster kinds (slimes/zombies/bats/etc.).
# A KILL bounty stores the count at roll time as its baseline, so progress = now - base.
# Filtering animals/passive kinds happens where we listen to Events.enemy_killed.
var _bounty_kills : Dictionary = {}   # enemy kind -> lifetime count (this run)

var _running := false


func unlock_station(name: String) -> void:
	if name != "" and not unlocked_stations.has(name):
		unlocked_stations[name] = true


func station_unlocked(name: String) -> bool:
	return unlocked_stations.has(name)


func start_run(seed: int) -> void:
	world_seed   = seed
	play_time    = 0.0
	elapsed = 0.0
	death_count  = 0
	boss_count   = 0
	max_depth    = 0
	blocks_mined = 0
	reputation   = 50
	hardmode     = false
	unlocked_stations = {}
	bounties     = {}
	_bounty_kills = {}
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
		# Divide by the day-length setting so a higher multiplier lengthens the whole
		# day/night cycle (and everything keyed on time-of-day) uniformly.
		elapsed += delta
		play_time += delta / maxf(1.0, Settings.day_length_mult)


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


# ══════════════════════════════════════════════════════════════════════════════
# Repeatable Bounties — small per-NPC missions that give the surface a reason to
# roam/fight/gather. Each shop NPC holds ONE active bounty (Progression.bounties).
# The NPC dialogue card (NPCUI) shows its text + progress, pays the reward when the
# goal is met, and rolls a NEW one. Three objective types: KILL / COLLECT / DEPTH.
# ══════════════════════════════════════════════════════════════════════════════

# Common monster kinds a KILL bounty may target (must match Enemy.gd `kind` values).
# Deliberately the easy, plentiful surface/shallow foes — NOT bosses, NOT animals
# ("sheep"/"bird" never reach record_bounty_kill, so they can't be picked or counted).
const BOUNTY_KILL_KINDS := ["slime", "zombie", "bat"]
# PT-BR plural label used in the mission text per kind.
const BOUNTY_KILL_LABEL := { "slime": "Slimes", "zombie": "Zumbis", "bat": "Morcegos" }
# Common gatherable items a COLLECT bounty may target (valid Items ids).
const BOUNTY_COLLECT_ITEMS := ["wood", "stone", "iron_ore"]

# Depth calibration — MIRRORS StoryManager so a "metros de profundidade" bounty reads
# in the same meters the story/HUD narrative uses (row→meters below surface).
const BOUNTY_SURFACE_ROW := 78
const BOUNTY_CORE_ROW := 511
const BOUNTY_CORE_DEPTH_METERS := 1500.0


## Lifetime → meters-below-surface, mirroring StoryManager._blocks_to_meters so the
## DEPTH bounty target/progress match the player's perceived depth.
func depth_meters(block_row: int) -> int:
	var below := maxf(0.0, float(block_row - BOUNTY_SURFACE_ROW))
	var span := maxf(1.0, float(BOUNTY_CORE_ROW - BOUNTY_SURFACE_ROW))
	return int((below / span) * BOUNTY_CORE_DEPTH_METERS)


## Fed by the NPCManager's Events.enemy_killed listener (which already excludes animals
## and bosses). Only bounty-eligible kinds are tallied, so the counter stays cheap.
func record_bounty_kill(kind: String) -> void:
	if kind in BOUNTY_KILL_KINDS:
		_bounty_kills[kind] = int(_bounty_kills.get(kind, 0)) + 1


func get_bounty(npc_type: String) -> Dictionary:
	return bounties.get(npc_type, {})


func has_bounty(npc_type: String) -> bool:
	return not get_bounty(npc_type).is_empty()


## Rolls a fresh random bounty for `npc_type`, snapshotting the baseline it measures
## against (current kill-count for KILL, current depth for DEPTH; COLLECT reads the
## live inventory so needs no baseline). Stored in `bounties` and returned.
func roll_bounty(npc_type: String) -> Dictionary:
	var pick : int = randi() % 3
	var b : Dictionary = {}
	if pick == 0:
		var kind : String = BOUNTY_KILL_KINDS[randi() % BOUNTY_KILL_KINDS.size()]
		var n : int = randi_range(5, 10)
		b = { "kind": "kill", "target": kind, "amount": n,
			  "base": int(_bounty_kills.get(kind, 0)),
			  "reward": 15 + n * 3 }
	elif pick == 1:
		var item : String = BOUNTY_COLLECT_ITEMS[randi() % BOUNTY_COLLECT_ITEMS.size()]
		var n2 : int = randi_range(10, 20)
		b = { "kind": "collect", "target": item, "amount": n2, "base": 0,
			  "reward": 12 + n2 }
	else:
		# Goal = current depth + a 30–80 m push, rounded to a tidy 10 m, so it's always
		# a fresh "go a bit deeper" ask rather than something already satisfied.
		var here : int = depth_meters(max_depth)
		var push : int = (randi_range(30, 80) / 10) * 10
		var goal : int = ((here + push) / 10) * 10
		b = { "kind": "depth", "target": "", "amount": goal, "base": here,
			  "reward": 25 + int((goal - here) / 4) }
	bounties[npc_type] = b
	return b


## Current progress for the active bounty as (current, target). (0,0) if none.
## `inv` is the player Inventory (only needed to count a COLLECT item); may be null.
func bounty_progress(npc_type: String, inv = null) -> Vector2i:
	var b := get_bounty(npc_type)
	if b.is_empty():
		return Vector2i.ZERO
	var amount : int = int(b.get("amount", 0))
	match String(b.get("kind", "")):
		"kill":
			var got : int = int(_bounty_kills.get(String(b["target"]), 0)) - int(b.get("base", 0))
			return Vector2i(clampi(got, 0, amount), amount)
		"collect":
			var have : int = 0
			if inv != null:
				have = inv.count_item(String(b["target"]))
			return Vector2i(mini(have, amount), amount)
		"depth":
			var now : int = depth_meters(max_depth)
			return Vector2i(clampi(now, 0, amount), amount)
	return Vector2i.ZERO


func bounty_met(npc_type: String, inv = null) -> bool:
	var b := get_bounty(npc_type)
	if b.is_empty():
		return false
	var p := bounty_progress(npc_type, inv)
	return p.x >= p.y and p.y > 0


## Human-readable PT-BR mission line, e.g. "Elimine 8 Zumbis" / "Reúna 15 Madeira" /
## "Alcance 120 m de profundidade". Empty string if there's no active bounty.
func bounty_text(npc_type: String) -> String:
	var b := get_bounty(npc_type)
	if b.is_empty():
		return ""
	var amount : int = int(b.get("amount", 0))
	match String(b.get("kind", "")):
		"kill":
			var label : String = BOUNTY_KILL_LABEL.get(String(b["target"]), String(b["target"]))
			return "Elimine %d %s" % [amount, label]
		"collect":
			return "Reúna %d %s" % [amount, Items.item_name(String(b["target"]))]
		"depth":
			return "Alcance %d m de profundidade" % amount
	return ""


## Short progress tag for the UI, e.g. "Zumbis: 3/8", "Madeira: 12/15", "90/120 m".
func bounty_progress_text(npc_type: String, inv = null) -> String:
	var b := get_bounty(npc_type)
	if b.is_empty():
		return ""
	var p := bounty_progress(npc_type, inv)
	match String(b.get("kind", "")):
		"kill":
			var label : String = BOUNTY_KILL_LABEL.get(String(b["target"]), String(b["target"]))
			return "%s: %d/%d" % [label, p.x, p.y]
		"collect":
			return "%s: %d/%d" % [Items.item_name(String(b["target"])), p.x, p.y]
		"depth":
			return "%d/%d m" % [p.x, p.y]
	return ""


func bounty_reward(npc_type: String) -> int:
	return int(get_bounty(npc_type).get("reward", 0))


## Pays out a COMPLETED bounty: clears it (so the UI rolls a fresh one), bumps
## reputation, and returns the coin reward to credit. Returns 0 if not claimable.
## Coins are added by the caller (it owns the player Inventory ref).
func claim_bounty(npc_type: String, inv = null) -> int:
	if not bounty_met(npc_type, inv):
		return 0
	var b := get_bounty(npc_type)
	var reward : int = bounty_reward(npc_type)
	# A COLLECT bounty is a DELIVERY: hand over the items on claim, so it rewards active
	# gathering instead of merely owning the materials (and can't be re-claimed off the
	# same stack, or the items both sold AND turned in for coins).
	if String(b.get("kind", "")) == "collect" and inv != null:
		inv.remove_item(String(b["target"]), int(b.get("amount", 0)))
	bounties.erase(npc_type)
	add_reputation(2)   # small standing bump, mirrors shop-transaction rep gains
	return reward


## Persistence helpers — bounty state piggybacks on NPCManager.get_state()/apply_state()
## (the only save block reachable without editing World.gd). Round-trips the active
## bounties + the kill tally so KILL/DEPTH baselines stay meaningful across a load.
func bounties_state() -> Dictionary:
	return { "bounties": bounties.duplicate(true), "kills": _bounty_kills.duplicate(true) }


func apply_bounties_state(data: Dictionary) -> void:
	if data.is_empty():
		return
	var b = data.get("bounties", {})
	if b is Dictionary:
		bounties = (b as Dictionary).duplicate(true)
	var k = data.get("kills", {})
	if k is Dictionary:
		_bounty_kills = {}
		for key in k:
			_bounty_kills[String(key)] = int(k[key])

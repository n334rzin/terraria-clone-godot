## EnemyManager.gd
## Spawns enemies just off-screen around the player and despawns far ones.
## Rules:
##   • Near the surface  → slimes, only at night.
##   • Underground       → bats, any time.
## Bosses (later sprint) will bypass these caps.

class_name EnemyManager
extends Node2D

const MAX_ENEMIES    := 4       # base surface cap at dusk — ramps up toward midnight
const SPAWN_INTERVAL := 9.0      # base cadence at dusk — shortens toward midnight
const GRACE_PERIOD   := 32.0     # no spawns right after the world loads (calmer intro)
const DESPAWN_BLOCKS := 46       # despawn beyond this many blocks from player

var chunk_manager
var player
var generator : WorldGenerator
var drop_manager

var _timer : float = GRACE_PERIOD   # start with a grace period (no instant spawn)

# Boss-gated vaults: worldgen emits Events.vault_guardian with each vault's floor
# centre; we wake its guardian construct(s) once the player gets close.
const VAULT_TRIGGER_BLOCKS := 7
var _pending_vaults : Array[Vector2i] = []
var _triggered_vaults : Dictionary = {}   # Vector2i → true (woken; never re-wakes)

# Adaptive music: report when a hostile is within this range of the player so the
# soundtrack can switch to a tense combat theme.
const DANGER_BLOCKS := 22
var _combat_active := false
var _was_night := false   # tracks the night→day edge so dawn cleanup runs once
var _corrupt_moon := false   # Lua Corrompida → bigger cap + faster spawns this night


func setup(cm, plyr, gen: WorldGenerator, dm) -> void:
	chunk_manager = cm
	player        = plyr
	generator     = gen
	drop_manager  = dm
	if not Events.vault_guardian.is_connected(_on_vault_guardian):
		Events.vault_guardian.connect(_on_vault_guardian)
	if not Events.corrupt_moon_changed.is_connected(_on_corrupt_moon):
		Events.corrupt_moon_changed.connect(_on_corrupt_moon)


func _on_corrupt_moon(active: bool) -> void:
	_corrupt_moon = active


func _process(dt: float) -> void:
	# is_instance_valid (not == null) so a FREED player reference can't slip through to
	# player.is_dead / the per-frame sub-calls (_check_vaults, _update_combat_state).
	if not is_instance_valid(player) or player.is_dead:
		return
	_timer -= dt
	if _timer <= 0.0:
		# Night ramps up GRADUALLY: at dusk spawns trickle (full interval), and the
		# deeper into the night it gets the faster they come — so darkness feels like
		# rising pressure instead of a flat switch flipping on.
		var np := _night_progress()
		_timer = SPAWN_INTERVAL * (1.0 - 0.6 * np)   # 9s at dusk → ~3.6s at midnight
		if _corrupt_moon:
			_timer *= 0.65                            # Lua Corrompida: they come faster
		# --- ADDED: difficulty spawn rate --- shorten the interval on Hard / lengthen on
		# Easy. enemy_spawn_mult() is 0.7/1.0/1.4 (Easy/Normal/Hard); dividing the interval
		# by it means Hard's 1.4 → ~0.71× the wait (faster) and Easy's 0.7 → ~1.43× (slower).
		# Guarded so a sibling not having shipped the method yet can't break spawning.
		if Settings.has_method("enemy_spawn_mult"):
			_timer /= maxf(Settings.enemy_spawn_mult(), 0.01)
		_try_spawn(np)
		# Daytime safety net: each tick, burn off any NON-daylight-safe monster that has
		# leaked onto the day surface (e.g. a cave flyer that wandered up, or one that
		# survived dawn just below the cleanup line). Dawn cleanup only runs on the edge;
		# this keeps the day surface clear continuously. (Skips hardmode, like dawn.)
		if not _is_night():
			_dawn_cleanup()
	_despawn_far()
	_check_vaults()
	_update_combat_state()
	# Surface monsters are nocturnal: at sunrise they burn away, leaving the day safe
	# to explore. Run once on the night→day edge (not every frame).
	var night := _is_night()
	if _was_night and not night:
		_dawn_cleanup()
	_was_night = night


## Clears near-surface enemies at sunrise (deep/cave dwellers stay). Hardmode keeps
## its daytime raiders. A small puff sells the "burning away in the light" beat.
func _dawn_cleanup() -> void:
	if Progression.hardmode:
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		if e.is_in_group("bosses"):
			continue                                   # a summoned boss must not burn away at sunrise
		if e.is_in_group("animals"):
			continue                                   # passive critters aren't nocturnal monsters
		if e.get("daylight_safe"):
			continue                                   # helmeted raiders / spiders survive the day
		var ebx := floori(e.global_position.x / Blocks.BLOCK_SIZE)
		var eby := floori(e.global_position.y / Blocks.BLOCK_SIZE)
		if eby - generator.get_surface_row(ebx) < 8:
			Events.hit_fx.emit(e.global_position, Color(1.0, 0.85, 0.5))
			e.queue_free()


func _enemy_count() -> int:
	# Passive animals share the "enemies" group (so the player's weapons hit them) but must
	# NOT count toward the monster spawn cap, or critters would suppress real spawns.
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.is_in_group("animals"):
			n += 1
	return n


func _is_night() -> bool:
	var t := fmod(Progression.play_time / Lighting.DAY_DURATION, 1.0)
	var day_light := 0.5 - 0.5 * cos(t * TAU)
	return day_light < 0.35


## 0 at dusk/dawn (day_light = 0.35), ramping to 1 at deepest midnight (day_light = 0).
## Drives both the spawn cadence and the on-screen cap so night builds progressively.
func _night_progress() -> float:
	var t := fmod(Progression.play_time / Lighting.DAY_DURATION, 1.0)
	var day_light := 0.5 - 0.5 * cos(t * TAU)
	return clampf((0.35 - day_light) / 0.35, 0.0, 1.0)


func _try_spawn(np: float = 0.0) -> void:
	# Surface cap grows with how deep into the night it is (4 at dusk → 8 at midnight);
	# hardmode adds a few more on top for extra pressure.
	var cap := MAX_ENEMIES + int(round(np * 4.0)) + (3 if Progression.hardmode else 0)
	if _corrupt_moon:
		cap += 5                                       # Lua Corrompida: a denser swarm
	# --- ADDED: difficulty spawn rate --- scale the on-screen cap by difficulty so Hard
	# allows a denser crowd and Easy a sparser one (0.7/1.0/1.4). maxi(.,1) keeps at least
	# one slot. Guarded in case a sibling hasn't shipped enemy_spawn_mult() yet.
	if Settings.has_method("enemy_spawn_mult"):
		cap = maxi(1, int(round(float(cap) * Settings.enemy_spawn_mult())))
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
		if chunk_manager.get_block(bx, surf - 1) != Blocks.AIR:
			return
		var surf_pool: Array
		if _is_night():
			# --- ADDED: biome-specific mobs --- the night roster depends on the BIOME of the
			# spawn column (bx, where the enemy will actually appear — not the player's column),
			# so each biome's surface feels distinct. Hardmode still overrides with the tougher
			# roster (kept untouched) so endgame pressure reads the same everywhere.
			surf_pool = _surface_pool_for_biome(bx)
			if hard:
				surf_pool = ["zombie", "crystal_spider", "cyber_infiltrator", "caster", "fire_demon"]
		else:
			# Daytime is no longer fully safe: rarer than night, and only daylight-hardy
			# threats roam — prowling spiders + helmeted (armored) raiders that don't burn.
			if randf() > 0.4:
				return
			surf_pool = ["crystal_spider", "armored_zombie"]
			if hard:
				surf_pool.append("cyber_infiltrator")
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
			kind = ["crystal_spider", "cyber_infiltrator", "caster", "fire_demon", "scrap_sentinel", "charger"][randi() % 6]
		else:
			kind = ["bat", "crystal_spider", "cyber_infiltrator", "caster", "charger"][randi() % 5]
		_spawn(kind, bx, by)


## --- ADDED: biome-specific mobs ---
## Per-biome night surface roster, keyed by the biome of the SPAWN column `bx` (so the
## set matches where the enemy actually appears). Every kind here is a real Enemy kind
## (Enemy._configure). Falls back to the basic forest/plains pool for any biome we don't
## map explicitly. Only consulted in normal mode — hardmode overrides with its own roster.
func _surface_pool_for_biome(bx: int) -> Array:
	if generator == null:
		return ["slime", "zombie"]
	var biome: int = generator.biome_at(bx)
	match biome:
		WorldGenerator.BIOME_DESERT:
			# Dry, machine-scarred waste: salvage constructs + raiders, no soft slimes.
			return ["scrap_sentinel", "charger", "cyber_infiltrator"]
		WorldGenerator.BIOME_SNOW:
			# Frozen tundra: a slow, heavy, trudging set (the slugglish kinds).
			return ["slime", "scrap_sentinel", "armored_zombie"]
		WorldGenerator.BIOME_JUNGLE:
			# Dense jungle: fast, aggressive ambushers (the high-speed kinds).
			return ["bat", "crystal_spider", "charger"]
		WorldGenerator.BIOME_CORRUPT, WorldGenerator.BIOME_ALIEN:
			# Core-9 corruption / alien scar: the eerie crystal-infected set.
			return ["crystal_spider", "caster", "cyber_infiltrator"]
		_:  # FOREST / PLAINS / anything unmapped → the classic basic pool.
			return ["slime", "zombie", "bat"]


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
	if player == null or not is_instance_valid(player):
		return
	var limit := DESPAWN_BLOCKS * Blocks.BLOCK_SIZE
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.global_position.distance_to(player.global_position) > limit:
			e.queue_free()


# ── Boss-gated vault guardians ────────────────────────────────────────────────

func _on_vault_guardian(pos: Vector2i) -> void:
	if _triggered_vaults.has(pos) or pos in _pending_vaults:
		return
	_pending_vaults.append(pos)


## Wakes a vault's guardian construct(s) once the player enters its chamber.
func _check_vaults() -> void:
	if _pending_vaults.is_empty():
		return
	var pbx := floori(player.global_position.x / Blocks.BLOCK_SIZE)
	var pby := floori(player.global_position.y / Blocks.BLOCK_SIZE)
	for i: int in range(_pending_vaults.size() - 1, -1, -1):
		var v: Vector2i = _pending_vaults[i]
		if absi(v.x - pbx) <= VAULT_TRIGGER_BLOCKS and absi(v.y - pby) <= VAULT_TRIGGER_BLOCKS:
			_pending_vaults.remove_at(i)
			_triggered_vaults[v] = true
			_wake_guardians(v)


## Spawns the guardian constructs flanking the hoard and announces them.
func _wake_guardians(v: Vector2i) -> void:
	_spawn("scrap_sentinel", v.x - 3, v.y)
	_spawn("scrap_sentinel", v.x + 3, v.y)
	Events.toast.emit("Os guardiões do cofre despertam!", Color(1.0, 0.5, 0.3))


## Reports to the music system whether a hostile is close enough to count as "in
## combat", so the soundtrack tenses up (and relaxes once they're gone or dead).
func _update_combat_state() -> void:
	# distance_squared avoids a sqrt per enemy every frame (this runs each _process).
	var limit_sq := float(DANGER_BLOCKS * Blocks.BLOCK_SIZE)
	limit_sq *= limit_sq
	var danger := false
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		# In range AND actually visible: a hostile lurking behind a wall shouldn't trip the
		# combat soundtrack. The range check runs first (cheap) so the LOS raycast only fires
		# for the few enemies already close. Passive critters share the group but never count.
		if e.is_in_group("animals"):
			continue
		if e.global_position.distance_squared_to(player.global_position) > limit_sq:
			continue
		if not _has_los_to(e.global_position):
			continue
		danger = true
		break
	if danger != _combat_active:
		_combat_active = danger
		Events.combat_state_changed.emit(danger)


## True if no solid block sits between the player's centre and `target` (a world-pixel
## position). Mirrors Enemy._has_los_to_player: steps the segment in ~half-block strides and
## samples the chunk manager; the first solid interior cell blocks sight. No chunk manager →
## treat as visible (never worse than the old proximity-only check). Used so the combat-music
## proximity (and any future LOS need here) ignores hostiles hiding behind terrain.
func _has_los_to(target: Vector2) -> bool:
	if chunk_manager == null or not is_instance_valid(player):
		return true
	var from: Vector2 = player.global_position
	var seg: Vector2 = target - from
	var dist: float = seg.length()
	var step: float = Blocks.BLOCK_SIZE * 0.5
	if dist <= step:
		return true
	var steps: int = int(ceil(dist / step))
	var inv: float = 1.0 / float(steps)
	for i: int in range(1, steps):
		var p: Vector2 = from + seg * (float(i) * inv)
		var b: int = chunk_manager.get_block(
			floori(p.x / Blocks.BLOCK_SIZE),
			floori(p.y / Blocks.BLOCK_SIZE))
		if Blocks.is_solid(b):
			return false
	return true

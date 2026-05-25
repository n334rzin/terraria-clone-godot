## WorldEvents.gd
## Dynamic events that keep the world alive:
##   • Night Horde  — chance to spawn a wave of enemies when night falls.
##   • Meteor Strike — periodically a meteor hits the surface near the player,
##     leaving a hellstone crater and dropping hellstone.

class_name WorldEvents
extends Node

# Share the SINGLE day-length clock with the visuals + enemy spawns; a separate
# local value here made night events fire on a different cycle than the visible
# day/night (it could be visually noon while a night horde triggered).
const DAY_DURATION := Lighting.DAY_DURATION
const METEOR_MIN := 600.0
const METEOR_MAX := 1200.0

var chunk_manager
var player
var generator : WorldGenerator
var enemy_manager
var drop_manager

var _was_night : bool = false
var _meteor_t  : float = 0.0

# --- ADDED: progression --- Fallen Stars rain a few times each night.
const STAR_MIN_INTERVAL := 9.0
const STAR_MAX_INTERVAL := 16.0
const STARS_PER_NIGHT    := 5
var _star_t      : float = 0.0
var _stars_left  : int = 0

# --- ADDED: weather --- occasional surface rain. Clear spells are long, rain spells
# shorter, so rain is an atmospheric punctuation rather than a constant. FX layers
# (AmbientFX particles + ScreenFX overcast dim) react to Events.weather_changed.
const WEATHER_CLEAR_MIN := 150.0
const WEATHER_CLEAR_MAX := 300.0
const WEATHER_RAIN_MIN  := 45.0
const WEATHER_RAIN_MAX  := 95.0
var _raining   : bool = false
var _weather_t : float = 0.0
var _lightning_t : float = 0.0

# --- ADDED: Lua Corrompida --- a rare blood-moon night (gated behind the 1st boss):
# the moon turns red (Sky) and surface monsters come harder + faster (EnemyManager).
const CORRUPT_MOON_CHANCE := 0.14
var _corrupt_moon : bool = false

# --- ADDED: biome weather --- surface weather tied to the player's biome: a sandstorm
# in the desert, a blizzard in the snow. Mirrors the rain timer/state structure but is
# gated by biome + surface presence. We periodically roll a chance to begin a storm,
# run it for a spell, then clear. Atmosphere-first: the FX layers carry the weight; the
# gameplay effect is a gentle, subtle periodic nudge (see _biome_weather_tick).
const BIOME_WX_CHECK     := 18.0    # seconds between "should a storm start?" rolls
const BIOME_WX_CHANCE    := 0.32    # chance per check when eligible (on-surface biome)
const BIOME_WX_DUR_MIN   := 30.0    # a storm runs ~30–60s, then clears
const BIOME_WX_DUR_MAX   := 60.0
const BIOME_WX_TICK      := 2.5     # cadence of the gentle gameplay nudge while active
var _biome_wx       : String = ""   # "" / "sandstorm" / "blizzard"
var _biome_wx_check : float = 0.0   # countdown to the next start-roll
var _biome_wx_left  : float = 0.0   # remaining duration of the active storm
var _biome_wx_tick  : float = 0.0   # countdown to the next gentle gameplay nudge
var _biome_wx_forced : bool = false # set when force_biome_weather started it; exempts the
									 # storm from the biome/surface auto-clear (for testing)


func setup(cm, plyr, gen: WorldGenerator, em, dm) -> void:
	chunk_manager = cm
	player        = plyr
	generator     = gen
	enemy_manager = em
	drop_manager  = dm


func _ready() -> void:
	_meteor_t = randf_range(480.0, 720.0)
	_weather_t = randf_range(WEATHER_CLEAR_MIN, WEATHER_CLEAR_MAX)   # start clear; first rain later
	_biome_wx_check = randf_range(BIOME_WX_CHECK, BIOME_WX_CHECK * 2.0)   # first biome-weather roll later


func _is_night() -> bool:
	var t := fmod(Progression.play_time / DAY_DURATION, 1.0)
	return (0.5 - 0.5 * cos(t * TAU)) < 0.30


func _process(dt: float) -> void:
	if player == null or player.is_dead:
		return
	var night := _is_night()
	if night and not _was_night:
		_try_horde()
		# --- ADDED: progression --- arm this night's batch of Fallen Stars.
		_stars_left = STARS_PER_NIGHT
		_star_t = randf_range(STAR_MIN_INTERVAL, STAR_MAX_INTERVAL)
		_maybe_corrupt_moon()
	elif not night and _was_night and _corrupt_moon:
		_set_corrupt_moon(false)            # the corrupted night ends at dawn
	_was_night = night

	# --- ADDED: progression --- drip Fallen Stars onto the surface near the player.
	if night and _stars_left > 0:
		_star_t -= dt
		if _star_t <= 0.0:
			_star_t = randf_range(STAR_MIN_INTERVAL, STAR_MAX_INTERVAL)
			_stars_left -= 1
			_spawn_fallen_star()

	_meteor_t -= dt
	if _meteor_t <= 0.0:
		_meteor_t = randf_range(METEOR_MIN, METEOR_MAX)
		_strike_meteor()

	# --- ADDED: weather --- flip rain on/off; the FX layers react to the signal.
	_weather_t -= dt
	if _weather_t <= 0.0:
		_raining = not _raining
		_weather_t = randf_range(WEATHER_RAIN_MIN, WEATHER_RAIN_MAX) if _raining else randf_range(WEATHER_CLEAR_MIN, WEATHER_CLEAR_MAX)
		if _raining:
			_lightning_t = randf_range(3.0, 8.0)
		Events.weather_changed.emit(_raining)
		Events.toast.emit("Começou a chover." if _raining else "A chuva passou.", Color("#9fc0e0"))
	# Lightning punctuates a storm: a bright flash (ScreenFX) + a thunder shake. Only
	# while the player is near the surface — otherwise they'd feel a thunder shake with
	# no visible flash deep underground (ScreenFX gates the flash to the surface).
	if _raining:
		_lightning_t -= dt
		if _lightning_t <= 0.0:
			_lightning_t = randf_range(5.0, 13.0)
			var lpbx := floori(player.global_position.x / Blocks.BLOCK_SIZE)
			if floori(player.global_position.y / Blocks.BLOCK_SIZE) - generator.get_surface_row(lpbx) < 12:
				Events.lightning.emit()
				Events.camera_shake.emit(2.5)

	# --- ADDED: biome weather --- drive the sandstorm/blizzard state machine.
	_update_biome_weather(dt)


# --- ADDED: biome weather ---
## True when the player is at/near the surface (not deep underground), so biome
## weather only kicks in where it can actually be seen (it's a sky/surface event).
func _on_surface() -> bool:
	var pbx := floori(player.global_position.x / Blocks.BLOCK_SIZE)
	var pby := floori(player.global_position.y / Blocks.BLOCK_SIZE)
	return pby - generator.get_surface_row(pbx) < 8


## Maps the player's current biome to the storm kind it produces ("" if neither).
func _biome_weather_kind() -> String:
	var pbx := floori(player.global_position.x / Blocks.BLOCK_SIZE)
	var biome := generator.biome_at(pbx)
	if biome == WorldGenerator.BIOME_DESERT:
		return "sandstorm"
	if biome == WorldGenerator.BIOME_SNOW:
		return "blizzard"
	return ""


## Sandstorm/blizzard state machine. While clear, periodically roll to start a storm
## (only when the player is on the surface in a desert/snow biome). While active, run
## the duration down, apply a gentle gameplay nudge, and end the storm if the player
## leaves the surface or the timer expires.
func _update_biome_weather(dt: float) -> void:
	if _biome_wx != "":
		_biome_wx_left -= dt
		# A subtle gameplay nudge so the storm is felt, not just seen. Kept tiny on
		# purpose (atmosphere first): a sliver of damage only while truly exposed.
		_biome_wx_tick -= dt
		if _biome_wx_tick <= 0.0:
			_biome_wx_tick = BIOME_WX_TICK
			_biome_weather_nudge()
		# End when the spell runs out. A naturally-started storm also ends if the player
		# descends or walks out of its biome; a force-triggered one (test/harness) ignores
		# those so the forced visuals persist for capture, clearing only on its timer.
		var ended := _biome_wx_left <= 0.0
		if not _biome_wx_forced and (not _on_surface() or _biome_weather_kind() != _biome_wx):
			ended = true
		if ended:
			_set_biome_weather("")
		return

	# Clear: count down to the next start-roll, then maybe begin a storm.
	_biome_wx_check -= dt
	if _biome_wx_check <= 0.0:
		_biome_wx_check = randf_range(BIOME_WX_CHECK, BIOME_WX_CHECK * 2.0)
		if _on_surface() and randf() < BIOME_WX_CHANCE:
			var kind := _biome_weather_kind()
			if kind != "":
				_set_biome_weather(kind)


## Apply/clear a biome-weather state: update the flag, arm timers on start, emit the
## signal so the FX layers react, and toast the player (PT-BR). Mirrors _set_corrupt_moon.
func _set_biome_weather(kind: String) -> void:
	if kind == _biome_wx:
		return
	_biome_wx = kind
	if kind != "":
		_biome_wx_left = randf_range(BIOME_WX_DUR_MIN, BIOME_WX_DUR_MAX)
		_biome_wx_tick = BIOME_WX_TICK
	else:
		_biome_wx_forced = false   # cleared → forget the forced exemption
	Events.biome_weather_changed.emit(kind)
	if kind == "sandstorm":
		Events.toast.emit("Uma tempestade de areia se ergue.", Color("#e0c089"))
	elif kind == "blizzard":
		Events.toast.emit("Uma nevasca cai sobre a tundra.", Color("#cfe4ff"))
	else:
		Events.toast.emit("O céu se acalma.", Color("#cfd6e0"))


## A gentle, optional gameplay effect while a storm rages — a tiny chip of damage only
## while the player is exposed on the surface. Deliberately subtle so the weather reads
## as atmosphere, not a hazard. Guarded so it never fires underground.
func _biome_weather_nudge() -> void:
	if not _on_surface() or player.is_dead:
		return
	player.take_damage(1)


## PUBLIC: force a biome-weather state for testing/harness capture. Pass "sandstorm",
## "blizzard", or "" to clear. Bypasses the biome/surface gate so the visuals can be
## triggered on demand; the normal timer-driven path still clears it when conditions end.
func force_biome_weather(kind: String) -> void:
	_biome_wx_forced = kind != ""
	_set_biome_weather(kind)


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


# --- ADDED: Lua Corrompida ---
## Rolls (once per night) for a Corrupted Moon. Gated behind the first boss so it's a
## mid-game+ surprise rather than something a fresh player hits on night one.
func _maybe_corrupt_moon() -> void:
	if _corrupt_moon or Progression.boss_count < 1:
		return
	if randf() < CORRUPT_MOON_CHANCE:
		_set_corrupt_moon(true)


func _set_corrupt_moon(on: bool) -> void:
	_corrupt_moon = on
	Events.corrupt_moon_changed.emit(on)
	if on:
		Events.toast.emit("A Lua Corrompida se ergue — a noite será longa.", Color("#ff5566"))
	else:
		Events.toast.emit("A Lua Corrompida se põe.", Color("#ff9090"))


# --- ADDED: progression ---
## Drops a Fallen Star from the sky onto the surface near the player at night.
## Uses the existing DropManager (gravity + block collision land it on the floor).
func _spawn_fallen_star() -> void:
	if drop_manager == null:
		return
	var pbx := floori(player.global_position.x / Blocks.BLOCK_SIZE)
	var bx := clampi(pbx + randi_range(-18, 18), 2, WorldGenerator.WORLD_WIDTH - 2)
	var surf := generator.get_surface_row(bx)
	# Spawn well above the surface so it visibly streaks down before landing.
	var spawn_y := (surf - 10) * Blocks.BLOCK_SIZE
	var pos := Vector2(bx * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5, spawn_y)
	drop_manager.spawn("fallen_star", 1, pos)
	Events.toast.emit("✦ Uma estrela cadente caiu!", Color("#fff2a0"))


func _strike_meteor() -> void:
	var pbx := floori(player.global_position.x / Blocks.BLOCK_SIZE)
	# Land closer to the player (less scatter across the map) than the old ±14.
	var bx := clampi(pbx + randi_range(-9, 9), 4, WorldGenerator.WORLD_WIDTH - 4)
	var surf := generator.get_surface_row(bx)

	# In the cold tundra the meteor freezes to OBSIDIAN instead of hot hellstone.
	var fill := Blocks.OBSIDIAN if generator.biome_at(bx) == WorldGenerator.BIOME_SNOW else Blocks.HELLSTONE
	# Carve/fill a small crater — but DON'T punch through built blocks (a house/structure
	# the player or village made); the meteor respects walls instead of vaporising homes.
	# Also skip ANY cell the player edited (see _is_player_modified) so a fort built from
	# NATURAL blocks they mined (stone/dirt/sand/wood) is protected too, not only crafted ones.
	for dy in range(-2, 3):
		for dx in range(-3, 4):
			if dx * dx + dy * dy <= 7:
				var by := surf + dy
				if _is_built(chunk_manager.get_block(bx + dx, by)) or _is_player_modified(bx + dx, by):
					continue
				if dy < 0:
					chunk_manager.set_block(bx + dx, by, Blocks.AIR)
				else:
					chunk_manager.set_block(bx + dx, by, fill)

	var impact := Vector2(bx * Blocks.BLOCK_SIZE, surf * Blocks.BLOCK_SIZE)
	if drop_manager:
		drop_manager.spawn("hellstone", randi_range(2, 4), impact)
		drop_manager.spawn("ash", randi_range(1, 3), impact)
	Events.toast.emit("☄ Um meteoro caiu!", Color("#ffaa44"))
	Events.camera_shake.emit(9.0)

	# Hurt the player if caught in the blast
	if player.global_position.distance_to(impact) < 5 * Blocks.BLOCK_SIZE:
		player.take_damage(25)


## Built/structure blocks the meteor must not vaporise (houses, village, player builds).
const _BUILT := [Blocks.PLANK, Blocks.WINDOW, Blocks.ROOF, Blocks.DOOR_CLOSED, Blocks.DOOR_OPEN,
	Blocks.CHEST, Blocks.WORKBENCH, Blocks.FURNACE, Blocks.ANVIL, Blocks.ALCHEMY_TABLE,
	Blocks.METAL_HULL, Blocks.WOOD, Blocks.TORCH_BLOCK,
	# structure shells/décor too, so a meteor can't punch through a surface ship/temple/lab
	Blocks.OBSIDIAN, Blocks.SILICON_STONE, Blocks.FLESH_STONE, Blocks.GLOW_CRYSTAL,
	Blocks.DATA_TERMINAL, Blocks.RAIL, Blocks.MINECART, Blocks.FOSSIL]
func _is_built(id: int) -> bool:
	return id in _BUILT


## True if the player has edited this world cell (placed or mined). Backed by
## ChunkManager.changes — the per-cell edit log keyed by Vector2i(bx,by) that
## set_block/set_block_silent write and the save system persists. This protects
## player builds made from NATURAL blocks (a stone/dirt/wood fort) from the meteor
## crater, without protecting untouched natural terrain. Guarded so a missing/odd
## chunk_manager can't crash the strike.
func _is_player_modified(bx: int, by: int) -> bool:
	if chunk_manager == null:
		return false
	var edits = chunk_manager.changes
	if edits == null:
		return false
	return edits.has(Vector2i(bx, by))

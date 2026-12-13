## Settings.gd — Autoload singleton
## Player options (audio volumes + fullscreen), persisted to user://settings.json.
## Creates the "Music" and "SFX" audio buses at startup so AudioManager can route
## music and effects independently. Must load BEFORE AudioManager (autoload order).
extends Node

const PATH := "user://settings.json"

var master_vol : float = 1.0   # 0..1 linear
var music_vol  : float = 0.8
var sfx_vol    : float = 1.0
var fullscreen : bool  = false
var camera_zoom := 1.65
var shake_amount := 0.65

func set_zoom(v: float) -> void:
	camera_zoom = clampf(v,1.4,2.4)
	_save()

func set_shake(v: float) -> void:
	shake_amount = clampf(v,0,1)
	_save()


# Graphics quality preset. The renderers (Lighting glow, AmbientFX particles,
# ScreenFX shaders) read quality_params() and re-apply on graphics_quality_changed.
const QUALITY_TIERS := ["low", "medium", "high", "extreme"]
var graphics_quality : String = "high"
signal graphics_quality_changed(quality: String)
# --- ADDED: pacing --- multiplier on the day/night cycle length (1 = default 420s; 2 =
# twice as long). Progression divides play_time's advance by this, so the whole cycle +
# everything keyed on time-of-day slows uniformly. 1.0..3.0.
var day_length_mult : float = 1.0

# --- ADDED: difficulty --- 0=Tranquilo (easy), 1=Normal, 2=Difícil (hard). Scales how
# much damage the PLAYER takes (dmg_taken_mult) and enemy spawn frequency
# (enemy_spawn_mult); other systems read those multipliers. Persisted across runs.
var difficulty : int = 1

# Set once the player beats the game; unlocks the seed picker in the main menu
# (new games are random until then). Persisted across runs.
var game_beaten : bool = false

# Set after the "how to play" card is shown once, so it never auto-pops again
# (controls live in the pause menu afterward). Persisted across runs.
var seen_intro : bool = false


func _ready() -> void:
	_ensure_buses()
	_load()
	_apply()


func _ensure_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


# ── Public setters (called by the options UI) ─────────────────────────────────

func set_master(v: float) -> void:    master_vol = clampf(v, 0.0, 1.0); _apply(); _save()
func set_music(v: float) -> void:     music_vol  = clampf(v, 0.0, 1.0); _apply(); _save()
func set_sfx(v: float) -> void:       sfx_vol    = clampf(v, 0.0, 1.0); _apply(); _save()
func set_fullscreen(on: bool) -> void: fullscreen = on; _apply(); _save()

func set_game_beaten(on: bool) -> void:
	if game_beaten == on:
		return
	game_beaten = on
	_save()

func set_seen_intro(on: bool) -> void:
	if seen_intro == on:
		return
	seen_intro = on
	_save()

func set_day_length_mult(v: float) -> void:
	day_length_mult = clampf(v, 1.0, 3.0)
	_save()


func set_difficulty(d: int) -> void:
	difficulty = clampi(d, 0, 2)
	_save()


## How much damage the PLAYER takes, scaled by difficulty (read by the Player).
func dmg_taken_mult() -> float:
	match difficulty:
		0:  return 0.6
		2:  return 1.6
		_:  return 1.0


## Enemy spawn frequency, scaled by difficulty (read by the EnemyManager).
func enemy_spawn_mult() -> float:
	match difficulty:
		0:  return 0.7
		2:  return 1.4
		_:  return 1.0


func difficulty_name() -> String:
	match difficulty:
		0:  return "Tranquilo"
		2:  return "Difícil"
		_:  return "Normal"


func set_graphics_quality(q: String) -> void:
	if not QUALITY_TIERS.has(q):
		q = "high"
	graphics_quality = q
	_save()
	graphics_quality_changed.emit(q)

## Per-tier render knobs. Keep "light but very pretty": low kills the expensive
## glow + heavy shaders + particles but keeps gameplay lighting; extreme maxes it.
func quality_params() -> Dictionary:
	match graphics_quality:
		"low":
			return { "glow": false, "glow_intensity": 0.0,  "particles": 0.0, "heavy_shaders": false }
		"medium":
			return { "glow": true,  "glow_intensity": 0.55, "particles": 0.6, "heavy_shaders": false }
		"extreme":
			return { "glow": true,  "glow_intensity": 1.15, "particles": 1.2, "heavy_shaders": true }
		_:  # high (default)
			return { "glow": true,  "glow_intensity": 0.9,  "particles": 1.0, "heavy_shaders": true }


func _apply() -> void:
	_set_bus("Master", master_vol)
	_set_bus("Music", music_vol)
	_set_bus("SFX", sfx_vol)
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func _set_bus(bus_name: String, vol: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, vol <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(vol, 0.0001)))


# ── Persistence ───────────────────────────────────────────────────────────────

func _load() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	camera_zoom = clampf(float(data.get("zoom",1.65)),1.4,2.4)
	shake_amount = clampf(float(data.get("shake",0.65)),0,1)
	master_vol = clampf(float(data.get("master", master_vol)), 0.0, 1.0)
	music_vol  = clampf(float(data.get("music", music_vol)), 0.0, 1.0)
	sfx_vol    = clampf(float(data.get("sfx", sfx_vol)), 0.0, 1.0)
	fullscreen = bool(data.get("fullscreen", fullscreen))
	var q := str(data.get("graphics_quality", graphics_quality))
	graphics_quality = q if QUALITY_TIERS.has(q) else "high"
	game_beaten = bool(data.get("game_beaten", game_beaten))
	seen_intro = bool(data.get("seen_intro", seen_intro))
	day_length_mult = clampf(float(data.get("day_length_mult", day_length_mult)), 1.0, 3.0)
	difficulty = clampi(int(data.get("difficulty", difficulty)), 0, 2)


func _save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"zoom": camera_zoom, "shake": shake_amount, "master": master_vol, "music": music_vol, "sfx": sfx_vol, "fullscreen": fullscreen,
		"graphics_quality": graphics_quality, "game_beaten": game_beaten,
		"seen_intro": seen_intro, "day_length_mult": day_length_mult,
		"difficulty": difficulty,
	}))

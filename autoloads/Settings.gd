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
	master_vol = clampf(float(data.get("master", master_vol)), 0.0, 1.0)
	music_vol  = clampf(float(data.get("music", music_vol)), 0.0, 1.0)
	sfx_vol    = clampf(float(data.get("sfx", sfx_vol)), 0.0, 1.0)
	fullscreen = bool(data.get("fullscreen", fullscreen))


func _save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"master": master_vol, "music": music_vol, "sfx": sfx_vol, "fullscreen": fullscreen,
	}))

## SaveSystem.gd — Autoload singleton
## Persists a run to user://savegame.json. Stores seed, player, inventory,
## equipment, progression, quests, and the player-made block diff.
extends Node

const PATH := "user://savegame.json"


func has_save() -> bool:
	return FileAccess.file_exists(PATH)


func save(data: Dictionary) -> bool:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_error("SaveSystem: cannot open save file for writing")
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	return true


func load_data() -> Dictionary:
	if not has_save():
		return {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func delete() -> void:
	if has_save():
		DirAccess.remove_absolute(PATH)


## Lightweight save metadata for the menu's "continue" card (seed, depth reached,
## play time, level, bosses, last-saved time) — so the player sees what they're
## resuming, Terraria-style, without spinning up a full run.
func info() -> Dictionary:
	var d := load_data()
	if d.is_empty():
		return {}
	var pr: Dictionary = d.get("progression", {})
	var q: Dictionary = d.get("quests", {})
	return {
		"seed": int(d.get("seed", 0)),
		"max_depth": int(pr.get("max_depth", 0)),
		"play_time": float(pr.get("play_time", 0.0)),
		"boss_count": int(pr.get("boss_count", 0)),
		"level": int(q.get("level", 1)),
		"hardmode": bool(pr.get("hardmode", false)),
		"modified_unix": FileAccess.get_modified_time(PATH),
	}

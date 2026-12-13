## SaveSystem.gd — Autoload singleton
## Persists a run to user://savegame.json. Stores seed, player, inventory,
## equipment, progression, quests, and the player-made block diff.
extends Node

const PATH := "user://savegame.json"


const TEMP := PATH + ".pending"
const BACKUP := PATH + ".bak"

func has_save() -> bool:
	return FileAccess.file_exists(PATH) or FileAccess.file_exists(BACKUP)

func save(data: Dictionary) -> bool:
	# Write and validate before replacing the last good expedition. The backup
	# also covers a crash between rotation and the final rename on Windows.
	var f := FileAccess.open(TEMP, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.flush()
	var written := f.get_error() == OK
	f.close()
	if not written or _read(TEMP).is_empty():
		return false
	var dir := DirAccess.open("user://")
	if dir == null:
		return false
	if not _read(PATH).is_empty():
		if dir.file_exists(BACKUP) and dir.remove(BACKUP) != OK:
			return false
		if dir.rename(PATH, BACKUP) != OK:
			return false
	elif dir.file_exists(PATH) and dir.remove(PATH) != OK:
		return false
	if dir.rename(TEMP,PATH) != OK:
		if dir.file_exists(BACKUP):
			dir.rename(BACKUP,PATH)
		return false
	return true


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null:
		return {}
	var json := JSON.new()
	var status := json.parse(file.get_as_text())
	file.close()
	if status != OK or not json.data is Dictionary:
		return {}
	var run: Dictionary = json.data
	if not run.has("seed") or not run.get("player") is Dictionary:
		return {}
	if not run.get("inventory",[]) is Array or not run.get("changes",[]) is Array:
		return {}
	return run


func load_data() -> Dictionary:
	var data := _read(PATH)
	return data if not data.is_empty() else _read(BACKUP)


func delete() -> void:
	for path in [PATH,BACKUP,TEMP]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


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
		"play_time": float(d.get("elapsed", pr.get("play_time", 0.0))),
		"boss_count": int(pr.get("boss_count", 0)),
		"level": int(q.get("level", 1)),
		"hardmode": bool(pr.get("hardmode", false)),
		"modified_unix": FileAccess.get_modified_time(PATH if FileAccess.file_exists(PATH) else BACKUP),
	}

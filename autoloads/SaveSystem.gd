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

## Appearance.gd — Autoload singleton
## Stores the player's modular look as a per-slot selection (skin/hair/face/
## shirt/pants/shoe), persisted to user://. Emits `changed` so the Player and
## the customization UI rebuild. Also keeps a few flat colours for the
## procedural fallback character (used only if part assets are missing).
extends Node

signal changed

const PATH := "user://appearance.json"
const SLOTS := ["skin", "hair", "face", "shirt", "pants", "shoe"]
const SLOT_LABELS := {
	"skin": "Pele", "hair": "Cabelo", "face": "Rosto",
	"shirt": "Camisa", "pants": "Calça", "shoe": "Sapato",
}

var sel: Dictionary = { "skin": 0, "hair": 0, "face": 0, "shirt": 0, "pants": 0, "shoe": 0 }


func _ready() -> void:
	_load()


func cycle(slot: String, dir: int) -> void:
	if not sel.has(slot):
		return
	sel[slot] = wrapi(int(sel[slot]) + dir, 0, int(CharacterComposer.COUNTS[slot]))
	_save()
	changed.emit()


func randomize_all() -> void:
	for s in SLOTS:
		sel[s] = randi() % int(CharacterComposer.COUNTS[s])
	_save()
	changed.emit()


# ── Procedural-fallback colours (only used if charparts assets are missing) ────
func body() -> Color:   return Color("#4060c0")
func head() -> Color:   return Color("#e8c880")
func accent() -> Color: return Color("#2a3aa0")


# ── Persistence ───────────────────────────────────────────────────────────────
func _load() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) == TYPE_DICTIONARY and d.has("sel"):
		for s in SLOTS:
			if d["sel"].has(s):
				sel[s] = clampi(int(d["sel"][s]), 0, int(CharacterComposer.COUNTS[s]) - 1)


func _save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({ "sel": sel }))
		f.close()

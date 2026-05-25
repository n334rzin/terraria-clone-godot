## Appearance.gd — Autoload singleton
## Stores the player's modular look as per-slot selections for the HeroRonin
## protagonist: hairstyle + hair colour, top style + colour, pants style + colour,
## shoe style, and skin. Persisted to user://. Emits `changed` so the Player and the
## customization UI rebuild.
extends Node

signal changed

# Preloaded (not the `HeroRonin` global) so this autoload parses even before the
# class-name cache is warm in headless runs.
const HR := preload("res://scripts/HeroRonin.gd")

const PATH := "user://appearance.json"
const SLOTS := ["cabelo", "corcabelo", "roupa", "corroupa", "calca", "corcalca", "sapato", "pele"]
const SLOT_LABELS := {
	"cabelo": "Cabelo", "corcabelo": "Cor do cabelo", "roupa": "Roupa",
	"corroupa": "Cor da roupa", "calca": "Calça", "corcalca": "Cor da calça",
	"sapato": "Sapato", "pele": "Pele",
}

var sel: Dictionary = {
	"cabelo": 0, "corcabelo": 0, "roupa": 0, "corroupa": 0,
	"calca": 0, "corcalca": 0, "sapato": 0, "pele": 2,
}


func _ready() -> void:
	_load()


func cycle(slot: String, dir: int) -> void:
	if not sel.has(slot):
		return
	sel[slot] = wrapi(int(sel[slot]) + dir, 0, int(HR.COUNTS[slot]))
	_save()
	changed.emit()


func randomize_all() -> void:
	for s in SLOTS:
		sel[s] = randi() % int(HR.COUNTS[s])
	_save()
	changed.emit()


# ── Procedural-fallback colours (only used if the sprite fails to compose) ─────
func body() -> Color:   return Color("#b01818")
func head() -> Color:   return Color("#e0b48a")
func accent() -> Color: return Color("#1a1a20")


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
				sel[s] = clampi(int(d["sel"][s]), 0, int(HR.COUNTS[s]) - 1)


func _save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({ "sel": sel }))
		f.close()

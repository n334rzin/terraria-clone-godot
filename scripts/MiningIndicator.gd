## Mining feedback in world pixels. Stage changes expose a branching fracture
## while leaving the underlying mineral readable. No material or tile is edited.
class_name MiningIndicator
extends Node2D

const Ink := preload("res://scripts/HudInk.gd")
const TILE := Blocks.BLOCK_SIZE
const LIFE := 0.16
const FISSURES := [
	[Vector2i(8, 7), Vector2i(9, 7), Vector2i(8, 8), Vector2i(7, 8)],
	[Vector2i(9, 6), Vector2i(10, 6), Vector2i(10, 5), Vector2i(11, 5)],
	[Vector2i(7, 9), Vector2i(6, 9), Vector2i(6, 10), Vector2i(5, 11), Vector2i(4, 11)],
	[Vector2i(7, 7), Vector2i(6, 6), Vector2i(6, 5), Vector2i(5, 5), Vector2i(4, 4), Vector2i(3, 4)],
	[Vector2i(8, 9), Vector2i(9, 10), Vector2i(9, 11), Vector2i(10, 12), Vector2i(10, 13)],
	[Vector2i(12, 4), Vector2i(12, 3), Vector2i(13, 3), Vector2i(14, 2), Vector2i(3, 12), Vector2i(2, 13)],
]

var _pos := Vector2i.ZERO
var _frac := -1.0
var _burst_pos := Vector2.ZERO
var _burst := 0.0


func _ready() -> void:
	z_index = 20
	light_mask = 0
	Events.mining_progress.connect(_on_progress)
	Events.player_died.connect(_clear)
	set_process(false)


func _clear() -> void:
	_frac = -1.0
	_burst = 0.0
	set_process(false)
	queue_redraw()


func _on_progress(block_pos: Vector2i, frac: float) -> void:
	_pos = block_pos
	_frac = frac
	if frac >= 1.0:
		_burst_pos = Vector2(_pos * TILE)
		_burst = LIFE
		set_process(true)
	queue_redraw()


func _process(dt: float) -> void:
	_burst = maxf(0.0, _burst - dt)
	if _burst == 0.0:
		set_process(false)
	queue_redraw()


func _brackets(start: Vector2, spread: float, tint: Color) -> void:
	for dx in [-1, 1]:
		for dy in [-1, 1]:
			var p := start + Vector2(0 if dx < 0 else TILE - 1, 0 if dy < 0 else TILE - 1)
			p += Vector2(dx, dy) * spread
			var arm := Vector2(-3 * dx if dx > 0 else 0, -3 * dy if dy > 0 else 0)
			draw_rect(Rect2(p + Vector2(arm.x, 0), Vector2(4, 1)), tint)
			draw_rect(Rect2(p + Vector2(0, arm.y), Vector2(1, 4)), tint)


func _draw() -> void:
	if _burst > 0.0:
		_brackets(_burst_pos, 1 + roundf(5 * (1.0 - _burst / LIFE)), Color(Ink.TURQUOISE, _burst / LIFE))
	if _frac < 0.0 or _frac >= 1.0:
		return
	var p := Vector2(_pos * TILE)
	var tone := Ink.AMBER.lerp(Ink.TURQUOISE, smoothstep(0.5, 0.94, _frac))
	_brackets(p, 1, Ink.INK)
	_brackets(p, 0, tone)
	# Each fragment is a single logical pixel with a light-facing edge.
	var stage := floori(_frac * (FISSURES.size() + 1))
	for layer in [1, 0]:
		for branch in range(stage):
			for point in FISSURES[branch]:
				var at := p + Vector2(point) + Vector2(layer, 0)
				draw_rect(Rect2(at, Vector2.ONE), Color(Ink.IVORY, 0.45) if layer == 1 else Color(Ink.INK, 0.88))
	Ink.rect(self, p.x - 3, p.y - 6, TILE + 6, 4, Ink.INK)
	Ink.rect(self, p.x - 2, p.y - 5, TILE + 4, 2, Ink.LINE)
	var head := maxf(1, roundf((TILE + 4) * _frac))
	Ink.rect(self, p.x - 2, p.y - 5, head, 2, tone)
	Ink.rect(self, p.x - 3 + head, p.y - 5, 1, 2, Ink.IVORY)

## MiningIndicator.gd
## Draws a small world-space progress bar above the block the player is mining.
## Driven by Events.mining_progress(block_pos, frac); frac < 0 hides the bar.

class_name MiningIndicator
extends Node2D

var _pos  : Vector2i = Vector2i.ZERO
var _frac : float    = -1.0


func _ready() -> void:
	z_index = 20
	Events.mining_progress.connect(_on_progress)


func _on_progress(block_pos: Vector2i, frac: float) -> void:
	_pos  = block_pos
	_frac = frac
	queue_redraw()


func _draw() -> void:
	if _frac < 0.0 or _frac >= 1.0:
		return
	var bs := float(Blocks.BLOCK_SIZE)
	var x := _pos.x * bs
	var y := _pos.y * bs - 6.0
	draw_rect(Rect2(x - 1, y - 1, bs + 2, 5), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(x, y, bs, 3), Color(0.25, 0.18, 0.05))
	draw_rect(Rect2(x, y, bs * _frac, 3), Color(1.0, 0.85, 0.3))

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
	# Fill shifts amber → bright green as the block nears breaking, so "almost done"
	# reads at a glance instead of staying one flat colour the whole way.
	var fill := Color(1.0, 0.85, 0.3).lerp(Color(0.45, 1.0, 0.4), _frac)
	var fill_w := bs * _frac
	draw_rect(Rect2(x - 1, y - 1, bs + 2, 5), Color(0, 0, 0, 0.7))   # backing/border
	draw_rect(Rect2(x, y, bs, 3), Color(0.25, 0.18, 0.05))          # empty track
	draw_rect(Rect2(x, y, fill_w, 3), fill)                        # progress fill
	draw_rect(Rect2(x, y, fill_w, 1), fill.lightened(0.4))         # crisp top highlight

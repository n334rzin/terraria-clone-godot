## FallingBlock.gd
## A gravity block (sand/ash) in mid-fall: it drops, lands on the first solid below,
## and converts back into a real block there. Spawned by World when a gravity block
## loses its support (e.g. you mine out from under a sand dune). Referenced by
## PRELOAD from World (the project's CLI-safe pattern for newly-added scripts).

extends Node2D

const GRAVITY := 640.0
const MAX_AGE := 6.0          # give up if it never finds a floor (fell down a pit)

var block_id : int = Blocks.SAND
var _vy  : float = 0.0
var _age : float = 0.0
var _cm                       # ChunkManager


func setup(cm, id: int, pos: Vector2) -> void:
	_cm = cm
	block_id = id
	global_position = pos


func _ready() -> void:
	z_index = 5
	queue_redraw()


func _process(dt: float) -> void:
	if _cm == null:
		queue_free()
		return
	_age += dt
	_vy += GRAVITY * dt
	var bs := float(Blocks.BLOCK_SIZE)
	var ny := global_position.y + _vy * dt
	var col := floori(global_position.x / bs)
	var foot_row := floori((ny + bs * 0.5) / bs)

	# Land once the cell under the block's foot is solid: settle one cell above it.
	if Blocks.is_solid(_cm.get_block(col, foot_row)) or foot_row >= WorldGenerator.WORLD_HEIGHT - 1:
		var rest_row := foot_row - 1
		# Stacking fix: when several grains collapse together, a lower one may already
		# have filled rest_row this frame. Climb to the first FREE cell above so the
		# grain stacks instead of vanishing (the old code queue_free'd without settling).
		while rest_row > 0 and Blocks.is_solid(_cm.get_block(col, rest_row)):
			rest_row -= 1
		# Only settle into a real, free cell at row >= 1 — never write into the sky row 0
		# (a fully-stacked column would otherwise dump the grain on the world's top edge).
		if rest_row >= 1 and not Blocks.is_solid(_cm.get_block(col, rest_row)):
			_cm.set_block_silent(col, rest_row, block_id)   # silent → no re-trigger / debris storm
		queue_free()
		return

	if _age >= MAX_AGE:
		queue_free()             # never found a floor — let it vanish
		return
	global_position.y = ny


func _draw() -> void:
	var bs := float(Blocks.BLOCK_SIZE)
	var c := Blocks.get_color(block_id)
	var r := Rect2(-bs * 0.5, -bs * 0.5, bs, bs)
	draw_rect(r, c)
	draw_rect(r, c.darkened(0.35), false, 1.0)   # soft outline so it reads as a tumbling block

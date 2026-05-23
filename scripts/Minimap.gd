## Minimap.gd
## Toggle with M. Renders a small top-down view of blocks around the player,
## with the player centred and nearby enemies as red dots.

class_name Minimap
extends CanvasLayer

const MAP_W := 96     # blocks wide
const MAP_H := 72     # blocks tall
const SCALE := 2
const REFRESH := 0.25

var _player
var _chunk_manager

var _rect   : TextureRect
var _img    : Image
var _tex    : ImageTexture
var _timer  : float = 0.0
var _enemy_overlay : Node2D


func setup(player, cm) -> void:
	_player = player
	_chunk_manager = cm


func _ready() -> void:
	layer = 12
	_img = Image.create(MAP_W, MAP_H, false, Image.FORMAT_RGBA8)
	_tex = ImageTexture.create_from_image(_img)

	_rect = TextureRect.new()
	_rect.texture        = _tex
	_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rect.custom_minimum_size = Vector2(MAP_W * SCALE, MAP_H * SCALE)
	_rect.size           = Vector2(MAP_W * SCALE, MAP_H * SCALE)
	_rect.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_rect.position = Vector2(-MAP_W * SCALE - 12, -MAP_H * SCALE - 80)
	add_child(_rect)
	_rect.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map"):
		_rect.visible = not _rect.visible


func _process(dt: float) -> void:
	if not _rect.visible or _player == null:
		return
	_timer -= dt
	if _timer > 0.0:
		return
	_timer = REFRESH
	_rebuild()


func _rebuild() -> void:
	var pbx := floori(_player.global_position.x / Blocks.BLOCK_SIZE)
	var pby := floori(_player.global_position.y / Blocks.BLOCK_SIZE)
	var ox := pbx - MAP_W / 2
	var oy := pby - MAP_H / 2

	for y in range(MAP_H):
		for x in range(MAP_W):
			var bid: int = _chunk_manager.get_block(ox + x, oy + y)
			var c : Color
			if bid == Blocks.AIR:
				c = Color(0.05, 0.07, 0.12, 0.85)
			else:
				c = Blocks.get_color(bid)
				c.a = 0.95
			_img.set_pixel(x, y, c)

	# Player marker (centre)
	_img.set_pixel(MAP_W / 2, MAP_H / 2, Color.WHITE)

	# Enemy dots
	for e in get_tree().get_nodes_in_group("enemies"):
		var ex := floori(e.global_position.x / Blocks.BLOCK_SIZE) - ox
		var ey := floori(e.global_position.y / Blocks.BLOCK_SIZE) - oy
		if ex >= 0 and ex < MAP_W and ey >= 0 and ey < MAP_H:
			_img.set_pixel(ex, ey, Color(1, 0.2, 0.2))

	_tex.update(_img)

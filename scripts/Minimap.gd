## A local, side-on survey of loaded terrain. M toggles it without consuming
## mouse input. Coordinates and contacts stay separate from the terrain texture.
class_name Minimap
extends CanvasLayer

const Ink := preload("res://scripts/HudInk.gd")
const MAP_W := 96
const MAP_H := 72
const SCALE := 2
const REFRESH := 0.25
const SIZE := Vector2(MAP_W * SCALE + 28, MAP_H * SCALE + 68)
const FIELD := Rect2(14, 34, MAP_W * SCALE, MAP_H * SCALE)
const CONTACT_RANGE := Rect2(19, 39, MAP_W * SCALE - 10, MAP_H * SCALE - 10)
const PLAYER := Color("#fff4c9")
const FRIEND := Ink.TURQUOISE
const HOSTILE := Ink.CORAL
const VOID := Color("#0a1a2b")

var _player: Node2D
var _chunk_manager
var _rect: Control
var _img: Image
var _tex: ImageTexture
var _timer := 0.0
var _center := Vector2i.ZERO
var _contacts: Array = []
var _colors := {}
var _ink := Ink.new()
var _open := false
var _pulse := 0.0


func setup(player, cm) -> void:
	_player = player
	_chunk_manager = cm


func _ready() -> void:
	layer = 12
	_rect = Control.new()
	_rect.name = "LocalMap"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_rect)
	_rect.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_rect.size = SIZE
	_rect.set_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 18)
	_rect.draw.connect(_draw_chart)
	_rect.hide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map") and not Events.is_modal_open():
		_open = not _open
		_timer = 0
		_pulse = 0
		get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	_rect.visible = _open and not Events.is_modal_open() and is_instance_valid(_player)
	if not _rect.visible:
		return
	_timer -= dt
	_pulse = fmod(_pulse + dt, 1.2)
	if _timer <= 0.0:
		_timer = REFRESH
		_rebuild()


func _prepare_terrain() -> void:
	_img = Image.create(MAP_W, MAP_H, false, Image.FORMAT_RGBA8)
	_tex = ImageTexture.create_from_image(_img)
	for bid in Blocks.DATA:
		var color := Blocks.get_color(bid)
		_colors[bid] = Color(color.lerp(VOID, 0.29), 1.0)
	_colors[Blocks.AIR] = VOID
	_colors[Blocks.WATER] = Color("#4096cc")
	_colors[Blocks.LAVA] = Color("#ff745a")
	_colors[Blocks.TORCH_BLOCK] = Ink.AMBER
	_colors[Blocks.CAMPFIRE] = Ink.AMBER


func _rebuild() -> void:
	if _img == null:
		_prepare_terrain()
	_center = Vector2i((_player.global_position / Blocks.BLOCK_SIZE).floor())
	var origin := _center - Vector2i(MAP_W / 2, MAP_H / 2)
	for y in range(MAP_H):
		for x in range(MAP_W):
			var bid: int = _chunk_manager.get_block(origin.x + x, origin.y + y)
			_img.set_pixel(x, y, _colors.get(bid, VOID))
	_tex.update(_img)
	_contacts.clear()
	for group in ["enemies", "npcs"]:
		for actor in get_tree().get_nodes_in_group(group):
			# Passive animals are members of "enemies" for combat queries only.
			if actor.is_in_group("animals") or not actor.is_visible_in_tree():
				continue
			var cell := Vector2i((actor.global_position / Blocks.BLOCK_SIZE).floor())
			var point := FIELD.get_center() + Vector2(cell - _center) * SCALE
			if CONTACT_RANGE.has_point(point):
				_contacts.append([point, group == "npcs", actor.is_in_group("bosses")])
	_rect.queue_redraw()


func _draw_chart() -> void:
	if _tex == null:
		return
	var c := _rect
	Ink.panel(c, Rect2(Vector2.ZERO, SIZE))
	_ink.icon(c, "map", 14, 8, Ink.TURQUOISE)
	Ink.label(c, "Mapa", Rect2(42, 8, 46, 21), 20)
	Ink.label(c, "X %d   Y %d" % [_center.x, _center.y], Rect2(84, 8, 120, 21), 18, Ink.SOFT, HORIZONTAL_ALIGNMENT_RIGHT)
	c.draw_rect(FIELD.grow(1), Ink.RIM)
	c.draw_texture_rect(_tex, FIELD, false)
	for i in range(-2, 3):
		var offset := i * 16 * SCALE
		Ink.rect(c, FIELD.get_center().x + offset, FIELD.position.y, 1, FIELD.size.y, Color(Ink.TURQUOISE, 0.09))
		Ink.rect(c, FIELD.position.x, FIELD.get_center().y + offset, FIELD.size.x, 1, Color(Ink.TURQUOISE, 0.09))
	for entry in _contacts:
		_contact(entry[0], FRIEND if entry[1] else HOSTILE, entry[2])
	var center := FIELD.get_center()
	c.draw_arc(center, 7 + floorf(_pulse * 6), 0.0, TAU, 16, Color(PLAYER, 0.65 - _pulse * 0.5), 1)
	_beacon(center)
	_beacon(Vector2(20, 194))
	Ink.label(c, "Você", Rect2(30, 183, 43, 22), 18)
	_contact(Vector2(83, 194), FRIEND)
	Ink.label(c, "Aliado", Rect2(91, 183, 54, 22), 18)
	_contact(Vector2(153, 194), HOSTILE)
	Ink.label(c, "Hostil", Rect2(162, 183, 48, 22), 18)


func _contact(p: Vector2, tint: Color, boss: bool = false) -> void:
	var r := 4 if boss else 2
	_rect.draw_rect(Rect2(p.x - r - 1, p.y - r - 1, 2 * r + 2, 2 * r + 2), Ink.INK)
	_rect.draw_rect(Rect2(p.x - r, p.y - r, 2 * r, 2 * r), tint)
	if boss:
		_rect.draw_rect(Rect2(p.x - 2, p.y - 2, 4, 4), Ink.IVORY)


func _beacon(p: Vector2) -> void:
	for radius in [6, 4]:
		var d := float(radius)
		_rect.draw_colored_polygon(PackedVector2Array([
			p + Vector2(0, -d), p + Vector2(d, 0), p + Vector2(0, d), p + Vector2(-d, 0),
		]), Ink.INK if radius == 6 else PLAYER)

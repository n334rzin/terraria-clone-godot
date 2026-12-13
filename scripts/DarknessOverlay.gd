## DarknessOverlay.gd
## Terraria-style underground darkness: the subsurface is NOT visible from above and
## must be revealed by descending and placing torches. A small per-tile darkness
## texture is computed over a window around the player and stretched over the world:
##   • BASE darkness ramps up with how far a tile is below ITS OWN column's surface,
##     so deep tiles stay black even while the player stands on the surface looking
##     down (the old global CanvasModulate couldn't do this — it lit everything on
##     screen at once).
##   • LIGHT SOURCES (the player's carry-glow + placed torches/furnaces/lava/crystals)
##     carve the darkness away radially, revealing the pocket around them.
## Drawn as one dark quad above the world tiles, UNSHADED so the additive 2D torch
## lights can't wash the darkness out. Recomputed only when the player changes tile or
## a block changes (throttled), so it stays cheap.
extends Node2D

const TILE  := 16
const W     := 96            # region width in tiles (wider than the screen at zoom 2)
const H     := 64            # region height in tiles
const RAMP  := 7.0           # tiles below a column's surface to reach full dark
const MAX_DARK := 0.97       # all-but-black unlit underground → torches are REQUIRED to see
const UNDERWORLD_DARK := 0.55  # the molten hell layer stays dimly self-lit, not a black void
const PLAYER_R := 6.0        # shorter reach than a torch, without a blind spot below the feet
const RECOMPUTE_DT := 0.08

var _player
var _generator
var _chunk_manager

var _mask : ShaderMaterial
var _img : Image
var _tex : ImageTexture
var _origin : Vector2i = Vector2i(0, 0)   # region top-left, in tiles
var _t : float = 0.0
var _last_tile : Vector2i = Vector2i(-999999, -999999)
var _dirty : bool = true


func setup(player, generator, chunk_manager) -> void:
	_player = player
	_generator = generator
	_chunk_manager = chunk_manager


func _ready() -> void:
	z_index = 80
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # soft darkness gradients
	# UNSHADED: the world's additive torch/carry Light2D must NOT brighten this dark
	# quad — reveal is done in the computed texture, not by the lights.
	# Static light sources use a cached mask. The moving carry light is a
	# sub-tile radial falloff, so each step glides instead of popping 16 px.
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode unshaded;
uniform vec2 player_tile;
uniform float radius;
void fragment() {
	vec2 tile = UV / TEXTURE_PIXEL_SIZE;
	float fade = smoothstep(0.11, 1.0, distance(tile, player_tile) / radius);
	COLOR = vec4(0.0, 0.0, 0.0, texture(TEXTURE, UV).a * fade);
}
"""
	_mask = ShaderMaterial.new()
	_mask.shader = shader
	_mask.set_shader_parameter("radius", PLAYER_R)
	material = _mask
	_img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	_tex = ImageTexture.create_from_image(_img)
	if Events.block_placed.is_connected(_on_block_changed) == false:
		Events.block_placed.connect(_on_block_changed)
		Events.block_broken.connect(_on_block_changed)


func _on_block_changed(_pos: Vector2i, _id: int = 0) -> void:
	_dirty = true


func _process(dt: float) -> void:
	if _player == null or _generator == null or _chunk_manager == null:
		return
	_t -= dt
	var ptile := Vector2i(
		floori(_player.global_position.x / TILE),
		floori(_player.global_position.y / TILE))
	# Keep a safe margin during teleports. Ordinary movement does not
	# require rebaking thousands of tiles on every single step.
	if _dirty or _t <= 0.0 or ptile.distance_squared_to(_last_tile) > 64:
		_t = RECOMPUTE_DT
		_last_tile = ptile
		_dirty = false
		_recompute(ptile)
		queue_redraw()
	_mask.set_shader_parameter("player_tile", _player.global_position / TILE - Vector2(_origin))


func _recompute(ptile: Vector2i) -> void:
	_origin = Vector2i(ptile.x - W / 2, ptile.y - H / 2)

	# Per-column surface row (cached once per column for the whole region).
	var surf := PackedInt32Array()
	surf.resize(W)
	for cx in range(W):
		surf[cx] = int(_generator.get_surface_row(_origin.x + cx))

	# The hell layer glows from its own lava/hellstone, so cap its darkness much lower than
	# the pitch-black caves above — otherwise the Abismo reads as a featureless black void
	# instead of the molten underworld.
	var underworld_row := int(WorldGenerator.WORLD_HEIGHT * 0.82)
	# 1) Base darkness: 0 at/above each column's surface, ramping to MAX_DARK below.
	for cy in range(H):
		var by := _origin.y + cy
		var maxd := UNDERWORLD_DARK if by >= underworld_row else MAX_DARK
		for cx in range(W):
			var d := by - surf[cx] - 1
			var a := 0.0
			if d > 0:
				a = clampf(float(d) / RAMP, 0.0, 1.0) * maxd
			_img.set_pixel(cx, cy, Color(0, 0, 0, a))

	# 2) Carve the light from each emissive block (torches, furnace, lava, crystals).
	for cy in range(H):
		var by := _origin.y + cy
		for cx in range(W):
			var bx := _origin.x + cx
			var emit := Blocks.get_light_emission(_chunk_manager.get_block(bx, by))
			if emit > 0:
				_carve(Vector2i(bx, by), 4.0 + float(emit) * 0.28)

	_tex.update(_img)


## Reduces darkness in a disc around tile `c`: fully clear at the centre, fading back
## toward the current darkness at radius `r`. Each light scales the pixel's remaining
## alpha by `keep`, so overlapping lights compound (more lights → brighter pocket).
func _carve(c: Vector2i, r: float) -> void:
	if r <= 0.0:
		return
	var ri := int(ceil(r))
	for oy in range(-ri, ri + 1):
		var cy := c.y - _origin.y + oy
		if cy < 0 or cy >= H:
			continue
		for ox in range(-ri, ri + 1):
			var cx := c.x - _origin.x + ox
			if cx < 0 or cx >= W:
				continue
			var dist := sqrt(float(ox * ox + oy * oy))
			if dist >= r:
				continue
			var px := _img.get_pixel(cx, cy)
			if px.a <= 0.0:
				continue   # already fully revealed — nothing to carve
			var keep := clampf(dist / r, 0.0, 1.0)   # 0 at centre → 1 at edge
			_img.set_pixel(cx, cy, Color(0, 0, 0, px.a * keep))


func _draw() -> void:
	if _tex == null:
		return
	var pos := Vector2(_origin.x * TILE, _origin.y * TILE)
	draw_texture_rect(_tex, Rect2(pos, Vector2(W * TILE, H * TILE)), false)

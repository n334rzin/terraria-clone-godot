## ChunkManager.gd
## Manages chunk loading / unloading and TileMap population.
##
## Architecture:
##   • World data is stored per-chunk as PackedByteArray (one byte = block ID).
##   • A single TileMap node renders all loaded chunks.
##   • TileSet is built programmatically — one atlas source per block type,
##     using a 1×1 pixel ImageTexture of the block colour.
##   • Chunks within RENDER_DISTANCE of the player are kept loaded;
##     farther chunks are evicted from the TileMap (data stays in _data cache).

class_name ChunkManager
extends Node

const CHUNK_SIZE      := WorldGenerator.CHUNK_SIZE
const RENDER_DISTANCE := 4       # chunks in each direction

# ── Node references ───────────────────────────────────────────────────────────
var _tilemap     : TileMap
var _tileset     : TileSet
var _generator   : WorldGenerator

# ── Data caches ───────────────────────────────────────────────────────────────
# chunk world-coord → PackedByteArray
var _data        : Dictionary = {}
# chunk world-coord → bool (is currently painted on TileMap)
var _loaded      : Dictionary = {}
# Player-made block changes, Vector2i(bx,by) → block_id. Persisted in saves and
# re-applied to chunks as they generate.
var changes      : Dictionary = {}

# ── TileSet source IDs (one per block type) ───────────────────────────────────
# block_id → TileSetAtlasSource id in _tileset
var _source_ids  : Dictionary = {}

# Physics layer index in the TileSet
const PHYSICS_LAYER := 0

# Collision polygon for a full 16×16 tile (centred at tile origin, Godot 4 convention)
const _FULL_POLY := [
	Vector2(-8, -8),
	Vector2( 8, -8),
	Vector2( 8,  8),
	Vector2(-8,  8),
]


func _init(generator: WorldGenerator) -> void:
	_generator = generator


func _ready() -> void:
	_build_tileset()
	_build_tilemap()


# ── Public API ────────────────────────────────────────────────────────────────

## Call every frame with the player's block position.
func update_around(player_block: Vector2i) -> void:
	var pc := Vector2i(
		floori(float(player_block.x) / CHUNK_SIZE),
		floori(float(player_block.y) / CHUNK_SIZE)
	)

	# Load / paint chunks in range
	for dy in range(-RENDER_DISTANCE, RENDER_DISTANCE + 1):
		for dx in range(-RENDER_DISTANCE, RENDER_DISTANCE + 1):
			var cp := Vector2i(pc.x + dx, pc.y + dy)
			if not _data.has(cp):
				_generate_chunk(cp)
			if not _loaded.get(cp, false):
				_paint_chunk(cp)

	# Evict chunks out of range
	for cp in _loaded.keys():
		if abs(cp.x - pc.x) > RENDER_DISTANCE + 1 or abs(cp.y - pc.y) > RENDER_DISTANCE + 1:
			_unpaint_chunk(cp)


## Returns the block ID at world block position, or AIR if ungenerated.
func get_block(bx: int, by: int) -> int:
	var cp  := Vector2i(floori(float(bx) / CHUNK_SIZE), floori(float(by) / CHUNK_SIZE))
	var lx  := bx - cp.x * CHUNK_SIZE
	var ly  := by - cp.y * CHUNK_SIZE
	if not _data.has(cp):
		return Blocks.AIR
	return _data[cp][ly * CHUNK_SIZE + lx]


## Sets a block at world block position and refreshes the TileMap cell.
func set_block(bx: int, by: int, block_id: int) -> void:
	var cp  := Vector2i(floori(float(bx) / CHUNK_SIZE), floori(float(by) / CHUNK_SIZE))
	var lx  := bx - cp.x * CHUNK_SIZE
	var ly  := by - cp.y * CHUNK_SIZE
	if not _data.has(cp):
		return
	var old_id: int = _data[cp][ly * CHUNK_SIZE + lx]
	_data[cp][ly * CHUNK_SIZE + lx] = block_id
	changes[Vector2i(bx, by)] = block_id
	_set_tile(bx, by, block_id)
	# On break, report the OLD id so listeners know what was destroyed (debris
	# colour, chest contents, etc.); on place, report the new id.
	if block_id == Blocks.AIR:
		Events.block_broken.emit(Vector2i(bx, by), old_id)
	else:
		Events.block_placed.emit(Vector2i(bx, by), block_id)


# ── TileSet construction ──────────────────────────────────────────────────────

func _build_tileset() -> void:
	_tileset = TileSet.new()
	_tileset.tile_size = Vector2i(Blocks.BLOCK_SIZE, Blocks.BLOCK_SIZE)
	_tileset.add_physics_layer(PHYSICS_LAYER)

	var next_id := 0
	for block_id in Blocks.DATA.keys():
		if block_id == Blocks.AIR:
			continue
		var source_id : int = next_id
		next_id += 1
		var src := _make_source_for_block(block_id)
		# Source must be attached to the TileSet (which owns the physics layer)
		# BEFORE we can configure per-tile collision polygons.
		_tileset.add_source(src, source_id)
		_source_ids[block_id] = source_id

		if Blocks.is_solid(block_id):
			var td := src.get_tile_data(Vector2i.ZERO, 0)
			if td != null:
				td.add_collision_polygon(PHYSICS_LAYER)
				td.set_collision_polygon_points(PHYSICS_LAYER, 0, _FULL_POLY)


func _make_source_for_block(block_id: int) -> TileSetAtlasSource:
	# CanvasTexture bundles a diffuse + normal map so the TileMap is lit with
	# real per-pixel relief by Light2D / DirectionalLight2D.
	var ct := CanvasTexture.new()
	ct.diffuse_texture = ImageTexture.create_from_image(_make_block_image(block_id))
	ct.normal_texture  = ImageTexture.create_from_image(_make_normal_image(block_id))
	ct.texture_filter  = CanvasItem.TEXTURE_FILTER_NEAREST
	# Matte by default; only emissive blocks catch a faint highlight. Strong
	# specular under coloured point-lights produced the noisy red/green sheen.
	ct.specular_shininess = 4.0
	ct.specular_color = Color(0.22, 0.22, 0.22) if Blocks.is_emissive(block_id) else Color(0.05, 0.05, 0.05)

	var src := TileSetAtlasSource.new()
	src.texture             = ct
	src.texture_region_size = Vector2i(Blocks.BLOCK_SIZE, Blocks.BLOCK_SIZE)
	src.create_tile(Vector2i.ZERO)
	return src


## Builds a beveled normal map: tiles are slightly raised in the centre and
## chamfered at the edges, so directional light reads them as 3-D blocks.
func _make_normal_image(block_id: int) -> Image:
	var S := Blocks.BLOCK_SIZE
	var h := PackedFloat32Array()
	h.resize(S * S)

	# Clean, noise-free relief: flat face with a thin chamfer at the very border.
	# (The old per-pixel random jitter read as muddy grain once lit.)
	for y in range(S):
		for x in range(S):
			var height := 0.5
			var edge := mini(mini(x, y), mini(S - 1 - x, S - 1 - y))
			if edge <= 1:
				height -= (1 - edge) * 0.10
			h[y * S + x] = height

	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var strength := 1.1
	for y in range(S):
		for x in range(S):
			var l := h[y * S + maxi(0, x - 1)]
			var r := h[y * S + mini(S - 1, x + 1)]
			var u := h[maxi(0, y - 1) * S + x]
			var d := h[mini(S - 1, y + 1) * S + x]
			var n := Vector3(-(r - l) * strength, -(d - u) * strength, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	return img


# ── Procedural block textures ─────────────────────────────────────────────────

const _STONE_GRAY := Color("#6e6e6e")
const _ORES := [Blocks.COAL, Blocks.COPPER_ORE, Blocks.IRON_ORE, Blocks.GOLD_ORE]

func _shade(c: Color, amt: float) -> Color:
	return Color(clampf(c.r + amt, 0, 1), clampf(c.g + amt, 0, 1), clampf(c.b + amt, 0, 1), c.a)


## Builds a detailed 16×16 texture for a block: base + grain noise + dark edges
## + per-type overlays (grass top, wood grain, plank seams, ore speckles, glow).
func _make_block_image(block_id: int) -> Image:
	var S := Blocks.BLOCK_SIZE
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var base := Blocks.get_color(block_id)
	var is_ore := block_id in _ORES
	if is_ore:
		base = _STONE_GRAY

	var rng := RandomNumberGenerator.new()
	rng.seed = block_id * 9301 + 49297

	# Base fill: grain noise + darker borders
	for y in range(S):
		for x in range(S):
			var c := _shade(base, rng.randf_range(-0.06, 0.06))
			if x == 0 or y == 0 or x == S - 1 or y == S - 1:
				c = _shade(c, -0.12)
			img.set_pixel(x, y, c)

	match block_id:
		Blocks.GRASS:
			var dirt := Color("#7a5230")
			for y in range(5, S):
				for x in range(S):
					img.set_pixel(x, y, _shade(dirt, rng.randf_range(-0.06, 0.06)))
			# grass blades poking down
			for x in range(S):
				if rng.randf() < 0.5:
					img.set_pixel(x, 5, _shade(base, 0.05))
		Blocks.WOOD:
			for gx in [3, 4, 10, 11]:
				for y in range(S):
					img.set_pixel(gx, y, _shade(base, -0.10))
		Blocks.PLANK:
			for sy in [0, 5, 10, 15]:
				for x in range(S):
					img.set_pixel(x, mini(sy, S - 1), _shade(base, -0.14))
		Blocks.LEAVES:
			for y in range(S):
				for x in range(S):
					var r := rng.randf()
					if r < 0.12:
						img.set_pixel(x, y, Color(0, 0, 0, 0))   # gaps
					elif r < 0.30:
						img.set_pixel(x, y, _shade(base, 0.08))

	# Ore speckles
	if is_ore:
		var ore_col := Blocks.get_color(block_id)
		for _i in range(rng.randi_range(4, 6)):
			var bx := rng.randi_range(2, S - 3)
			var by := rng.randi_range(2, S - 3)
			var rad := rng.randi_range(1, 2)
			for yy in range(by - rad, by + rad + 1):
				for xx in range(bx - rad, bx + rad + 1):
					if xx < 0 or yy < 0 or xx >= S or yy >= S:
						continue
					if (xx - bx) * (xx - bx) + (yy - by) * (yy - by) <= rad * rad:
						img.set_pixel(xx, yy, _shade(ore_col, rng.randf_range(-0.05, 0.10)))

	# Emissive blocks get a brighter centre so they read as glowing
	if Blocks.is_emissive(block_id):
		var glow := _shade(base, 0.18)
		for y in range(4, S - 4):
			for x in range(4, S - 4):
				img.set_pixel(x, y, glow)

	return img


# ── TileMap construction ──────────────────────────────────────────────────────

func _build_tilemap() -> void:
	_tilemap = TileMap.new()
	_tilemap.tile_set = _tileset
	_tilemap.name     = "WorldTileMap"
	add_child(_tilemap)


# ── Chunk generation / painting ───────────────────────────────────────────────

func _generate_chunk(cp: Vector2i) -> void:
	var chunk_data := _generator.generate_chunk(cp)
	_generator.place_trees(cp, chunk_data)
	_data[cp] = chunk_data
	# Re-apply any saved player changes that fall inside this chunk
	if not changes.is_empty():
		var base_bx := cp.x * CHUNK_SIZE
		var base_by := cp.y * CHUNK_SIZE
		for pos in changes:
			if pos.x >= base_bx and pos.x < base_bx + CHUNK_SIZE \
			   and pos.y >= base_by and pos.y < base_by + CHUNK_SIZE:
				chunk_data[(pos.y - base_by) * CHUNK_SIZE + (pos.x - base_bx)] = changes[pos]
	_maybe_place_loot_chest(cp, chunk_data)
	Events.emit_signal("chunk_loaded", cp)


## Occasionally drops a treasure chest into an underground air pocket. World
## listens on Events.loot_chest to fill it with depth-scaled loot.
func _maybe_place_loot_chest(cp: Vector2i, data: PackedByteArray) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cp) ^ (Progression.world_seed * 2654435761)
	if rng.randf() > 0.12:
		return
	for _attempt in range(20):
		var lx := rng.randi_range(1, CHUNK_SIZE - 2)
		var ly := rng.randi_range(1, CHUNK_SIZE - 2)
		var bx := cp.x * CHUNK_SIZE + lx
		var by := cp.y * CHUNK_SIZE + ly
		if by < _generator.get_surface_row(bx) + 6:
			continue                                   # underground only
		if changes.has(Vector2i(bx, by)):
			continue                                   # respect player edits
		var here: int = data[ly * CHUNK_SIZE + lx]
		var below: int = data[(ly + 1) * CHUNK_SIZE + lx]
		if here == Blocks.AIR and Blocks.is_solid(below):
			data[ly * CHUNK_SIZE + lx] = Blocks.CHEST
			Events.loot_chest.emit(Vector2i(bx, by))
			return


func _paint_chunk(cp: Vector2i) -> void:
	var data : PackedByteArray = _data[cp]
	var base_bx := cp.x * CHUNK_SIZE
	var base_by := cp.y * CHUNK_SIZE

	for local_y in range(CHUNK_SIZE):
		for local_x in range(CHUNK_SIZE):
			var block_id := data[local_y * CHUNK_SIZE + local_x]
			_set_tile(base_bx + local_x, base_by + local_y, block_id)

	_loaded[cp] = true


## Replace the block-diff and regenerate everything (used when loading a save).
func reload_with_changes(new_changes: Dictionary) -> void:
	changes = new_changes
	_data.clear()
	_loaded.clear()
	_tilemap.clear()


func _unpaint_chunk(cp: Vector2i) -> void:
	var base_bx := cp.x * CHUNK_SIZE
	var base_by := cp.y * CHUNK_SIZE
	for local_y in range(CHUNK_SIZE):
		for local_x in range(CHUNK_SIZE):
			_tilemap.erase_cell(0, Vector2i(base_bx + local_x, base_by + local_y))
	_loaded[cp] = false
	Events.emit_signal("chunk_unloaded", cp)


func _set_tile(bx: int, by: int, block_id: int) -> void:
	var cell := Vector2i(bx, by)
	if block_id == Blocks.AIR:
		_tilemap.erase_cell(0, cell)
	elif _source_ids.has(block_id):
		_tilemap.set_cell(0, cell, _source_ids[block_id], Vector2i.ZERO)
	else:
		_tilemap.erase_cell(0, cell)

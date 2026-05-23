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
			for v in range(VARIANTS):
				var td := src.get_tile_data(Vector2i(v, 0), 0)
				if td != null:
					td.add_collision_polygon(PHYSICS_LAYER)
					td.set_collision_polygon_points(PHYSICS_LAYER, 0, _FULL_POLY)


# Per-block texture variants. Each solid cell picks one by position hash, so
# large expanses of the same material don't read as one repeated stamp.
const VARIANTS := 4

func _make_source_for_block(block_id: int) -> TileSetAtlasSource:
	# CanvasTexture bundles a diffuse + normal map so the TileMap is lit with
	# real per-pixel relief by Light2D / DirectionalLight2D. The atlas lays the
	# variants out in a horizontal strip.
	var S := Blocks.BLOCK_SIZE
	var diffuse := Image.create(S * VARIANTS, S, false, Image.FORMAT_RGBA8)
	var normal  := Image.create(S * VARIANTS, S, false, Image.FORMAT_RGBA8)
	var region := Rect2i(0, 0, S, S)
	for v in range(VARIANTS):
		diffuse.blit_rect(_make_block_image(block_id, v), region, Vector2i(v * S, 0))
		normal.blit_rect(_make_normal_image(block_id, v), region, Vector2i(v * S, 0))

	var ct := CanvasTexture.new()
	ct.diffuse_texture = ImageTexture.create_from_image(diffuse)
	ct.normal_texture  = ImageTexture.create_from_image(normal)
	ct.texture_filter  = CanvasItem.TEXTURE_FILTER_NEAREST
	# Matte by default; only emissive blocks catch a faint highlight. Strong
	# specular under coloured point-lights produced the noisy red/green sheen.
	ct.specular_shininess = 4.0
	ct.specular_color = Color(0.22, 0.22, 0.22) if Blocks.is_emissive(block_id) else Color(0.05, 0.05, 0.05)

	var src := TileSetAtlasSource.new()
	src.texture             = ct
	src.texture_region_size = Vector2i(S, S)
	for v in range(VARIANTS):
		src.create_tile(Vector2i(v, 0))
	return src


## Builds an organic normal map from low-amplitude grain — NO edge chamfer.
## The old per-tile edge bevel made directional light redraw a grid between
## every block; we want same-material tiles to read as one continuous surface,
## so relief comes only from subtle internal texture, not tile borders.
func _make_normal_image(block_id: int, variant: int = 0) -> Image:
	var S := Blocks.BLOCK_SIZE
	var h := PackedFloat32Array()
	h.resize(S * S)

	var rng := RandomNumberGenerator.new()
	rng.seed = block_id * 2749 + variant * 977 + 13
	for y in range(S):
		for x in range(S):
			h[y * S + x] = 0.5 + rng.randf_range(-0.06, 0.06)

	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var strength := 0.7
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
const _ORES := [Blocks.COAL, Blocks.COPPER_ORE, Blocks.IRON_ORE, Blocks.GOLD_ORE, Blocks.SILVER_ORE,
	Blocks.MITHRIL_ORE, Blocks.ADAMANTITE_ORE]   # --- ADDED: Bosses & Hardmode wave ---

func _shade(c: Color, amt: float) -> Color:
	return Color(clampf(c.r + amt, 0, 1), clampf(c.g + amt, 0, 1), clampf(c.b + amt, 0, 1), c.a)


## Builds a detailed 16×16 texture for a block. Tiles are SEAMLESS: there is no
## per-edge border darkening, so identical neighbouring blocks read as one
## continuous surface (the old all-edge border created an ugly black grid).
## Depth/detail come from grain noise + per-type overlays (cracks, veins, grain).
func _make_block_image(block_id: int, variant: int = 0) -> Image:
	var S := Blocks.BLOCK_SIZE
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var base := Blocks.get_color(block_id)
	var is_ore := block_id in _ORES
	if is_ore:
		base = _STONE_GRAY

	var rng := RandomNumberGenerator.new()
	rng.seed = block_id * 9301 + variant * 6151 + 49297

	# Base fill: pure grain noise, no borders → seamless when tiled.
	var grain := 0.05
	match block_id:
		Blocks.SAND:       grain = 0.07
		Blocks.STONE, Blocks.DEEPSTONE: grain = 0.08
		Blocks.OBSIDIAN:   grain = 0.04
	for y in range(S):
		for x in range(S):
			img.set_pixel(x, y, _shade(base, rng.randf_range(-grain, grain)))

	# Larger-scale tonal mottling so natural materials read as rock/earth, not a
	# flat colour with fine noise. Seamless (random soft blobs, no edges).
	match block_id:
		Blocks.DIRT:                     _mottle(img, rng, base, 6, 0.10)
		Blocks.STONE, Blocks.DEEPSTONE:  _mottle(img, rng, base, 8, 0.13)
		Blocks.SAND:                     _mottle(img, rng, base, 5, 0.08)

	match block_id:
		Blocks.GRASS:
			var dirt := Color("#6a4420")
			for y in range(4, S):
				for x in range(S):
					# Gently darken toward the bottom so stacked dirt reads with depth.
					var depth_shade := -0.04 * (float(y - 4) / float(S - 4))
					img.set_pixel(x, y, _shade(dirt, rng.randf_range(-0.06, 0.06) + depth_shade))
			# bright sunlit grass crown on top + irregular blades poking into the dirt
			for x in range(S):
				img.set_pixel(x, 0, _shade(base, 0.20))   # bright top-lit rim
				img.set_pixel(x, 1, _shade(base, 0.10))
				var bl := rng.randi_range(2, 5)
				for y in range(2, bl):
					img.set_pixel(x, y, _shade(base, rng.randf_range(-0.04, 0.06)))
		Blocks.DIRT:
			for _i in range(rng.randi_range(5, 8)):   # small pebbles
				var px := rng.randi_range(1, S - 2)
				var py := rng.randi_range(1, S - 2)
				img.set_pixel(px, py, _shade(base, -0.12))
		Blocks.STONE, Blocks.DEEPSTONE:
			_draw_cracks(img, rng, _shade(base, -0.18), 3)
			# A couple of larger dark cavities give stone a chiselled, rocky read.
			for _i in range(rng.randi_range(1, 2)):
				var cvx := rng.randi_range(2, S - 4)
				var cvy := rng.randi_range(2, S - 4)
				for yy in range(cvy, mini(cvy + 3, S)):
					for xx in range(cvx, mini(cvx + 3, S)):
						img.set_pixel(xx, yy, _shade(img.get_pixel(xx, yy), -0.10))
			for _i in range(rng.randi_range(6, 10)):   # light flecks (mica glint)
				img.set_pixel(rng.randi_range(0, S - 1), rng.randi_range(0, S - 1), _shade(base, 0.12))
		Blocks.WOOD:
			for gx in [3, 4, 10, 11]:
				for y in range(S):
					img.set_pixel(gx, y, _shade(base, -0.12 + rng.randf_range(-0.03, 0.03)))
		Blocks.PLANK:
			for sy in [0, 5, 10, 15]:
				for x in range(S):
					img.set_pixel(x, mini(sy, S - 1), _shade(base, -0.16))
			for x in [7, 8]:                            # nail/seam hint
				img.set_pixel(x, 2, _shade(base, -0.2))
				img.set_pixel(x, 13, _shade(base, -0.2))
		Blocks.OBSIDIAN:
			for _i in range(rng.randi_range(3, 5)):     # glossy violet highlights
				var hx := rng.randi_range(1, S - 2)
				var hy := rng.randi_range(1, S - 3)
				img.set_pixel(hx, hy, Color("#6a3aa0"))
				img.set_pixel(hx, hy + 1, _shade(Color("#6a3aa0"), -0.1))
		Blocks.LEAVES:
			for y in range(S):
				for x in range(S):
					var r := rng.randf()
					if r < 0.12:
						img.set_pixel(x, y, Color(0, 0, 0, 0))   # gaps
					elif r < 0.30:
						img.set_pixel(x, y, _shade(base, 0.10))
		# --- ADDED: O Eco de Core-9 wave ---
		Blocks.AETHERIUM_ORE:
			# Cyan glowing crystal speckles embedded in the rock.
			var aeth := Color("#34e0e8")
			for _i in range(rng.randi_range(4, 6)):
				var ax := rng.randi_range(2, S - 3)
				var ay := rng.randi_range(2, S - 3)
				img.set_pixel(ax, ay, aeth)
				img.set_pixel(mini(ax + 1, S - 1), ay, _shade(aeth, -0.12))
				img.set_pixel(ax, mini(ay + 1, S - 1), _shade(aeth, 0.18))
			for _i in range(rng.randi_range(2, 3)):           # bright crystal glints
				var agx := rng.randi_range(1, S - 2)
				var agy := rng.randi_range(1, S - 2)
				img.set_pixel(agx, agy, aeth.lerp(Color(1, 1, 1), 0.6))
		Blocks.PURE_AETHERIUM_ORE:
			# Brighter white-cyan glints; denser and more luminous than raw.
			var pure := Color("#bdf6ff")
			for _i in range(rng.randi_range(5, 8)):
				var px := rng.randi_range(1, S - 2)
				var py := rng.randi_range(1, S - 2)
				img.set_pixel(px, py, pure)
				img.set_pixel(mini(px + 1, S - 1), py, pure.lerp(Color(1, 1, 1), 0.5))
				img.set_pixel(px, mini(py + 1, S - 1), _shade(pure, -0.08))
		Blocks.DATA_TERMINAL:
			# Dark screen face with green circuit/scanline traces.
			var screen := Color("#0e1a14")
			for yy in range(2, S - 2):
				for xx in range(2, S - 2):
					img.set_pixel(xx, yy, screen)
			var circ := Color("#46e87a")
			for sy in range(3, S - 3, 3):                     # horizontal scanlines
				for x in range(3, S - 3):
					if rng.randf() < 0.7:
						img.set_pixel(x, sy, _shade(circ, rng.randf_range(-0.1, 0.05)))
			for _i in range(rng.randi_range(3, 5)):           # bright node dots
				img.set_pixel(rng.randi_range(3, S - 4), rng.randi_range(3, S - 4), circ.lerp(Color(1, 1, 1), 0.5))
		Blocks.SILICON_STONE:
			# Plain stone re-skin with copper/green circuit traces.
			_draw_cracks(img, rng, _shade(base, -0.16), 2)
			var trace := Color("#3fbf6a")
			var cop := Color("#c47030")
			for _i in range(rng.randi_range(2, 3)):
				var tx := rng.randi_range(1, S - 2)
				var ty := rng.randi_range(1, S - 2)
				var tlen := rng.randi_range(3, 6)
				var horiz := rng.randf() < 0.5
				for _seg in range(tlen):
					if tx < 0 or ty < 0 or tx >= S or ty >= S:
						break
					img.set_pixel(tx, ty, trace if rng.randf() < 0.7 else cop)
					if horiz: tx += 1
					else: ty += 1
		Blocks.FLESH_STONE:
			# Dark metallic-red rock laced with darker veins.
			_draw_cracks(img, rng, _shade(base, -0.20), 3)
			var vein := Color("#8a2030")
			for _i in range(rng.randi_range(2, 4)):
				var vx := rng.randi_range(1, S - 2)
				var vy := rng.randi_range(1, S - 2)
				var steps := rng.randi_range(3, 6)
				for _s in range(steps):
					if vx >= 0 and vy >= 0 and vx < S and vy < S:
						img.set_pixel(vx, vy, vein)
					vx += rng.randi_range(-1, 1)
					vy += rng.randi_range(0, 1)
		Blocks.DOOR_CLOSED:
			# A real framed wooden door, not a plain plank block.
			var dframe := _shade(base, -0.30)
			for y in range(S):
				img.set_pixel(0, y, dframe)
				img.set_pixel(S - 1, y, dframe)
			for x in range(S):
				img.set_pixel(x, 0, dframe)
				img.set_pixel(x, S - 1, dframe)
			for sx in [5, 10]:                       # vertical plank seams
				for y in range(1, S - 1):
					img.set_pixel(sx, y, _shade(base, -0.16))
			for d in range(2, S - 2):                # diagonal cross-brace
				img.set_pixel(d, d, _shade(base, -0.10))
			img.set_pixel(S - 4, S >> 1, Color("#241608"))           # handle
			img.set_pixel(S - 4, (S >> 1) + 1, Color("#241608"))
		Blocks.DOOR_OPEN:
			# Open doorway: a side jamb + lintel; the rest is walk-through air.
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var ojamb := _shade(base, -0.28)
			for y in range(S):
				img.set_pixel(0, y, ojamb)
				img.set_pixel(1, y, _shade(base, -0.14))
			for x in range(S):
				img.set_pixel(x, 0, ojamb)
		Blocks.CAMPFIRE:
			# Logs + an HDR teardrop flame that blooms via the WorldEnvironment.
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var logc := Color("#4a2f18")
			for i in range(2, S - 2):
				img.set_pixel(i, S - 3, logc)
				img.set_pixel(i, S - 2, _shade(logc, -0.10))
			var fcx := float(S) * 0.5
			for y in range(2, S - 3):
				var fw := (1.0 - float(y - 2) / float(S - 5)) * 4.5 + 0.5
				for x in range(S):
					var fdx := absf(float(x) + 0.5 - fcx)
					if fdx <= fw:
						img.set_pixel(x, y, Color(2.6, 1.5, 0.4).lerp(Color(2.8, 0.55, 0.12), fdx / maxf(fw, 0.01)))
		Blocks.TORCH_BLOCK:
			# A torch: wooden handle + an HDR flame head.
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var tstick := Color("#4a2f18")
			for y in range(7, S):
				img.set_pixel(7, y, tstick)
				img.set_pixel(8, y, _shade(tstick, -0.10))
			for y in range(1, 8):
				var tw := (1.0 - float(y - 1) / 7.0) * 3.0 + 0.6
				for x in range(S):
					var tdx := absf(float(x) + 0.5 - 7.5)
					if tdx <= tw:
						img.set_pixel(x, y, Color(2.8, 1.6, 0.5).lerp(Color(2.9, 0.6, 0.15), tdx / maxf(tw, 0.01)))

	# Ore speckles: vein blobs in the ore colour + a couple of bright glints.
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
		for _i in range(rng.randi_range(2, 3)):          # bright metallic glints
			var gx2 := rng.randi_range(1, S - 2)
			var gy2 := rng.randi_range(1, S - 2)
			img.set_pixel(gx2, gy2, _shade(ore_col, 0.45))
			# tiny white specular dot beside the glint for a faceted, gemmy sparkle
			if gx2 + 1 < S:
				img.set_pixel(gx2 + 1, gy2, ore_col.lerp(Color(1, 1, 1), 0.7))

	# Emissive blocks glow from a hot core fading outward. Campfire/torch are skipped
	# — they draw their own HDR flame art, which the WorldEnvironment bloom lights.
	if Blocks.is_emissive(block_id) and block_id != Blocks.CAMPFIRE and block_id != Blocks.TORCH_BLOCK:
		var hot := _shade(base, 0.30)
		var cx := S * 0.5
		for y in range(S):
			for x in range(S):
				var d := Vector2(x - cx + 0.5, y - cx + 0.5).length() / (S * 0.6)
				if d < 1.0:
					img.set_pixel(x, y, img.get_pixel(x, y).lerp(hot, (1.0 - d) * 0.7))
		# Hellstone gets bright cracks
		if block_id == Blocks.HELLSTONE:
			_draw_cracks(img, rng, Color("#ffcc44"), 2)

	return img


## Draws a few short jagged dark/bright strokes for cracks or veins.
func _draw_cracks(img: Image, rng: RandomNumberGenerator, col: Color, count: int) -> void:
	var S := Blocks.BLOCK_SIZE
	for _i in range(count):
		var x := rng.randi_range(1, S - 2)
		var y := rng.randi_range(1, S - 2)
		var steps := rng.randi_range(3, 6)
		for _s in range(steps):
			if x >= 0 and y >= 0 and x < S and y < S:
				img.set_pixel(x, y, col)
			x += rng.randi_range(-1, 1)
			y += rng.randi_range(0, 1)


## Scatters soft tonal blobs over the tile so a material reads as rock/earth with
## natural variation, instead of a flat fill. Stays seamless (no tile-edge work).
func _mottle(img: Image, rng: RandomNumberGenerator, base: Color, count: int, amp: float) -> void:
	var S := Blocks.BLOCK_SIZE
	for _i in range(count):
		var cx := rng.randi_range(0, S - 1)
		var cy := rng.randi_range(0, S - 1)
		var r := rng.randi_range(1, 3)
		var sh := rng.randf_range(-amp, amp)
		for yy in range(cy - r, cy + r + 1):
			for xx in range(cx - r, cx + r + 1):
				if xx < 0 or yy < 0 or xx >= S or yy >= S:
					continue
				if (xx - cx) * (xx - cx) + (yy - cy) * (yy - cy) <= r * r:
					img.set_pixel(xx, yy, _shade(img.get_pixel(xx, yy), sh))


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
	_generator.place_liquids(cp, chunk_data)   # --- ADDED: World & Exploration wave ---
	_generator.place_pots(cp, chunk_data)       # --- ADDED: World & Exploration wave ---
	_generator.place_data_terminals(cp, chunk_data)   # --- ADDED: O Eco de Core-9 wave ---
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
	_maybe_place_life_crystal(cp, chunk_data)   # --- ADDED: progression ---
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


# --- ADDED: progression ---
## Rarely plants a Life Crystal in a Cavern-depth air pocket resting on a solid
## floor. Deterministic from the world seed (mirrors _maybe_place_loot_chest).
## Uncommon: ~1 per several underground chunks.
func _maybe_place_life_crystal(cp: Vector2i, data: PackedByteArray) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(cp) * 31) ^ (Progression.world_seed * 40503)
	if rng.randf() > 0.16:
		return
	for _attempt in range(20):
		var lx := rng.randi_range(1, CHUNK_SIZE - 2)
		var ly := rng.randi_range(1, CHUNK_SIZE - 2)
		var bx := cp.x * CHUNK_SIZE + lx
		var by := cp.y * CHUNK_SIZE + ly
		# Cavern depth: well below the surface (≈60+ blocks down).
		if by < _generator.get_surface_row(bx) + 60:
			continue
		if changes.has(Vector2i(bx, by)):
			continue                                   # respect player edits
		var here: int = data[ly * CHUNK_SIZE + lx]
		var below: int = data[(ly + 1) * CHUNK_SIZE + lx]
		if here == Blocks.AIR and Blocks.is_solid(below):
			data[ly * CHUNK_SIZE + lx] = Blocks.LIFE_CRYSTAL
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
		var v: int = (abs(bx * 73856093) ^ abs(by * 19349663)) % VARIANTS
		_tilemap.set_cell(0, cell, _source_ids[block_id], Vector2i(v, 0))
	else:
		_tilemap.erase_cell(0, cell)

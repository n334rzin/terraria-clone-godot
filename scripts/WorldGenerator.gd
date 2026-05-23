## WorldGenerator.gd
## Procedural 2-D world generation using FastNoiseLite.
## Generates one chunk (16×16 blocks) at a time on demand.
##
## World layout (block rows from top):
##   0  – SKY_TOP    : pure air
##   surface_row     : grass/dirt surface (noise-offset per column)
##   surface+1..+4   : dirt
##   surface+5..deep : stone (with ore veins)
##   world_height-5  : deepstone / hellstone
##   world_height-1  : bedrock row
##
## Ore depth rules (approx block rows below surface):
##   coal      :  8 – 40
##   copper    : 12 – 60
##   iron      : 20 – 80
##   gold      : 35 – 120
##   hellstone : bottom 20 rows only

class_name WorldGenerator
extends RefCounted

# ── World dimensions ──────────────────────────────────────────────────────────
const WORLD_WIDTH  := 1024   # blocks
const WORLD_HEIGHT := 512    # blocks
const CHUNK_SIZE   := 16     # blocks per chunk side
const SURFACE_ROW  := 80     # average surface row (0 = top)

# ── Biomes ────────────────────────────────────────────────────────────────────
const BIOME_PLAINS := 0
const BIOME_DESERT := 1
const BIOME_FOREST := 2

# ── Noise objects ─────────────────────────────────────────────────────────────
var _terrain_noise  : FastNoiseLite
var _cave_noise     : FastNoiseLite
var _ore_noise      : FastNoiseLite
var _biome_noise    : FastNoiseLite

var _seed : int = 0


func _init(seed_value: int) -> void:
	_seed = seed_value
	_setup_noise()


func _setup_noise() -> void:
	# Terrain surface height variation
	_terrain_noise = FastNoiseLite.new()
	_terrain_noise.seed           = _seed
	_terrain_noise.noise_type     = FastNoiseLite.TYPE_PERLIN
	_terrain_noise.frequency      = 0.004
	_terrain_noise.fractal_octaves = 4

	# Cave generation (3-D Perlin threshold)
	_cave_noise = FastNoiseLite.new()
	_cave_noise.seed           = _seed + 1
	_cave_noise.noise_type     = FastNoiseLite.TYPE_PERLIN
	_cave_noise.frequency      = 0.018
	_cave_noise.fractal_octaves = 3

	# Ore cluster variation
	_ore_noise = FastNoiseLite.new()
	_ore_noise.seed           = _seed + 2
	_ore_noise.noise_type     = FastNoiseLite.TYPE_VALUE
	_ore_noise.frequency      = 0.05

	# Biome distribution (very low frequency = wide bands)
	_biome_noise = FastNoiseLite.new()
	_biome_noise.seed       = _seed + 3
	_biome_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	_biome_noise.frequency  = 0.0016


## Biome at a column: PLAINS / DESERT / FOREST.
func biome_at(bx: int) -> int:
	var n := _biome_noise.get_noise_1d(float(bx))
	if n < -0.28:
		return BIOME_DESERT
	if n > 0.30:
		return BIOME_FOREST
	return BIOME_PLAINS


## Public surface-row accessor (used by the lighting system).
func get_surface_row(bx: int) -> int:
	return _surface_row_at(bx)


## Returns a PackedByteArray of size CHUNK_SIZE*CHUNK_SIZE with block IDs.
## chunk_pos is in chunk coordinates (not block coordinates).
func generate_chunk(chunk_pos: Vector2i) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(CHUNK_SIZE * CHUNK_SIZE)

	var base_bx := chunk_pos.x * CHUNK_SIZE
	var base_by := chunk_pos.y * CHUNK_SIZE

	for local_y in range(CHUNK_SIZE):
		for local_x in range(CHUNK_SIZE):
			var bx := base_bx + local_x
			var by := base_by + local_y
			var idx := local_y * CHUNK_SIZE + local_x
			data[idx] = _get_block(bx, by)

	return data


# ── Per-block logic ───────────────────────────────────────────────────────────

func _surface_row_at(bx: int) -> int:
	var n := _terrain_noise.get_noise_1d(float(bx))   # –1..1
	return SURFACE_ROW + int(n * 20.0)


func _get_block(bx: int, by: int) -> int:
	# World bounds
	if bx < 0 or bx >= WORLD_WIDTH:
		return Blocks.AIR
	if by < 0:
		return Blocks.AIR
	if by >= WORLD_HEIGHT:
		return Blocks.BEDROCK

	# Absolute bottom row → bedrock
	if by >= WORLD_HEIGHT - 1:
		return Blocks.BEDROCK

	var surface := _surface_row_at(bx)
	var depth   := by - surface   # <0 = above, 0 = surface, >0 = below

	# ── Above surface ─────────────────────────────────────────────────────────
	if depth < 0:
		return Blocks.AIR

	# ── Surface / near-surface ────────────────────────────────────────────────
	var biome := biome_at(bx)

	if depth == 0:
		return Blocks.SAND if biome == BIOME_DESERT else Blocks.GRASS

	if depth <= 4:
		# Carve caves near surface only rarely
		if _is_cave(bx, by, 0.72):
			return Blocks.AIR
		if biome == BIOME_DESERT:
			return Blocks.SAND if depth <= 3 else Blocks.STONE
		return Blocks.DIRT

	# ── Stone layer ───────────────────────────────────────────────────────────
	# Deep stone / hellstone near bottom
	var from_bottom := WORLD_HEIGHT - 1 - by
	if from_bottom <= 5:
		return Blocks.BEDROCK
	if from_bottom <= 20:
		return _hellstone_or_deepstone(bx, by)

	# Cave carving
	if _is_cave(bx, by, 0.65):
		return Blocks.AIR

	# Ore veins
	var ore := _ore_at(bx, by, depth)
	if ore != Blocks.AIR:
		return ore

	# Default stone (deepstone at depth > 160)
	if depth > 160:
		return Blocks.DEEPSTONE
	return Blocks.STONE


func _is_cave(bx: int, by: int, threshold: float) -> bool:
	var n := _cave_noise.get_noise_2d(float(bx), float(by))
	return n > threshold


func _hellstone_or_deepstone(bx: int, by: int) -> int:
	var n := _ore_noise.get_noise_2d(float(bx), float(by))
	return Blocks.HELLSTONE if n > 0.2 else Blocks.DEEPSTONE


func _ore_at(bx: int, by: int, depth: int) -> int:
	var n := _ore_noise.get_noise_2d(float(bx), float(by))

	# Each ore has a noise threshold and depth range
	if depth >= 8  and depth <= 40  and n > 0.55:  return Blocks.COAL
	if depth >= 12 and depth <= 60  and n > 0.60:  return Blocks.COPPER_ORE
	if depth >= 20 and depth <= 80  and n > 0.62:  return Blocks.IRON_ORE
	if depth >= 35 and depth <= 120 and n > 0.65:  return Blocks.GOLD_ORE
	return Blocks.AIR


## Finds a safe spawn column near the world centre.
## Returns block coordinates Vector2i(bx, by) where the player should stand.
func find_spawn() -> Vector2i:
	var cx := WORLD_WIDTH / 2
	for offset in range(0, 60):
		for dx: int in [offset, -offset]:
			var bx: int = cx + dx
			var surf := _surface_row_at(bx)
			# Check 3 blocks of head-room above surface
			if surf > 3:
				return Vector2i(bx, surf - 1)
	return Vector2i(cx, SURFACE_ROW - 1)


## Places trees in a chunk after terrain generation (mutates data array).
func place_trees(chunk_pos: Vector2i, data: PackedByteArray) -> void:
	var base_bx := chunk_pos.x * CHUNK_SIZE
	var base_by := chunk_pos.y * CHUNK_SIZE

	# Use deterministic pseudo-random based on chunk position
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(chunk_pos) ^ _seed

	for local_x in range(1, CHUNK_SIZE - 1):
		var bx    := base_bx + local_x
		var surf  := _surface_row_at(bx)
		var local_surf := surf - base_by

		# Surface must be inside this chunk
		if local_surf < 0 or local_surf >= CHUNK_SIZE:
			continue

		# Grass block below?
		if data[local_surf * CHUNK_SIZE + local_x] != Blocks.GRASS:
			continue

		# Tree density depends on biome (desert has none)
		var tree_chance := 0.12
		match biome_at(bx):
			BIOME_FOREST: tree_chance = 0.42
			BIOME_DESERT: tree_chance = 0.0
		if rng.randf() > tree_chance:
			continue

		# Tree trunk height 3-5
		var trunk_h := rng.randi_range(3, 5)
		for dy in range(1, trunk_h + 1):
			var wy := local_surf - dy
			if wy >= 0:
				data[wy * CHUNK_SIZE + local_x] = Blocks.WOOD

		# Canopy (3×3 leaves at top)
		var canopy_y := local_surf - trunk_h - 1
		for ldy in range(-1, 2):
			for ldx in range(-1, 2):
				var lx := local_x + ldx
				var ly := canopy_y + ldy
				if lx >= 0 and lx < CHUNK_SIZE and ly >= 0 and ly < CHUNK_SIZE:
					if data[ly * CHUNK_SIZE + lx] == Blocks.AIR:
						data[ly * CHUNK_SIZE + lx] = Blocks.LEAVES

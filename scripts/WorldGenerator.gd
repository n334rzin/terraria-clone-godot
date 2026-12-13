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
# Effectively endless: 16× the old width. Generation is deterministic per column and
# chunks stream around the player, so the only practical cap is float precision far
# from the origin — 16384 blocks keeps the centre spawn (~131k px) well inside the
# safe range. (True unbounded infinity would need origin-rebasing — a future pass.)
const WORLD_WIDTH  := 16384  # blocks
const WORLD_HEIGHT := 512    # blocks
const CHUNK_SIZE   := 16     # blocks per chunk side
const SURFACE_ROW  := 80     # average surface row (0 = top)

# ── Pot placement ───────────────────────────────────────────────────────────
# Pots are placed PROPORTIONALLY to available cave floor: each candidate floor
# slot rolls POT_SLOT_CHANCE, capped at POT_MAX_PER_CHUNK per chunk. This keeps
# pot density stable when tunnel passes change how much floor area exists (a flat
# 1-3 per chunk made pots explode as caves got denser). POT_SLOT_CHANCE is the
# single tuning knob for overall pot density.
const POT_SLOT_CHANCE  := 0.04   # per-floor-slot probability (4%)
const POT_MAX_PER_CHUNK := 3     # hard cap per chunk

# ── Biomes ────────────────────────────────────────────────────────────────────
const BIOME_PLAINS  := 0
const BIOME_DESERT  := 1
const BIOME_FOREST  := 2
const BIOME_SNOW    := 3   # --- ADDED: surface biomes wave --- cold Tundra (snow surface)
const BIOME_JUNGLE  := 4   # --- ADDED: surface biomes wave --- lush dense jungle
const BIOME_CORRUPT := 5   # --- ADDED: surface biomes wave --- Core-9 surface-corruption scar
const BIOME_ALIEN   := 6   # --- ADDED: alien-biome wave --- rare sci-fi Core-9 region:
                           # teal ALIEN_GRASS over ALIEN_DIRT / ALIEN_STONE, glowing ALIEN_CRYSTAL.
                           # Carved as occasional zones by a decorrelated biome-noise sample (like the
                           # CORRUPT scar), so it appears at certain x-ranges regardless of climate.

# ── Underground regions ("cave biomes") ───────────────────────────────────────
# --- ADDED: underground-variety wave --- low-frequency REGIONAL theming so different
# stretches of the underground feel distinct. A region is picked from a smooth, very-low-
# frequency 2-D field (reusing _biome_noise at a decorrelated offset → wide contiguous
# zones, no per-tile noise, no extra noise object). Each region only BIASES existing
# blocks/décor — it never introduces a new block constant:
#   ICY     → patches of plain stone re-skinned to SNOW (frozen caverns)
#   LUSH    → patches re-skinned to JUNGLE_GRASS (mossy overgrowth) + a little tall grass
#   CRYSTAL → stone stays normal, but GLOW_CRYSTAL clusters are far more common here
#   ASHEN   → patches re-skinned to ASH (a barren, scorched stretch)
#   NORMAL  → unchanged plain stone (the common default; keeps regions special)
const REGION_NORMAL  := 0
const REGION_ICY     := 1
const REGION_LUSH    := 2
const REGION_CRYSTAL := 3
const REGION_ASHEN   := 4

# ── Noise objects ─────────────────────────────────────────────────────────────
var _terrain_noise  : FastNoiseLite
var _cave_noise     : FastNoiseLite
var _worm_noise     : FastNoiseLite   # --- ADDED: ridged "worm" field → connected tunnels
var _ore_noise      : FastNoiseLite
var _vein_noise     : FastNoiseLite   # tighter, per-ore clusters (decorrelated samples)
var _scatter_noise  : FastNoiseLite   # tiny lone-nugget pockets that reward exploring
var _biome_noise    : FastNoiseLite
var _liquid_noise   : FastNoiseLite   # --- ADDED: World & Exploration wave (liquids) ---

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

	# "Worm" field: thin winding TUNNELS carved where this noise is near its zero contour
	# (a continuous line), so the underground reads as a connected cave SYSTEM you can
	# travel through, not just isolated Perlin-threshold blobs.
	_worm_noise = FastNoiseLite.new()
	_worm_noise.seed            = _seed + 7
	_worm_noise.noise_type      = FastNoiseLite.TYPE_PERLIN
	_worm_noise.frequency       = 0.013
	_worm_noise.fractal_octaves = 2

	# Ore cluster variation
	_ore_noise = FastNoiseLite.new()
	_ore_noise.seed           = _seed + 2
	_ore_noise.noise_type     = FastNoiseLite.TYPE_VALUE
	_ore_noise.frequency      = 0.05

	# Per-ore veins: a tighter VALUE field; each ore samples it at a unique offset so
	# the metals form their OWN clusters instead of nesting on one noise (which made
	# the underground read as a few sparse, samey bands).
	_vein_noise = FastNoiseLite.new()
	_vein_noise.seed           = _seed + 5
	_vein_noise.noise_type     = FastNoiseLite.TYPE_VALUE
	_vein_noise.frequency      = 0.085

	# Scatter: small lone nuggets sprinkled through the stone so digging always turns
	# up SOMETHING and the caves feel rewarding rather than dead.
	_scatter_noise = FastNoiseLite.new()
	_scatter_noise.seed        = _seed + 6
	_scatter_noise.noise_type  = FastNoiseLite.TYPE_VALUE
	_scatter_noise.frequency   = 0.16

	# Biome distribution (very low frequency = wide bands)
	_biome_noise = FastNoiseLite.new()
	_biome_noise.seed       = _seed + 3
	_biome_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	_biome_noise.frequency  = 0.0016

	# --- ADDED: World & Exploration wave --- liquid pocket placement (deterministic per seed)
	_liquid_noise = FastNoiseLite.new()
	_liquid_noise.seed       = _seed + 4
	_liquid_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	_liquid_noise.frequency  = 0.06


## Biome at a column. A cold→hot climate gradient (SNOW / PLAINS / FOREST / JUNGLE /
## DESERT) with an overlaid CORRUPT scar — a decorrelated sample of the biome field
## carves occasional infected zones anywhere on the gradient, so the Core-9 corruption
## reads as a spreading infection (Terraria-style) rather than a temperature band.
func biome_at(bx: int) -> int:
	# NOTE: FastNoiseLite.get_noise_1d samples Perlin on the y=0 lattice line, so its
	# practical range is a compressed, slightly asymmetric ~[-0.50, +0.43] (measured via
	# `-- biomescan`), NOT [-1, 1]. All thresholds below are fitted to that real range.
	# --- ADDED: alien-biome wave --- a rare ALIEN scar, sampled from another decorrelated
	# offset of the biome field and gated near its high extreme so it carves only OCCASIONAL
	# zones (rarer than CORRUPT), independent of the climate gradient. Checked first so an
	# alien zone wins the column outright (its terrain is fully self-contained).
	var a := _biome_noise.get_noise_1d(float(bx) - 21000.0)
	if a > 0.36:
		return BIOME_ALIEN
	var c := _biome_noise.get_noise_1d(float(bx) + 9000.0)
	if c > 0.32:
		return BIOME_CORRUPT
	var n := _biome_noise.get_noise_1d(float(bx))   # cold (–0.50) .. hot (+0.43)
	if n < -0.30:
		return BIOME_SNOW
	if n < -0.12:
		return BIOME_PLAINS
	if n < 0.06:
		return BIOME_FOREST
	if n < 0.24:
		return BIOME_JUNGLE
	return BIOME_DESERT


## --- ADDED: underground-variety wave --- Underground REGION at a cell. Sampled from a
## smooth, very-low-frequency 2-D field (the biome noise reused at a big decorrelated
## offset and scaled down) so regions are wide and contiguous — a given cave stretch is
## one theme, not a per-tile speckle. Only meaningful underground; callers gate on depth.
## NORMAL dominates (regions sit at the field's extremes) so themed zones stay special.
func region_at(bx: int, by: int) -> int:
	# Reuse _biome_noise (freq 0.0016) at 0.5× rate + offset → an even broader 2-D field.
	var r := _biome_noise.get_noise_2d(float(bx) * 0.5 - 4200.0, float(by) * 0.5 + 5100.0)
	if r < -0.34:
		return REGION_ICY
	if r > 0.34:
		return REGION_ASHEN
	# A second decorrelated sample splits the mid-band into lush / crystal pockets, so
	# these two don't merely ring the icy/ashen extremes but form their own zones.
	if r > -0.10 and r < 0.12:
		var s := _biome_noise.get_noise_2d(float(bx) * 0.5 + 8800.0, float(by) * 0.5 - 2600.0)
		if s < -0.26:
			return REGION_LUSH
		if s > 0.26:
			return REGION_CRYSTAL
	return REGION_NORMAL


## Public surface-row accessor (used by the lighting system).
func get_surface_row(bx: int) -> int:
	return _surface_row_at(bx)


## World seed accessor (used by StructureGenerator so structures share the seed).
func get_seed() -> int:
	return _seed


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
		if biome == BIOME_DESERT:
			return Blocks.SAND
		if biome == BIOME_SNOW:
			return Blocks.SNOW
		if biome == BIOME_CORRUPT:
			return Blocks.CORRUPT_GRASS
		if biome == BIOME_JUNGLE:
			return Blocks.JUNGLE_GRASS
		if biome == BIOME_ALIEN:
			return Blocks.ALIEN_GRASS   # --- ADDED: alien-biome wave --- teal alien topsoil cap
		return Blocks.GRASS

	if depth <= 4:
		# Carve caves near surface only rarely (raised 0.72→0.78: tighter near-surface pockets)
		if _is_cave(bx, by, 0.78):
			return Blocks.AIR
		if biome == BIOME_DESERT:
			return Blocks.SAND if depth <= 3 else Blocks.STONE
		if biome == BIOME_SNOW:
			return Blocks.SNOW if depth <= 2 else Blocks.DIRT   # snow crust over frozen dirt
		if biome == BIOME_CORRUPT:
			return Blocks.FLESH_STONE if depth <= 3 else Blocks.STONE   # flesh-infected crust
		if biome == BIOME_ALIEN:
			return Blocks.ALIEN_DIRT if depth <= 3 else Blocks.ALIEN_STONE   # alien subsoil → alien rock
		return Blocks.DIRT   # plains/forest/jungle share earthy subsurface

	# ── Stone layer ───────────────────────────────────────────────────────────
	# Deep stone / hellstone near bottom
	var from_bottom := WORLD_HEIGHT - 1 - by
	if from_bottom <= 5:
		return Blocks.BEDROCK
	if from_bottom <= 20:
		return _hellstone_or_deepstone(bx, by)

	# Cave carving: blob pockets (Perlin threshold) OR winding worm TUNNELS that connect
	# them into a navigable system. Tunnels start a bit below the surface crust.
	# Cavern threshold raised 0.65→0.72 so only stronger noise carves → smaller, less
	# hollow caverns (still connected by the worm tunnels below).
	if _is_cave(bx, by, 0.72) or (depth > 8 and from_bottom > 22 and _is_tunnel(bx, by)):
		return Blocks.AIR

	# Ore veins
	var ore := _ore_at(bx, by, depth)
	if ore != Blocks.AIR:
		return ore

	# --- ADDED: O Eco de Core-9 wave --- depth-based biome theming.
	# A SMALL, bounded fraction of plain stone/deepstone is re-skinned per narrative
	# band: Jardins de Silício (rows ~179-317) → SILICON_STONE; Abismo Senciente
	# (rows ~317-511) → FLESH_STONE. Driven by a dedicated decorrelated noise sample
	# so the patches cluster organically; ores/caves/liquids are already resolved.
	var tn := _ore_noise.get_noise_2d(float(bx) + 3000.0, float(by) - 3000.0)
	if by >= 317 and by < WORLD_HEIGHT - 6 and tn > 0.62:
		return Blocks.FLESH_STONE
	if by >= 179 and by < 317 and tn > 0.64:
		return Blocks.SILICON_STONE

	# --- ADDED: alien-biome wave --- alien underground. In an ALIEN column the whole rock
	# column below the subsoil reads as ALIEN_STONE (so the biome is a complete, cohesive
	# vertical zone — its own ground/colour top-to-bottom — not a surface recolour). Gated to
	# the upper-mid underground (by < 179) so the deep narrative bands (Jardins de Silício /
	# Abismo) keep their identity below; placed BEFORE the region re-skin so alien wins its
	# columns outright. Glowing ALIEN_CRYSTAL clusters are embedded in the wall via a
	# decorrelated VALUE-ish sample of the vein field, so they appear in any chunk pipeline
	# (no reliance on place_crystals) yet stay sparse — clusters, not a crystal wall.
	if biome == BIOME_ALIEN and depth > 0 and by < 179:
		if _vein_noise.get_noise_2d(float(bx) - 6400.0, float(by) + 6400.0) > 0.55:
			return Blocks.ALIEN_CRYSTAL
		return Blocks.ALIEN_STONE

	# --- ADDED: underground-variety wave --- regional ("cave biome") stone re-skin.
	# A bounded, PATCHY fraction of the remaining plain stone is recoloured to match the
	# local underground region, so different stretches read distinct without new blocks.
	# Runs only well below the crust (depth > 6) and ABOVE the narrative depth-bands (by <
	# 179), so it themes the broad upper-mid underground without muddying the Jardins de
	# Silício / Abismo bands. The patch gate reuses `tn` (no extra noise sample) →
	# contiguous blotches, never a solid wall of one material. CRYSTAL keeps normal stone
	# (its identity is the denser GLOW_CRYSTAL décor, handled in place_crystals).
	if depth > 6 and by < 179:
		var region := region_at(bx, by)
		if tn > -0.20 and tn < 0.50:        # ~middle band of the field → a minority of cells
			if region == REGION_ICY:
				return Blocks.SNOW
			if region == REGION_LUSH:
				return Blocks.JUNGLE_GRASS
			if region == REGION_ASHEN:
				return Blocks.ASH

	# Default stone (deepstone at depth > 160)
	if depth > 160:
		return Blocks.DEEPSTONE
	return Blocks.STONE


func _is_cave(bx: int, by: int, threshold: float) -> bool:
	var n := _cave_noise.get_noise_2d(float(bx), float(by))
	return n > threshold


## A winding tunnel: the worm field's near-zero contour forms continuous lines through the
## rock, so carving |noise| < width yields connected corridors (not isolated blobs).
func _is_tunnel(bx: int, by: int) -> bool:
	# Half-width narrowed 0.045→0.034 so corridors are a bit tighter (still continuous,
	# since they still straddle the worm field's zero contour — just slimmer).
	return absf(_worm_noise.get_noise_2d(float(bx), float(by))) < 0.034


func _hellstone_or_deepstone(bx: int, by: int) -> int:
	var n := _ore_noise.get_noise_2d(float(bx), float(by))
	return Blocks.HELLSTONE if n > 0.2 else Blocks.DEEPSTONE


func _ore_at(bx: int, by: int, depth: int) -> int:
	# Each metal samples the vein field at its OWN offset, so the ores form independent
	# clusters with OVERLAPPING depth bands — a given depth can turn up several metals,
	# which reads far richer than the old single-noise nested bands.
	if depth >= 6  and depth <= 46  and _vein_noise.get_noise_2d(float(bx), float(by)) > 0.46:
		return Blocks.COAL
	if depth >= 10 and depth <= 72  and _vein_noise.get_noise_2d(float(bx) + 480.0, float(by) + 520.0) > 0.48:
		return Blocks.COPPER_ORE
	if depth >= 18 and depth <= 98  and _vein_noise.get_noise_2d(float(bx) - 520.0, float(by) + 880.0) > 0.50:
		return Blocks.IRON_ORE
	if depth >= 26 and depth <= 124 and _vein_noise.get_noise_2d(float(bx) + 880.0, float(by) - 540.0) > 0.54:
		return Blocks.SILVER_ORE
	if depth >= 34 and depth <= 160 and _vein_noise.get_noise_2d(float(bx) - 900.0, float(by) - 920.0) > 0.58:
		return Blocks.GOLD_ORE
	# Aetherium veins use a decorrelated sample so they form their own clusters. Raw
	# spans a broad depth (rows ~120-340); pure only in the deep Abismo (rows ~340-500).
	var an := _ore_noise.get_noise_2d(float(bx) - 2000.0, float(by) + 2000.0)
	if by >= 340 and by <= 500 and an > 0.40: return Blocks.PURE_AETHERIUM_ORE
	if by >= 120 and by <= 340 and an > 0.46: return Blocks.AETHERIUM_ORE
	# Hardmode ores only generate after the flesh-wall enables hardmode (defaults off),
	# decorrelated so they form their own deep veins.
	if Progression.hardmode:
		var hn := _ore_noise.get_noise_2d(float(bx) + 1000.0, float(by) - 1000.0)
		if depth >= 60  and depth <= 200 and hn > 0.42: return Blocks.MITHRIL_ORE
		if depth >= 110               and hn > 0.48: return Blocks.ADAMANTITE_ORE
	# Scatter: a sprinkle of lone, depth-appropriate nuggets so no dig is fruitless.
	if _scatter_noise.get_noise_2d(float(bx), float(by)) > 0.74:
		if depth >= 34: return Blocks.GOLD_ORE
		if depth >= 18: return Blocks.IRON_ORE
		if depth >= 10: return Blocks.COPPER_ORE
		if depth >= 6:  return Blocks.COAL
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


## Max canopy half-extent (round crown reaches rad+1 ≤ 5) plus a margin; a tree rooted
## within this many columns of a chunk edge can still spill its canopy into the chunk.
const TREE_REACH := 6

## Places trees in a chunk after terrain generation (mutates data array).
## Trees are decided PER COLUMN deterministically (not by a per-chunk sequential RNG), so
## a canopy from a tree rooted in a neighbouring column/chunk still draws the part that
## overlaps THIS chunk — fixing the bare-trunk "poles" left when a crown crossed a chunk
## boundary. Mirrors the deterministic lattice used by liquids/structures.
var legacy_grove := false

func place_trees(chunk_pos: Vector2i, data: PackedByteArray) -> void:
	var base_bx := chunk_pos.x * CHUNK_SIZE
	var base_by := chunk_pos.y * CHUNK_SIZE

	# Scan a column band WIDER than the chunk so neighbour-rooted canopies overlap inward.
	for bx in range(base_bx - TREE_REACH, base_bx + CHUNK_SIZE + TREE_REACH):
		if bx <= 0 or bx >= WORLD_WIDTH - 1:
			continue
		var surf := _surface_row_at(bx)
		# Surface block == what generate_chunk wrote at depth 0 (recomputed so columns in
		# neighbouring chunks can be evaluated without their data array; depth-0 is never
		# cave-carved and trees run before liquids/structures, so this is exact).
		var surf_block := _get_block(bx, surf)

		# --- ADDED: desert + alien-biome surface décor ---
		# Single-COLUMN surface props placed here (in the tree pass, which both chunk
		# pipelines call) so non-temperate biomes aren't bare. Each prop occupies only its
		# own column, so — unlike tree canopies — there is no cross-chunk spill: _decor_set
		# writes a cell only when it falls inside THIS chunk and lands on AIR, and every
		# chunk evaluates the same per-column deterministic RNG, so neighbours agree. Done
		# before the grass gate below (which `continue`s on non-grass surfaces).
		if surf_block == Blocks.SAND:
			_place_desert_surface(data, base_bx, base_by, bx, surf)
			continue   # desert has no trees; décor handled above
		if surf_block == Blocks.ALIEN_GRASS:
			_place_alien_surface(data, base_bx, base_by, bx, surf)
			continue   # alien biome has no normal trees; crystals handled above

		if surf_block != Blocks.GRASS and surf_block != Blocks.CORRUPT_GRASS \
				and surf_block != Blocks.JUNGLE_GRASS and surf_block != Blocks.SNOW:
			continue

		# Per-COLUMN deterministic RNG: every chunk that touches this tree agrees on it.
		var rng := RandomNumberGenerator.new()
		rng.seed = (hash(bx) * 2654435761) ^ (_seed * 40503)

		# Per-biome tree style: density, canopy material, trunk height, crown size, vines.
		var biome := biome_at(bx)
		var slot_chance := 0.4
		var slot_w := 10                            # plains: sparse, wide spacing
		var leaf_block := Blocks.LEAVES
		var trunk_min := 4
		var trunk_max := 7
		var rad_min := 2
		var rad_max := 3
		var vines := false
		var is_pine := false
		match biome:
			BIOME_FOREST:
				slot_chance = 0.85; slot_w = 6      # a real wood: trees ~every 7 cols, gaps of sky
			BIOME_DESERT:
				slot_chance = 0.0
			BIOME_CORRUPT:
				slot_chance = 0.7; slot_w = 7       # twisted infected trees
				leaf_block = Blocks.CORRUPT_LEAVES
			BIOME_JUNGLE:
				slot_chance = 0.92; slot_w = 4      # dense lush canopy, but trunks still distinct
				trunk_min = 6
				trunk_max = 10
				rad_min = 3
				rad_max = 4
				vines = true
			BIOME_SNOW:
				slot_chance = 0.55; slot_w = 9      # scattered snowy conifers (let snow show)
				trunk_min = 4
				trunk_max = 6
				is_pine = true
		# SEPARATED trees: a per-biome slot lattice allows at most ONE tree per slot_w-wide slot,
		# at a deterministic central offset, so trunks never pack into a wall and sky shows
		# between crowns. The slot decision is keyed only to the slot index (every chunk agrees).
		var slot := floori(float(bx) / float(slot_w))
		var slot_rng := RandomNumberGenerator.new()
		slot_rng.seed = (hash(slot) * 2654435761) ^ (_seed * 92821) ^ (slot_w * 2246822519)
		var tree_offset := 1 + (slot_rng.randi() % (slot_w - 2))
		if slot_rng.randf() >= slot_chance or bx != slot * slot_w + tree_offset:
			continue

		# The crash site is a clearing. Keep the exact lattice for worlds saved
		# before this update: their block edits still refer to the original trees.
		if not legacy_grove and absi(bx - (WORLD_WIDTH >> 1)) < 9:
			continue
		var trunk_h := rng.randi_range(trunk_min, trunk_max)
		for dy in range(1, trunk_h + 1):
			_tree_set(data, base_bx, base_by, bx, surf - dy, Blocks.TREE_TRUNK, true)

		# Flared roots + a couple of leafy side branches give broadleaf trees a real
		# silhouette instead of a bare pole (Terraria-style). Firs keep a clean narrow
		# bole. All via _tree_set, so they're chunk-clip-safe and only land on air.
		if not is_pine and legacy_grove:
			if rng.randf() < 0.7:
				_tree_set(data, base_bx, base_by, bx - 1, surf - 1, Blocks.TREE_TRUNK, false)
			if rng.randf() < 0.7:
				_tree_set(data, base_bx, base_by, bx + 1, surf - 1, Blocks.TREE_TRUNK, false)
			if trunk_h >= 5:
				for _bi in range(rng.randi_range(0, 2)):
					var brow := surf - rng.randi_range(2, trunk_h - 2)
					var bdir := 1 if rng.randf() < 0.5 else -1
					_tree_set(data, base_bx, base_by, bx + bdir, brow, Blocks.TREE_TRUNK, false)
					_tree_set(data, base_bx, base_by, bx + bdir, brow - 1, leaf_block, false)
					_tree_set(data, base_bx, base_by, bx + bdir * 2, brow, leaf_block, false)

		var canopy_cy := surf - trunk_h - 1
		var rad := rng.randi_range(rad_min, rad_max)
		if is_pine:
			# Conifer: stacked triangular tiers of dark needles narrowing to a point, so
			# tundra trees read as snowy firs rather than round broadleaf crowns. The base
			# tiers wrap the upper trunk; the lower trunk stays bare.
			var tiers := rng.randi_range(5, 7)
			for t in range(tiers):
				var wy := canopy_cy + 2 - t            # base overlaps upper trunk, apex above
				var half := maxi(2 - t / 2, 0)         # 2,2,1,1,0.. stepped fir silhouette
				for ddx in range(-half, half + 1):
					_tree_set(data, base_bx, base_by, bx + ddx, wy, leaf_block, false)
		else:
			# Varied leafy crown so no two trees look alike: a per-tree style stretches the
			# oval tall / broad / compact, and a few edge cells drop out for an organic,
			# non-identical silhouette. All draws use the per-column rng (deterministic, so
			# every chunk that stamps this tree produces the exact same leaves).
			var style := rng.randi() % 4
			var sx := 1.0 if legacy_grove else 1.23
			var sy := 1.0 if legacy_grove else 1.15
			var thr := 1.15
			match style:
				1: sy = 0.72 if legacy_grove else 0.96; thr = 1.06               # tall, narrow crown
				2: sx = 0.72 if legacy_grove else 1.06                           # broad, spreading crown
				3: rad = maxi(rad - 1, 1); thr = 1.28  # small, dense bush
			for ldy in range(-rad - 1, rad + 1):
				for ldx in range(-rad - 1, rad + 2):
					var nx := (float(ldx) / float(rad + 1)) * sx
					var ny := (float(ldy) / float(rad + 1)) * sy
					var d2 := nx * nx + ny * ny
					if d2 > thr:
						continue                       # round the crown's corners off
					if d2 > 0.72 and rng.randf() < 0.22 and legacy_grove:
						continue                       # nibble the edge → organic, varied outline
					_tree_set(data, base_bx, base_by, bx + ldx, canopy_cy + ldy, leaf_block, false)

		# Jungle: vines dangling beside the trunk from the canopy down toward the ground.
		if vines:
			for vdx: int in [-rad, rad]:
				var vcol := bx + vdx
				var ground := _surface_row_at(vcol)       # don't dangle into the ground
				var vlen := rng.randi_range(3, 6)
				for vd in range(vlen):
					var vy := canopy_cy + 1 + vd
					if vy >= ground:
						break
					var lx := vcol - base_bx
					var ly := vy - base_by
					if lx < 0 or lx >= CHUNK_SIZE or ly < 0 or ly >= CHUNK_SIZE:
						continue
					if data[ly * CHUNK_SIZE + lx] == Blocks.AIR:
						data[ly * CHUNK_SIZE + lx] = leaf_block


## Writes a tree cell into (wx,wy) only if it lies in THIS chunk. Leaves (force=false)
## fall only on air or trunk so terrain/structures aren't disturbed; trunk writes
## (force=true) overwrite unconditionally. Cells outside the chunk are left to whichever
## chunk owns them — it runs the same deterministic pass and stamps its overlapping share.
func _tree_set(data: PackedByteArray, base_bx: int, base_by: int, wx: int, wy: int, block: int, force: bool) -> void:
	var lx := wx - base_bx
	var ly := wy - base_by
	if lx < 0 or lx >= CHUNK_SIZE or ly < 0 or ly >= CHUNK_SIZE:
		return
	if not force:
		var cell: int = data[ly * CHUNK_SIZE + lx]
		if cell != Blocks.AIR and cell != Blocks.TREE_TRUNK:
			return
	data[ly * CHUNK_SIZE + lx] = block


# --- ADDED: desert + alien-biome surface décor ---
## Single-cell décor writer: writes (wx,wy) only when it lies in THIS chunk AND the cell is
## empty AIR. Mirrors _tree_set(force=false) but is used for the single-column surface props
## of the desert/alien passes — anything off-chunk is left to the chunk that owns it (which
## runs the identical deterministic pass). Returns whether it wrote, so callers can stop a
## stacked column the moment it leaves the chunk or hits something.
func _decor_set(data: PackedByteArray, base_bx: int, base_by: int, wx: int, wy: int, block: int) -> bool:
	var lx := wx - base_bx
	var ly := wy - base_by
	if lx < 0 or lx >= CHUNK_SIZE or ly < 0 or ly >= CHUNK_SIZE:
		return false
	if data[ly * CHUNK_SIZE + lx] != Blocks.AIR:
		return false
	data[ly * CHUNK_SIZE + lx] = block
	return true


## Desert surface life: scatters CACTUS columns (1–3 tall) on the sand, plus the very
## occasional surface ROCK (a lone STONE resting on the sand). Per-COLUMN deterministic RNG
## so every chunk that evaluates this column agrees; sparse so the desert stays open, not
## crowded. Each prop is a single column (cross-chunk-safe via _decor_set). The cactus
## stands in the air rows directly above the sand top (`surf`).
func _place_desert_surface(data: PackedByteArray, base_bx: int, base_by: int, bx: int, surf: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = ((hash(bx) * 2654435761) ^ (_seed * 40503)) ^ 0xCAC7
	var roll := rng.randf()
	if roll < 0.08:
		# Cactus column: grow upward from the sand surface.
		var h := rng.randi_range(1, 3)
		for dy in range(1, h + 1):
			if not _decor_set(data, base_bx, base_by, bx, surf - dy, Blocks.CACTUS):
				break   # blocked or left the chunk → stop the column
	elif roll < 0.10:
		# Rare lone surface rock (a weathered boulder on the dunes).
		_decor_set(data, base_bx, base_by, bx, surf - 1, Blocks.STONE)


## Alien surface life: scatters glowing ALIEN_CRYSTAL spires (1–2 tall) on the alien
## topsoil so the biome surface reads eerie and lit, not a flat teal field. Same
## per-COLUMN deterministic, single-column, cross-chunk-safe pattern as the desert pass.
func _place_alien_surface(data: PackedByteArray, base_bx: int, base_by: int, bx: int, surf: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = ((hash(bx) * 2654435761) ^ (_seed * 40503)) ^ 0xA11E7
	if rng.randf() >= 0.10:
		return
	var h := rng.randi_range(1, 2)
	for dy in range(1, h + 1):
		if not _decor_set(data, base_bx, base_by, bx, surf - dy, Blocks.ALIEN_CRYSTAL):
			break


# --- ADDED: foraging wave ────────────────────────────────────────────────────
## Sprinkles forageable berry bushes (Blocks.BERRY_BUSH) on temperate grass surfaces,
## giving the surface a renewable-feeling food source to gather. A bush is a single
## non-solid décor cell in the air directly above a grass top.
##
## CROSS-CHUNK SAFETY: a bush occupies exactly ONE column (unlike trees, whose canopies
## span columns), so it can only ever land in the chunk that owns that column — there is
## no inter-chunk overlap to reconcile. We still seed the RNG PER ABSOLUTE COLUMN (never
## global randf), so the decision for column bx is identical no matter which chunk asks,
## matching place_trees' deterministic style. Runs AFTER place_trees, so the air cell of a
## tree-trunk column is already TREE_TRUNK and the AIR check below skips it automatically.
func place_berry_bushes(chunk_pos: Vector2i, data: PackedByteArray) -> void:
	var base_bx := chunk_pos.x * CHUNK_SIZE
	var base_by := chunk_pos.y * CHUNK_SIZE

	for local_x in range(CHUNK_SIZE):
		var bx := base_bx + local_x
		if bx <= 0 or bx >= WORLD_WIDTH - 1:
			continue

		# Temperate biomes only: forests, plains and jungle. No desert/corrupt/snow.
		var biome := biome_at(bx)
		var bush_chance := 0.0
		match biome:
			BIOME_FOREST:
				bush_chance = 0.10   # lush undergrowth → bushes most common here
			BIOME_PLAINS:
				bush_chance = 0.08   # open grassland with scattered bushes
			BIOME_JUNGLE:
				bush_chance = 0.09   # dense greenery, plenty of fruit
			_:
				continue             # desert / corrupt / snow: no berry bushes

		# The surface cell holds grass; the bush stands in the air directly above it.
		var surf := _surface_row_at(bx)
		var surf_block := _get_block(bx, surf)
		if surf_block != Blocks.GRASS and surf_block != Blocks.JUNGLE_GRASS:
			continue                 # plains/forest write GRASS; jungle writes JUNGLE_GRASS

		var above := surf - 1        # air row the bush occupies
		var ly := above - base_by
		if ly < 0 or ly >= CHUNK_SIZE:
			continue                 # the grass top + its air cell aren't both in this chunk
		# Only on a genuinely empty cell: skips tree-trunk columns (trunk wrote here) and
		# anything else (liquids/structures run later, so this is plain AIR at this stage).
		if data[ly * CHUNK_SIZE + local_x] != Blocks.AIR:
			continue

		# Per-COLUMN deterministic RNG (every chunk that evaluates this column agrees).
		var rng := RandomNumberGenerator.new()
		rng.seed = (hash(bx) * 2654435761) ^ (_seed * 374761393)
		if rng.randf() >= bush_chance:
			continue

		data[ly * CHUNK_SIZE + local_x] = Blocks.BERRY_BUSH


# --- ADDED: surface flora wave ──────────────────────────────────────────────
## Scatters decorative ground cover — tufts of tall grass and clusters of wildflowers —
## across temperate grass so the surface reads alive instead of bare. Mirrors
## place_berry_bushes (per-column deterministic, skips occupied cells) but is far denser
## (it's common ground cover) and runs AFTER bushes/trees so it never overwrites them.
func place_surface_flora(chunk_pos: Vector2i, data: PackedByteArray) -> void:
	var base_bx := chunk_pos.x * CHUNK_SIZE
	var base_by := chunk_pos.y * CHUNK_SIZE

	for local_x in range(CHUNK_SIZE):
		var bx := base_bx + local_x
		if bx <= 0 or bx >= WORLD_WIDTH - 1:
			continue

		# Temperate biomes only (same as bushes); flowers favour open plains.
		var biome := biome_at(bx)
		var grass_chance := 0.0
		var flower_chance := 0.0
		match biome:
			BIOME_FOREST:
				grass_chance = 0.40
				flower_chance = 0.12
			BIOME_PLAINS:
				grass_chance = 0.34
				flower_chance = 0.16
			BIOME_JUNGLE:
				grass_chance = 0.48
				flower_chance = 0.06
			_:
				continue

		var surf := _surface_row_at(bx)
		var surf_block := _get_block(bx, surf)
		if surf_block != Blocks.GRASS and surf_block != Blocks.JUNGLE_GRASS:
			continue

		var above := surf - 1
		var ly := above - base_by
		if ly < 0 or ly >= CHUNK_SIZE:
			continue
		# Empty air only: skips tree-trunk columns + berry bushes (both placed earlier).
		if data[ly * CHUNK_SIZE + local_x] != Blocks.AIR:
			continue

		# Per-COLUMN deterministic RNG, salted so it doesn't correlate with the bush roll.
		var rng := RandomNumberGenerator.new()
		rng.seed = ((hash(bx) * 2654435761) ^ (_seed * 374761393)) ^ 0x5f3759df
		var roll := rng.randf()
		if roll < flower_chance:
			data[ly * CHUNK_SIZE + local_x] = Blocks.FLOWER
		elif roll < flower_chance + grass_chance:
			data[ly * CHUNK_SIZE + local_x] = Blocks.TALL_GRASS


# --- ADDED: beehive wave ────────────────────────────────────────────────────
## Hangs the occasional wild beehive under a forest/jungle canopy: rare + deterministic
## per column, it finds the lowest LEAVES cell in the column and drops a BEEHIVE in the
## open cell just below it. Runs AFTER place_trees (needs the canopy already stamped).
func place_beehives(chunk_pos: Vector2i, data: PackedByteArray) -> void:
	for local_x in range(CHUNK_SIZE):
		var bx := chunk_pos.x * CHUNK_SIZE + local_x
		if bx <= 0 or bx >= WORLD_WIDTH - 1:
			continue
		var biome := biome_at(bx)
		if biome != BIOME_FOREST and biome != BIOME_JUNGLE:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = ((hash(bx) * 2654435761) ^ (_seed * 374761393)) ^ 0x6EE71
		if rng.randf() >= 0.05:                 # ~5% of forest/jungle columns get a hive
			continue
		# Lowest LEAVES cell in this column (max local row that holds canopy).
		var lowest_leaf := -1
		for ly in range(CHUNK_SIZE):
			var lid: int = data[ly * CHUNK_SIZE + local_x]
			if lid == Blocks.LEAVES or lid == Blocks.CORRUPT_LEAVES:
				lowest_leaf = ly
		if lowest_leaf < 0:
			continue
		var hy := lowest_leaf + 1                # hang it in the open cell below the canopy
		if hy >= CHUNK_SIZE:
			continue
		if data[hy * CHUNK_SIZE + local_x] != Blocks.AIR:
			continue
		data[hy * CHUNK_SIZE + local_x] = Blocks.BEEHIVE


# --- ADDED: World & Exploration wave ────────────────────────────────────────
## Places water pools and lava lakes as STATIC tiles, then runs the classic
## Terraria obsidian post-pass where the two touch.  Rather than relying on rare
## pre-existing caves (which left liquids virtually never spawning), this carves
## DEDICATED bowl-shaped pockets driven by deterministic per-chunk noise/RNG and
## fills the lower part bottom-up so pools have visible depth.  A fraction of
## lava lakes get a thin water cap so the contact converts to obsidian.
func place_liquids(chunk_pos: Vector2i, data: PackedByteArray) -> void:
	# Two depth bands, measured below the average surface row:
	#   water : shallow-to-mid underground   (depth 14 .. 150 below surface)
	#   lava  : deep underground / hell layer (depth 150+ and not in bedrock)
	var lava_band_top := SURFACE_ROW + 150
	var deepest_open  := WORLD_HEIGHT - 22   # keep lakes out of the bedrock floor

	# One candidate pool per ~grid cell; the cell is keyed on absolute block
	# coords so neighbouring chunks agree on the same pool deterministically.
	# We sample a coarse grid of potential pool centres and carve any whose
	# centre noise clears the bar, then stamp the part of that pool overlapping
	# this chunk.  Pool centres live on an 18-block lattice.
	var base_bx := chunk_pos.x * CHUNK_SIZE
	var base_by := chunk_pos.y * CHUNK_SIZE
	const LATTICE := 18

	# --- ADDED: surface water wave --- shallow surface ponds / oases (see _stamp_surface_pond).
	# Carved on a WIDE column lattice so they're occasional, BEFORE the underground pools so the
	# shared _drain_floating_water sweep at the end also validates them (any water cell that
	# ends up unsupported over a dip drains, leaving only contained basins). Surface ponds span
	# columns but only a few rows tall, so the relevant lattice is horizontal.
	const SURF_LATTICE := 44
	var sgx0 := int(floor(float(base_bx - 9) / SURF_LATTICE))
	var sgx1 := int(floor(float(base_bx + CHUNK_SIZE - 1 + 9) / SURF_LATTICE))
	for sgx in range(sgx0, sgx1 + 1):
		_stamp_surface_pond(sgx, SURF_LATTICE, base_bx, base_by, data)

	# Range of lattice cells whose pools could overlap this chunk (radius ≤ 9).
	var gx0 := int(floor(float(base_bx - 9) / LATTICE))
	var gx1 := int(floor(float(base_bx + CHUNK_SIZE - 1 + 9) / LATTICE))
	var gy0 := int(floor(float(base_by - 9) / LATTICE))
	var gy1 := int(floor(float(base_by + CHUNK_SIZE - 1 + 9) / LATTICE))

	for gy in range(gy0, gy1 + 1):
		for gx in range(gx0, gx1 + 1):
			_stamp_pool(gx, gy, LATTICE, base_bx, base_by, lava_band_top, deepest_open, data)

	_obsidian_pass(data)
	_drain_floating_water(base_bx, base_by, data)


## Carves and fills one lattice-cell pool, writing only the tiles that fall
## inside the chunk whose origin is (base_bx, base_by).  Deterministic per cell.
func _stamp_pool(gx: int, gy: int, lattice: int, base_bx: int, base_by: int,
		lava_band_top: int, deepest_open: int, data: PackedByteArray) -> void:
	# Per-cell RNG (independent of chunk so the pool is identical from any chunk).
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(Vector2i(gx, gy)) * 2654435761) ^ (_seed * 40503)

	# Jitter the centre within the cell so pools don't sit on a rigid grid.
	var cx := gx * lattice + rng.randi_range(2, lattice - 3)
	var cy := gy * lattice + rng.randi_range(2, lattice - 3)

	# Depth gate: pools only underground (avoid surface/sky and bedrock).
	var surf_c := _surface_row_at(cx)
	if cy < surf_c + 14:
		return
	if cy > deepest_open:
		return

	var is_lava := cy >= lava_band_top
	# Spawn probability tuned per band (noise + RNG keeps it deterministic but
	# organic).  Water is more common than lava.
	var pool_noise := _liquid_noise.get_noise_2d(float(cx) * 0.5, float(cy) * 0.5)
	var spawn_chance := 0.04 if is_lava else 0.13
	if pool_noise < 0.0:
		spawn_chance *= 0.5
	if rng.randf() > spawn_chance:
		return

	# Bowl dimensions.  Half-width a bit larger than half-height → wide shallow
	# pools.  Liquid fills from the bottom up to ~fill_frac of the bowl height.
	var rx := rng.randi_range(3, 7)
	var ry := rng.randi_range(2, 4)
	var fill_frac := rng.randf_range(0.45, 0.8)
	var liquid: int = Blocks.LAVA if is_lava else Blocks.WATER

	# Occasionally cap a lava lake with a thin water layer so the contact tiles
	# convert to obsidian in _obsidian_pass (worldgen obsidian, classic style).
	var water_cap := is_lava and rng.randf() < 0.22

	var top    := cy - ry            # bowl rim row (open air above liquid)
	var bottom := cy + ry            # bowl floor row
	var fill_top := bottom - int(round(float(bottom - top) * fill_frac))

	for wy in range(top, bottom + 1):
		var ly := wy - base_by
		if ly < 0 or ly >= CHUNK_SIZE:
			continue
		# Elliptical horizontal extent for this row (narrower toward the floor).
		var dy := float(wy - cy) / float(ry)
		var span := 1.0 - dy * dy
		if span <= 0.0:
			continue
		var half := int(round(sqrt(span) * float(rx)))
		for wx in range(cx - half, cx + half + 1):
			var lx := wx - base_bx
			if lx < 0 or lx >= CHUNK_SIZE:
				continue
			# Never carve above the local surface (no open-sky scars).
			if wy <= _surface_row_at(wx) + 2:
				continue
			if wy >= WORLD_HEIGHT - 6:
				continue                     # protect the bedrock band
			var idx := ly * CHUNK_SIZE + lx
			if wy >= fill_top:
				data[idx] = liquid           # filled lower portion
			else:
				data[idx] = Blocks.AIR       # carved air headroom above liquid

	# Stamp a thin water cap one row above the lava surface to seed obsidian.
	if water_cap:
		var cap_y := fill_top - 1
		var ly2 := cap_y - base_by
		if ly2 >= 0 and ly2 < CHUNK_SIZE and cap_y > _surface_row_at(cx) + 2:
			var dy2 := float(cap_y - cy) / float(ry)
			var span2 := 1.0 - dy2 * dy2
			if span2 > 0.0:
				var half2 := int(round(sqrt(span2) * float(rx)))
				for wx in range(cx - half2, cx + half2 + 1):
					var lx2 := wx - base_bx
					if lx2 >= 0 and lx2 < CHUNK_SIZE:
						data[ly2 * CHUNK_SIZE + lx2] = Blocks.WATER


# --- ADDED: surface water wave ─────────────────────────────────────────────
## Carves ONE shallow surface pond (or desert oasis) for a column-lattice cell and stamps
## the part overlapping this chunk. Deterministic per cell (keyed on absolute coords) so
## neighbouring chunks carve the identical basin. Contained-by-construction: the basin is a
## bowl dug DOWN into the existing solid ground, every water column gets an explicit SOLID
## floor beneath its deepest cell, and the cells just above the water are cleared to AIR for
## an open surface. The shared _drain_floating_water sweep (run after this) is the safety
## net — any water that still lacks support over a freak terrain dip is removed — so ponds
## never float. Only PLAINS / FOREST (basins) and DESERT (oasis) host them; kept occasional.
func _stamp_surface_pond(sgx: int, lattice: int, base_bx: int, base_by: int, data: PackedByteArray) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(sgx) * 2654435761) ^ (_seed * 1572869) ^ 0x90D5

	# Jittered centre column within the cell.
	var cx := sgx * lattice + rng.randi_range(4, lattice - 5)
	if cx <= 1 or cx >= WORLD_WIDTH - 2:
		return

	# Biome gate: ponds in plains/forest; an oasis in the desert. Elsewhere none.
	var biome := biome_at(cx)
	var is_oasis := biome == BIOME_DESERT
	if biome != BIOME_PLAINS and biome != BIOME_FOREST and not is_oasis:
		return

	# Occasional: a per-cell roll. Oases are rarer (a desert should stay mostly dry).
	var chance := 0.30 if is_oasis else 0.45
	if rng.randf() > chance:
		return

	var surf_c := _surface_row_at(cx)
	if surf_c < 6:
		return

	# Bowl: half-width a bit larger than depth → wide shallow water. Water TOP sits one row
	# below the centre ground (a recessed basin); each column's depth tapers to the edges.
	var rx := rng.randi_range(3, 7)
	var max_depth := rng.randi_range(2, 4)
	var ground_block: int = Blocks.SAND if is_oasis else Blocks.DIRT
	var water_top := surf_c + 1

	for wx in range(cx - rx, cx + rx + 1):
		if wx <= 1 or wx >= WORLD_WIDTH - 2:
			continue
		var fdx := float(wx - cx) / float(rx)
		var span := 1.0 - fdx * fdx
		if span <= 0.0:
			continue
		var col_depth := maxi(1, int(round(float(max_depth) * span)))
		var basin_floor := water_top + col_depth      # first SOLID row beneath the water

		# Water column: from the water surface down to just above the basin floor.
		for wy in range(water_top, basin_floor):
			var ly := wy - base_by
			var lx := wx - base_bx
			if lx < 0 or lx >= CHUNK_SIZE or ly < 0 or ly >= CHUNK_SIZE:
				continue
			data[ly * CHUNK_SIZE + lx] = Blocks.WATER

		# Force the floor (and the cell below it) SOLID so the basin holds water and the
		# drain sweep keeps it. Writes only inside the chunk.
		for gy in range(basin_floor, basin_floor + 2):
			var gly := gy - base_by
			var glx := wx - base_bx
			if glx < 0 or glx >= CHUNK_SIZE or gly < 0 or gly >= CHUNK_SIZE:
				continue
			var cur: int = data[gly * CHUNK_SIZE + glx]
			if not Blocks.is_solid(cur):
				data[gly * CHUNK_SIZE + glx] = ground_block

		# Open the lip: clear the two rows just above the water surface so the pond is
		# exposed (carve away any ground mound right over the basin mouth). These rows lie
		# at/above the recessed water surface within the pond footprint, so clearing them
		# only removes a low mound over the mouth; where terrain is already lower the cells
		# are AIR and the write is a no-op.
		for ay in range(water_top - 2, water_top):
			var aly := ay - base_by
			var alx := wx - base_bx
			if alx < 0 or alx >= CHUNK_SIZE or aly < 0 or aly >= CHUNK_SIZE:
				continue
			data[aly * CHUNK_SIZE + alx] = Blocks.AIR

	# Oasis greenery: a couple of grass tufts on the damp sand rim flanking the water, so
	# the desert pool reads as a little oasis rather than a bare puddle. Non-solid, on AIR
	# directly above a solid rim cell; cross-chunk-safe via the in-chunk check.
	if is_oasis:
		for ox: int in [cx - rx - 1, cx - rx, cx + rx, cx + rx + 1]:
			if ox <= 1 or ox >= WORLD_WIDTH - 2:
				continue
			if rng.randf() >= 0.5:
				continue
			var osurf := _surface_row_at(ox)
			var aly := (osurf - 1) - base_by
			var alx := ox - base_bx
			if alx < 0 or alx >= CHUNK_SIZE or aly < 0 or aly >= CHUNK_SIZE:
				continue
			var below: int = _get_block(ox, osurf)
			if data[aly * CHUNK_SIZE + alx] == Blocks.AIR and Blocks.is_solid(below):
				data[aly * CHUNK_SIZE + alx] = Blocks.TALL_GRASS


## Where a water tile is orthogonally adjacent to a lava tile, convert both
## contact tiles to obsidian (classic Terraria interaction). Local-only check.
func _obsidian_pass(data: PackedByteArray) -> void:
	var to_obsidian := {}
	for local_y in range(CHUNK_SIZE):
		for local_x in range(CHUNK_SIZE):
			if data[local_y * CHUNK_SIZE + local_x] != Blocks.WATER:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx := local_x + d.x
				var ny := local_y + d.y
				if nx < 0 or nx >= CHUNK_SIZE or ny < 0 or ny >= CHUNK_SIZE:
					continue
				if data[ny * CHUNK_SIZE + nx] == Blocks.LAVA:
					to_obsidian[local_y * CHUNK_SIZE + local_x] = true
					to_obsidian[ny * CHUNK_SIZE + nx] = true
	for i in to_obsidian:
		data[i] = Blocks.OBSIDIAN


## Removes FLOATING water — tiles with nothing solid holding them up. A water bowl is
## carved as an ellipse into whatever terrain existed, so when one lands over a cave/
## tunnel (or its thin edges / lava water-cap overhang a void) the lower cells end up with
## AIR beneath them and read as water hanging in mid-air. Rule (Terraria-correct): water
## may only rest on a solid floor or on more water; any water cell with AIR directly below
## drains. Iterated TOP-DOWN repeatedly so a whole unsupported column collapses — once the
## bottom cell drains, the one above it now has air below and drains too — leaving only
## water that bottoms out on solid (a real basin). Cheap: a few in-place sweeps over the
## CHUNK_SIZE² byte array, bounded by CHUNK_SIZE passes (no recursion, no allocations).
##
## Bottom chunk row: the supporting cell lives in the chunk below (not in `data`), so we
## consult the deterministic base terrain via _get_block — if that's solid the water is
## kept (it rests on the rock/soil of the next chunk), else it's a void and drains.
func _drain_floating_water(base_bx: int, base_by: int, data: PackedByteArray) -> void:
	var changed := true
	var guard := 0
	while changed and guard < CHUNK_SIZE:
		changed = false
		guard += 1
		for ly in range(CHUNK_SIZE):
			for lx in range(CHUNK_SIZE):
				var idx := ly * CHUNK_SIZE + lx
				if data[idx] != Blocks.WATER:
					continue
				var below_solid := false
				if ly + 1 < CHUNK_SIZE:
					var b: int = data[(ly + 1) * CHUNK_SIZE + lx]
					# Solid floor, or more water below (a stacked column rests on its base),
					# or lava below (a water cap legitimately sits on the lava surface).
					below_solid = Blocks.is_solid(b) or b == Blocks.WATER or b == Blocks.LAVA
				else:
					# Lowest row: support is in the chunk below — judge by base terrain.
					var bb: int = _get_block(base_bx + lx, base_by + ly + 1)
					below_solid = Blocks.is_solid(bb)
				if not below_solid:
					data[idx] = Blocks.AIR   # nothing under it → it was floating
					changed = true


## Places breakable pots on underground floors.  Deterministic per chunk+seed.
## Instead of throwing random darts that almost never hit a cave floor, we SCAN
## every column for air-resting-on-solid floor positions (cave floors, the rims
## of carved liquid pools, etc.) and place a few pots there.  If a chunk has no
## such floor, we carve a tiny nook so the chunk still hosts the odd pot.
func place_pots(chunk_pos: Vector2i, data: PackedByteArray) -> void:
	var base_bx := chunk_pos.x * CHUNK_SIZE
	var base_by := chunk_pos.y * CHUNK_SIZE
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(chunk_pos) * 2246822519) ^ (_seed * 668265263)

	# Gather every valid floor slot in this chunk (air with solid directly below,
	# underground, not in the protected bedrock band).
	var slots: Array[Vector2i] = []
	for lx in range(CHUNK_SIZE):
		for ly in range(CHUNK_SIZE - 1):
			var bx := base_bx + lx
			var by := base_by + ly
			if by < _surface_row_at(bx) + 6:
				continue                               # underground only
			if by >= WORLD_HEIGHT - 6:
				continue
			var here: int = data[ly * CHUNK_SIZE + lx]
			var below: int = data[(ly + 1) * CHUNK_SIZE + lx]
			if here == Blocks.AIR and Blocks.is_solid(below):
				slots.append(Vector2i(lx, ly))

	if slots.is_empty():
		# No natural floor — carve a small nook on a fraction of chunks so pots
		# aren't strictly gated on cave density.
		if rng.randf() > 0.35:
			return
		var lx := rng.randi_range(2, CHUNK_SIZE - 3)
		var ly := rng.randi_range(2, CHUNK_SIZE - 3)
		var bx := base_bx + lx
		var by := base_by + ly
		if by < _surface_row_at(bx) + 8 or by >= WORLD_HEIGHT - 6:
			return
		if not Blocks.is_solid(data[ly * CHUNK_SIZE + lx]):
			return
		data[ly * CHUNK_SIZE + lx] = Blocks.AIR        # nook the pot stands in
		data[(ly - 1) * CHUNK_SIZE + lx] = Blocks.AIR  # headroom above
		data[(ly + 1) * CHUNK_SIZE + lx] = Blocks.POT  # pot on the floor below
		return

	# Place pots PROPORTIONALLY to floor area: each slot independently rolls
	# POT_SLOT_CHANCE, so denser caves get more pots and sparse ones fewer —
	# without the old flat 1-3 per chunk that tripled density as tunnels grew.
	# Capped at POT_MAX_PER_CHUNK. Uses the same per-chunk seeded `rng`, so the
	# result stays deterministic per chunk+seed (no global randf()).
	var placed := 0
	for s: Vector2i in slots:
		if placed >= POT_MAX_PER_CHUNK:
			break
		if rng.randf() < POT_SLOT_CHANCE:
			data[s.y * CHUNK_SIZE + s.x] = Blocks.POT
			placed += 1


# --- ADDED: O Eco de Core-9 wave ────────────────────────────────────────────
## Plants glowing Aetherium crystal clusters on deep cave floors so descending is
## rewarding (each casts its own cyan light). Deterministic per chunk+seed; sparse
## and only well below the surface, so they read as special finds.
##
## --- ADDED: underground-variety wave --- now region-aware: a CRYSTAL region makes the
## clusters far more common (its defining feature), and ICY / LUSH regions get a subtle
## FLOOR accent — the ground tile under a cave floor is re-skinned to SNOW (frosty) or
## JUNGLE_GRASS (mossy), with the odd TALL_GRASS tuft in lush — so those stretches read
## distinct underfoot. The region is sampled ONCE at the chunk centre (regions are wide,
## a 16² chunk sits inside one), keeping this cheap and contiguous. No new block consts.
func place_crystals(chunk_pos: Vector2i, data: PackedByteArray) -> void:
	var base_bx := chunk_pos.x * CHUNK_SIZE
	var base_by := chunk_pos.y * CHUNK_SIZE
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(chunk_pos) * 911) ^ (_seed * 2246822519)

	var region := region_at(base_bx + CHUNK_SIZE / 2, base_by + CHUNK_SIZE / 2)
	# Crystal region: most chunks DO get crystals; elsewhere they stay rare specials.
	var chunk_gate: float = 0.78 if region == REGION_CRYSTAL else 0.32
	if rng.randf() > chunk_gate:
		return

	var slots: Array[Vector2i] = []
	for lx in range(CHUNK_SIZE):
		for ly in range(CHUNK_SIZE - 1):
			var bx := base_bx + lx
			var by := base_by + ly
			if by < _surface_row_at(bx) + 40:        # deep caves only
				continue
			if by >= WORLD_HEIGHT - 6:
				continue
			var here: int = data[ly * CHUNK_SIZE + lx]
			var below: int = data[(ly + 1) * CHUNK_SIZE + lx]
			if here == Blocks.AIR and Blocks.is_solid(below):
				slots.append(Vector2i(lx, ly))
	if slots.is_empty():
		return

	# CRYSTAL region grows the clusters; other regions keep the original sparse 1-2.
	var max_count: int = 4 if region == REGION_CRYSTAL else 2
	var count: int = min(rng.randi_range(1, max_count), slots.size())
	for _i in range(count):
		var pick := rng.randi_range(0, slots.size() - 1)
		var s: Vector2i = slots[pick]
		slots.remove_at(pick)
		data[s.y * CHUNK_SIZE + s.x] = Blocks.GLOW_CRYSTAL

	# Subtle FLOOR accents for ICY / LUSH on the REMAINING (non-crystal) floors. We
	# re-skin the SOLID GROUND beneath the floor (keeps the cave walkable) and, in lush,
	# sometimes stand a non-solid TALL_GRASS tuft in the open floor cell. Bounded by a
	# per-floor roll so it's a light dusting, not a wholesale repaint.
	if region == REGION_ICY or region == REGION_LUSH:
		var ground_block: int = Blocks.SNOW if region == REGION_ICY else Blocks.JUNGLE_GRASS
		for s2: Vector2i in slots:
			if rng.randf() >= 0.5:
				continue
			var gi := (s2.y + 1) * CHUNK_SIZE + s2.x      # the solid tile under the floor
			var g: int = data[gi]
			if g == Blocks.STONE or g == Blocks.DEEPSTONE:
				data[gi] = ground_block
			if region == REGION_LUSH and rng.randf() < 0.35:
				var fi := s2.y * CHUNK_SIZE + s2.x        # open floor cell above the ground
				if data[fi] == Blocks.AIR:
					data[fi] = Blocks.TALL_GRASS


## Sparsely embeds a recovered DATA_TERMINAL (quest chip) into solid stone in the
## Jardins de Silício band (rows ~179-317). Deterministic per chunk+seed and very
## rare (~1 every several dozen chunks in-band) so only a handful exist per world.
func place_data_terminals(chunk_pos: Vector2i, data: PackedByteArray) -> void:
	var base_bx := chunk_pos.x * CHUNK_SIZE
	var base_by := chunk_pos.y * CHUNK_SIZE

	# Chunk must overlap the Act II band at all.
	if base_by + CHUNK_SIZE <= 179 or base_by >= 317:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(chunk_pos) * 2654435761) ^ (_seed * 974711)
	if rng.randf() > 0.04:        # ~1 in 25 in-band chunks hosts a terminal
		return

	# Try a few cells; replace a solid, non-bedrock stone-ish tile in-band.
	for _attempt in range(16):
		var lx := rng.randi_range(0, CHUNK_SIZE - 1)
		var ly := rng.randi_range(0, CHUNK_SIZE - 1)
		var by := base_by + ly
		if by < 179 or by >= 317:
			continue
		var here: int = data[ly * CHUNK_SIZE + lx]
		# Embed in ordinary solid rock only (skip ores, bedrock, liquids, air).
		if here == Blocks.STONE or here == Blocks.DEEPSTONE or here == Blocks.SILICON_STONE:
			data[ly * CHUNK_SIZE + lx] = Blocks.DATA_TERMINAL
			return

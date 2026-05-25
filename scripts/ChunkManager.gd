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

# Worldgen structures (ruins/labs/…). Preloaded (not by class_name) for CLI safety.
const StructureGen := preload("res://scripts/StructureGenerator.gd")

# ── Node references ───────────────────────────────────────────────────────────
var _tilemap     : TileMap
var _liquid_tilemap : TileMap     # WATER/LAVA on their own layer so they can run a
                                  # wave shader (see res://water.gdshader) — otherwise
                                  # liquids read as flat static squares.
var _foliage_tilemap : TileMap    # LEAVES on their own layer so a wind-sway shader
                                  # (res://foliage.gdshader) makes the canopy rustle.
var _tileset     : TileSet
var _generator   : WorldGenerator
var _structures  : StructureGen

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

# ── Background walls (Lever 2) ────────────────────────────────────────────────
# A second TileMap painted BEHIND the foreground at every underground cell, so a
# dug-out cave reads as an enclosed space (textured rock backdrop) instead of a
# window onto the dark sky. Walls depend only on world position (depth band), are
# never touched by mining (they sit behind the air you carve), and carry no
# collision.
var _wall_tilemap   : TileMap
var _wall_tileset   : TileSet
var _wall_source_ids: Dictionary = {}   # wall_type → TileSetAtlasSource id
# Per-cell wall overrides (Vector2i → wall_type). Lets above-ground rooms (NPC
# huts) get a wall behind their interior so they read as enclosed cabins instead
# of a frame you see the sky through. Kept across save reloads (the village is
# rebuilt on every world start) so the backing persists.
var _wall_overrides : Dictionary = {}

const WALL_DIRT    := 0
const WALL_STONE   := 1
const WALL_SILICON := 2   # Jardins de Silício band (rows 179-316)
const WALL_FLESH   := 3   # Abismo Senciente band (rows 317+)
const WALL_DEEP    := 4   # near-bottom deepstone band
const WALL_WOOD    := 5   # warm plank backing for house interiors (override only)
const WALL_TYPES   := [WALL_DIRT, WALL_STONE, WALL_SILICON, WALL_FLESH, WALL_DEEP, WALL_WOOD]

# ── Edge overlay (Lever 1 — autotiling) ───────────────────────────────────────
# A second TileMap LAYER drawn on top of the base material, carrying neighbour-
# aware edge treatment (top rim-light, drop shadow, side/corner ambient
# occlusion) so the terrain silhouette reads as a sculpted 3-D mass instead of
# flat stacked squares. Material-agnostic: one 256-tile atlas keyed by an 8-bit
# air-neighbour mask, reused for every block. A separate grass-fringe atlas is
# stamped into AIR cells sitting directly above grass, softening the surface line.
const OVERLAY_LAYER   := 1
const FRINGE_VARIANTS := 16
var _edge_source_id   := -1
var _fringe_source_id := -1
var _water_surface_source_id := -1   # wavy bright crest drawn on top-exposed WATER cells

# ── Glowing crystals (Lever: rewarding deep caves) ────────────────────────────
# GLOW_CRYSTAL décor blocks each spawn a small additive cyan PointLight2D so the
# deep underground has glowing formations that light their surroundings, instead
# of flat dark stone. Lights are tracked per cell and freed on mine / chunk unload.
var _crystal_lights   : Dictionary = {}   # Vector2i → PointLight2D
var _lava_lights      : Dictionary = {}   # Vector2i → PointLight2D (exposed lava-surface glow)
# PLACED emissive blocks (torches/campfires/furnaces/windows the player or village
# put down — tracked in `changes`) each get a warm PointLight2D. Managed here, per
# cell, so they're freed on chunk unload and re-made on reload — no leak. (Previously
# Lighting created these on block_placed but only freed them on block_broken, so a
# light survived forever once its chunk evicted.)
var _block_lights     : Dictionary = {}   # Vector2i → PointLight2D
# Emissive blocks that should NOT cast a placed point-light (ores glow via HDR bloom
# only; crystal/lava have their own dedicated light lifecycle above).
const _NO_BLOCK_LIGHT := [Blocks.GLOW_CRYSTAL, Blocks.LAVA, Blocks.HELLSTONE,
	Blocks.AETHERIUM_ORE, Blocks.PURE_AETHERIUM_ORE, Blocks.DATA_TERMINAL,
	Blocks.MITHRIL_ORE, Blocks.ADAMANTITE_ORE]
var _crystal_light_tex: Texture2D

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
	_structures = StructureGen.new(generator)


func _ready() -> void:
	_crystal_light_tex = _make_glow_tex()
	_build_wall_tileset()
	_build_wall_tilemap()
	_build_tileset()
	_build_tilemap()


## Small radial glow texture (white centre → transparent) for crystal point-lights.
func _make_glow_tex() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.5, Color(1, 1, 1, 0.45))
	var gt := GradientTexture2D.new()
	gt.gradient  = g
	gt.fill      = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to   = Vector2(1.0, 0.5)
	gt.width  = 256
	gt.height = 256
	return gt


func _spawn_crystal_light(cell: Vector2i) -> void:
	var light := PointLight2D.new()
	light.texture       = _crystal_light_tex
	light.color         = Color(0.45, 0.90, 1.0)
	light.energy        = 1.6
	light.texture_scale = 1.5
	light.blend_mode    = Light2D.BLEND_MODE_ADD
	light.global_position = Vector2(cell.x * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5,
		cell.y * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5)
	add_child(light)
	_crystal_lights[cell] = light


func _free_crystal_light(cell: Vector2i) -> void:
	if _crystal_lights.has(cell):
		_crystal_lights[cell].queue_free()
		_crystal_lights.erase(cell)


## Warm additive glow for an exposed lava-surface cell (reuses the radial texture).
func _spawn_lava_light(cell: Vector2i) -> void:
	var light := PointLight2D.new()
	light.texture       = _crystal_light_tex
	light.color         = Color(1.0, 0.5, 0.18)
	light.energy        = 1.15
	light.texture_scale = 1.7
	light.blend_mode    = Light2D.BLEND_MODE_ADD
	light.global_position = Vector2(cell.x * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5,
		cell.y * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5)
	add_child(light)
	_lava_lights[cell] = light


func _free_lava_light(cell: Vector2i) -> void:
	if _lava_lights.has(cell):
		_lava_lights[cell].queue_free()
		_lava_lights.erase(cell)


## Warm point-light for a PLACED emissive block (torch/campfire/furnace/window…).
## Colour is the block's own hue warmed toward lamplight; brighter blocks (per the
## block's `light` field) glow a little stronger.
func _spawn_block_light(cell: Vector2i, block_id: int) -> void:
	var light := PointLight2D.new()
	light.texture       = _crystal_light_tex
	light.color         = Blocks.get_color(block_id).lerp(Color(1.0, 0.85, 0.5), 0.4)
	# Gentle warm glow. Kept well under the bloom HDR threshold so a torch lights a room
	# WITHOUT over-brightening a nearby sprite (an NPC standing by a wall/lamp torch) into
	# a blown-out white blob — the recurring "claridade na cara" bug. The player's
	# carry-light handles actual cave navigation; these placed lights are mood/decor.
	light.energy        = clampf(0.55 + float(Blocks.get_light_emission(block_id)) * 0.025, 0.55, 0.9)
	light.texture_scale = 1.3
	light.blend_mode    = Light2D.BLEND_MODE_ADD
	light.global_position = Vector2(cell.x * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5,
		cell.y * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5)
	add_child(light)
	_block_lights[cell] = light


func _free_block_light(cell: Vector2i) -> void:
	if _block_lights.has(cell):
		_block_lights[cell].queue_free()
		_block_lights.erase(cell)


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
	if block_id != Blocks.WATER and block_id != Blocks.LAVA:
		_liquid_level.erase(Vector2i(bx, by))   # a cell that's no longer liquid has no level
	_set_tile(bx, by, block_id)
	_refresh_overlay_around(bx, by)
	# On break, report the OLD id so listeners know what was destroyed (debris
	# colour, chest contents, etc.); on place, report the new id.
	if block_id == Blocks.AIR:
		Events.block_broken.emit(Vector2i(bx, by), old_id)
		# Mining the ground out from under ground-anchored foliage (grass tufts,
		# flowers, saplings, bushes, crops, a sand-rooted cactus) leaves it floating;
		# clear that foliage too so it falls away with its lost support. Done AFTER the
		# break event so debris/quest hooks fire for the dug tile first. Recurses through
		# set_block, so the dropped foliage emits its own break (drops its item) — and a
		# stack of cactus segments unzips cell by cell.
		if old_id != Blocks.AIR:
			_drop_unsupported_foliage_above(bx, by)
	else:
		Events.block_placed.emit(Vector2i(bx, by), block_id)
	# Let nearby liquids react to this edit (e.g. water falls into a freed cell).
	_queue_liquid_around(bx, by)


## Foliage/décor that needs a block beneath it to stand (grows up from the ground).
## When the supporting tile is mined away, a tile of this kind directly above is left
## floating and must drop. CACTUS is handled separately (only unsupported on sand).
const _GROUND_FOLIAGE := [Blocks.TALL_GRASS, Blocks.FLOWER, Blocks.SAPLING,
	Blocks.BERRY_BUSH, Blocks.CROP_SEEDLING, Blocks.CROP_RIPE]


## Called when the cell (bx,by) was just cleared to AIR. If the tile DIRECTLY ABOVE is
## ground-anchored foliage that has now lost its support, clear it too (it drops via its
## own block_broken). Mirrors Terraria/Minecraft: dig the dirt under a flower and the
## flower pops. Only triggers when the cell below the foliage is genuinely empty (AIR /
## liquid), so foliage that still rests on another solid block is left untouched.
func _drop_unsupported_foliage_above(bx: int, by: int) -> void:
	var above := get_block(bx, by - 1)
	if above == Blocks.AIR:
		return
	var needs_support := above in _GROUND_FOLIAGE
	# A cactus segment is supported by sand OR another cactus segment below it; once that
	# is gone it floats. (Cactus is solid, so it isn't covered by the décor list above.)
	if not needs_support and above == Blocks.CACTUS:
		needs_support = true
	if not needs_support:
		return
	# Only drop it if what's now beneath it can't hold it up (the dug cell is empty, not
	# refilled by a falling block / placement in the same frame).
	var ground := get_block(bx, by)
	if ground == Blocks.AIR or ground == Blocks.WATER or ground == Blocks.LAVA:
		set_block(bx, by - 1, Blocks.AIR)


## Like set_block but emits NO block_broken/placed signal — so no debris/FX/quest
## side-effects. For bulk edits (dev harness carving, future tools) where the
## particle storm from hundreds of set_block calls would swamp the view.
## Returns true if the write landed (false if the target chunk isn't loaded) — the liquid
## sim uses this so it only clears a source cell once the destination actually accepted the
## fluid, instead of deleting liquid at the edge of ungenerated chunks.
func set_block_silent(bx: int, by: int, block_id: int) -> bool:
	var cp  := Vector2i(floori(float(bx) / CHUNK_SIZE), floori(float(by) / CHUNK_SIZE))
	var lx  := bx - cp.x * CHUNK_SIZE
	var ly  := by - cp.y * CHUNK_SIZE
	if not _data.has(cp):
		return false
	_data[cp][ly * CHUNK_SIZE + lx] = block_id
	changes[Vector2i(bx, by)] = block_id
	if block_id != Blocks.WATER and block_id != Blocks.LAVA:
		_liquid_level.erase(Vector2i(bx, by))   # a cell that's no longer liquid has no level
	_set_tile(bx, by, block_id)
	_refresh_overlay_around(bx, by)
	return true


# ── Liquid physics (water/lava fall + obsidian) ───────────────────────────────
# A bounded cellular update: liquids fall STRAIGHT DOWN into air (volume-conserving,
# so it can never loop or duplicate), and lava hardens to obsidian where it meets
# water. Only cells near player edits are queued, and a per-frame budget keeps it
# cheap. Liquids fall, then SPREAD sideways toward the nearest reachable drop (and a
# pressured column fans out to level itself), so a fallen column doesn't just sit there.
var _liquid_dirty : Dictionary = {}
var _liquid_t : float = 0.0
const LIQUID_TICK := 0.06
const LIQUID_BUDGET := 192
const SPREAD_RANGE := 8     # how far a liquid "sees" sideways for a drop to flow toward

# ── Liquid fill levels (Minecraft-style) ──────────────────────────────────────
# Each liquid cell holds a fill level 1..LIQUID_MAX. A WATER/LAVA cell with NO entry
# is FULL (LIQUID_MAX) — so untouched worldgen pools cost no memory. The flow sim
# falls then EQUALISES levels with neighbours, so spills taper and shallow pools sit
# below the rim instead of reading as solid block rectangles.
const LIQUID_MAX := 8
var _liquid_level : Dictionary = {}   # Vector2i → 1..LIQUID_MAX-1 (full cells omitted)


## Fill level of a liquid cell: 0 if it isn't liquid, else 1..LIQUID_MAX (default full).
func _liq_level(bx: int, by: int) -> int:
	var id := get_block(bx, by)
	if id != Blocks.WATER and id != Blocks.LAVA:
		return 0
	return int(_liquid_level.get(Vector2i(bx, by), LIQUID_MAX))


## Writes a liquid cell at a given fill level (<=0 clears it to AIR). Keeps the level
## dict in sync with the block and paints the matching fill-height tile. Returns true
## if the write landed (the target chunk is loaded).
func _set_liquid(bx: int, by: int, id: int, level: int) -> bool:
	var cell := Vector2i(bx, by)
	if level <= 0:
		_liquid_level.erase(cell)
		return set_block_silent(bx, by, Blocks.AIR)
	level = mini(level, LIQUID_MAX)
	# Set the level BEFORE the block so _set_tile paints the right fill height.
	if level >= LIQUID_MAX:
		_liquid_level.erase(cell)   # full → default (no entry)
	else:
		_liquid_level[cell] = level
	var landed := set_block_silent(bx, by, id)
	if not landed:
		_liquid_level.erase(cell)   # roll back if the target chunk isn't loaded
	return landed


func queue_liquid(bx: int, by: int) -> void:
	_liquid_dirty[Vector2i(bx, by)] = true

## Queue a just-changed cell + the neighbours that might now flow: the cell ABOVE can
## fall into a freed space, sides may spill in. Called from set_block (player edits).
func _queue_liquid_around(bx: int, by: int) -> void:
	queue_liquid(bx, by)
	queue_liquid(bx, by - 1)
	queue_liquid(bx - 1, by)
	queue_liquid(bx + 1, by)

## Steps the liquid sim: pops a budget of dirty cells per tick. Called every frame.
func tick_physics(dt: float) -> void:
	_tick_saplings(dt)
	_tick_crops(dt)
	_liquid_t -= dt
	if _liquid_t > 0.0 or _liquid_dirty.is_empty():
		return
	_liquid_t = LIQUID_TICK
	var n := 0
	for cell: Vector2i in _liquid_dirty.keys():
		if n >= LIQUID_BUDGET:
			break
		_liquid_dirty.erase(cell)
		n += 1
		_flow_cell(cell.x, cell.y)

func _flow_cell(bx: int, by: int) -> void:
	var id := get_block(bx, by)
	if id != Blocks.WATER and id != Blocks.LAVA:
		return
	# Lava hardens to obsidian where it touches water.
	if id == Blocks.LAVA:
		for d: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			if get_block(bx + d.x, by + d.y) == Blocks.WATER:
				_liquid_level.erase(Vector2i(bx, by))
				set_block_silent(bx, by, Blocks.OBSIDIAN)
				queue_liquid(bx + d.x, by + d.y)
				return
	var L := _liq_level(bx, by)
	if L <= 0:
		return
	# 1. FALL — pour as much as fits into the cell below (gravity first). Levels mean a
	# falling column is a thin stream that fills the floor bottom-up, not a solid block.
	var below_id := get_block(bx, by + 1)
	if below_id == Blocks.AIR or below_id == id:
		var below_L := _liq_level(bx, by + 1)   # 0 when the cell below is air
		if below_L < LIQUID_MAX:
			var down := mini(L, LIQUID_MAX - below_L)
			# Only commit if the destination write LANDED (so water is never lost or
			# duplicated at the edge of the loaded area).
			if down > 0 and _set_liquid(bx, by + 1, id, below_L + down):
				L -= down
				_set_liquid(bx, by, id, L)
				queue_liquid(bx, by + 1)
				queue_liquid(bx, by + 2)
				queue_liquid(bx, by - 1)
				queue_liquid(bx - 1, by)
				queue_liquid(bx + 1, by)
				if L <= 0:
					return
	# 2. EQUALISE sideways — give to a meaningfully-lower neighbour so spills TAPER and
	# pools level off flat. The >=2 gap + halve-the-difference transfer can never
	# oscillate (a 1-deep sheet won't crawl), so it settles instead of churning forever.
	if L >= 2:
		for dir: int in [-1, 1]:
			var n_id := get_block(bx + dir, by)
			if n_id != Blocks.AIR and n_id != id:
				continue
			var n_L := _liq_level(bx + dir, by)
			if n_L <= L - 2:
				var give := (L - n_L) / 2
				if give >= 1 and _set_liquid(bx + dir, by, id, n_L + give):
					L -= give
					_set_liquid(bx, by, id, L)
					queue_liquid(bx + dir, by)
					queue_liquid(bx + dir, by + 1)
					queue_liquid(bx - 1, by)
					queue_liquid(bx + 1, by)
					if L < 2:
						break


## Scans horizontally from (bx,by) in `step` (-1/+1) for the nearest cell this liquid could
## fall from (air directly below), passing through air / its own liquid and stopping at a
## wall. Returns the step distance to that drop, or -1 if none within SPREAD_RANGE.
func _flow_scan(bx: int, by: int, step: int, id: int) -> int:
	for dist in range(1, SPREAD_RANGE + 1):
		var cx := bx + step * dist
		var here := get_block(cx, by)
		if here != Blocks.AIR and here != id:
			return -1                          # wall / other liquid blocks this direction
		if get_block(cx, by + 1) == Blocks.AIR:
			return dist                        # a place to fall from
	return -1


# ── Sapling growth (Terraria-style trees) ─────────────────────────────────────
# Planted saplings mature into full trees over time. Every SAPLING_TICK seconds we scan
# the loaded chunks for saplings and grow a fraction of those with head-room. Scanning is
# cheap (a few thousand cell reads, only every few seconds) and robust to save/unload
# since it reads live chunk data rather than a runtime registry.
var _sapling_t : float = 0.0
const SAPLING_TICK := 4.0
const SAPLING_GROW_CHANCE := 0.34

func _tick_saplings(dt: float) -> void:
	_sapling_t += dt
	if _sapling_t < SAPLING_TICK:
		return
	_sapling_t = 0.0
	var found: Array[Vector2i] = []
	# Scan only the chunks currently PAINTED around the player (bounded ~RENDER_DISTANCE²),
	# not the whole _data cache — which grows as you explore and would make this an
	# ever-slower full-world scan every tick (and saplings only grow near the player anyway).
	for cp: Vector2i in _loaded.keys():
		if not _data.has(cp):
			continue
		var d: PackedByteArray = _data[cp]
		var base_bx := cp.x * CHUNK_SIZE
		var base_by := cp.y * CHUNK_SIZE
		for i in range(d.size()):
			if d[i] == Blocks.SAPLING:
				found.append(Vector2i(base_bx + (i % CHUNK_SIZE), base_by + int(i / CHUNK_SIZE)))
	for s: Vector2i in found:
		if randf() < SAPLING_GROW_CHANCE and _sapling_can_grow(s):
			grow_tree_at(s)

## True if a sapling at `s` has the vertical head-room to become a tree.
func _sapling_can_grow(s: Vector2i) -> bool:
	for k in range(1, 8):
		var b := get_block(s.x, s.y - k)
		if b != Blocks.AIR and b != Blocks.LEAVES and b != Blocks.CORRUPT_LEAVES:
			return false
	return true

## Replaces the sapling at `base` with a full tree (trunk + canopy) of its biome's style.
## Public so the dev harness can force-grow for verification. Writes silently (no per-tile
## debris/FX) and persists via the change-log like any edit.
func grow_tree_at(base: Vector2i) -> void:
	var biome := 0
	if _generator != null:
		biome = _generator.biome_at(base.x)
	var leaf := Blocks.LEAVES
	var is_pine := false
	var tmin := 4
	var tmax := 6
	var rad := 2
	match biome:
		WorldGenerator.BIOME_JUNGLE:
			tmin = 6
			tmax = 9
			rad = 3
		WorldGenerator.BIOME_CORRUPT:
			leaf = Blocks.CORRUPT_LEAVES
		WorldGenerator.BIOME_SNOW:
			is_pine = true
	var trunk_h := randi_range(tmin, tmax)
	# Grow the trunk upward but STOP at the first non-air cell (the sapling cell itself,
	# base.y, is replaced regardless) — so a sapling under a ledge/overhang grows only as
	# tall as the headroom allows instead of punching its trunk straight through rock.
	var grown := 0
	for dy in range(0, trunk_h):
		var ty := base.y - dy
		if dy > 0 and get_block(base.x, ty) != Blocks.AIR:
			break
		set_block_silent(base.x, ty, Blocks.TREE_TRUNK)
		grown += 1
	# Flared roots at the base for broadleaf trees (firs keep a narrow bole).
	if not is_pine:
		if randf() < 0.7 and get_block(base.x - 1, base.y) == Blocks.AIR:
			set_block_silent(base.x - 1, base.y, Blocks.TREE_TRUNK)
		if randf() < 0.7 and get_block(base.x + 1, base.y) == Blocks.AIR:
			set_block_silent(base.x + 1, base.y, Blocks.TREE_TRUNK)
	var top := base.y - grown
	if is_pine:
		var tiers := randi_range(5, 7)
		for t in range(tiers):
			var wy := top + 2 - t
			var half := maxi(2 - int(t / 2.0), 0)
			for ddx in range(-half, half + 1):
				_grow_leaf(base.x + ddx, wy, leaf)
	else:
		# Organic broadleaf crown: a rounded blob whose edge is jittered per-cell so the
		# silhouette reads as ragged foliage rather than a hard green rectangle. The crown
		# is lifted one cell above the trunk top so the bole pokes into its underside.
		var cr := rad + 1
		var cy := top - 1
		for ldy in range(-cr - 1, cr + 1):
			for ldx in range(-cr - 1, cr + 2):
				var nx := float(ldx) / float(cr)
				var ny := float(ldy) / float(cr) * 0.88
				var hsh := absi(((base.x + ldx) * 73856093) ^ ((cy + ldy) * 19349663))
				var jit := (float(hsh % 100) / 100.0 - 0.5) * 0.5
				if nx * nx + ny * ny > 1.0 + jit:
					continue
				_grow_leaf(base.x + ldx, cy + ldy, leaf)

func _grow_leaf(bx: int, by: int, leaf: int) -> void:
	if get_block(bx, by) == Blocks.AIR:
		set_block_silent(bx, by, leaf)


# --- ADDED: farming wave --- planted crops mature like saplings. Mirrors _tick_saplings:
# every CROP_TICK seconds grow a fraction of the seedlings that sit on soil with headroom.
var _crop_t : float = 0.0
const CROP_TICK := 5.0
const CROP_GROW_CHANCE := 0.30

func _tick_crops(dt: float) -> void:
	_crop_t += dt
	if _crop_t < CROP_TICK:
		return
	_crop_t = 0.0
	var found: Array[Vector2i] = []
	for cp: Vector2i in _loaded.keys():
		if not _data.has(cp):
			continue
		var d: PackedByteArray = _data[cp]
		var base_bx := cp.x * CHUNK_SIZE
		var base_by := cp.y * CHUNK_SIZE
		for i in range(d.size()):
			if d[i] == Blocks.CROP_SEEDLING:
				found.append(Vector2i(base_bx + (i % CHUNK_SIZE), base_by + int(i / CHUNK_SIZE)))
	for s: Vector2i in found:
		if randf() < CROP_GROW_CHANCE and _crop_can_grow(s):
			set_block_silent(s.x, s.y, Blocks.CROP_RIPE)

## True if a crop seedling sits on soil (grass/dirt) with an open cell above it.
func _crop_can_grow(s: Vector2i) -> bool:
	var below := get_block(s.x, s.y + 1)
	if below != Blocks.GRASS and below != Blocks.DIRT and below != Blocks.JUNGLE_GRASS:
		return false
	return get_block(s.x, s.y - 1) == Blocks.AIR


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

	# Overlay sources (no collision): the 256-tile edge atlas + grass fringe.
	_edge_source_id = next_id
	next_id += 1
	_tileset.add_source(_make_edge_source(), _edge_source_id)
	_fringe_source_id = next_id
	next_id += 1
	_tileset.add_source(_make_fringe_source(), _fringe_source_id)
	_water_surface_source_id = next_id
	next_id += 1
	_tileset.add_source(_make_water_surface_source(), _water_surface_source_id)


# Per-block texture variants. Each solid cell picks one by position hash, so
# large expanses of the same material don't read as one repeated stamp.
const VARIANTS := 4

func _make_source_for_block(block_id: int) -> TileSetAtlasSource:
	# Liquids use a fill-height atlas (one tile per level 1..LIQUID_MAX) instead of
	# the 4 texture variants, so partial cells render at their water level.
	if block_id == Blocks.WATER or block_id == Blocks.LAVA:
		return _make_liquid_source(block_id)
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
## Liquid fill-height atlas: LIQUID_MAX tiles, tile (level-1) filled from the bottom to
## level/LIQUID_MAX of the cell. Driven by the wave shader on _liquid_tilemap.
func _make_liquid_source(block_id: int) -> TileSetAtlasSource:
	var S := Blocks.BLOCK_SIZE
	var strip := Image.create(S * LIQUID_MAX, S, false, Image.FORMAT_RGBA8)
	var region := Rect2i(0, 0, S, S)
	for lvl in range(1, LIQUID_MAX + 1):
		strip.blit_rect(_make_liquid_image(block_id, lvl), region, Vector2i((lvl - 1) * S, 0))
	var ct := CanvasTexture.new()
	ct.diffuse_texture = ImageTexture.create_from_image(strip)
	ct.texture_filter  = CanvasItem.TEXTURE_FILTER_NEAREST
	var src := TileSetAtlasSource.new()
	src.texture             = ct
	src.texture_region_size = Vector2i(S, S)
	for lvl in range(LIQUID_MAX):
		src.create_tile(Vector2i(lvl, 0))
	return src


## One liquid cell filled from the bottom to `level`/LIQUID_MAX height (transparent above),
## with a brighter surface line on top. Water is translucent + rippled; lava near-opaque molten.
func _make_liquid_image(block_id: int, level: int) -> Image:
	var S := Blocks.BLOCK_SIZE
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var base := Blocks.get_color(block_id)
	var fill_h := clampi(int(round(float(level) / float(LIQUID_MAX) * float(S))), 1, S)
	var top_y := S - fill_h
	var rng := RandomNumberGenerator.new()
	rng.seed = block_id * 911 + level * 277 + 7
	if block_id == Blocks.WATER:
		for y in range(top_y, S):
			var t := float(y - top_y) / float(maxi(fill_h - 1, 1))
			var c := base.lerp(_shade(base, -0.16), t)   # deepen toward the bottom
			c.a = base.a                                  # translucent (~0.55)
			for x in range(S):
				img.set_pixel(x, y, c)
		for x in range(S):                                # bright surface line
			img.set_pixel(x, top_y, Color(0.72, 0.86, 1.0, base.a))
		for _i in range(rng.randi_range(2, 4)):           # caustic streaks
			var ry := rng.randi_range(top_y, S - 1)
			for x in range(S):
				if (x + ry) % 3 == 0:
					img.set_pixel(x, ry, _shade(img.get_pixel(x, ry), 0.14))
		return img
	# Lava: near-opaque molten rock with a hot crust line + bright flecks.
	var lop := Color(base.r, base.g, base.b, 0.96)
	for y in range(top_y, S):
		for x in range(S):
			img.set_pixel(x, y, _shade(lop, rng.randf_range(-0.10, 0.06)))
	for x in range(S):
		img.set_pixel(x, top_y, Color(1.0, 0.82, 0.32, 0.96))
	for _i in range(rng.randi_range(2, 4)):
		img.set_pixel(rng.randi_range(0, S - 1), rng.randi_range(top_y, S - 1), Color(1.0, 0.85, 0.34, 0.96))
	return img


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

	# Liquids: a watery/molten base (the wave shader on _liquid_tilemap animates it).
	if block_id == Blocks.WATER:
		for y in range(S):
			for x in range(S):
				var t := float(y) / float(S - 1)
				var c := base.lerp(_shade(base, -0.14), t)   # deepen toward the bottom
				c.a = base.a                                  # keep it translucent (~0.55)
				img.set_pixel(x, y, c)
		for _i in range(rng.randi_range(3, 5)):               # bright caustic streaks
			var ry := rng.randi_range(1, S - 2)
			for x in range(S):
				if (x + ry) % 3 == 0:
					img.set_pixel(x, ry, _shade(img.get_pixel(x, ry), 0.16))
		for _i in range(rng.randi_range(2, 3)):               # sparkle glints
			img.set_pixel(rng.randi_range(0, S - 1), rng.randi_range(0, S - 1), Color(0.72, 0.86, 1.0, base.a))
		return img
	if block_id == Blocks.LAVA:
		var lop := Color(base.r, base.g, base.b, 0.95)        # near-opaque molten rock
		for y in range(S):
			for x in range(S):
				img.set_pixel(x, y, _shade(lop, rng.randf_range(-0.10, 0.06)))
		for _i in range(rng.randi_range(3, 5)):               # dark cooled crust
			var cx := rng.randi_range(1, S - 3)
			var cy := rng.randi_range(1, S - 3)
			for yy in range(cy, mini(cy + 2, S)):
				for xx in range(cx, mini(cx + 2, S)):
					img.set_pixel(xx, yy, _shade(lop, -0.30))
		for _i in range(rng.randi_range(2, 4)):               # bright molten cracks
			var lx := rng.randi_range(1, S - 2)
			var ly := rng.randi_range(1, S - 2)
			for _s in range(rng.randi_range(2, 4)):
				if lx >= 0 and ly >= 0 and lx < S and ly < S:
					img.set_pixel(lx, ly, Color(1.0, 0.85, 0.32, 0.95))
				lx += rng.randi_range(-1, 1)
				ly += rng.randi_range(0, 1)
		return img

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
		Blocks.WOOD, Blocks.TREE_TRUNK:
			# Bark: a lit left edge, a shaded right edge, vertical grain lines + a few knots.
			for y in range(S):
				img.set_pixel(0, y, _shade(base, 0.18))
				img.set_pixel(1, y, _shade(base, 0.08))
				img.set_pixel(S - 2, y, _shade(base, -0.14))
				img.set_pixel(S - 1, y, _shade(base, -0.24))
			for gx in [5, 9, 12]:
				for y in range(S):
					if (y + gx * 2) % 5 != 0:
						img.set_pixel(gx, y, _shade(base, -0.12 + rng.randf_range(-0.03, 0.03)))
			for _i in range(rng.randi_range(2, 3)):
				var ky := rng.randi_range(2, S - 4)
				var kx := rng.randi_range(4, S - 5)
				img.set_pixel(kx, ky, _shade(base, -0.30))
				img.set_pixel(kx, mini(ky + 1, S - 1), _shade(base, -0.18))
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
			# Layered canopy: tones cluster in 2x2 leaf-clumps (not per-pixel static) over a
			# top-lit / bottom-shaded gradient, with sky gaps + a few bright sun dapples.
			var lf := [_shade(base, -0.24), _shade(base, -0.08), base, _shade(base, 0.16)]
			for y in range(S):
				for x in range(S):
					var hsh := ((x >> 1) * 73856093) ^ ((y >> 1) * 19349663) ^ (block_id * 8273) ^ (variant * 2654435761)
					var rr := float(absi(hsh) % 1000) / 1000.0
					if rr < 0.10:
						img.set_pixel(x, y, Color(0, 0, 0, 0))   # sky gaps
						continue
					var lc: Color = lf[int(rr * 4.0) % 4]
					if y < 4:
						lc = _shade(lc, 0.10)                     # top-lit crown
					elif y > S - 4:
						lc = _shade(lc, -0.12)                    # shaded underside
					img.set_pixel(x, y, lc)
			for _i in range(rng.randi_range(2, 3)):               # sun dapples
				img.set_pixel(rng.randi_range(2, S - 3), rng.randi_range(1, S - 5), _shade(base, 0.34))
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
		Blocks.FOSSIL:
			# Petrified bone: a pale ivory matrix laced with darker hairline fractures
			# and a few porous pits, so it reads as old bone, not a flat tan block.
			_draw_cracks(img, rng, _shade(base, -0.22), 3)
			for _i in range(rng.randi_range(4, 7)):       # porous pits
				var fpx := rng.randi_range(1, S - 2)
				var fpy := rng.randi_range(1, S - 2)
				img.set_pixel(fpx, fpy, _shade(base, -0.16))
			for _i in range(rng.randi_range(3, 5)):       # bright bone glints
				img.set_pixel(rng.randi_range(0, S - 1), rng.randi_range(0, S - 1), _shade(base, 0.16))
			for fx in range(S):                           # faint top rim-light
				img.set_pixel(fx, 0, _shade(base, 0.10))
		Blocks.SNOW:
			# Crisp snow: a bright sunlit crust, sparkle glints, and faint blue-grey
			# dimples so stacked snow reads with depth instead of a flat white fill.
			for x in range(S):
				img.set_pixel(x, 0, _shade(base, 0.16))
				img.set_pixel(x, 1, _shade(base, 0.08))
			for _i in range(rng.randi_range(5, 8)):
				img.set_pixel(rng.randi_range(0, S - 1), rng.randi_range(2, S - 1), _shade(base, 0.22))
			for _i in range(rng.randi_range(3, 5)):
				var sdx := rng.randi_range(1, S - 2)
				var sdy := rng.randi_range(4, S - 2)
				img.set_pixel(sdx, sdy, _shade(base, -0.12))
		Blocks.CORRUPT_GRASS:
			# Diseased violet topsoil over a dark corrupted under-layer (ties the surface
			# scar to the deep flesh-corruption visually).
			var csoil := Color("#3a2535")
			for y in range(4, S):
				for x in range(S):
					var cd := -0.04 * (float(y - 4) / float(S - 4))
					img.set_pixel(x, y, _shade(csoil, rng.randf_range(-0.06, 0.06) + cd))
			for x in range(S):
				img.set_pixel(x, 0, _shade(base, 0.22))   # bright sickly rim-light
				img.set_pixel(x, 1, _shade(base, 0.10))
				var cbl := rng.randi_range(2, 5)
				for y in range(2, cbl):
					img.set_pixel(x, y, _shade(base, rng.randf_range(-0.05, 0.06)))
			for _i in range(rng.randi_range(3, 5)):       # darker infection blotches
				img.set_pixel(rng.randi_range(0, S - 1), rng.randi_range(1, 4), _shade(base, -0.18))
		Blocks.CORRUPT_LEAVES:
			# Twisted dark-violet canopy: gappy like leaves, with sickly highlights.
			for y in range(S):
				for x in range(S):
					var rr := rng.randf()
					if rr < 0.14:
						img.set_pixel(x, y, Color(0, 0, 0, 0))   # gaps
					elif rr < 0.30:
						img.set_pixel(x, y, _shade(base, 0.14))
					elif rr < 0.40:
						img.set_pixel(x, y, _shade(base, -0.14))
		Blocks.JUNGLE_GRASS:
			# Lush deep-green topsoil over rich dark jungle earth, with taller blades.
			var jsoil := Color("#4a3318")
			for y in range(4, S):
				for x in range(S):
					var jd := -0.04 * (float(y - 4) / float(S - 4))
					img.set_pixel(x, y, _shade(jsoil, rng.randf_range(-0.06, 0.06) + jd))
			for x in range(S):
				img.set_pixel(x, 0, _shade(base, 0.18))
				img.set_pixel(x, 1, _shade(base, 0.08))
				var jbl := rng.randi_range(3, 6)          # taller, denser blades
				for y in range(2, jbl):
					img.set_pixel(x, y, _shade(base, rng.randf_range(-0.05, 0.08)))
		Blocks.SAPLING:
			# A young sprout: transparent tile with a short stem + a tiny two-leaf bud at
			# the bottom-centre. Matures into a full tree via the growth tick.
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var stem := Color("#5a3a1c")
			var leaf := Color("#5fae3c")
			var cx := S >> 1
			for y in range(S - 1, S - 7, -1):             # stem rises from the ground
				img.set_pixel(cx, y, stem)
			img.set_pixel(cx, S - 7, _shade(leaf, 0.12))  # top bud
			img.set_pixel(cx - 1, S - 6, leaf)            # left leaf
			img.set_pixel(cx - 2, S - 6, _shade(leaf, -0.08))
			img.set_pixel(cx + 1, S - 6, leaf)            # right leaf
			img.set_pixel(cx + 2, S - 6, _shade(leaf, -0.08))
			img.set_pixel(cx - 1, S - 7, _shade(leaf, 0.10))
			img.set_pixel(cx + 1, S - 7, _shade(leaf, 0.10))
		Blocks.BERRY_BUSH:
			# --- ADDED: foraging wave --- a low leafy mound of green foliage hugging the
			# ground with a few bright red berries dotted on. Transparent tile (non-solid
			# décor): clear it, stamp a rounded gappy bush in the lower-centre, then berries.
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var bush := Blocks.get_color(block_id)              # green foliage tint
			var bcx := S >> 1
			var bcy := S - 5                                    # mound centred low (sits on ground)
			var bh := 5.0                                       # vertical radius
			var bw := 6.0                                       # horizontal radius (wider than tall)
			for y in range(S):
				for x in range(S):
					var ndx := float(x - bcx) / bw
					var ndy := float(y - bcy) / bh
					if ndx * ndx + ndy * ndy > 1.0:
						continue                                # round the mound
					var rr2 := rng.randf()
					if rr2 < 0.12:
						continue                                # leafy gaps along the edge
					var sh := 0.12 if rr2 < 0.34 else (-0.14 if rr2 < 0.5 else 0.0)
					img.set_pixel(x, y, _shade(bush, sh))
			# Bright red berries scattered over the foliage.
			var berry := Color("#d23a4a")
			for _i in range(rng.randi_range(3, 5)):
				var brx := bcx + rng.randi_range(-4, 4)
				var bry := bcy + rng.randi_range(-3, 2)
				if brx < 0 or bry < 0 or brx >= S or bry >= S:
					continue
				if img.get_pixel(brx, bry).a < 0.5:
					continue                                    # keep berries on the leaves
				img.set_pixel(brx, bry, berry)
				if brx + 1 < S:
					img.set_pixel(brx + 1, bry, _shade(berry, -0.18))
				img.set_pixel(brx, bry, _shade(berry, 0.10))   # tiny top highlight
		Blocks.TALL_GRASS:
			# --- ADDED: surface flora wave --- a transparent tuft of grass blades rising
			# from the ground at varied heights, with a little colour + lean jitter.
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			for gx in range(2, S - 1, 2):
				var gh := rng.randi_range(4, 9)
				var glean := rng.randi_range(-1, 1)
				for gk in range(gh):
					var gyy := S - 1 - gk
					var gxx := gx + int(round(float(glean) * float(gk) / float(gh)))
					if gxx < 0 or gxx >= S:
						continue
					var gsh := 0.12 if gk > gh - 3 else rng.randf_range(-0.12, 0.05)
					img.set_pixel(gxx, gyy, _shade(base, gsh))
		Blocks.FLOWER:
			# --- ADDED: surface flora wave --- a small cluster of wildflowers: short green
			# stems topped with mixed-colour blooms (a patch of variety in one tile).
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var stem2 := Color("#4f9438")
			var blooms := [Color("#e85a6a"), Color("#ffd24a"), Color("#f2f2f5"), Color("#c071e0")]
			for fi in range(rng.randi_range(3, 4)):
				var fx := 3 + fi * 3 + rng.randi_range(-1, 1)
				if fx < 1 or fx >= S - 1:
					continue
				var fh := rng.randi_range(4, 8)
				for fk in range(fh):
					img.set_pixel(fx, S - 1 - fk, _shade(stem2, rng.randf_range(-0.08, 0.06)))
				var fby := S - 1 - fh
				var bcol: Color = blooms[rng.randi_range(0, blooms.size() - 1)]
				if fby - 1 >= 0:
					img.set_pixel(fx, fby - 1, _shade(bcol, -0.06))
				if fx - 1 >= 0:
					img.set_pixel(fx - 1, fby, _shade(bcol, -0.12))
				if fx + 1 < S:
					img.set_pixel(fx + 1, fby, _shade(bcol, -0.12))
				img.set_pixel(fx, fby, _shade(bcol, 0.20))   # bright bloom centre
		Blocks.CROP_SEEDLING:
			# --- ADDED: farming wave --- a young sprout: short stem + two tiny leaves,
			# hugging the ground. Matures into CROP_RIPE via _tick_crops.
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var spr := Color("#6fae4a")
			var scx := S >> 1
			for y in range(S - 1, S - 5, -1):
				img.set_pixel(scx, y, _shade(spr, -0.10))
			img.set_pixel(scx - 1, S - 4, spr)
			img.set_pixel(scx - 2, S - 5, _shade(spr, 0.10))
			img.set_pixel(scx + 1, S - 4, spr)
			img.set_pixel(scx + 2, S - 5, _shade(spr, 0.10))
			img.set_pixel(scx, S - 5, _shade(spr, 0.16))
		Blocks.CROP_RIPE:
			# --- ADDED: farming wave --- a mature crop: a leafy clump with a ripe orange
			# tuber bulging at the base, ready to harvest (mine) for food.
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var leaf2 := Color("#5fae3c")
			var rcx := S >> 1
			for y in range(2, S - 3):
				for x in range(rcx - 5, rcx + 6):
					var ndx2 := float(x - rcx) / 6.0
					var ndy2 := float(y - (S - 9)) / 6.0
					if ndx2 * ndx2 + ndy2 * ndy2 > 1.0:
						continue
					if rng.randf() < 0.14:
						continue
					img.set_pixel(x, y, _shade(leaf2, rng.randf_range(-0.12, 0.10)))
			var tub := Color("#e0913a")
			for y in range(S - 5, S - 1):
				for x in range(rcx - 3, rcx + 3):
					var tdx := float(x - rcx) / 3.2
					var tdy := float(y - (S - 3)) / 2.6
					if tdx * tdx + tdy * tdy <= 1.0:
						img.set_pixel(x, y, _shade(tub, 0.10 if y <= S - 3 else -0.06))
		Blocks.BEEHIVE:
			# --- ADDED: beehive wave --- a teardrop papery hive on a thin stalk: golden
			# banded body, a dark entrance hole, a honey drip at the bottom.
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var hcx := S >> 1
			var hcy := S - 7
			for y in range(0, 3):                          # attachment stalk
				img.set_pixel(hcx, y, _shade(base, -0.30))
			for y in range(2, S):                          # teardrop body w/ paper bands
				var ry := float(y - hcy) / 7.0
				var halfw := int(round(6.0 * sqrt(maxf(0.0, 1.0 - ry * ry * 0.7))))
				var band := 0.12 if (int(y / 2) % 2 == 0) else -0.08
				for x in range(hcx - halfw, hcx + halfw + 1):
					img.set_pixel(x, y, _shade(base, band))
			for ey in range(hcy, hcy + 3):                 # dark entrance hole
				for ex in range(hcx - 1, hcx + 2):
					if ex >= 0 and ex < S and ey >= 0 and ey < S:
						img.set_pixel(ex, ey, _shade(base, -0.5))
			img.set_pixel(hcx, S - 1, _shade(base, 0.22))  # honey drip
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
		Blocks.WINDOW:
			# Lit window: warm HDR glass (blooms like lamplight) split by a dark wood
			# cross-frame, with a soft shine in each pane. Reads as a cosy home.
			var wframe := Color("#3a2a16")
			var glass := Color(2.1, 1.62, 0.82)
			var glow_hi := Color(2.9, 2.3, 1.3)
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, glass)
			for i in range(S):
				img.set_pixel(0, i, wframe); img.set_pixel(S - 1, i, wframe)
				img.set_pixel(i, 0, wframe); img.set_pixel(i, S - 1, wframe)
			for i in range(S):                          # cross mullion
				img.set_pixel(7, i, wframe); img.set_pixel(8, i, wframe)
				img.set_pixel(i, 7, wframe); img.set_pixel(i, 8, wframe)
			for p in [[3, 3], [11, 3], [3, 11], [11, 11]]:   # pane shine
				img.set_pixel(p[0], p[1], glow_hi)
				img.set_pixel(p[0] + 1, p[1], glow_hi)
		Blocks.ROOF:
			# Terracotta shingles: overlapping horizontal courses (sunlit lip + a shadow
			# line beneath) with offset vertical seams, so the roof reads as tiled.
			for sy in range(0, S, 4):
				for x in range(S):
					img.set_pixel(x, sy, _shade(base, 0.18))            # sunlit course lip
					if sy + 3 < S:
						img.set_pixel(x, sy + 3, _shade(base, -0.24))   # shadow under course
				var off : int = 2 if ((sy / 4) % 2 == 0) else 5         # brick-offset seams
				for x in range(off, S, 5):
					for y in range(sy + 1, mini(sy + 3, S)):
						img.set_pixel(x, y, _shade(base, -0.14))
		Blocks.POT:
			# A clay pot / urn (breakable loot pot): a rounded terracotta body with a
			# flared rim, lit-left / shaded-right, a decorative band + sheen, drawn on a
			# transparent tile. Fixes pots rendering as a plain coloured cube.
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var pbody: Color = base
			var plit: Color = _shade(base, 0.18)
			var pdk: Color = _shade(base, -0.20)
			var pdk2: Color = _shade(base, -0.42)
			var pcx: int = S / 2
			for y in range(5, 15):                       # rounded body (narrow neck → bulge → base)
				var tt: float = float(y - 5) / 9.0
				var halfw: int = int(round(2.4 + sin(tt * PI) * 3.3))
				for x in range(pcx - halfw, pcx + halfw):
					var c: Color = pbody
					if x <= pcx - halfw + 1:
						c = plit
					elif x >= pcx + halfw - 2:
						c = pdk
					img.set_pixel(x, y, c)
			for x in range(pcx - 2, pcx + 2):            # base shadow
				img.set_pixel(x, 14, pdk2)
			for x in range(pcx - 3, pcx + 3):            # flared rim
				img.set_pixel(x, 3, plit)
				img.set_pixel(x, 4, pdk)
			for x in range(pcx - 3, pcx + 3):            # decorative band
				img.set_pixel(x, 9, pdk)
			img.set_pixel(pcx - 2, 7, plit)              # sheen glint
		Blocks.CAMPFIRE:
			# Polished campfire: a ring of grey hearth stones, three criss-cross logs with
			# round end-grain, and a full 4-tone HDR flame (deep-orange tips -> orange ->
			# yellow -> near-white hot core) that blooms via the WorldEnvironment, plus
			# rising ember sparks. Centred, transparent background.
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var cf_cx := float(S) * 0.5
			# ── Hearth stones ringing the base ──────────────────────────────────────
			# A few rounded grey stones sitting on the ground line, each a lit top pixel
			# over a shaded body so they read as little rocks, not flat squares.
			var cf_stone := Color("#787a83")
			var cf_stone_d := _shade(cf_stone, -0.22)
			var cf_stone_hi := _shade(cf_stone, 0.20)
			# stone = [left_x, top_y, width]
			for st: Vector3i in [Vector3i(0, S - 3, 3), Vector3i(4, S - 2, 3), Vector3i(9, S - 2, 3), Vector3i(S - 3, S - 3, 3)]:
				for sxo in range(st.z):
					var sx2: int = st.x + sxo
					if sx2 < 0 or sx2 >= S:
						continue
					img.set_pixel(sx2, st.y, cf_stone_hi)
					if st.y + 1 < S:
						img.set_pixel(sx2, st.y + 1, cf_stone if sxo == 0 or sxo == st.z - 1 else cf_stone_d)
			# ── Criss-cross logs (three, neat teepee) ───────────────────────────────
			# Two leaning logs + one near-flat log across the front, each with a lit top
			# edge, a shaded underside, and a round end-grain ring at the exposed butt.
			var cf_log := Color("#6a4422")
			var cf_log_hi := _shade(cf_log, 0.22)
			var cf_log_d := _shade(cf_log, -0.24)
			var cf_grain := Color("#caa46a")     # pale heartwood ring
			var cf_grain_c := _shade(cf_log, -0.34)
			for i in range(6):                    # left-leaning log (rises to the right)
				var lxl: int = 2 + i
				var lyl: int = (S - 3) - i
				if lxl < S and lyl >= 0:
					img.set_pixel(lxl, lyl, cf_log_hi)
					if lyl + 1 < S:
						img.set_pixel(lxl, lyl + 1, cf_log_d)
			for i in range(6):                    # right-leaning log (rises to the left)
				var lxr: int = (S - 3) - i
				var lyr: int = (S - 3) - i
				if lxr >= 0 and lyr >= 0:
					img.set_pixel(lxr, lyr, cf_log_hi)
					if lyr + 1 < S:
						img.set_pixel(lxr, lyr + 1, cf_log_d)
			for x in range(4, S - 4):             # front cross log (near-flat)
				img.set_pixel(x, S - 4, cf_log)
				img.set_pixel(x, S - 3, cf_log_d)
			# Round end-grain butts at the two front log ends.
			for eg: Vector2i in [Vector2i(3, S - 4), Vector2i(S - 4, S - 4)]:
				img.set_pixel(eg.x, eg.y, cf_grain)
				if eg.y + 1 < S:
					img.set_pixel(eg.x, eg.y + 1, cf_grain_c)
			# ── Layered HDR flame ───────────────────────────────────────────────────
			var cf_tip := Color(2.6, 0.55, 0.12)    # deep-orange outer
			var cf_orange := Color(2.8, 1.15, 0.22) # orange
			var cf_yellow := Color(3.0, 2.1, 0.5)   # yellow
			var cf_core := Color(3.0, 2.8, 2.0)     # near-white hot core
			var cf_top := 1
			var cf_bot := S - 4
			for y in range(cf_top, cf_bot):
				var fy := float(y - cf_top) / float(cf_bot - cf_top)   # 0 top → 1 base
				# Rounded body: narrow at the crown, bulging low, tapering back in at the
				# very base where it meets the logs — a teardrop, not a triangle.
				var bulge := sin(fy * PI) * 0.55 + fy * 0.55
				var cf_w := 0.8 + bulge * 4.6
				# Gentle asymmetric lean so the flame flickers rather than sitting rigid.
				var lean := sin(fy * 3.0) * 0.9
				var axis := cf_cx + lean
				for x in range(S):
					var d := absf(float(x) + 0.5 - axis)
					if d > cf_w:
						continue
					var t := d / maxf(cf_w, 0.01)          # 0 centre → 1 edge
					var col: Color
					if t < 0.28:
						col = cf_core.lerp(cf_yellow, t / 0.28)
					elif t < 0.55:
						col = cf_yellow.lerp(cf_orange, (t - 0.28) / 0.27)
					else:
						col = cf_orange.lerp(cf_tip, (t - 0.55) / 0.45)
					# Cooler, dimmer toward the very top tip.
					if fy < 0.22:
						col = col.lerp(cf_tip, (0.22 - fy) / 0.22 * 0.5)
					img.set_pixel(x, y, col)
			# A small detached inner tongue for extra life.
			img.set_pixel(int(cf_cx), cf_top, cf_orange)
			img.set_pixel(int(cf_cx), cf_top + 1, cf_yellow)
			# ── Rising ember sparks ─────────────────────────────────────────────────
			img.set_pixel(int(cf_cx) - 4, 2, Color(2.8, 1.3, 0.4))
			img.set_pixel(int(cf_cx) + 3, 1, Color(2.7, 0.9, 0.25))
			img.set_pixel(int(cf_cx) + 1, 4, Color(3.0, 1.6, 0.5))
		Blocks.GLOW_CRYSTAL:
			# Glowing Aetherium crystal cluster on transparent décor (its own
			# PointLight2D does the illumination; here we draw the faceted shards).
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			_crystal_cluster(img)
		Blocks.TORCH_BLOCK:
			# Polished torch: a tapered wooden handle (thinner at the foot, widening to the
			# head) with visible vertical grain, a bound cloth/tar head lashed on with twine,
			# and a SOFT multi-layer HDR flame (deep-orange outer -> orange -> yellow ->
			# near-white hot core) shaped as a rounded, gently-leaning teardrop with embers.
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var t_cx := 7.5
			# ── Tapered wooden handle ───────────────────────────────────────────────
			var t_wood := Color("#6a4422")
			for y in range(8, S):
				# Handle widens slightly toward the head (head_y=8 → 3px, foot → ~2px).
				var hw: int = 1 if y >= S - 3 else 2
				var hxl: int = int(round(t_cx)) - 1
				for k in range(hw + 1):
					var hx: int = hxl + k
					if hx < 0 or hx >= S:
						continue
					var shade: float = 0.20 if k == 0 else (-0.26 if k == hw else -0.04)
					# Faint broken vertical grain striping down the middle.
					if k == 1 and (y % 3) == 0:
						shade = -0.14
					img.set_pixel(hx, y, _shade(t_wood, shade))
			# ── Bound cloth / tar head ──────────────────────────────────────────────
			# A darker pitch-soaked wad at the top of the handle, lashed with two pale
			# twine bands — this is what burns, so the flame sits right on it.
			var t_tar := Color("#3e2a18")
			for y in range(5, 8):
				for x in range(int(t_cx) - 2, int(t_cx) + 3):
					if x >= 0 and x < S:
						img.set_pixel(x, y, _shade(t_tar, 0.06 if y == 5 else (-0.10 if y == 7 else 0.0)))
			var t_twine := Color("#b89a5e")
			for x in range(int(t_cx) - 2, int(t_cx) + 3):
				if x >= 0 and x < S:
					img.set_pixel(x, 8, t_twine)              # lower lashing band
			img.set_pixel(int(t_cx) - 2, 7, _shade(t_twine, -0.12))   # diagonal twine wrap hints
			img.set_pixel(int(t_cx) + 2, 6, _shade(t_twine, -0.12))
			# ── Soft layered HDR flame head ─────────────────────────────────────────
			var t_tip := Color(2.6, 0.55, 0.12)    # deep-orange outer
			var t_orange := Color(2.8, 1.2, 0.25)  # orange
			var t_yellow := Color(3.0, 2.15, 0.55) # yellow
			var t_core := Color(3.0, 2.8, 2.1)     # near-white hot core
			var t_top := 0
			var t_bot := 7                          # flame sits on the cloth head
			for y in range(t_top, t_bot):
				var fy := float(y - t_top) / float(t_bot - t_top)   # 0 top → 1 base
				# Rounded teardrop: pinched at the crown, fullest just below middle.
				var bulge := sin(fy * PI) * 0.5 + fy * 0.5
				var t_w := 0.6 + bulge * 3.0
				# Subtle asymmetric flicker lean (curls slightly to one side near the tip).
				var lean := sin(fy * 2.6 + 0.6) * 0.8
				var axis := t_cx + lean
				for x in range(S):
					var d := absf(float(x) + 0.5 - axis)
					if d > t_w:
						continue
					var t := d / maxf(t_w, 0.01)
					var col: Color
					if t < 0.3:
						col = t_core.lerp(t_yellow, t / 0.3)
					elif t < 0.58:
						col = t_yellow.lerp(t_orange, (t - 0.3) / 0.28)
					else:
						col = t_orange.lerp(t_tip, (t - 0.58) / 0.42)
					if fy < 0.25:                    # cooler, dimmer crown tip
						col = col.lerp(t_tip, (0.25 - fy) / 0.25 * 0.5)
					img.set_pixel(x, y, col)
			# Ember dots drifting off the flame.
			img.set_pixel(int(t_cx) + 2, 1, Color(2.7, 1.1, 0.3))
			img.set_pixel(int(t_cx) - 2, 3, Color(2.8, 1.5, 0.45))
		Blocks.LADDER:
			# A wooden ladder on transparent décor: two side rails (lit left edge, shaded
			# right edge) with several rungs, each rung carrying a 1px top highlight.
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var ld_wood := Color("#6b4423")
			var ld_hi := _shade(ld_wood, 0.22)
			var ld_sh := _shade(ld_wood, -0.22)
			# Two vertical side rails (2px each).
			for ry: int in [3, 12]:
				for y in range(S):
					img.set_pixel(ry, y, ld_hi)          # lit left edge
					img.set_pixel(ry + 1, y, ld_sh)      # shaded right edge
			# Horizontal rungs spanning between the rails.
			for ry: int in [2, 6, 10, 14]:
				for x in range(4, 12):
					img.set_pixel(x, ry, ld_wood)
					img.set_pixel(x, ry + 1, ld_sh)
				for x in range(4, 12):
					img.set_pixel(x, ry - 1, ld_hi)      # 1px highlight along rung top

		# --- ADDED: desert + furniture + alien-biome wave ---
		Blocks.CACTUS:
			# A ribbed green cactus column with rounded shoulders, a lit left rib + shaded
			# right rib, and little pale spines poking from the sides. Transparent sides so
			# the column reads as a plant, not a full square block.
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var cac: Color = Blocks.get_color(Blocks.CACTUS)
			if cac == Color.MAGENTA:                  # fallback if sibling DATA not in yet
				cac = Color("#4f8a3a")
			var cac_hi := _shade(cac, 0.20)
			var cac_l := 4                            # body spans columns 4..11
			var cac_r := 11
			for y in range(1, S):
				for x in range(cac_l, cac_r + 1):
					var rib: float = 0.0
					if x == cac_l:    rib = 0.18      # lit left edge
					elif x == cac_r:  rib = -0.22     # shaded right edge
					elif (x - cac_l) % 3 == 0: rib = -0.12   # vertical rib grooves
					else: rib = rng.randf_range(-0.05, 0.06)
					img.set_pixel(x, y, _shade(cac, rib))
			# Rounded top crown.
			img.set_pixel(cac_l, 1, Color(0, 0, 0, 0))
			img.set_pixel(cac_r, 1, Color(0, 0, 0, 0))
			for x in range(cac_l + 1, cac_r):
				img.set_pixel(x, 0, _shade(cac_hi, 0.06))
			# Pale spines along the ribs (alternating sides).
			var cac_spine := Color("#e6e2b0")
			for sy in range(3, S - 1, 3):
				img.set_pixel(cac_l - 1, sy, cac_spine)
				img.set_pixel(cac_r + 1, sy + 1, cac_spine)
				img.set_pixel(cac_l + 3, sy, _shade(cac_spine, -0.1))
		Blocks.BED:
			# A bed drawn within the tile (non-solid décor): a dark wooden frame with a
			# head/foot board, a soft mattress, a striped blanket pulled up, and a white
			# pillow at the head end. Reads clearly as a bed.
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var bd_wood := Color("#6b4326")
			var bd_wood_d := _shade(bd_wood, -0.26)
			var bd_mat := Color("#e7e0d2")           # mattress / sheet
			var bd_blanket := Color("#b8424e")       # red blanket
			var bd_blanket_d := _shade(bd_blanket, -0.16)
			var bd_pillow := Color("#fbfaf5")
			var bd_top := 6                           # bed occupies the lower half of the tile
			var bd_bot := S - 1
			# Frame rails (top edge + bottom edge) and the two end posts.
			for x in range(1, S - 1):
				img.set_pixel(x, bd_top, _shade(bd_wood, 0.16))
				img.set_pixel(x, bd_bot, bd_wood_d)
			for py: int in [bd_top - 2, bd_top - 1, bd_top, bd_top + 1, bd_top + 2, bd_top + 3]:
				if py >= 0 and py < S:
					img.set_pixel(1, py, bd_wood)       # head board (taller, left)
					img.set_pixel(0, py, bd_wood_d)
			for py in range(bd_top, bd_bot):
				img.set_pixel(S - 1, py, bd_wood)       # foot board (right)
			# Mattress fill.
			for y in range(bd_top + 1, bd_bot):
				for x in range(2, S - 1):
					img.set_pixel(x, y, bd_mat)
			# Blanket pulled up over the foot two-thirds, with a folded lip.
			for y in range(bd_top + 1, bd_bot):
				for x in range(6, S - 1):
					img.set_pixel(x, y, bd_blanket if ((x + y) % 4 != 0) else bd_blanket_d)
			for y in range(bd_top + 1, bd_bot):
				img.set_pixel(6, y, _shade(bd_blanket, 0.18))   # lit fold edge
			# Pillow at the head end.
			for y in range(bd_top + 1, bd_top + 4):
				for x in range(2, 6):
					img.set_pixel(x, y, bd_pillow if y < bd_top + 3 else _shade(bd_pillow, -0.10))
		Blocks.RAIN_COLLECTOR:
			# A wooden barrel/basin: tapered stave body with a lit left + shaded right, two
			# dark metal hoops banding it, and a still water surface caught inside the rim.
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var rc_wood := Color("#7a5230")
			var rc_wood_hi := _shade(rc_wood, 0.18)
			var rc_hoop := Color("#4a4a52")
			var rc_top := 2
			var rc_l := 2
			var rc_r := S - 3
			for y in range(rc_top, S - 1):
				for x in range(rc_l, rc_r + 1):
					var sh: float = 0.16 if x == rc_l else (-0.22 if x == rc_r else rng.randf_range(-0.05, 0.05))
					if (x - rc_l) % 4 == 0 and x != rc_l and x != rc_r:
						sh = -0.12                       # stave seams
					img.set_pixel(x, y, _shade(rc_wood, sh))
			# Water surface inside the rim.
			var rc_water := Color(0.30, 0.55, 0.95, 0.92)
			for y in range(rc_top + 1, rc_top + 4):
				for x in range(rc_l + 1, rc_r):
					img.set_pixel(x, y, rc_water if y > rc_top + 1 else _shade(rc_water, 0.22))
			# Rim lip over the water.
			for x in range(rc_l, rc_r + 1):
				img.set_pixel(x, rc_top, rc_wood_hi)
			# Two metal hoops around the body.
			for hy: int in [rc_top + 5, S - 4]:
				for x in range(rc_l, rc_r + 1):
					img.set_pixel(x, hy, rc_hoop)
					if hy + 1 < S:
						img.set_pixel(x, hy + 1, _shade(rc_hoop, -0.18))
		Blocks.ALIEN_GRASS:
			# Eerie alien topsoil: a violet-grey under-layer crowned with glowing teal
			# fronds and an odd luminous speckle, so it reads as otherworldly ground.
			var ag_soil := Color("#2e2740")
			for y in range(4, S):
				for x in range(S):
					var agd := -0.04 * (float(y - 4) / float(S - 4))
					img.set_pixel(x, y, _shade(ag_soil, rng.randf_range(-0.06, 0.06) + agd))
			var ag_top: Color = Blocks.get_color(Blocks.ALIEN_GRASS)
			if ag_top == Color.MAGENTA:
				ag_top = Color("#2fb8a6")
			for x in range(S):
				img.set_pixel(x, 0, _shade(ag_top, 0.24))   # bright teal rim
				img.set_pixel(x, 1, _shade(ag_top, 0.10))
				var agbl := rng.randi_range(2, 5)
				for y in range(2, agbl):
					img.set_pixel(x, y, _shade(ag_top, rng.randf_range(-0.05, 0.08)))
			for _i in range(rng.randi_range(3, 5)):          # luminous spores
				img.set_pixel(rng.randi_range(0, S - 1), rng.randi_range(1, 5), Color(0.7, 2.0, 1.8))
		Blocks.ALIEN_DIRT:
			# Alien subsoil: violet-grey earth flecked with cold teal mineral grains.
			var ad: Color = Blocks.get_color(Blocks.ALIEN_DIRT)
			if ad == Color.MAGENTA:
				ad = Color("#3a3350")
			_mottle(img, rng, ad, 6, 0.10)
			for _i in range(rng.randi_range(5, 8)):
				var adx := rng.randi_range(1, S - 2)
				var ady := rng.randi_range(1, S - 2)
				img.set_pixel(adx, ady, Color(0.35, 0.85, 0.82))    # teal mineral fleck
			for _i in range(rng.randi_range(3, 5)):
				img.set_pixel(rng.randi_range(1, S - 2), rng.randi_range(1, S - 2), _shade(ad, -0.16))
		Blocks.ALIEN_STONE:
			# Alien bedrock: cold violet stone laced with faint teal veins + glints.
			var ast: Color = Blocks.get_color(Blocks.ALIEN_STONE)
			if ast == Color.MAGENTA:
				ast = Color("#403a55")
			_mottle(img, rng, ast, 8, 0.12)
			_draw_cracks(img, rng, _shade(ast, -0.20), 3)
			var ast_vein := Color(0.3, 0.8, 0.85)
			for _i in range(rng.randi_range(2, 4)):
				var vx := rng.randi_range(1, S - 2)
				var vy := rng.randi_range(1, S - 2)
				for _s in range(rng.randi_range(3, 6)):
					if vx >= 0 and vy >= 0 and vx < S and vy < S:
						img.set_pixel(vx, vy, ast_vein)
					vx += rng.randi_range(-1, 1)
					vy += rng.randi_range(0, 1)
			for _i in range(rng.randi_range(3, 5)):
				img.set_pixel(rng.randi_range(0, S - 1), rng.randi_range(0, S - 1), _shade(ast, 0.14))
		Blocks.ALIEN_CRYSTAL:
			# A glowing faceted alien crystal that fills the tile: an HDR teal/violet body
			# with bright bloomed facets and dark seams, so it lights up under bloom. Solid
			# block, so it is drawn full-tile (no transparency).
			var xc_body := Color(0.45, 1.5, 1.45)    # HDR teal core (blooms)
			var xc_violet := Color(1.1, 0.6, 1.7)    # violet flank
			var xc_seam := Color(0.10, 0.30, 0.34)
			var xc_hi := Color(2.4, 2.9, 2.9)        # near-white facet glints
			var cxf := float(S) * 0.5
			var cyf := float(S) * 0.5
			for y in range(S):
				for x in range(S):
					var nx := (float(x) + 0.5 - cxf) / cxf
					var ny := (float(y) + 0.5 - cyf) / cyf
					# Diamond facet split: blend teal↔violet across a diagonal.
					var mix: float = clampf((nx + ny) * 0.5 + 0.5, 0.0, 1.0)
					var c := xc_body.lerp(xc_violet, mix)
					# Darken toward the rim so the gem reads as faceted, brightest at core.
					var rim: float = maxf(absf(nx), absf(ny))
					c = c.lerp(xc_seam, clampf((rim - 0.5) * 1.3, 0.0, 0.85))
					img.set_pixel(x, y, c)
			# Facet seams (a few diagonal dark lines) + bright glints.
			for k in range(S):
				img.set_pixel(k, k, xc_seam)
				img.set_pixel(S - 1 - k, k, _shade(xc_seam, 0.05))
			for gp: Vector2i in [Vector2i(5, 4), Vector2i(10, 6), Vector2i(7, 10), Vector2i(11, 11)]:
				img.set_pixel(gp.x, gp.y, xc_hi)

		Blocks.METAL_HULL:
			# Riveted hull plating: an 8px panel grid + corner rivet studs + a top sheen.
			for sx: int in [0, 8]:
				for y in range(S):
					img.set_pixel(sx, y, _shade(base, -0.24))
			for sy: int in [0, 8]:
				for x in range(S):
					img.set_pixel(x, sy, _shade(base, -0.24))
			for rv: Vector2i in [Vector2i(3, 3), Vector2i(3, 11), Vector2i(11, 3), Vector2i(11, 11)]:
				img.set_pixel(rv.x, rv.y, _shade(base, 0.30))
			for x in range(S):
				img.set_pixel(x, 1, _shade(base, 0.12))

		Blocks.RAIL:
			# A mine-cart track laid on a floor: wooden ties + a sheened steel rail.
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var tie := Color("#4a3320")
			for tx in range(0, S, 4):
				img.set_pixel(tx, 13, tie)
				img.set_pixel(tx, 14, tie)
			var railc := Color("#80828c")
			for x in range(S):
				img.set_pixel(x, 12, railc)
				img.set_pixel(x, 13, _shade(railc, -0.30))
		Blocks.MINECART:
			# An ore cart on the rail: an outlined steel tub of ore on two wheels
			# (light body + dark outline so it reads against the dark mine floor).
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, Color(0, 0, 0, 0))
			var outl := Color("#15151b")
			var cbody := Color("#777787")
			for y in range(6, 13):
				for x in range(3, 13):
					if x == 3 or x == 12 or y == 12:
						img.set_pixel(x, y, outl)
					elif x <= 5 or x >= 10 or y >= 10:
						img.set_pixel(x, y, cbody)
			for x in range(4, 12):
				img.set_pixel(x, 6, Color("#9c9cac"))
			var core := Color("#8a6a44")
			for x in range(5, 11):
				img.set_pixel(x, 7, core)
				img.set_pixel(x, 8, _shade(core, -0.12))
			img.set_pixel(6, 7, Color("#d4b474"))
			img.set_pixel(9, 8, Color("#c4a464"))
			var wheel := Color("#222228")
			for wx: int in [5, 10]:
				img.set_pixel(wx - 1, 13, wheel)
				img.set_pixel(wx, 13, wheel)
				img.set_pixel(wx, 14, wheel)

		Blocks.CHEST:
			# Wooden chest with high contrast so it reads clearly underground: a domed
			# lid, dark iron bands + corner rivets, and a gold lock with a keyhole.
			var cwood := base
			var clid  := _shade(base, 0.18)
			var cband := _shade(base, -0.55)
			var cedge := _shade(base, -0.72)
			for y in range(S):
				for x in range(S):
					img.set_pixel(x, y, clid if y < 6 else cwood)
			# Wood grain on the body
			for x in range(3, 13):
				img.set_pixel(x, 9,  _shade(cwood, -0.14))
				img.set_pixel(x, 12, _shade(cwood, -0.14))
			# Domed lid: bright top edge, darker rounded corners
			for x in range(3, 13):
				img.set_pixel(x, 0, _shade(clid, 0.3))
			img.set_pixel(2, 0, cedge); img.set_pixel(13, 0, cedge)
			# Lid seam + side bands + outline
			for x in range(S):
				img.set_pixel(x, 5, cband); img.set_pixel(x, 6, cband)
				img.set_pixel(x, 15, cedge)
			for y in range(S):
				img.set_pixel(2, y, cband); img.set_pixel(13, y, cband)
				img.set_pixel(0, y, cedge); img.set_pixel(15, y, cedge)
			# Corner rivets
			for rv: Array in [[2, 1], [13, 1], [2, 14], [13, 14]]:
				img.set_pixel(int(rv[0]), int(rv[1]), Color("#d9d9e2"))
			# Gold lock plate + keyhole
			for y in range(6, 11):
				for x in range(6, 10):
					img.set_pixel(x, y, Color("#ffd24a"))
			for x in range(6, 10):
				img.set_pixel(x, 6, Color("#fff0a0"))
			img.set_pixel(7, 8, Color("#3a2a08")); img.set_pixel(8, 8, Color("#3a2a08"))
			img.set_pixel(8, 9, Color("#3a2a08"))
		Blocks.FURNACE:
			# Stone furnace with a glowing arched mouth.
			for y in range(7, 14):
				for x in range(4, 12):
					img.set_pixel(x, y, Color("#15100c"))
			for y in range(9, 14):
				var fw := y - 8
				for x in range(8 - fw, 8 + fw):
					if x >= 4 and x < 12:
						img.set_pixel(x, y, Color(2.4, 1.3, 0.4).lerp(Color(2.8, 0.7, 0.18), float(13 - y) / 5.0))
			for x in range(S):
				img.set_pixel(x, 0, _shade(base, 0.2))
		Blocks.ANVIL:
			# Iron anvil: a heavy top face, a narrow waist and a base.
			var alite := _shade(base, 0.28)
			var adark := _shade(base, -0.3)
			for x in range(2, 15):
				img.set_pixel(x, 4, base); img.set_pixel(x, 5, adark)
			for x in range(2, 6):
				img.set_pixel(x, 4, alite)
			for y in range(6, 9):
				for x in range(6, 10):
					img.set_pixel(x, y, adark)
			for x in range(3, 13):
				img.set_pixel(x, 11, base); img.set_pixel(x, 12, adark)
		Blocks.WORKBENCH:
			# Workbench: a plank worktop on legs, with a saw resting on it.
			var wdark := _shade(base, -0.32)
			for x in range(S):
				img.set_pixel(x, 5, base); img.set_pixel(x, 6, base)
				img.set_pixel(x, 4, _shade(base, 0.2))
			for lx: int in [3, 12]:
				for y in range(7, S):
					img.set_pixel(lx, y, wdark)
			for sx in range(4, 12):
				img.set_pixel(sx, 3 - (sx - 4) / 3, Color("#cfd6dd"))   # saw blade
			img.set_pixel(4, 3, Color("#7f6a4a"))
		Blocks.ALCHEMY_TABLE:
			# Alchemy table: a dark bench bearing a glowing purple flask.
			for x in range(S):
				img.set_pixel(x, 9, _shade(base, -0.2)); img.set_pixel(x, 10, _shade(base, -0.35))
			for lx: int in [3, 12]:
				for y in range(11, S):
					img.set_pixel(lx, y, _shade(base, -0.45))
			for fy in range(4, 9):
				for fx in range(6, 11):
					if absi(fx - 8) + absi(fy - 6) <= 3:
						img.set_pixel(fx, fy, Color("#b07cff"))   # bubbling flask
			img.set_pixel(7, 4, Color(0.95, 0.9, 1.0, 0.8))      # glass shine
		Blocks.LIFE_CRYSTAL:
			# A faceted life crystal (the emissive pass adds its red glow).
			for y in range(S):
				for x in range(S):
					var dd := absi(x - 8) + absi(y - 8)
					if dd <= 6:
						img.set_pixel(x, y, base if dd > 2 else _shade(base, 0.3))
			img.set_pixel(6, 6, Color(1, 0.8, 0.88))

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

	# Emissive blocks glow from a hot core fading outward. Campfire/torch/crystals are
	# skipped — they draw their own HDR art, which the WorldEnvironment bloom lights
	# (the generic hot-core overlay would wash out their hand-drawn facets/flame).
	if Blocks.is_emissive(block_id) and block_id != Blocks.CAMPFIRE and block_id != Blocks.TORCH_BLOCK and block_id != Blocks.GLOW_CRYSTAL and block_id != Blocks.WINDOW and block_id != Blocks.ALIEN_CRYSTAL:
		var hot := _shade(base, 0.30)
		var cx := S * 0.5
		for y in range(S):
			for x in range(S):
				var d := Vector2(x - cx + 0.5, y - cx + 0.5).length() / (S * 0.6)
				if d < 1.0:
					img.set_pixel(x, y, img.get_pixel(x, y).lerp(hot, (1.0 - d) * 0.7))
		# Hellstone gets HDR molten cracks (>1 so they bloom and the hell layer glows).
		if block_id == Blocks.HELLSTONE:
			_draw_cracks(img, rng, Color(2.6, 1.5, 0.4), 3)
			_draw_cracks(img, rng, Color(3.0, 0.9, 0.2), 2)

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
## Faceted cyan crystal cluster (tapering shards) on a transparent tile. The
## cell's PointLight2D supplies the glow; this is the shard art.
func _crystal_cluster(img: Image) -> void:
	var S := Blocks.BLOCK_SIZE
	var body := Color(0.45, 1.25, 1.5)       # HDR-ish cyan so it blooms when its light hits it
	var edge := Color(0.12, 0.52, 0.66)
	var hi := Color(1.9, 2.5, 2.7)           # bright tips → bloom highlights
	var shards := [[8, 13, 3], [4, 8, 2], [12, 9, 2], [10, 6, 1], [6, 5, 1]]
	for s: Array in shards:
		var bx := int(s[0])
		var h := int(s[1])
		var w0 := int(s[2])
		for k in range(h):
			var y := S - 1 - k
			if y < 0:
				continue
			var t := float(k) / float(maxi(h - 1, 1))
			var half := int(round(float(w0) * (1.0 - t)))
			for dx in range(-half, half + 1):
				var x := bx + dx
				if x < 0 or x >= S:
					continue
				var col := body
				if dx == -half or dx == half:
					col = edge
				elif dx == -half + 1:
					col = hi
				img.set_pixel(x, y, col)
		img.set_pixel(clampi(bx, 0, S - 1), maxi(0, S - h), hi)   # bright tip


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
	_tilemap.add_layer(-1)            # layer 1 = edge overlay, drawn above the base
	add_child(_tilemap)

	# Liquids live on their own TileMap (sharing the same TileSet) so we can drive
	# them with an animated wave shader. z just behind the solid blocks (z0) and in
	# front of the wall backdrop (z-50): a submerged block still occludes the liquid,
	# but the liquid shows the cave wall through its translucency.
	_liquid_tilemap = TileMap.new()
	_liquid_tilemap.tile_set = _tileset
	_liquid_tilemap.name     = "LiquidTileMap"
	_liquid_tilemap.z_index  = -1
	_liquid_tilemap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var wmat := ShaderMaterial.new()
	wmat.shader = load("res://water.gdshader")
	_liquid_tilemap.material = wmat
	add_child(_liquid_tilemap)

	# Foliage (leaves) on its own layer too, with a wind-sway shader. z1: in front of
	# solid blocks (the canopy reads over the trunk) but behind entities (z2)/player (z3).
	_foliage_tilemap = TileMap.new()
	_foliage_tilemap.tile_set = _tileset
	_foliage_tilemap.name     = "FoliageTileMap"
	_foliage_tilemap.z_index  = 1
	_foliage_tilemap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var fmat := ShaderMaterial.new()
	fmat.shader = load("res://foliage.gdshader")
	_foliage_tilemap.material = fmat
	add_child(_foliage_tilemap)


# ── Wall tileset / tilemap construction (Lever 2) ─────────────────────────────

func _build_wall_tileset() -> void:
	_wall_tileset = TileSet.new()
	_wall_tileset.tile_size = Vector2i(Blocks.BLOCK_SIZE, Blocks.BLOCK_SIZE)
	var next := 0
	for wt: int in WALL_TYPES:
		_wall_tileset.add_source(_make_wall_source(wt), next)
		_wall_source_ids[wt] = next
		next += 1


func _build_wall_tilemap() -> void:
	_wall_tilemap = TileMap.new()
	_wall_tilemap.tile_set = _wall_tileset
	_wall_tilemap.name     = "WallTileMap"
	_wall_tilemap.z_index  = -50      # behind the foreground (z 0); still in front of the Sky CanvasLayer (-10)
	_wall_tilemap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_wall_tilemap)


# Base colours per wall band — dark, low-saturation versions of the matching
# foreground material so the backdrop reads as recessed rock the carry-light
# reveals, with clear value separation from the blocks in front.
func _wall_base_color(wt: int) -> Color:
	match wt:
		WALL_DIRT:    return Color("#33240f")
		WALL_STONE:   return Color("#2f333d")
		WALL_SILICON: return Color("#232e27")
		WALL_FLESH:   return Color("#311619")
		WALL_DEEP:    return Color("#3a1c12")
		WALL_WOOD:    return Color("#54412a")
	return Color("#222222")


func _make_wall_source(wt: int) -> TileSetAtlasSource:
	var S := Blocks.BLOCK_SIZE
	var diffuse := Image.create(S * VARIANTS, S, false, Image.FORMAT_RGBA8)
	var region := Rect2i(0, 0, S, S)
	for v in range(VARIANTS):
		diffuse.blit_rect(_make_wall_image(wt, v), region, Vector2i(v * S, 0))
	var src := TileSetAtlasSource.new()
	src.texture             = ImageTexture.create_from_image(diffuse)
	src.texture_region_size = Vector2i(S, S)
	for v in range(VARIANTS):
		src.create_tile(Vector2i(v, 0))
	return src


## Organic dark rock backdrop. Deliberately has NO per-tile border/bevel — that
## re-introduces the grid the user disliked; depth comes from value separation
## plus the foreground edge AO in front of it.
func _make_wall_image(wt: int, variant: int) -> Image:
	var S := Blocks.BLOCK_SIZE
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var base := _wall_base_color(wt)
	var rng := RandomNumberGenerator.new()
	rng.seed = (wt + 1) * 1597 + variant * 313 + 7

	# Low base grain (avoid salt-and-pepper static).
	for y in range(S):
		for x in range(S):
			img.set_pixel(x, y, _shade(base, rng.randf_range(-0.028, 0.028)))

	# Seamless broad + fine tonal blobs (wrap toroidally so adjacent tiles blend
	# with no grid/seam). Varying darkness reads as a rough rock face fading into
	# shadow, instead of a uniform field or a tiled lattice.
	for _i in range(rng.randi_range(3, 4)):
		_blob_wrap(img, rng.randi_range(0, S - 1), rng.randi_range(0, S - 1),
			rng.randi_range(4, 7), rng.randf_range(-0.12, 0.08))
	for _i in range(rng.randi_range(5, 7)):
		_blob_wrap(img, rng.randi_range(0, S - 1), rng.randi_range(0, S - 1),
			rng.randi_range(1, 2), rng.randf_range(-0.08, 0.05))

	# Wooden interior backing reads as vertical boards (seams + a sheen beside each).
	if wt == WALL_WOOD:
		var seam := _shade(base, -0.20)
		var sheen := _shade(base, 0.10)
		for sx in [2, 7, 12]:
			for y in range(S):
				img.set_pixel(sx, y, _shade(seam, rng.randf_range(-0.03, 0.03)))
				img.set_pixel(sx + 1, y, sheen if (y % 2) == 0 else img.get_pixel(sx + 1, y))
	return img


## Soft circular tonal blob centred at (cx,cy), radius r, intensity sh — wrapped at
## the tile edges so the wall tiles seamlessly (no per-tile grid or seams).
func _blob_wrap(img: Image, cx: int, cy: int, r: int, sh: float) -> void:
	var S := Blocks.BLOCK_SIZE
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var d2 := dx * dx + dy * dy
			if d2 > r * r:
				continue
			var fall := 1.0 - sqrt(float(d2)) / float(r)
			var xx := ((cx + dx) % S + S) % S
			var yy := ((cy + dy) % S + S) % S
			img.set_pixel(xx, yy, _shade(img.get_pixel(xx, yy), sh * fall))


# ── Edge overlay textures (Lever 1 — autotiling) ──────────────────────────────

## Builds the 256-tile edge atlas (16×16 grid). Tile (m&15, m>>4) carries the
## edge treatment for air-neighbour mask m. Drawn over the base material with
## alpha blending, so white pixels lighten (rim light) and black pixels darken
## (shadow / ambient occlusion).
func _make_edge_source() -> TileSetAtlasSource:
	var S := Blocks.BLOCK_SIZE
	var atlas := Image.create(S * 16, S * 16, false, Image.FORMAT_RGBA8)
	var region := Rect2i(0, 0, S, S)
	for m in range(256):
		atlas.blit_rect(_make_edge_image(m), region, Vector2i((m & 15) * S, (m >> 4) * S))
	var src := TileSetAtlasSource.new()
	src.texture             = ImageTexture.create_from_image(atlas)
	src.texture_region_size = Vector2i(S, S)
	for m in range(256):
		src.create_tile(Vector2i(m & 15, m >> 4))
	return src


## Composites colour `c` at alpha `a` OVER the existing pixel (straight-alpha
## "over"), so stacked rim/shadow strokes blend correctly into one RGBA tile.
func _over(img: Image, x: int, y: int, c: Color, a: float) -> void:
	var dst := img.get_pixel(x, y)
	var oa := a + dst.a * (1.0 - a)
	if oa <= 0.0001:
		img.set_pixel(x, y, Color(0, 0, 0, 0))
		return
	var inv := dst.a * (1.0 - a)
	img.set_pixel(x, y, Color(
		(c.r * a + dst.r * inv) / oa,
		(c.g * a + dst.g * inv) / oa,
		(c.b * a + dst.b * inv) / oa,
		oa))


const _BLACK := Color(0, 0, 0)
const _WHITE := Color(1, 1, 1)

## Edge treatment for one 8-bit air-neighbour mask. Light is assumed to come from
## above: top-exposed edges get a bright rim, bottom a drop shadow, sides a mild
## occlusion, and inner (concave) corners a small AO dab.
func _make_edge_image(mask: int) -> Image:
	var S := Blocks.BLOCK_SIZE
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var open_n := (mask & 1) != 0
	var open_e := (mask & 2) != 0
	var open_s := (mask & 4) != 0
	var open_w := (mask & 8) != 0

	# Side occlusion (rows 2..S-1 so the top corners stay lit).
	if open_w:
		for y in range(2, S):
			_over(img, 0, y, _BLACK, 0.34)
			_over(img, 1, y, _BLACK, 0.16)
	if open_e:
		for y in range(2, S):
			_over(img, S - 1, y, _BLACK, 0.34)
			_over(img, S - 2, y, _BLACK, 0.16)

	# Bottom drop shadow (grounds the block).
	if open_s:
		for x in range(S):
			_over(img, x, S - 1, _BLACK, 0.52)
			_over(img, x, S - 2, _BLACK, 0.30)
			_over(img, x, S - 3, _BLACK, 0.14)

	# Top rim light — applied last so it wins at the top corners.
	if open_n:
		for x in range(S):
			_over(img, x, 0, _WHITE, 0.34)
			_over(img, x, 1, _WHITE, 0.16)
			_over(img, x, 2, _WHITE, 0.06)

	# Concave inner-corner AO: a diagonal neighbour is open while both of its
	# cardinals are solid (a notch carved into the mass — e.g. cave wall corners).
	if (mask & 16) != 0 and not open_n and not open_e:        # NE
		_over(img, S - 1, 0, _BLACK, 0.30); _over(img, S - 2, 0, _BLACK, 0.15); _over(img, S - 1, 1, _BLACK, 0.15)
	if (mask & 32) != 0 and not open_s and not open_e:        # SE
		_over(img, S - 1, S - 1, _BLACK, 0.30); _over(img, S - 2, S - 1, _BLACK, 0.15); _over(img, S - 1, S - 2, _BLACK, 0.15)
	if (mask & 64) != 0 and not open_s and not open_w:        # SW
		_over(img, 0, S - 1, _BLACK, 0.30); _over(img, 1, S - 1, _BLACK, 0.15); _over(img, 0, S - 2, _BLACK, 0.15)
	if (mask & 128) != 0 and not open_n and not open_w:       # NW
		_over(img, 0, 0, _BLACK, 0.30); _over(img, 1, 0, _BLACK, 0.15); _over(img, 0, 1, _BLACK, 0.15)

	return img


## Grass-fringe atlas: blades rising from the bottom of an AIR cell that sits
## directly above grass, so the surface line reads as soft growth rather than a
## hard square top. A few column variants picked by world-x.
func _make_fringe_source() -> TileSetAtlasSource:
	var S := Blocks.BLOCK_SIZE
	var strip := Image.create(S * FRINGE_VARIANTS, S, false, Image.FORMAT_RGBA8)
	var region := Rect2i(0, 0, S, S)
	for v in range(FRINGE_VARIANTS):
		strip.blit_rect(_make_fringe_image(v), region, Vector2i(v * S, 0))
	var src := TileSetAtlasSource.new()
	src.texture             = ImageTexture.create_from_image(strip)
	src.texture_region_size = Vector2i(S, S)
	for v in range(FRINGE_VARIANTS):
		src.create_tile(Vector2i(v, 0))
	return src


## One fringe cell: always a low grass base (keeps the surface line continuous),
## with ~1 in 4 columns sprouting a flower, mushroom or taller clump so the
## meadow reads lush and varied instead of a flat green strip.
func _make_fringe_image(variant: int) -> Image:
	var S := Blocks.BLOCK_SIZE
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1009 + variant * 277
	_fringe_grass(img, rng, variant == 3 or variant == 9)
	match variant:
		5:  _fringe_flower(img, rng, Color("#ff5a6a"))   # red
		8:  _fringe_flower(img, rng, Color("#ffd24a"))   # golden
		11: _fringe_flower(img, rng, Color("#e9ecff"))   # white
		14: _fringe_mushroom(img, rng)
	return img


## Water-surface crest atlas: a wavy bright waterline drawn at the TOP of a water
## cell that has air above. Variants shift the wave phase so a long shoreline
## ripples instead of repeating one stamp. Transparent below the thin crest.
func _make_water_surface_source() -> TileSetAtlasSource:
	var S := Blocks.BLOCK_SIZE
	var strip := Image.create(S * FRINGE_VARIANTS, S, false, Image.FORMAT_RGBA8)
	var region := Rect2i(0, 0, S, S)
	for v in range(FRINGE_VARIANTS):
		strip.blit_rect(_make_water_surface_image(v), region, Vector2i(v * S, 0))
	var src := TileSetAtlasSource.new()
	src.texture             = ImageTexture.create_from_image(strip)
	src.texture_region_size = Vector2i(S, S)
	for v in range(FRINGE_VARIANTS):
		src.create_tile(Vector2i(v, 0))
	return src


func _make_water_surface_image(variant: int) -> Image:
	var S := Blocks.BLOCK_SIZE
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)   # transparent base
	var phase := float(variant) * 0.7
	var crest := Color(0.82, 0.94, 1.0)      # bright foam
	var body  := Color(0.40, 0.66, 0.98)     # lighter water just under the crest
	for x in range(S):
		var w := sin(float(x) * 0.85 + phase) + 0.5 * sin(float(x) * 1.9 - phase * 1.3)
		var hh := clampi(1 + int(round(1.3 + 0.9 * w)), 1, 4)
		for y in range(hh):
			if y == 0:
				img.set_pixel(x, y, Color(crest.r, crest.g, crest.b, 0.92))
			else:
				var a := clampf(0.55 - 0.12 * float(y), 0.12, 0.55)
				img.set_pixel(x, y, Color(body.r, body.g, body.b, a))
	var srng := RandomNumberGenerator.new()
	srng.seed = 7331 + variant * 131
	for _i in range(srng.randi_range(1, 2)):
		img.set_pixel(srng.randi_range(0, S - 1), 0, Color(1, 1, 1, 0.95))
	return img


func _fringe_grass(img: Image, rng: RandomNumberGenerator, tall: bool) -> void:
	var S := Blocks.BLOCK_SIZE
	var grass := Blocks.get_color(Blocks.GRASS)
	var base := 4 if tall else 2
	for x in range(S):
		var h := rng.randi_range(base, base + 3)
		if rng.randf() < 0.18:
			h += rng.randi_range(1, 5 if tall else 3)
		h = mini(h, S - 1)
		for k in range(h):
			var y := S - 1 - k
			var t := float(k) / float(maxi(h - 1, 1))
			img.set_pixel(x, y, _shade(grass, lerpf(0.05, 0.24, t) + rng.randf_range(-0.04, 0.04)))


func _fringe_flower(img: Image, rng: RandomNumberGenerator, bloom: Color) -> void:
	var S := Blocks.BLOCK_SIZE
	var stem := _shade(Blocks.get_color(Blocks.GRASS), -0.05)
	var sx := clampi(8 + rng.randi_range(-2, 2), 2, S - 3)
	var top := maxi(2, S - rng.randi_range(8, 12))
	for y in range(top, S):
		img.set_pixel(sx, y, stem)
	img.set_pixel(clampi(sx - 1, 0, S - 1), mini(top + 3, S - 1), _shade(stem, 0.10))  # leaves
	img.set_pixel(clampi(sx + 1, 0, S - 1), mini(top + 5, S - 1), _shade(stem, 0.10))
	for d: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(1, -1)]:
		img.set_pixel(clampi(sx + d.x, 0, S - 1), clampi(top + d.y, 0, S - 1), bloom)
	img.set_pixel(sx, top, Color("#ffe66a"))             # bright center


func _fringe_mushroom(img: Image, rng: RandomNumberGenerator) -> void:
	var S := Blocks.BLOCK_SIZE
	var sx := clampi(8 + rng.randi_range(-2, 2), 3, S - 4)
	var top := S - rng.randi_range(3, 5)
	for y in range(top, S):
		img.set_pixel(sx, y, Color("#ece2d0"))           # pale stem
		img.set_pixel(sx + 1, y, Color("#d6ccb6"))
	var cap := Color("#cc3a2a")
	for dx in range(-3, 5):
		img.set_pixel(clampi(sx + dx - 1, 0, S - 1), top - 1, cap)
	for dx in range(-2, 4):
		img.set_pixel(clampi(sx + dx - 1, 0, S - 1), top - 2, cap)
	img.set_pixel(sx, top - 3, _shade(cap, 0.12))        # cap crown
	img.set_pixel(clampi(sx - 1, 0, S - 1), top - 1, Color("#ffece0"))   # spots
	img.set_pixel(clampi(sx + 2, 0, S - 1), top - 2, Color("#ffece0"))


# ── Wall + overlay runtime placement ──────────────────────────────────────────

## Which background wall (if any) belongs at a world cell. `surface` is the
## column's surface row (passed in to avoid re-sampling noise per cell).
func _wall_type_at(by: int, surface: int) -> int:
	if by - surface < 1:
		return -1                                   # at/above surface → sky, no wall
	if by >= WorldGenerator.WORLD_HEIGHT - 21:
		return WALL_DEEP
	if by >= 317:
		return WALL_FLESH
	if by >= 179:
		return WALL_SILICON
	if by - surface <= 5:
		return WALL_DIRT
	return WALL_STONE


func _set_wall(bx: int, by: int, surface: int) -> void:
	var cell := Vector2i(bx, by)
	var wt: int = _wall_overrides[cell] if _wall_overrides.has(cell) else _wall_type_at(by, surface)
	if wt < 0:
		_wall_tilemap.erase_cell(0, cell)
		return
	var v: int = (absi(bx * 73856093) ^ absi(by * 19349663)) % VARIANTS
	_wall_tilemap.set_cell(0, cell, _wall_source_ids[wt], Vector2i(v, 0))


## Forces a specific wall type at a cell regardless of depth — e.g. a warm wood
## backing behind an NPC hut interior so the room reads as enclosed instead of a
## window onto the sky. Persists in _wall_overrides (survives chunk reload) and
## paints immediately when the chunk is loaded.
func set_wall_at(bx: int, by: int, wall_type: int) -> void:
	_wall_overrides[Vector2i(bx, by)] = wall_type
	var cp := Vector2i(floori(float(bx) / CHUNK_SIZE), floori(float(by) / CHUNK_SIZE))
	if _loaded.get(cp, false):
		var v: int = (absi(bx * 73856093) ^ absi(by * 19349663)) % VARIANTS
		_wall_tilemap.set_cell(0, Vector2i(bx, by), _wall_source_ids[wall_type], Vector2i(v, 0))


## True if the cell reads as "open" (exposed to air) for edge purposes. Cells in
## ungenerated chunks are treated as SOLID so we never draw a spurious edge at the
## loaded-area frontier (it resolves once the neighbour chunk loads).
func _open(bx: int, by: int) -> bool:
	var cp := Vector2i(floori(float(bx) / CHUNK_SIZE), floori(float(by) / CHUNK_SIZE))
	if not _data.has(cp):
		return false
	var lx := bx - cp.x * CHUNK_SIZE
	var ly := by - cp.y * CHUNK_SIZE
	return not Blocks.is_solid(_data[cp][ly * CHUNK_SIZE + lx])


func _edge_mask(bx: int, by: int) -> int:
	var m := 0
	if _open(bx,     by - 1): m |= 1     # N
	if _open(bx + 1, by):     m |= 2     # E
	if _open(bx,     by + 1): m |= 4     # S
	if _open(bx - 1, by):     m |= 8     # W
	if _open(bx + 1, by - 1): m |= 16    # NE
	if _open(bx + 1, by + 1): m |= 32    # SE
	if _open(bx - 1, by + 1): m |= 64    # SW
	if _open(bx - 1, by - 1): m |= 128   # NW
	return m


## Paints the layer-1 overlay for one cell: an edge tile for a solid block with an
## exposed face, or a grass fringe for an air cell sitting on grass, else nothing.
func _set_overlay(bx: int, by: int) -> void:
	var cell := Vector2i(bx, by)
	var here := get_block(bx, by)
	if Blocks.is_solid(here):
		var mask := _edge_mask(bx, by)
		if mask == 0:
			_tilemap.erase_cell(OVERLAY_LAYER, cell)
		else:
			_tilemap.set_cell(OVERLAY_LAYER, cell, _edge_source_id, Vector2i(mask & 15, mask >> 4))
	elif here == Blocks.WATER and get_block(bx, by - 1) == Blocks.AIR:
		# Top of a water body → a wavy bright waterline crest, so the surface reads
		# as a rippling edge instead of a hard flat block top.
		var vw: int = absi(bx * 2654435761) % FRINGE_VARIANTS
		_tilemap.set_cell(OVERLAY_LAYER, cell, _water_surface_source_id, Vector2i(vw, 0))
	elif here == Blocks.AIR and get_block(bx, by + 1) == Blocks.GRASS:
		var v: int = absi(bx * 2654435761) % FRINGE_VARIANTS
		_tilemap.set_cell(OVERLAY_LAYER, cell, _fringe_source_id, Vector2i(v, 0))
	else:
		_tilemap.erase_cell(OVERLAY_LAYER, cell)


## Recompute the overlay for a cell and its 8 neighbours (their masks reference
## the changed cell). Skips cells whose chunk isn't currently loaded.
func _refresh_overlay_around(bx: int, by: int) -> void:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var nx := bx + dx
			var ny := by + dy
			var cp := Vector2i(floori(float(nx) / CHUNK_SIZE), floori(float(ny) / CHUNK_SIZE))
			if _loaded.get(cp, false):
				_set_overlay(nx, ny)


## After a chunk is painted, refresh the 1-cell border of each already-loaded
## cardinal neighbour facing it: those border masks were computed when this chunk
## was still "unknown" (solid), so they may now need an edge.
func _refresh_loaded_neighbor_borders(cp: Vector2i) -> void:
	var cs := CHUNK_SIZE
	if _loaded.get(Vector2i(cp.x - 1, cp.y), false):
		for k in range(cs):
			_set_overlay((cp.x - 1) * cs + (cs - 1), cp.y * cs + k)
	if _loaded.get(Vector2i(cp.x + 1, cp.y), false):
		for k in range(cs):
			_set_overlay((cp.x + 1) * cs, cp.y * cs + k)
	if _loaded.get(Vector2i(cp.x, cp.y - 1), false):
		for k in range(cs):
			_set_overlay(cp.x * cs + k, (cp.y - 1) * cs + (cs - 1))
	if _loaded.get(Vector2i(cp.x, cp.y + 1), false):
		for k in range(cs):
			_set_overlay(cp.x * cs + k, (cp.y + 1) * cs)


# ── Chunk generation / painting ───────────────────────────────────────────────

func _generate_chunk(cp: Vector2i) -> void:
	var chunk_data := _generator.generate_chunk(cp)
	_generator.place_trees(cp, chunk_data)
	_generator.place_beehives(cp, chunk_data)       # --- ADDED: beehive wave (after trees: hangs under canopy) ---
	_generator.place_berry_bushes(cp, chunk_data)   # --- ADDED: foraging wave (after trees: skips trunk columns) ---
	_generator.place_surface_flora(cp, chunk_data)  # --- ADDED: surface flora wave (after bushes: fills the rest) ---
	_generator.place_liquids(cp, chunk_data)   # --- ADDED: World & Exploration wave ---
	_generator.place_pots(cp, chunk_data)       # --- ADDED: World & Exploration wave ---
	_generator.place_data_terminals(cp, chunk_data)   # --- ADDED: O Eco de Core-9 wave ---
	_generator.place_crystals(cp, chunk_data)         # --- ADDED: glowing crystal caves ---
	_apply_structures(cp, chunk_data)                 # --- ADDED: worldgen structures ---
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


# --- ADDED: worldgen structures ---
## Stamps any generated structures (abandoned-house ruins, future labs/mines) that
## overlap this chunk into `data`, then applies their furnishings: wood backing
## behind the interior + loot-filled chests (each handled by the cell's home chunk
## so a multi-chunk structure isn't double-counted). Runs BEFORE saved player edits
## are re-applied, so mined/placed blocks always win over the structure.
func _apply_structures(cp: Vector2i, data: PackedByteArray) -> void:
	var res := _structures.stamp_chunk(cp, data)
	var walls: Array = res["walls"]
	for w: Vector3i in walls:
		set_wall_at(w.x, w.y, w.z)
	var chests: Array = res["chests"]
	for c: Vector2i in chests:
		if not changes.has(c):
			Events.loot_chest.emit(c)
	var guardians: Array = res["guardians"]
	for g: Vector2i in guardians:
		Events.vault_guardian.emit(g)


func _paint_chunk(cp: Vector2i) -> void:
	var data : PackedByteArray = _data[cp]
	var base_bx := cp.x * CHUNK_SIZE
	var base_by := cp.y * CHUNK_SIZE

	# Surface row per column (drives wall bands) — sample the noise once per column.
	var surf := PackedInt32Array()
	surf.resize(CHUNK_SIZE)
	for local_x in range(CHUNK_SIZE):
		surf[local_x] = _generator.get_surface_row(base_bx + local_x)

	for local_y in range(CHUNK_SIZE):
		for local_x in range(CHUNK_SIZE):
			var bx := base_bx + local_x
			var by := base_by + local_y
			_set_tile(bx, by, data[local_y * CHUNK_SIZE + local_x])
			_set_wall(bx, by, surf[local_x])
			_set_overlay(bx, by)

	_loaded[cp] = true
	_refresh_loaded_neighbor_borders(cp)


## Replace the block-diff and regenerate everything (used when loading a save).
func reload_with_changes(new_changes: Dictionary) -> void:
	# Free every live light first — clearing _data/_loaded below skips the per-cell
	# _unpaint_chunk path, so without this the crystal/lava/block PointLight2Ds from
	# the previous world would leak (orphaned "ghost" lights) when loading a save.
	for lights: Dictionary in [_crystal_lights, _lava_lights, _block_lights]:
		for lt in lights.values():
			if is_instance_valid(lt):
				lt.queue_free()
		lights.clear()
	changes = new_changes
	_data.clear()
	_loaded.clear()
	_tilemap.clear()
	_liquid_tilemap.clear()
	_foliage_tilemap.clear()
	_wall_tilemap.clear()
	_liquid_level.clear()


func _unpaint_chunk(cp: Vector2i) -> void:
	var base_bx := cp.x * CHUNK_SIZE
	var base_by := cp.y * CHUNK_SIZE
	for local_y in range(CHUNK_SIZE):
		for local_x in range(CHUNK_SIZE):
			var cell := Vector2i(base_bx + local_x, base_by + local_y)
			_tilemap.erase_cell(0, cell)
			_tilemap.erase_cell(OVERLAY_LAYER, cell)
			_liquid_tilemap.erase_cell(0, cell)
			_foliage_tilemap.erase_cell(0, cell)
			_wall_tilemap.erase_cell(0, cell)
			_free_crystal_light(cell)
			_free_lava_light(cell)
			_free_block_light(cell)
	# ERASE the key (not `= false`): the eviction loop in update_around iterates
	# _loaded.keys(), so leaving evicted chunks in the dict meant every out-of-range
	# chunk was re-unpainted (a full CHUNK_SIZE² scan) EVERY frame — and _loaded grew
	# without bound as you explored, so the per-frame cost climbed until the FPS
	# collapsed. Erasing keeps _loaded scoped to the currently-painted window.
	_loaded.erase(cp)
	Events.emit_signal("chunk_unloaded", cp)


func _set_tile(bx: int, by: int, block_id: int) -> void:
	var cell := Vector2i(bx, by)
	# Glowing-crystal light lifecycle: spawn when a crystal occupies this cell,
	# free it when the cell becomes anything else (mined, replaced).
	if block_id == Blocks.GLOW_CRYSTAL:
		if not _crystal_lights.has(cell):
			_spawn_crystal_light(cell)
	else:
		_free_crystal_light(cell)
	# Dynamic lava glow: a warm light on each EXPOSED lava-surface cell (air/water
	# above) so lava pools cast orange light on the surrounding rock. Only surfaces
	# are lit (not buried lava), which keeps the light count low.
	var above := get_block(bx, by - 1)
	if block_id == Blocks.LAVA and above != Blocks.LAVA and not Blocks.is_solid(above):
		if not _lava_lights.has(cell):
			_spawn_lava_light(cell)
	else:
		_free_lava_light(cell)
	# Placed emissive blocks (in `changes`) cast a warm light. Gated to player/village
	# placements so worldgen ores stay bloom-only; freed/re-made with the chunk so the
	# light never outlives its block.
	if changes.has(cell) and Blocks.is_emissive(block_id) and not (block_id in _NO_BLOCK_LIGHT):
		if not _block_lights.has(cell):
			_spawn_block_light(cell, block_id)
	else:
		_free_block_light(cell)
	# Liquids → shader-driven liquid layer; leaves → wind-sway foliage layer; rest → base.
	if block_id == Blocks.WATER or block_id == Blocks.LAVA:
		_tilemap.erase_cell(0, cell)
		_foliage_tilemap.erase_cell(0, cell)
		var lvl: int = int(_liquid_level.get(cell, LIQUID_MAX))
		# A FULL surface cell (air above) renders one notch below the rim so the water
		# sits in the basin like real water, not flush to the cell's top edge.
		if lvl >= LIQUID_MAX and get_block(bx, by - 1) != block_id:
			lvl = LIQUID_MAX - 1
		_liquid_tilemap.set_cell(0, cell, _source_ids[block_id], Vector2i(lvl - 1, 0))
		return
	if block_id == Blocks.LEAVES or block_id == Blocks.CORRUPT_LEAVES:
		_tilemap.erase_cell(0, cell)
		_liquid_tilemap.erase_cell(0, cell)
		var vf: int = (absi(bx * 73856093) ^ absi(by * 19349663)) % VARIANTS
		_foliage_tilemap.set_cell(0, cell, _source_ids[block_id], Vector2i(vf, 0))
		return
	_liquid_tilemap.erase_cell(0, cell)
	_foliage_tilemap.erase_cell(0, cell)
	if block_id == Blocks.AIR:
		_tilemap.erase_cell(0, cell)
	elif _source_ids.has(block_id):
		var v: int = (absi(bx * 73856093) ^ absi(by * 19349663)) % VARIANTS
		_tilemap.set_cell(0, cell, _source_ids[block_id], Vector2i(v, 0))
	else:
		_tilemap.erase_cell(0, cell)

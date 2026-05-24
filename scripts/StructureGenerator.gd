## StructureGenerator.gd
## Procedural placement of discrete worldgen STRUCTURES, layered on top of the
## base terrain the same way place_trees / place_liquids are. The first structure
## is the surface "abandoned house" ruin; the lattice/stamp scaffolding here is
## reusable for the future labs / broken mines / vaults.
##
## The abandoned house is intentionally built in the SAME construction language as
## the lived-in NPC huts (see NPC._hut_layout): a bright PLANK shell — floor, flat
## ceiling, two side walls — over a WALL_WOOD interior backing, capped by a stepped
## gable roof, with a doorway and a furnished floor. It is then WEATHERED: a caved
## roof/ceiling section, crumbled upper walls, an open doorway, moss and rubble. So
## the world reads cohesively ("someone used to live here, like the townsfolk").
##
## CROSS-CHUNK SAFE: every structure lives on a deterministic per-seed lattice in
## ABSOLUTE block coordinates. Each chunk independently stamps ONLY the structure
## cells that fall inside it, and every per-cell decay decision is a pure function
## of (position, world-seed) — never a sequential RNG draw — so a structure
## spanning several chunks is written identically from any direction. Mirrors
## WorldGenerator._stamp_pool.
##
## Referenced by PRELOAD from ChunkManager: a freshly-added class_name is not in the
## headless-CLI global class cache — this project references new scripts by preload.

extends RefCounted

const CHUNK := WorldGenerator.CHUNK_SIZE

# Coarse vertical gate so deep chunks skip the whole pass. Surface row ≈ 80 ± 20;
# a house's roof rises ~9 rows above it and the foundation skirts a few below.
const BAND_MIN_ROW := 46
const BAND_MAX_ROW := 110

# Background wall type for the interior backing. Mirrors ChunkManager.WALL_WOOD
# (kept as a literal to avoid a circular preload between the two scripts).
const WALL_WOOD := 5

# ── Abandoned house (decayed cottage) tuning ──────────────────────────────────
const HOUSE_LATTICE      := 112   # one candidate site per ~112 columns of X
const HOUSE_SPAWN_CHANCE := 0.62
const HOUSE_MIN_HALFW := 2         # interior half-width → 7- or 9-wide footprint
const HOUSE_MAX_HALFW := 3
const HOUSE_MIN_H := 3             # interior height in tiles (kept short = cosy cabin)
const HOUSE_MAX_H := 4
const MAX_GROUND_SLOPE := 4        # reject sites whose footprint terrain varies more
const TOWN_EXCLUSION := 100        # keep ruins well clear of the spawn village huts

# Per-cell decay salts (decorrelate the position hashes).
const SALT_ROOF   := 11
const SALT_CEIL   := 17
const SALT_WALL   := 23
const SALT_MOSS   := 37
const SALT_RUBBLE := 53

var _seed : int = 0
var _gen  : WorldGenerator


func _init(generator: WorldGenerator) -> void:
	_gen  = generator
	_seed = generator.get_seed()


# ── Public: per-chunk stamping ────────────────────────────────────────────────

## Stamps every structure overlapping chunk `cp` into `data`. Returns the
## furnishings the caller must apply through ChunkManager — wall-backing cells
## (Vector3i = bx, by, wall_type) and chest cells (Vector2i) — restricted to cells
## INSIDE this chunk so each is applied exactly once (by its home chunk).
func stamp_chunk(cp: Vector2i, data: PackedByteArray) -> Dictionary:
	var walls: Array[Vector3i] = []
	var chests: Array[Vector2i] = []
	var base_bx := cp.x * CHUNK
	var base_by := cp.y * CHUNK
	if base_by + CHUNK <= BAND_MIN_ROW or base_by >= BAND_MAX_ROW:
		return { "walls": walls, "chests": chests }
	var reach := HOUSE_MAX_HALFW + 2
	var gi0 := floori(float(base_bx - reach) / float(HOUSE_LATTICE)) - 1
	var gi1 := floori(float(base_bx + CHUNK - 1 + reach) / float(HOUSE_LATTICE)) + 1
	for gi: int in range(gi0, gi1 + 1):
		var h := _house_at(gi)
		if h.is_empty():
			continue
		_stamp_house(h, base_bx, base_by, data, walls, chests)
	return { "walls": walls, "chests": chests }


## Nearest spawned house centre (cx, floor_row) to a column, for the dev harness.
## Returns (-1, -1) if none within the search radius.
func nearest_house_center(from_bx: int) -> Vector2i:
	var gi_c := floori(float(from_bx) / float(HOUSE_LATTICE))
	for r: int in range(0, 96):
		for gi: int in [gi_c + r, gi_c - r]:
			var h := _house_at(gi)
			if not h.is_empty():
				return Vector2i(int(h["cx"]), int(h["floor_y"]))
	return Vector2i(-1, -1)


# ── House descriptor (deterministic per lattice cell) ─────────────────────────

## Returns the house at lattice cell `gi`, or {} if none spawns there. Pure
## function of (gi, world-seed): draws a fixed sequence so any chunk agrees.
func _house_at(gi: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(gi) * 2654435761) ^ (_seed * 2246822519) ^ 0x515
	if rng.randf() >= HOUSE_SPAWN_CHANCE:
		return {}

	var half_w := rng.randi_range(HOUSE_MIN_HALFW, HOUSE_MAX_HALFW)
	var margin := 8
	var cx := gi * HOUSE_LATTICE + rng.randi_range(margin, HOUSE_LATTICE - margin)
	var left := cx - half_w - 1
	var right := cx + half_w + 1
	if left < 6 or right >= WorldGenerator.WORLD_WIDTH - 6:
		return {}
	if absi(cx - WorldGenerator.WORLD_WIDTH / 2) < TOWN_EXCLUSION:
		return {}

	# Need fairly flat ground under the whole footprint (no half-buried ruins).
	var smin := 1000000
	var smax := -1000000
	for bx: int in range(left, right + 1):
		var s := _gen.get_surface_row(bx)
		if s < smin: smin = s
		if s > smax: smax = s
	if smax - smin > MAX_GROUND_SLOPE:
		return {}

	var ih := rng.randi_range(HOUSE_MIN_H, HOUSE_MAX_H)
	var floor_y := smin                         # floor flush with the highest ground
	var ceil_y := floor_y - ih - 1              # solid (flat) ceiling row
	var roof_steps := half_w                    # 2 or 3 stepped gable rows

	# House-global decisions — fixed draw order keeps them chunk-independent.
	var door_right := rng.randf() < 0.5
	var interior_lo := left + 1
	var interior_hi := right - 1
	var chest_col := rng.randi_range(interior_lo, interior_hi)
	var pot_col := rng.randi_range(interior_lo, interior_hi)
	var has_pot := rng.randf() < 0.7
	var wb_col := rng.randi_range(interior_lo, interior_hi)
	var has_wb := rng.randf() < 0.45

	return {
		"left": left, "right": right, "cx": cx,
		"floor_y": floor_y, "ceil_y": ceil_y, "roof_steps": roof_steps,
		"door_col": right if door_right else left,
		"chest_col": chest_col,
		"pot_col": pot_col if (has_pot and pot_col != chest_col) else -1,
		"wb_col": wb_col if (has_wb and wb_col != chest_col and wb_col != pot_col) else -1,
	}


# ── House stamping ────────────────────────────────────────────────────────────

func _stamp_house(h: Dictionary, base_bx: int, base_by: int, data: PackedByteArray,
		walls: Array[Vector3i], chests: Array[Vector2i]) -> void:
	var left := int(h["left"]); var right := int(h["right"]); var cx := int(h["cx"])
	var floor_y := int(h["floor_y"]); var ceil_y := int(h["ceil_y"]); var roof_steps := int(h["roof_steps"])
	var door_col := int(h["door_col"])
	var chest_col := int(h["chest_col"]); var pot_col := int(h["pot_col"]); var wb_col := int(h["wb_col"])

	# 0) Warm wood backing behind the ROOM (so the open front + holes read as a
	#    ruined interior, not sky). The solid roof hides its own backing above.
	for ry: int in range(ceil_y + 1, floor_y + 1):
		for col: int in range(left, right + 1):
			if _in_chunk(base_bx, base_by, col, ry):
				walls.append(Vector3i(col, ry, WALL_WOOD))

	# 1) Clear the whole box + roof volume (removes overhanging trees/terrain).
	for ry: int in range(ceil_y - roof_steps - 1, floor_y):
		for col: int in range(left, right + 1):
			_put(data, base_bx, base_by, col, ry, Blocks.AIR)

	# 2) Plank floor across the footprint.
	for col: int in range(left, right + 1):
		_put(data, base_bx, base_by, col, floor_y, Blocks.PLANK)

	# 3) Foundation: fill the air gap from the floor down to each column's terrain.
	for col: int in range(left, right + 1):
		var surf := _gen.get_surface_row(col)
		for fy: int in range(floor_y + 1, surf):
			_put(data, base_bx, base_by, col, fy, Blocks.PLANK)

	# 4) Flat plank ceiling, a few boards fallen in over the years.
	for col: int in range(left, right + 1):
		if _hash01(SALT_CEIL, col, ceil_y) < 0.15:
			continue                                   # fallen-in ceiling board
		_put(data, base_bx, base_by, col, ceil_y, Blocks.PLANK)

	# 5) Side walls (PLANK), lightly crumbled toward the top; the doorway is a framed,
	#    walk-through open door (DOOR_OPEN) in the chosen wall.
	for wx: int in [left, right]:
		for ry: int in range(ceil_y + 1, floor_y):
			if wx == door_col and (ry == floor_y - 1 or ry == floor_y - 2):
				_put(data, base_bx, base_by, wx, ry, Blocks.DOOR_OPEN)
				continue                               # framed doorway
			var top_t := float(floor_y - ry) / float(maxi(1, floor_y - ceil_y))
			if _hash01(SALT_WALL, wx, ry) < 0.03 + 0.12 * top_t:
				continue                               # crumbled gap
			_put(data, base_bx, base_by, wx, ry, Blocks.PLANK)

	# 6) Roof: a plank board line across the top (matching the NPC huts) with the odd
	#    weathered board missing. The centre board is always kept so the ridge above
	#    it is supported (never a floating slab).
	for col: int in range(left, right + 1):
		if col != cx and _hash01(SALT_ROOF, col, ceil_y - 1) < 0.12:
			continue                                   # missing board
		_put(data, base_bx, base_by, col, ceil_y - 1, Blocks.PLANK)

	# 7) A small central ridge / chimney stub.
	_put(data, base_bx, base_by, cx, ceil_y - 2, Blocks.WOOD)

	# 8) Furnishings resting on the floor (chest = loot; pot/workbench = flavour).
	_put(data, base_bx, base_by, chest_col, floor_y - 1, Blocks.CHEST)
	if _in_chunk(base_bx, base_by, chest_col, floor_y - 1):
		chests.append(Vector2i(chest_col, floor_y - 1))
	if pot_col >= 0:
		_put(data, base_bx, base_by, pot_col, floor_y - 1, Blocks.POT)
	if wb_col >= 0:
		_put(data, base_bx, base_by, wb_col, floor_y - 1, Blocks.WORKBENCH)

	# 9) A little rubble spilling out of the doorway.
	var out_x := door_col - 1 if door_col == left else door_col + 1
	if _hash01(SALT_RUBBLE, out_x, floor_y - 1) < 0.7:
		_put(data, base_bx, base_by, out_x, floor_y - 1, Blocks.PLANK)

	# 10) Mossy overgrowth creeping over the weathered roof boards.
	for col: int in range(left + 1, right):
		if col != cx and _hash01(SALT_MOSS, col, ceil_y) < 0.2:
			_put(data, base_bx, base_by, col, ceil_y - 1, Blocks.LEAVES)


# ── Helpers ───────────────────────────────────────────────────────────────────

func _in_chunk(base_bx: int, base_by: int, bx: int, by: int) -> bool:
	return bx >= base_bx and bx < base_bx + CHUNK and by >= base_by and by < base_by + CHUNK


func _put(data: PackedByteArray, base_bx: int, base_by: int, bx: int, by: int, id: int) -> void:
	if bx < base_bx or bx >= base_bx + CHUNK or by < base_by or by >= base_by + CHUNK:
		return
	if by < 0 or by >= WorldGenerator.WORLD_HEIGHT:
		return
	data[(by - base_by) * CHUNK + (bx - base_bx)] = id


## Deterministic 0..1 value for a per-cell decision — pure in (salt, bx, by, seed),
## so it never depends on how many other cells a given chunk pass happened to visit.
func _hash01(salt: int, bx: int, by: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(Vector2i(bx, by)) * 2654435761) ^ (_seed * 40503) ^ (salt * 19349663)
	return rng.randf()

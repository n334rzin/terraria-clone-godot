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

# Background wall types for interior backing. Mirror ChunkManager.WALL_* (kept as
# literals to avoid a circular preload between the two scripts).
const WALL_STONE   := 1
const WALL_SILICON := 2
const WALL_DEEP    := 4
const WALL_WOOD    := 5

# ── Surface band (abandoned houses) ───────────────────────────────────────────
# Coarse vertical gate so other chunks skip the house pass. Surface row ≈ 80 ± 20;
# a house's roof rises ~9 rows above it and the foundation skirts a few below.
const HOUSE_BAND_MIN := 46
const HOUSE_BAND_MAX := 110

# ── Abandoned house (decayed cottage) tuning ──────────────────────────────────
const HOUSE_LATTICE      := 112   # one candidate site per ~112 columns of X
const HOUSE_SPAWN_CHANCE := 0.62
const HOUSE_MIN_HALFW := 2         # interior half-width → 7- or 9-wide footprint
const HOUSE_MAX_HALFW := 3
const HOUSE_MIN_H := 3             # interior height in tiles (kept short = cosy cabin)
const HOUSE_MAX_H := 4
const MAX_GROUND_SLOPE := 4        # reject sites whose footprint terrain varies more
const TOWN_EXCLUSION := 100        # keep ruins well clear of the spawn village huts

# ── Underground band (Aethel Corp labs) ───────────────────────────────────────
# Themed to the Jardins de Silício biome rows (SILICON_STONE/WALL_SILICON blend in).
const LAB_BAND_TOP := 168          # interior top row (depth where labs start)
const LAB_BAND_BOT := 300          # interior top row (deepest a lab starts)
const LAB_LATTICE      := 200      # one candidate per ~200 columns (rarer than houses)
const LAB_SPAWN_CHANCE := 0.5
const LAB_MIN_HALFW := 4           # interior half-width → 9- to 15-wide room
const LAB_MAX_HALFW := 7
const LAB_MIN_H := 4               # interior height
const LAB_MAX_H := 6

# ── Underground band (broken mines) ───────────────────────────────────────────
const MINE_BAND_TOP := 110         # tunnel top row (shallow underground)
const MINE_BAND_BOT := 378         # tunnel top row (deepest)
const MINE_LATTICE      := 120     # one candidate per ~120 columns (world is only 1024 wide)
const MINE_SPAWN_CHANCE := 0.62
const MINE_MIN_LEN := 16
const MINE_MAX_LEN := 30
const MINE_H := 5                  # interior height (head-room under the timbers)
const MINE_FRAME_SPACING := 5      # columns between support frames

# ── Deep band (boss-gated vaults) ─────────────────────────────────────────────
const VAULT_BAND_TOP := 238        # interior top row (deep → high-tier loot)
const VAULT_BAND_BOT := 420
const VAULT_LATTICE      := 220    # rarer/special (world is ~1024 wide → ~4 sites)
const VAULT_SPAWN_CHANCE := 0.6
const VAULT_MIN_HALFW := 4         # interior half-width → 9- to 13-wide chamber
const VAULT_MAX_HALFW := 6
const VAULT_MIN_H := 5
const VAULT_MAX_H := 7

# ── Surface band (wrecked ships) ──────────────────────────────────────────────
# A half-buried crashed hull — the protagonist is a space-scrap scavenger, so the
# planet is littered with the wrecks of others who tried to reach (or flee) it.
const SHIP_BAND_MIN := 44
const SHIP_BAND_MAX := 112
const SHIP_LATTICE      := 150
const SHIP_SPAWN_CHANCE := 0.55
const SHIP_MIN_HALFW := 8          # half-length → 17- to 25-long hull
const SHIP_MAX_HALFW := 12
const SHIP_MIN_HALFH := 3          # half-height → 7- to 9-tall hull
const SHIP_MAX_HALFH := 4
const SHIP_MAX_SLOPE := 7          # crashed hulls tolerate more uneven ground than houses

# ── Surface band (crashed escape pods) ────────────────────────────────────────
# A small, mostly-intact capsule (distinct from the big broken ship hull): a rounded
# metal pod with a porthole, an open hatch + a beacon, holding one good supply chest.
const POD_BAND_MIN := 50
const POD_BAND_MAX := 112
const POD_LATTICE      := 175      # rarer than houses, comparable to ships
const POD_SPAWN_CHANCE := 0.5
const POD_MIN_HALFW := 3           # half-width → 7- to 9-wide capsule
const POD_MAX_HALFW := 4
const POD_MIN_HALFH := 2           # half-height → 5- to 7-tall capsule
const POD_MAX_HALFH := 3
const POD_MAX_SLOPE := 4

# ── Deep band (ancient corrupted shrine / temple) ─────────────────────────────
const TEMPLE_BAND_TOP := 182       # interior top row
const TEMPLE_BAND_BOT := 352
const TEMPLE_LATTICE      := 170   # grand but reliably present (world is only ~1024 wide)
const TEMPLE_SPAWN_CHANCE := 0.55
const TEMPLE_MIN_HALFW := 7        # → 15- to 21-wide hall
const TEMPLE_MAX_HALFW := 10
const TEMPLE_MIN_H := 7            # tall, grand hall
const TEMPLE_MAX_H := 9
const TEMPLE_COL_SPACING := 4      # columns every N tiles

# ── Underground band (abandoned colony district / "city") ─────────────────────
const CITY_BAND_TOP := 152
const CITY_BAND_BOT := 316
const CITY_LATTICE      := 200     # big + uncommon, but present in the ~1024-wide world
const CITY_SPAWN_CHANCE := 0.5
const CITY_MIN_ROOMS := 3
const CITY_MAX_ROOMS := 5
const CITY_ROOM_W := 6             # interior width per dwelling
const CITY_MIN_H := 5
const CITY_MAX_H := 6

# ── Mid-depth crystal geodes (small landmark pockets) ─────────────────────────
# A round hollow lined with cyan glow-crystals and an Aetherium seam on the floor —
# a frequent "ooh, what's that glow?" find you break into while mining. Small +
# common (tight lattice), unlike the big set-piece structures above.
const GEODE_BAND_TOP := 120        # interior centre row (mid-depth)
const GEODE_BAND_BOT := 340
const GEODE_LATTICE      := 96     # one candidate per ~96 columns → stumble-into frequency
const GEODE_SPAWN_CHANCE := 0.5
const GEODE_MIN_R := 3             # radius → 7-wide pocket
const GEODE_MAX_R := 4             # radius → 9-wide pocket

# ── Act-II silicon gardens (bioluminescent flora cavern) ──────────────────────
# The literal "Jardins de Silício": a wide, low cavern in the Act-II band where the
# fused flora glows — LEAVES shrubs + cyan glow-flowers over a silicon-stone floor,
# Aetherium-veined, with the Corrupção creeping one corner. Reuses existing art.
const GARDEN_BAND_TOP := 182       # interior top row (within the silicon reskin band)
const GARDEN_BAND_BOT := 300
const GARDEN_LATTICE      := 150
const GARDEN_SPAWN_CHANCE := 0.5
const GARDEN_MIN_HALFW := 5        # → 11- to 17-wide cavern
const GARDEN_MAX_HALFW := 8
const GARDEN_MIN_H := 4
const GARDEN_MAX_H := 6

# ── Act-III abyss flesh chambers (deep biomechanical hollow) ──────────────────
# The "Abismo Senciente": a deep hollow whose walls are FLESH_STONE, veined with
# red-glowing HELLSTONE and infected (cyan) Aetherium, hung with fleshy growths —
# a menacing red-lit counterpart to the cyan geodes / green gardens. Reuses art.
const FLESH_BAND_TOP := 320        # interior top row (deep, before the underworld)
const FLESH_BAND_BOT := 430
const FLESH_LATTICE      := 150
const FLESH_SPAWN_CHANCE := 0.5
const FLESH_MIN_HALFW := 5         # → 11- to 17-wide chamber
const FLESH_MAX_HALFW := 8
const FLESH_MIN_H := 4
const FLESH_MAX_H := 6

# ── Mid-depth fossil dig-sites (petrified creature skeleton) ──────────────────
# A small carved pocket exposing the petrified skeleton of an ancient Core-9
# creature, half-excavated by Aethel surveyors (a wall data-terminal + lamp
# crystals). Mid-depth + uncommon: a memorable "what IS that?" landmark you mine
# for bone. Reuses the geode/garden pattern; bones are the new FOSSIL block.
const FOSSIL_BAND_TOP := 140       # interior top row (mid-depth)
const FOSSIL_BAND_BOT := 320
const FOSSIL_LATTICE      := 156   # uncommon landmark (≈ garden/flesh frequency)
const FOSSIL_SPAWN_CHANCE := 0.5
const FOSSIL_MIN_HALFW := 7        # → 15- to 19-wide pocket (room for the skeleton)
const FOSSIL_MAX_HALFW := 9
const FOSSIL_MIN_H := 5
const FOSSIL_MAX_H := 6

# ── Surface abandoned camps (a scavenger's last shelter) ──────────────────────
# A tiny open-roofed camp: a plank canopy on posts, a dead campfire on scorched
# ground, a supply cache, and a grave-cross. The premise's "others who tried and
# failed", as an intimate roadside find distinct from the cottage ruins / wrecks.
const CAMP_BAND_MIN := 44
const CAMP_BAND_MAX := 112
const CAMP_LATTICE      := 138
const CAMP_SPAWN_CHANCE := 0.5
const CAMP_MIN_HALFW := 2          # → 5- to 7-wide canopy
const CAMP_MAX_HALFW := 3
const CAMP_ROOF_H := 3             # canopy height above the highest ground
const CAMP_MAX_SLOPE := 4

# ── Extra surface villages (sister hamlets to the spawn town) ─────────────────
# Small INHABITED hut-clusters seeded at FIXED columns either side of the home
# village, so the player keeps stumbling on signs of life as they explore. A
# sibling NPC pass populates these same columns with villagers, so the offsets
# below are a hard CONTRACT shared with that agent (do NOT change them): one
# hamlet at HOME ± EXTRA_VILLAGE_OFFSETS, where HOME = the spawn-village centre
# column (resolved exactly like find_spawn / the existing TOWN_EXCLUSION test —
# WorldGenerator.WORLD_WIDTH / 2). Each hamlet is a row of a few cottages built
# in the SAME construction language as the home huts, reusing _stamp_house.
const EXTRA_VILLAGE_OFFSETS : Array[int] = [-1400, -700, 700, 1400]
const EXTRA_VILLAGE_HUTS := 3       # cottages per hamlet
const EXTRA_VILLAGE_SPACING := 11   # columns between hut centres (≥ widest hut + gap)
const EXTRA_VILLAGE_HALFW := 3      # interior half-width → 9-wide cottage (matches home huts)
const EXTRA_VILLAGE_H := 4          # interior height in tiles
const EXTRA_VILLAGE_MAX_SLOPE := 5  # reject a hut whose own footprint terrain varies more

# Per-cell decay/detail salts (decorrelate the position hashes).
const SALT_ROOF    := 11
const SALT_CEIL    := 17
const SALT_WALL    := 23
const SALT_MOSS    := 37
const SALT_RUBBLE  := 53
const SALT_LABCRACK := 67
const SALT_LABORE   := 71
const SALT_LABRUBBLE := 89
const SALT_MINEBEAM := 97
const SALT_MINEPOST := 101
const SALT_MINEORE  := 103
const SALT_VAULTCRACK := 107
const SALT_VAULTGEM   := 109
const SALT_SHIPSCORCH := 113
const SALT_SHIPBREACH := 127
const SALT_TEMPLECOL   := 131
const SALT_TEMPLEGLOW  := 137
const SALT_TEMPLECRACK := 139
const SALT_CITYCRACK   := 149
const SALT_CITYDECOR   := 151
const SALT_GEODE_SHELL := 163
const SALT_GEODE_ORE   := 167
const SALT_GARDEN_SHELL := 173
const SALT_GARDEN_FLORA := 179
const SALT_FLESH_SHELL := 181
const SALT_FLESH_GROW  := 191
const SALT_FOSSIL_SHELL := 197
const SALT_FOSSIL_BONE  := 199
const SALT_CAMP_SCATTER := 211
const SALT_POD          := 223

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
	var guardians: Array[Vector2i] = []
	var base_bx := cp.x * CHUNK
	var base_by := cp.y * CHUNK

	# Surface abandoned houses.
	if base_by + CHUNK > HOUSE_BAND_MIN and base_by < HOUSE_BAND_MAX:
		var hreach := HOUSE_MAX_HALFW + 2
		var hgi0 := floori(float(base_bx - hreach) / float(HOUSE_LATTICE)) - 1
		var hgi1 := floori(float(base_bx + CHUNK - 1 + hreach) / float(HOUSE_LATTICE)) + 1
		for gi: int in range(hgi0, hgi1 + 1):
			var h := _house_at(gi)
			if not h.is_empty():
				_stamp_house(h, base_bx, base_by, data, walls, chests)

	# Extra surface villages — fixed inhabited hamlets either side of the spawn town
	# (HOME ± EXTRA_VILLAGE_OFFSETS). Share the houses' surface band; each is a short
	# row of cottages stamped via the existing _stamp_house helper.
	if base_by + CHUNK > HOUSE_BAND_MIN and base_by < HOUSE_BAND_MAX:
		_stamp_extra_villages(base_bx, base_by, data, walls, chests)

	# Underground Aethel Corp labs.
	if base_by + CHUNK > LAB_BAND_TOP - 2 and base_by < LAB_BAND_BOT + LAB_MAX_H + 4:
		var lreach := LAB_MAX_HALFW + 3
		var lgi0 := floori(float(base_bx - lreach) / float(LAB_LATTICE)) - 1
		var lgi1 := floori(float(base_bx + CHUNK - 1 + lreach) / float(LAB_LATTICE)) + 1
		for gi: int in range(lgi0, lgi1 + 1):
			var lab := _lab_at(gi)
			if not lab.is_empty():
				_stamp_lab(lab, base_bx, base_by, data, walls, chests)

	# Underground broken mines.
	if base_by + CHUNK > MINE_BAND_TOP - 2 and base_by < MINE_BAND_BOT + MINE_H + 4:
		var mreach := MINE_MAX_LEN / 2 + 2
		var mgi0 := floori(float(base_bx - mreach) / float(MINE_LATTICE)) - 1
		var mgi1 := floori(float(base_bx + CHUNK - 1 + mreach) / float(MINE_LATTICE)) + 1
		for gi: int in range(mgi0, mgi1 + 1):
			var mine := _mine_at(gi)
			if not mine.is_empty():
				_stamp_mine(mine, base_bx, base_by, data, walls, chests)

	# Deep boss-gated vaults.
	if base_by + CHUNK > VAULT_BAND_TOP - 2 and base_by < VAULT_BAND_BOT + VAULT_MAX_H + 4:
		var vreach := VAULT_MAX_HALFW + 3
		var vgi0 := floori(float(base_bx - vreach) / float(VAULT_LATTICE)) - 1
		var vgi1 := floori(float(base_bx + CHUNK - 1 + vreach) / float(VAULT_LATTICE)) + 1
		for gi: int in range(vgi0, vgi1 + 1):
			var vault := _vault_at(gi)
			if not vault.is_empty():
				_stamp_vault(vault, base_bx, base_by, data, walls, chests, guardians)

	# Surface wrecked ships.
	if base_by + CHUNK > SHIP_BAND_MIN and base_by < SHIP_BAND_MAX:
		var sreach := SHIP_MAX_HALFW + 5
		var sgi0 := floori(float(base_bx - sreach) / float(SHIP_LATTICE)) - 1
		var sgi1 := floori(float(base_bx + CHUNK - 1 + sreach) / float(SHIP_LATTICE)) + 1
		for gi: int in range(sgi0, sgi1 + 1):
			var ship := _ship_at(gi)
			if not ship.is_empty():
				_stamp_ship(ship, base_bx, base_by, data, walls, chests)

	# Surface crashed escape pods (small intact capsules to salvage).
	if base_by + CHUNK > POD_BAND_MIN and base_by < POD_BAND_MAX:
		var preach := POD_MAX_HALFW + 4
		var pgi0 := floori(float(base_bx - preach) / float(POD_LATTICE)) - 1
		var pgi1 := floori(float(base_bx + CHUNK - 1 + preach) / float(POD_LATTICE)) + 1
		for gi: int in range(pgi0, pgi1 + 1):
			var pod := _pod_at(gi)
			if not pod.is_empty():
				_stamp_pod(pod, base_bx, base_by, data, walls, chests)

	# Deep ancient shrines / temples.
	if base_by + CHUNK > TEMPLE_BAND_TOP - 2 and base_by < TEMPLE_BAND_BOT + TEMPLE_MAX_H + 4:
		var treach := TEMPLE_MAX_HALFW + 3
		var tgi0 := floori(float(base_bx - treach) / float(TEMPLE_LATTICE)) - 1
		var tgi1 := floori(float(base_bx + CHUNK - 1 + treach) / float(TEMPLE_LATTICE)) + 1
		for gi: int in range(tgi0, tgi1 + 1):
			var temple := _temple_at(gi)
			if not temple.is_empty():
				_stamp_temple(temple, base_bx, base_by, data, walls, chests)

	# Deep abandoned colony districts ("cities").
	if base_by + CHUNK > CITY_BAND_TOP - 2 and base_by < CITY_BAND_BOT + CITY_MAX_H + 4:
		var creach := CITY_MAX_ROOMS * (CITY_ROOM_W + 1) / 2 + 3
		var cgi0 := floori(float(base_bx - creach) / float(CITY_LATTICE)) - 1
		var cgi1 := floori(float(base_bx + CHUNK - 1 + creach) / float(CITY_LATTICE)) + 1
		for gi: int in range(cgi0, cgi1 + 1):
			var city := _city_at(gi)
			if not city.is_empty():
				_stamp_city(city, base_bx, base_by, data, walls, chests)

	# Mid-depth crystal geodes (small + common).
	if base_by + CHUNK > GEODE_BAND_TOP - (GEODE_MAX_R + 3) and base_by < GEODE_BAND_BOT + GEODE_MAX_R + 3:
		var grch := GEODE_MAX_R + 2
		var ggi0 := floori(float(base_bx - grch) / float(GEODE_LATTICE)) - 1
		var ggi1 := floori(float(base_bx + CHUNK - 1 + grch) / float(GEODE_LATTICE)) + 1
		for gi: int in range(ggi0, ggi1 + 1):
			var geode := _geode_at(gi)
			if not geode.is_empty():
				_stamp_geode(geode, base_bx, base_by, data, walls)

	# Act-II bioluminescent silicon gardens.
	if base_by + CHUNK > GARDEN_BAND_TOP - 2 and base_by < GARDEN_BAND_BOT + GARDEN_MAX_H + 4:
		var ardch := GARDEN_MAX_HALFW + 3
		var argi0 := floori(float(base_bx - ardch) / float(GARDEN_LATTICE)) - 1
		var argi1 := floori(float(base_bx + CHUNK - 1 + ardch) / float(GARDEN_LATTICE)) + 1
		for gi: int in range(argi0, argi1 + 1):
			var garden := _garden_at(gi)
			if not garden.is_empty():
				_stamp_garden(garden, base_bx, base_by, data, walls, chests)

	# Act-III abyss flesh chambers.
	if base_by + CHUNK > FLESH_BAND_TOP - 2 and base_by < FLESH_BAND_BOT + FLESH_MAX_H + 4:
		var flch := FLESH_MAX_HALFW + 3
		var flgi0 := floori(float(base_bx - flch) / float(FLESH_LATTICE)) - 1
		var flgi1 := floori(float(base_bx + CHUNK - 1 + flch) / float(FLESH_LATTICE)) + 1
		for gi: int in range(flgi0, flgi1 + 1):
			var flesh := _flesh_at(gi)
			if not flesh.is_empty():
				_stamp_flesh(flesh, base_bx, base_by, data, walls, chests)

	# Mid-depth fossil dig-sites.
	if base_by + CHUNK > FOSSIL_BAND_TOP - 2 and base_by < FOSSIL_BAND_BOT + FOSSIL_MAX_H + 4:
		var foch := FOSSIL_MAX_HALFW + 3
		var fogi0 := floori(float(base_bx - foch) / float(FOSSIL_LATTICE)) - 1
		var fogi1 := floori(float(base_bx + CHUNK - 1 + foch) / float(FOSSIL_LATTICE)) + 1
		for gi: int in range(fogi0, fogi1 + 1):
			var fossil := _fossil_at(gi)
			if not fossil.is_empty():
				_stamp_fossil(fossil, base_bx, base_by, data, walls)

	# Surface abandoned camps.
	if base_by + CHUNK > CAMP_BAND_MIN and base_by < CAMP_BAND_MAX:
		var careach := CAMP_MAX_HALFW + 4
		var cagi0 := floori(float(base_bx - careach) / float(CAMP_LATTICE)) - 1
		var cagi1 := floori(float(base_bx + CHUNK - 1 + careach) / float(CAMP_LATTICE)) + 1
		for gi: int in range(cagi0, cagi1 + 1):
			var camp := _camp_at(gi)
			if not camp.is_empty():
				_stamp_camp(camp, base_bx, base_by, data, walls, chests)

	return { "walls": walls, "chests": chests, "guardians": guardians }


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


## Nearest spawned lab centre (cx, interior-centre row) to a column, for the harness.
func nearest_lab_center(from_bx: int) -> Vector2i:
	var gi_c := floori(float(from_bx) / float(LAB_LATTICE))
	for r: int in range(0, 96):
		for gi: int in [gi_c + r, gi_c - r]:
			var lab := _lab_at(gi)
			if not lab.is_empty():
				return Vector2i(int(lab["cx"]), (int(lab["y0"]) + int(lab["y1"])) / 2)
	return Vector2i(-1, -1)


## Nearest spawned mine centre (cx, tunnel-centre row) to a column, for the harness.
func nearest_mine_center(from_bx: int) -> Vector2i:
	var gi_c := floori(float(from_bx) / float(MINE_LATTICE))
	for r: int in range(0, 96):
		for gi: int in [gi_c + r, gi_c - r]:
			var mine := _mine_at(gi)
			if not mine.is_empty():
				return Vector2i(int(mine["cx"]), int(mine["ty"]) + MINE_H / 2)
	return Vector2i(-1, -1)


## Nearest spawned vault centre (cx, interior-centre row) to a column, for the harness.
func nearest_vault_center(from_bx: int) -> Vector2i:
	var gi_c := floori(float(from_bx) / float(VAULT_LATTICE))
	for r: int in range(0, 96):
		for gi: int in [gi_c + r, gi_c - r]:
			var vault := _vault_at(gi)
			if not vault.is_empty():
				return Vector2i(int(vault["cx"]), (int(vault["y0"]) + int(vault["y1"])) / 2)
	return Vector2i(-1, -1)


## Nearest spawned ship centre (cx, hull-centre row) to a column, for the harness.
func nearest_ship_center(from_bx: int) -> Vector2i:
	var gi_c := floori(float(from_bx) / float(SHIP_LATTICE))
	for r: int in range(0, 96):
		for gi: int in [gi_c + r, gi_c - r]:
			var ship := _ship_at(gi)
			if not ship.is_empty():
				return Vector2i(int(ship["cx"]), int(ship["cy"]))
	return Vector2i(-1, -1)


## Nearest spawned crashed-pod centre to a column, for the harness.
func nearest_pod_center(from_bx: int) -> Vector2i:
	var gi_c := floori(float(from_bx) / float(POD_LATTICE))
	for r: int in range(0, 96):
		for gi: int in [gi_c + r, gi_c - r]:
			var pod := _pod_at(gi)
			if not pod.is_empty():
				return Vector2i(int(pod["cx"]), int(pod["cy"]))
	return Vector2i(-1, -1)


## Nearest spawned temple centre (cx, interior-centre row) to a column, for the harness.
func nearest_temple_center(from_bx: int) -> Vector2i:
	var gi_c := floori(float(from_bx) / float(TEMPLE_LATTICE))
	for r: int in range(0, 96):
		for gi: int in [gi_c + r, gi_c - r]:
			var temple := _temple_at(gi)
			if not temple.is_empty():
				return Vector2i(int(temple["cx"]), (int(temple["y0"]) + int(temple["y1"])) / 2)
	return Vector2i(-1, -1)


## Nearest spawned colony-district centre (cx, interior-centre row), for the harness.
func nearest_city_center(from_bx: int) -> Vector2i:
	var gi_c := floori(float(from_bx) / float(CITY_LATTICE))
	for r: int in range(0, 96):
		for gi: int in [gi_c + r, gi_c - r]:
			var city := _city_at(gi)
			if not city.is_empty():
				return Vector2i(int(city["cx"]), (int(city["y0"]) + int(city["y1"])) / 2)
	return Vector2i(-1, -1)


## Nearest spawned geode centre (cx, cy) to a column, for the harness.
func nearest_geode_center(from_bx: int) -> Vector2i:
	var gi_c := floori(float(from_bx) / float(GEODE_LATTICE))
	for r: int in range(0, 160):
		for gi: int in [gi_c + r, gi_c - r]:
			var geode := _geode_at(gi)
			if not geode.is_empty():
				return Vector2i(int(geode["cx"]), int(geode["cy"]))
	return Vector2i(-1, -1)


## Nearest spawned silicon-garden centre (cx, interior-centre row), for the harness.
func nearest_garden_center(from_bx: int) -> Vector2i:
	var gi_c := floori(float(from_bx) / float(GARDEN_LATTICE))
	for r: int in range(0, 160):
		for gi: int in [gi_c + r, gi_c - r]:
			var garden := _garden_at(gi)
			if not garden.is_empty():
				return Vector2i(int(garden["cx"]), (int(garden["y0"]) + int(garden["y1"])) / 2)
	return Vector2i(-1, -1)


## Nearest spawned flesh-chamber centre (cx, interior-centre row), for the harness.
func nearest_flesh_center(from_bx: int) -> Vector2i:
	var gi_c := floori(float(from_bx) / float(FLESH_LATTICE))
	for r: int in range(0, 160):
		for gi: int in [gi_c + r, gi_c - r]:
			var flesh := _flesh_at(gi)
			if not flesh.is_empty():
				return Vector2i(int(flesh["cx"]), (int(flesh["y0"]) + int(flesh["y1"])) / 2)
	return Vector2i(-1, -1)


## Nearest spawned fossil dig-site centre (cx, interior-centre row), for the harness.
func nearest_fossil_center(from_bx: int) -> Vector2i:
	var gi_c := floori(float(from_bx) / float(FOSSIL_LATTICE))
	for r: int in range(0, 160):
		for gi: int in [gi_c + r, gi_c - r]:
			var fossil := _fossil_at(gi)
			if not fossil.is_empty():
				return Vector2i(int(fossil["cx"]), (int(fossil["y0"]) + int(fossil["y1"])) / 2)
	return Vector2i(-1, -1)


## Nearest spawned abandoned-camp centre (cx, base ground row), for the harness.
func nearest_camp_center(from_bx: int) -> Vector2i:
	var gi_c := floori(float(from_bx) / float(CAMP_LATTICE))
	for r: int in range(0, 160):
		for gi: int in [gi_c + r, gi_c - r]:
			var camp := _camp_at(gi)
			if not camp.is_empty():
				return Vector2i(int(camp["cx"]), int(camp["base_y"]))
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


# ── Extra surface villages (sister hamlets to the spawn town) ─────────────────

## The home-village centre column. Resolved EXACTLY like the spawn placement:
## World._setup_npcs feeds spawn_village(find_spawn().x), and find_spawn() starts
## at WORLD_WIDTH / 2 and returns the first column near it with head-room — which,
## given the surface sits at SURFACE_ROW(~80) ≫ 3, is the centre column itself. So
## HOME == WORLD_WIDTH / 2, the same anchor the TOWN_EXCLUSION tests already use.
func _home_center_bx() -> int:
	return WorldGenerator.WORLD_WIDTH / 2


## Stamps every extra-village hut that overlaps this chunk. Cheap + bounded: four
## fixed hamlets, EXTRA_VILLAGE_HUTS cottages each, gated to the surface band by the
## caller. Each hut is a deterministic _stamp_house descriptor (pure in its centre
## column + the world-seed), so a hut spanning chunk borders is written identically
## from any side — matching the lattice structures' cross-chunk contract.
func _stamp_extra_villages(base_bx: int, base_by: int, data: PackedByteArray,
		walls: Array[Vector3i], chests: Array[Vector2i]) -> void:
	var home := _home_center_bx()
	var reach := (EXTRA_VILLAGE_HUTS - 1) * EXTRA_VILLAGE_SPACING / 2 + EXTRA_VILLAGE_HALFW + 4
	for off: int in EXTRA_VILLAGE_OFFSETS:
		var vcx := home + off
		# Skip whole hamlets that can't touch this chunk's columns (cheap reject).
		if vcx + reach < base_bx or vcx - reach >= base_bx + CHUNK:
			continue
		var start := vcx - (EXTRA_VILLAGE_HUTS - 1) * EXTRA_VILLAGE_SPACING / 2
		for i: int in range(0, EXTRA_VILLAGE_HUTS):
			var hut_cx := start + i * EXTRA_VILLAGE_SPACING
			var h := _extra_hut_at(hut_cx, i)
			if h.is_empty():
				continue
			_stamp_house(h, base_bx, base_by, data, walls, chests)
			_furnish_extra_hut(h, i, base_bx, base_by, data)


## Builds a _stamp_house-compatible descriptor for an inhabited hamlet cottage at
## column `hut_cx`. Unlike _house_at there is NO spawn-chance / lattice gate (these
## huts are deliberate), but the SAME flat-ground requirement applies so a cottage
## never floats or buries itself; an unbuildable plot is simply dropped ({}).
func _extra_hut_at(hut_cx: int, slot: int) -> Dictionary:
	var half_w := EXTRA_VILLAGE_HALFW
	var left := hut_cx - half_w - 1
	var right := hut_cx + half_w + 1
	if left < 6 or right >= WorldGenerator.WORLD_WIDTH - 6:
		return {}

	# Need fairly flat ground under the whole footprint (mirrors _house_at).
	var smin := 1000000
	var smax := -1000000
	for bx: int in range(left, right + 1):
		var s := _gen.get_surface_row(bx)
		if s < smin: smin = s
		if s > smax: smax = s
	if smax - smin > EXTRA_VILLAGE_MAX_SLOPE:
		return {}

	var ih := EXTRA_VILLAGE_H
	var floor_y := smin                          # floor flush with the highest ground
	var ceil_y := floor_y - ih - 1               # solid (flat) ceiling row
	var roof_steps := half_w                     # stepped gable rows (same as houses)

	# Deterministic per-hut choices (pure in hut_cx + slot → chunk-independent). Doors
	# alternate side by slot so neighbouring cottages "open" toward each other onto a
	# shared street rather than all facing the same way.
	var door_right := (slot % 2 == 1)
	var interior_lo := left + 1
	var interior_hi := right - 1
	var chest_col := clampi(hut_cx - 1, interior_lo, interior_hi)
	var wb_col := clampi(hut_cx + 1, interior_lo, interior_hi)

	return {
		"left": left, "right": right, "cx": hut_cx,
		"floor_y": floor_y, "ceil_y": ceil_y, "roof_steps": roof_steps,
		"door_col": right if door_right else left,
		"chest_col": chest_col,
		"pot_col": -1,                            # accent added in _furnish_extra_hut
		"wb_col": wb_col if wb_col != chest_col else -1,
	}


## Re-asserts a few "lived-in" touches on a freshly stamped cottage so a hamlet hut
## reads as inhabited (a settlement) rather than a weathered ruin: a warm WINDOW in a
## wall, a TORCH on the floor for light, and one theme-accent station. Uses only _put
## + existing blocks, and only inside the current chunk (via _put's own bounds check).
func _furnish_extra_hut(h: Dictionary, slot: int, base_bx: int, base_by: int,
		data: PackedByteArray) -> void:
	var left := int(h["left"]); var right := int(h["right"]); var cx := int(h["cx"])
	var floor_y := int(h["floor_y"]); var ceil_y := int(h["ceil_y"])
	var door_col := int(h["door_col"])

	# A warm lit WINDOW high on the wall OPPOSITE the door (counts as a wall block).
	var win_wall := left if door_col == right else right
	var win_row := floor_y - 2
	if win_row > ceil_y + 1:
		_put(data, base_bx, base_by, win_wall, win_row, Blocks.WINDOW)

	# A torch on the interior floor for light (kept off the chest/workbench columns).
	var torch_col := clampi(cx + (1 if slot % 2 == 0 else -1), left + 1, right - 1)
	_put(data, base_bx, base_by, torch_col, floor_y - 1, Blocks.TORCH_BLOCK)

	# One theme-accent crafting station per hut, cycling existing furniture so the
	# hamlets feel light-themed (smithy / kitchen / etc.) without new block types.
	var accent_col := clampi(cx + (-2 if slot % 2 == 0 else 2), left + 1, right - 1)
	var accent := Blocks.FURNACE
	match slot % 4:
		0: accent = Blocks.FURNACE
		1: accent = Blocks.ANVIL
		2: accent = Blocks.CAMPFIRE
		_: accent = Blocks.POT
	if accent_col != torch_col:
		_put(data, base_bx, base_by, accent_col, floor_y - 1, accent)


# ── Aethel Corp lab (underground facility) ────────────────────────────────────

## Returns the lab at lattice cell `gi`, or {} if none spawns there. Pure function
## of (gi, world-seed). Labs are carved into solid stone in the Jardins de Silício
## depth band, so (unlike houses) they need no surface flatness check.
func _lab_at(gi: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(gi) * 374761393) ^ (_seed * 2654435761) ^ 0xA11
	if rng.randf() >= LAB_SPAWN_CHANCE:
		return {}
	var half_w := rng.randi_range(LAB_MIN_HALFW, LAB_MAX_HALFW)
	var hh := rng.randi_range(LAB_MIN_H, LAB_MAX_H)
	var margin := 24
	var cx := gi * LAB_LATTICE + rng.randi_range(margin, LAB_LATTICE - margin)
	var x0 := cx - half_w
	var x1 := cx + half_w
	if x0 < 6 or x1 >= WorldGenerator.WORLD_WIDTH - 6:
		return {}
	var y0 := rng.randi_range(LAB_BAND_TOP, LAB_BAND_BOT)   # interior top row
	var y1 := y0 + hh - 1
	if y1 + 2 >= WorldGenerator.WORLD_HEIGHT - 24:
		return {}
	var infection_left := rng.randf() < 0.5
	var chest_col := cx + rng.randi_range(-1, 1)
	return {
		"x0": x0, "x1": x1, "y0": y0, "y1": y1, "cx": cx,
		"infection_left": infection_left, "chest_col": chest_col,
	}


func _stamp_lab(lab: Dictionary, base_bx: int, base_by: int, data: PackedByteArray,
		walls: Array[Vector3i], chests: Array[Vector2i]) -> void:
	var x0 := int(lab["x0"]); var x1 := int(lab["x1"])
	var y0 := int(lab["y0"]); var y1 := int(lab["y1"])
	var cx := int(lab["cx"]); var infection_left := bool(lab["infection_left"])
	var chest_col := int(lab["chest_col"])
	var mid_y := (y0 + y1) / 2

	# 1) Carve the interior to AIR + tech-wall (silicon) backing.
	for col: int in range(x0, x1 + 1):
		for row: int in range(y0, y1 + 1):
			_put(data, base_bx, base_by, col, row, Blocks.AIR)
			if _in_chunk(base_bx, base_by, col, row):
				walls.append(Vector3i(col, row, WALL_SILICON))

	# 2) SILICON_STONE shell ring, with breach cracks + exposed Aetherium veins.
	for col: int in range(x0 - 1, x1 + 2):
		for row: int in range(y0 - 1, y1 + 2):
			if col > x0 - 1 and col < x1 + 1 and row > y0 - 1 and row < y1 + 1:
				continue                                   # interior (already carved)
			if _hash01(SALT_LABCRACK, col, row) < 0.09:
				continue                                   # breach open to the rock
			var mat := Blocks.SILICON_STONE
			if _hash01(SALT_LABORE, col, row) < 0.12:
				mat = Blocks.AETHERIUM_ORE                 # exposed cyan vein
			_put(data, base_bx, base_by, col, row, mat)

	# 3) The Corrupção Primal creeping in from one bottom corner (placed before the
	#    functional fittings so it never buries them).
	var cxn := (x0 - 1) if infection_left else (x1 + 1)
	for dr: int in range(0, 3):
		for dc: int in range(0, 3):
			var fc := cxn + (dc if infection_left else -dc)
			var fr := y1 + 1 - dr
			if _hash01(SALT_LABORE, fc + 500, fr) < 0.55:
				_put(data, base_bx, base_by, fc, fr, Blocks.FLESH_STONE)

	# 4) Wall-mounted data terminals (recoverable Aethel lab logs — story chips).
	_put(data, base_bx, base_by, x0 - 1, mid_y, Blocks.DATA_TERMINAL)
	_put(data, base_bx, base_by, x1 + 1, mid_y, Blocks.DATA_TERMINAL)

	# 5) Residual Aetherium glow-crystals (each casts a cyan PointLight2D): two on the
	#    floor + two hanging from the ceiling, so the bunker reads as a cyan-lit beacon
	#    in the dark and its glow leaks out through the wall breaches.
	_put(data, base_bx, base_by, x0 + 1, y1, Blocks.GLOW_CRYSTAL)
	_put(data, base_bx, base_by, x1 - 1, y1, Blocks.GLOW_CRYSTAL)
	_put(data, base_bx, base_by, cx - 2, y0, Blocks.GLOW_CRYSTAL)
	_put(data, base_bx, base_by, cx + 2, y0, Blocks.GLOW_CRYSTAL)

	# 6) Loot chest on the floor (registered; deep → strong loot via depth scaling).
	_put(data, base_bx, base_by, chest_col, y1, Blocks.CHEST)
	if _in_chunk(base_bx, base_by, chest_col, y1):
		chests.append(Vector2i(chest_col, y1))

	# 7) A little collapsed rubble on the floor (kept off the end glow-crystals).
	for col: int in range(x0 + 2, x1 - 1):
		if col != chest_col and _hash01(SALT_LABRUBBLE, col, y1) < 0.12:
			_put(data, base_bx, base_by, col, y1, Blocks.SILICON_STONE)


# ── Broken mine (collapsed mining drift) ──────────────────────────────────────

## Returns the mine at lattice cell `gi`, or {} if none spawns there. A long,
## low horizontal drift carved through the rock at an arbitrary underground depth.
func _mine_at(gi: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(gi) * 668265263) ^ (_seed * 374761393) ^ 0x3117
	if rng.randf() >= MINE_SPAWN_CHANCE:
		return {}
	var length := rng.randi_range(MINE_MIN_LEN, MINE_MAX_LEN)
	var margin := 16
	var cx := gi * MINE_LATTICE + rng.randi_range(margin, MINE_LATTICE - margin)
	var x0 := cx - length / 2
	var x1 := x0 + length - 1
	if x0 < 6 or x1 >= WorldGenerator.WORLD_WIDTH - 6:
		return {}
	var ty := rng.randi_range(MINE_BAND_TOP, MINE_BAND_BOT)
	if ty + MINE_H + 1 >= WorldGenerator.WORLD_HEIGHT - 22:
		return {}
	var collapse_start := rng.randi_range(x0 + 3, maxi(x0 + 3, x1 - 4))
	var collapse_len := rng.randi_range(2, 4)
	var chest_col := clampi(collapse_start - 2, x0 + 2, x1 - 2)
	var pot_col := clampi(collapse_start + collapse_len + 1, x0 + 2, x1 - 2)
	return {
		"x0": x0, "x1": x1, "cx": cx, "ty": ty,
		"collapse_start": collapse_start, "collapse_len": collapse_len,
		"chest_col": chest_col, "pot_col": pot_col,
	}


func _stamp_mine(mine: Dictionary, base_bx: int, base_by: int, data: PackedByteArray,
		walls: Array[Vector3i], chests: Array[Vector2i]) -> void:
	var x0 := int(mine["x0"]); var x1 := int(mine["x1"]); var ty := int(mine["ty"])
	var collapse_start := int(mine["collapse_start"]); var collapse_len := int(mine["collapse_len"])
	var chest_col := int(mine["chest_col"]); var pot_col := int(mine["pot_col"])
	var floor_y := ty + MINE_H - 1                         # lowest interior row (rock floor sits at ty+MINE_H)

	# 1) Carve the drift (rock floor at ty+MINE_H is left intact to stand on).
	for col: int in range(x0, x1 + 1):
		for row: int in range(ty, ty + MINE_H):
			_put(data, base_bx, base_by, col, row, Blocks.AIR)

	# 1b) Mine-cart rails laid along the drift floor (rock below stays solid; the
	#     cave-in bay is left un-railed since the rubble buried it).
	for col: int in range(x0 + 1, x1):
		if not (col >= collapse_start and col < collapse_start + collapse_len):
			_put(data, base_bx, base_by, col, floor_y, Blocks.RAIL)

	# 2) Timbered ceiling beam (WOOD) with the odd rotted gap.
	for col: int in range(x0, x1 + 1):
		if _hash01(SALT_MINEBEAM, col, ty) < 0.15:
			continue
		_put(data, base_bx, base_by, col, ty, Blocks.WOOD)

	# 3) Vertical end posts framing the drift mouths (against the rock; off the path).
	for row: int in range(ty + 1, ty + MINE_H):
		_put(data, base_bx, base_by, x0, row, Blocks.WOOD)
		_put(data, base_bx, base_by, x1, row, Blocks.WOOD)

	# 4) Support-frame brackets hanging from the beam at intervals (head-room kept
	#    clear below them). Non-collapsed bays only.
	var fx := x0 + MINE_FRAME_SPACING
	while fx < x1 - 1:
		if not (fx >= collapse_start and fx < collapse_start + collapse_len):
			_put(data, base_bx, base_by, fx, ty + 1, Blocks.WOOD)
		fx += MINE_FRAME_SPACING

	# 5) Cave-in: a rubble mound (taller toward its centre) blocking the collapse bay.
	var cmid := collapse_start + collapse_len / 2
	for col: int in range(collapse_start, collapse_start + collapse_len):
		var mound := MINE_H - 1 - absi(col - cmid)
		for k: int in range(0, maxi(1, mound)):
			var mat := Blocks.STONE if _hash01(SALT_MINEORE, col, floor_y - k) < 0.7 else Blocks.DIRT
			_put(data, base_bx, base_by, col, floor_y - k, mat)

	# 6) Loot — an old miners' chest + a pot on the floor (registered for loot).
	_put(data, base_bx, base_by, chest_col, floor_y, Blocks.CHEST)
	if _in_chunk(base_bx, base_by, chest_col, floor_y):
		chests.append(Vector2i(chest_col, floor_y))
	if pot_col != chest_col:
		_put(data, base_bx, base_by, pot_col, floor_y, Blocks.POT)

	# 7) Exposed Aetherium veins (cyan glow + light) spread along the drift floor —
	#    what the Aethel miners were chasing (the lore reason Core-9 dug too deep).
	#    Spaced so a long shaft stays navigable instead of pitch-black.
	var gx := x0 + 1
	while gx <= x1 - 1:
		if gx != chest_col and gx != pot_col and not (gx >= collapse_start and gx < collapse_start + collapse_len):
			_put(data, base_bx, base_by, gx, floor_y, Blocks.GLOW_CRYSTAL)
		gx += 7

	# 8) A couple of still-glowing torches (emissive bloom décor; non-solid).
	fx = x0 + MINE_FRAME_SPACING
	while fx < x1 - 1:
		if _hash01(SALT_MINEPOST, fx, ty) < 0.5 and not (fx >= collapse_start and fx < collapse_start + collapse_len):
			_put(data, base_bx, base_by, fx, ty + 2, Blocks.TORCH_BLOCK)
		fx += MINE_FRAME_SPACING

	# 9) Exposed ore the miners left in the surrounding rock (ceiling + floor seams).
	for col: int in range(x0 + 1, x1):
		if _hash01(SALT_MINEORE, col, ty - 1) < 0.16:
			_put(data, base_bx, base_by, col, ty - 1, _mine_ore(col, ty - 1))
		if _hash01(SALT_MINEORE, col, ty + MINE_H) < 0.16:
			_put(data, base_bx, base_by, col, ty + MINE_H, _mine_ore(col, ty + MINE_H))

	# 10) A salvageable ore cart parked near each drift mouth (on the rails, clear of
	#     the central cave-in/chest/pot; placed last so it sits on top of the track).
	#     The chest/pot can clamp onto x0+2 (when the cave-in hugs the mouth), so skip
	#     those columns or the cart would bury the registered loot chest under itself.
	for cart_col: int in [x0 + 2, x1 - 2]:
		if cart_col == chest_col or cart_col == pot_col:
			continue
		if not (cart_col >= collapse_start and cart_col < collapse_start + collapse_len):
			_put(data, base_bx, base_by, cart_col, floor_y, Blocks.MINECART)


## Picks a believable mine ore for a rock cell (mostly coal, some copper/iron).
func _mine_ore(bx: int, by: int) -> int:
	var r := _hash01(SALT_MINEBEAM, bx + 700, by)
	if r < 0.55:
		return Blocks.COAL
	if r < 0.8:
		return Blocks.COPPER_ORE
	return Blocks.IRON_ORE


# ── Boss-gated vault (deep treasure chamber) ──────────────────────────────────

## Returns the vault at lattice cell `gi`, or {} if none spawns there. A deep,
## fortified chamber holding a hoard, guarded by a construct that wakes on approach.
func _vault_at(gi: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(gi) * 2246822519) ^ (_seed * 668265263) ^ 0x7A17
	if rng.randf() >= VAULT_SPAWN_CHANCE:
		return {}
	var half_w := rng.randi_range(VAULT_MIN_HALFW, VAULT_MAX_HALFW)
	var hh := rng.randi_range(VAULT_MIN_H, VAULT_MAX_H)
	var margin := 24
	var cx := gi * VAULT_LATTICE + rng.randi_range(margin, VAULT_LATTICE - margin)
	var x0 := cx - half_w
	var x1 := cx + half_w
	if x0 < 8 or x1 >= WorldGenerator.WORLD_WIDTH - 8:
		return {}
	var y0 := rng.randi_range(VAULT_BAND_TOP, VAULT_BAND_BOT)   # interior top row
	var y1 := y0 + hh - 1
	if y1 + 3 >= WorldGenerator.WORLD_HEIGHT - 22:
		return {}
	return { "x0": x0, "x1": x1, "y0": y0, "y1": y1, "cx": cx }


func _stamp_vault(vault: Dictionary, base_bx: int, base_by: int, data: PackedByteArray,
		walls: Array[Vector3i], chests: Array[Vector2i], guardians: Array[Vector2i]) -> void:
	var x0 := int(vault["x0"]); var x1 := int(vault["x1"])
	var y0 := int(vault["y0"]); var y1 := int(vault["y1"]); var cx := int(vault["cx"])

	# 1) Carve the chamber + dark deep-rock backing.
	for col: int in range(x0, x1 + 1):
		for row: int in range(y0, y1 + 1):
			_put(data, base_bx, base_by, col, row, Blocks.AIR)
			if _in_chunk(base_bx, base_by, col, row):
				walls.append(Vector3i(col, row, WALL_DEEP))

	# 2) Thick OBSIDIAN vault shell (2 blocks deep → reads as fortified), with the
	#    odd cracked breach that lets the inner glow leak out into the rock.
	for col: int in range(x0 - 2, x1 + 3):
		for row: int in range(y0 - 2, y1 + 3):
			if col >= x0 and col <= x1 and row >= y0 and row <= y1:
				continue                                   # interior (carved)
			if _hash01(SALT_VAULTCRACK, col, row) < 0.05:
				continue                                   # cracked-open breach
			_put(data, base_bx, base_by, col, row, Blocks.OBSIDIAN)

	# 3) The hoard — three strong chests on the floor (deep → top loot tier + the
	#    rare treasure roll; registered so World fills them).
	for dx: int in [-2, 0, 2]:
		var ccol := cx + dx
		_put(data, base_bx, base_by, ccol, y1, Blocks.CHEST)
		if _in_chunk(base_bx, base_by, ccol, y1):
			chests.append(Vector2i(ccol, y1))

	# 4) Aetherium glow-crystals lighting the chamber (and leaking through breaches).
	_put(data, base_bx, base_by, x0 + 1, y0, Blocks.GLOW_CRYSTAL)
	_put(data, base_bx, base_by, x1 - 1, y0, Blocks.GLOW_CRYSTAL)
	_put(data, base_bx, base_by, x0 + 1, y1, Blocks.GLOW_CRYSTAL)
	_put(data, base_bx, base_by, x1 - 1, y1, Blocks.GLOW_CRYSTAL)

	# 5) Guardian marker at the chamber's floor centre. EnemyManager wakes the
	#    guardian construct(s) when the player gets close (handled once, by the
	#    cell's home chunk).
	if _in_chunk(base_bx, base_by, cx, y1):
		guardians.append(Vector2i(cx, y1))


# ── Wrecked ship (half-buried crashed hull) ───────────────────────────────────

## Returns the ship at lattice cell `gi`, or {} if none spawns there. A surface
## wreck: an elliptical hull half-sunk into the ground on fairly even terrain.
func _ship_at(gi: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(gi) * 40503) ^ (_seed * 2654435761) ^ 0x5417
	if rng.randf() >= SHIP_SPAWN_CHANCE:
		return {}
	var half_w := rng.randi_range(SHIP_MIN_HALFW, SHIP_MAX_HALFW)
	var half_h := rng.randi_range(SHIP_MIN_HALFH, SHIP_MAX_HALFH)
	var margin := 14
	var cx := gi * SHIP_LATTICE + rng.randi_range(margin, SHIP_LATTICE - margin)
	var x0 := cx - half_w
	var x1 := cx + half_w
	if x0 < 6 or x1 >= WorldGenerator.WORLD_WIDTH - 6:
		return {}
	if absi(cx - WorldGenerator.WORLD_WIDTH / 2) < TOWN_EXCLUSION:
		return {}
	var smin := 1000000
	var smax := -1000000
	for bx: int in range(x0, x1 + 1):
		var s := _gen.get_surface_row(bx)
		if s < smin: smin = s
		if s > smax: smax = s
	if smax - smin > SHIP_MAX_SLOPE:
		return {}
	var cy := _gen.get_surface_row(cx) - half_h + 2   # mostly above ground → the wreck silhouette shows
	var nose_right := rng.randf() < 0.5
	return {
		"x0": x0, "x1": x1, "cx": cx, "cy": cy,
		"half_w": half_w, "half_h": half_h, "nose_right": nose_right,
	}


func _stamp_ship(ship: Dictionary, base_bx: int, base_by: int, data: PackedByteArray,
		walls: Array[Vector3i], chests: Array[Vector2i]) -> void:
	var x0 := int(ship["x0"]); var x1 := int(ship["x1"])
	var cx := int(ship["cx"]); var cy := int(ship["cy"])
	var half_w := int(ship["half_w"]); var half_h := int(ship["half_h"])
	var nose_right := bool(ship["nose_right"])
	var a := float(half_w); var b := float(half_h)
	var deck_y := cy + half_h - 1

	# 1) TILTED elliptical hull (nose dug into the ground, stern kicked up) — a thick
	#    METAL_HULL shell + hollow interior (dark backing).
	var dir := 1 if nose_right else -1
	var slope := 0.4 * float(dir)
	for col: int in range(x0, x1 + 1):
		var nx := float(col - cx) / a
		if nx * nx > 1.0:
			continue
		var cyc := cy + int(round(slope * float(col - cx)))
		var span := sqrt(1.0 - nx * nx)
		var top := cyc - int(round(b * span))
		var bot := cyc + int(round(b * span))
		for row: int in range(top, bot + 1):
			var ny := float(row - cyc) / b
			if nx * nx + ny * ny > 0.6:
				_put(data, base_bx, base_by, col, row, Blocks.METAL_HULL)
			else:
				_put(data, base_bx, base_by, col, row, Blocks.AIR)
				if _in_chunk(base_bx, base_by, col, row):
					walls.append(Vector3i(col, row, WALL_STONE))

	# 2) A small flat deck at the centre (where the salvage settled) + head-room.
	for col: int in range(cx - 3, cx + 4):
		_put(data, base_bx, base_by, col, deck_y, Blocks.METAL_HULL)
		for r: int in [deck_y - 1, deck_y - 2]:
			_put(data, base_bx, base_by, col, r, Blocks.AIR)
			if _in_chunk(base_bx, base_by, col, r):
				walls.append(Vector3i(col, r, WALL_STONE))

	# 3) Torn-open breach in the hull top over the centre (drop in from above).
	for col: int in range(cx - 2, cx + 3):
		var nx2 := float(col - cx) / a
		var span2 := sqrt(maxf(0.0, 1.0 - nx2 * nx2))
		var top2 := cy + int(round(slope * float(col - cx))) - int(round(b * span2))
		_put(data, base_bx, base_by, col, top2, Blocks.AIR)
		_put(data, base_bx, base_by, col, top2 + 1, Blocks.AIR)

	# 4) Salvage on the deck: a loot chest + the ship's-log data terminal, lit by a
	#    leaking-reactor Aetherium crystal; scorch (ash) + a touch of corruption.
	var fy := deck_y - 1
	_put(data, base_bx, base_by, cx - 3, fy, Blocks.CHEST)
	if _in_chunk(base_bx, base_by, cx - 3, fy):
		chests.append(Vector2i(cx - 3, fy))
	_put(data, base_bx, base_by, cx + 3, fy, Blocks.DATA_TERMINAL)
	_put(data, base_bx, base_by, cx, fy, Blocks.GLOW_CRYSTAL)
	if _hash01(SALT_SHIPSCORCH, cx + 1, fy) < 0.6:
		_put(data, base_bx, base_by, cx + 1, fy, Blocks.ASH)
	if _hash01(SALT_SHIPSCORCH, cx - 1, fy) < 0.4:
		_put(data, base_bx, base_by, cx - 1, fy, Blocks.FLESH_STONE)

	# 5) Tapered nose cone driven into the ground (the low end) + a cockpit glow.
	var nose_col := x1 if nose_right else x0
	var nose_cyc := cy + int(round(slope * float(nose_col - cx)))
	for d: int in range(1, 4):
		var half_t := maxi(0, 2 - d)                  # 3 cells tall, then taper to a point
		for off: int in range(-half_t, half_t + 1):
			_put(data, base_bx, base_by, nose_col + dir * d, nose_cyc + off, Blocks.METAL_HULL)
	_put(data, base_bx, base_by, nose_col - dir, nose_cyc, Blocks.GLOW_CRYSTAL)

	# 5b) Crash site: a scorched scar on the surface at the impact + scattered debris.
	var impact_x := nose_col + dir * 2
	for sx: int in range(impact_x - 2, impact_x + 3):
		var sgrass := _gen.get_surface_row(sx)
		if _hash01(SALT_SHIPSCORCH, sx, sgrass) < 0.8:
			_put(data, base_bx, base_by, sx, sgrass, Blocks.ASH)
	for bx2: int in [x0 - 1, x0 - 2, x1 + 1, x1 + 2]:
		if _hash01(SALT_SHIPBREACH, bx2, 3) < 0.5:
			var s2 := _gen.get_surface_row(bx2)
			var debris := Blocks.METAL_HULL if _hash01(SALT_SHIPSCORCH, bx2, 7) < 0.5 else Blocks.ASH
			_put(data, base_bx, base_by, bx2, s2 - 1, debris)

	# 6) Raised stern: a swept tail fin (leans toward the nose so it reads as a fin,
	#    not a mast) + an engine nozzle that still glows.
	var tail_col := x0 if nose_right else x1
	var tail_cyc := cy + int(round(slope * float(tail_col - cx)))
	for fh: int in range(0, 3):
		_put(data, base_bx, base_by, tail_col + dir * (fh / 2), tail_cyc - half_h - fh, Blocks.METAL_HULL)
	_put(data, base_bx, base_by, tail_col - dir, tail_cyc, Blocks.GLOW_CRYSTAL)
	_put(data, base_bx, base_by, tail_col - dir, tail_cyc + 1, Blocks.METAL_HULL)


# ── Crashed escape pod ────────────────────────────────────────────────────────
func _pod_at(gi: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(gi) * 40503) ^ (_seed * 2654435761) ^ 0x70D
	if rng.randf() >= POD_SPAWN_CHANCE:
		return {}
	var half_w := rng.randi_range(POD_MIN_HALFW, POD_MAX_HALFW)
	var half_h := rng.randi_range(POD_MIN_HALFH, POD_MAX_HALFH)
	var margin := 10
	var cx := gi * POD_LATTICE + rng.randi_range(margin, POD_LATTICE - margin)
	var x0 := cx - half_w
	var x1 := cx + half_w
	if x0 < 6 or x1 >= WorldGenerator.WORLD_WIDTH - 6:
		return {}
	if absi(cx - WorldGenerator.WORLD_WIDTH / 2) < TOWN_EXCLUSION:
		return {}
	var smin := 1000000
	var smax := -1000000
	for bx: int in range(x0, x1 + 1):
		var s := _gen.get_surface_row(bx)
		if s < smin: smin = s
		if s > smax: smax = s
	if smax - smin > POD_MAX_SLOPE:
		return {}
	var cy := _gen.get_surface_row(cx) - half_h + 1   # capsule sits mostly above ground
	var hatch_right := rng.randf() < 0.5
	return {
		"x0": x0, "x1": x1, "cx": cx, "cy": cy,
		"half_w": half_w, "half_h": half_h, "hatch_right": hatch_right,
	}


## A small rounded capsule: METAL_HULL shell + hollow interior, a porthole window, an
## open side hatch, a beacon crystal and one supply chest. Distinct from the big ship.
func _stamp_pod(pod: Dictionary, base_bx: int, base_by: int, data: PackedByteArray,
		walls: Array[Vector3i], chests: Array[Vector2i]) -> void:
	var x0 := int(pod["x0"]); var x1 := int(pod["x1"])
	var cx := int(pod["cx"]); var cy := int(pod["cy"])
	var half_w := int(pod["half_w"]); var half_h := int(pod["half_h"])
	var hatch_right := bool(pod["hatch_right"])
	var a := float(half_w); var b := float(half_h)
	# 1) Rounded capsule hull (thick METAL_HULL shell, hollow dark interior).
	for col: int in range(x0, x1 + 1):
		var nx := float(col - cx) / a
		if nx * nx > 1.0:
			continue
		var span := sqrt(1.0 - nx * nx)
		var top := cy - int(round(b * span))
		var bot := cy + int(round(b * span))
		for row: int in range(top, bot + 1):
			var ny := float(row - cy) / b
			if nx * nx + ny * ny > 0.55:
				_put(data, base_bx, base_by, col, row, Blocks.METAL_HULL)
			else:
				_put(data, base_bx, base_by, col, row, Blocks.AIR)
				if _in_chunk(base_bx, base_by, col, row):
					walls.append(Vector3i(col, row, WALL_STONE))
	# 2) Porthole window high on the hull.
	_put(data, base_bx, base_by, cx, cy - half_h + 1, Blocks.WINDOW)
	# 3) Open hatch (entry) low on one side.
	var hx := (x1 - 1) if hatch_right else (x0 + 1)
	_put(data, base_bx, base_by, hx, cy, Blocks.AIR)
	_put(data, base_bx, base_by, hx, cy + half_h - 1, Blocks.AIR)
	# 4) Supply chest + a blinking beacon crystal on the interior floor.
	var fy := cy + half_h - 1
	_put(data, base_bx, base_by, cx, fy, Blocks.CHEST)
	if _in_chunk(base_bx, base_by, cx, fy):
		chests.append(Vector2i(cx, fy))
	var beacon_x := (cx - 1) if hatch_right else (cx + 1)
	_put(data, base_bx, base_by, beacon_x, cy - 1, Blocks.GLOW_CRYSTAL)
	# 5) Crash scorch around the base.
	for col: int in range(x0 - 1, x1 + 2):
		var gy := _gen.get_surface_row(col)
		if _hash01(SALT_POD, col, gy) < 0.45:
			_put(data, base_bx, base_by, col, gy, Blocks.ASH)


# ── Ancient shrine / temple (corrupted Aetherium hall) ────────────────────────

## Returns the temple at lattice cell `gi`, or {} if none spawns there. A tall,
## grand hall carved deep in the rock — a shrine the colony raised to the sentient
## Aetherium, now half-claimed by the Corrupção Primal.
func _temple_at(gi: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(gi) * 19349663) ^ (_seed * 83492791) ^ 0x7E11
	if rng.randf() >= TEMPLE_SPAWN_CHANCE:
		return {}
	var half_w := rng.randi_range(TEMPLE_MIN_HALFW, TEMPLE_MAX_HALFW)
	var hh := rng.randi_range(TEMPLE_MIN_H, TEMPLE_MAX_H)
	var margin := 24
	var cx := gi * TEMPLE_LATTICE + rng.randi_range(margin, TEMPLE_LATTICE - margin)
	var x0 := cx - half_w
	var x1 := cx + half_w
	if x0 < 8 or x1 >= WorldGenerator.WORLD_WIDTH - 8:
		return {}
	var y0 := rng.randi_range(TEMPLE_BAND_TOP, TEMPLE_BAND_BOT)   # interior top row
	var y1 := y0 + hh - 1
	if y1 + 2 >= WorldGenerator.WORLD_HEIGHT - 22:
		return {}
	return { "x0": x0, "x1": x1, "y0": y0, "y1": y1, "cx": cx }


func _stamp_temple(t: Dictionary, base_bx: int, base_by: int, data: PackedByteArray,
		walls: Array[Vector3i], chests: Array[Vector2i]) -> void:
	var x0 := int(t["x0"]); var x1 := int(t["x1"])
	var y0 := int(t["y0"]); var y1 := int(t["y1"]); var cx := int(t["cx"])

	# 1) Carve the hall + dark backing.
	for col: int in range(x0, x1 + 1):
		for row: int in range(y0, y1 + 1):
			_put(data, base_bx, base_by, col, row, Blocks.AIR)
			if _in_chunk(base_bx, base_by, col, row):
				walls.append(Vector3i(col, row, WALL_STONE))

	# 2) Stone shell (floor + ceiling + side walls), 1-thick, laced with the odd
	#    Aetherium vein and a few cracked breaches.
	for col: int in range(x0 - 1, x1 + 2):
		for row: int in [y0 - 1, y1 + 1]:
			if _hash01(SALT_TEMPLECRACK, col, row) >= 0.05:
				_put(data, base_bx, base_by, col, row, _temple_block(col, row))
	for row: int in range(y0 - 1, y1 + 2):
		for col: int in [x0 - 1, x1 + 1]:
			if _hash01(SALT_TEMPLECRACK, col, row) >= 0.05:
				_put(data, base_bx, base_by, col, row, _temple_block(col, row))

	# 3) Ruined colonnade: stone columns hanging from the ceiling (the walkway stays
	#    clear below), broken to varying heights, some with a glowing brazier hung at
	#    the foot. The altar's centre span is left open.
	var fx := x0 + 2
	while fx <= x1 - 2:
		if absi(fx - cx) > 2:
			var col_bot := y1 - 3 - int(_hash01(SALT_TEMPLECOL, fx, y0) * 2.0)
			# A 3-wide OBSIDIAN capital at the ceiling + a dark obsidian shaft (it
			# reads against the grey backing, unlike stone) veined with Aetherium.
			for cdx: int in [-1, 0, 1]:
				_put(data, base_bx, base_by, fx + cdx, y0, Blocks.OBSIDIAN)
			for row: int in range(y0, col_bot + 1):
				var cb := Blocks.AETHERIUM_ORE if _hash01(SALT_TEMPLEGLOW, fx, row) < 0.12 else Blocks.OBSIDIAN
				_put(data, base_bx, base_by, fx, row, cb)
			if _hash01(SALT_TEMPLEGLOW, fx, y1) < 0.55:
				_put(data, base_bx, base_by, fx, col_bot + 1, Blocks.GLOW_CRYSTAL)
		fx += TEMPLE_COL_SPACING

	# 4) Central altar: an OBSIDIAN dais bearing the relic chest, flanked by braziers.
	for dx: int in range(-2, 3):
		_put(data, base_bx, base_by, cx + dx, y1, Blocks.OBSIDIAN)
	_put(data, base_bx, base_by, cx, y1 - 1, Blocks.CHEST)
	if _in_chunk(base_bx, base_by, cx, y1 - 1):
		chests.append(Vector2i(cx, y1 - 1))
	_put(data, base_bx, base_by, cx - 2, y1 - 1, Blocks.GLOW_CRYSTAL)
	_put(data, base_bx, base_by, cx + 2, y1 - 1, Blocks.GLOW_CRYSTAL)

	# 5) The Corrupção Primal creeping up one corner.
	var ix := x0 if _hash01(SALT_TEMPLECOL, cx, y1) < 0.5 else x1
	var idir := 1 if ix == x0 else -1
	for dr: int in range(0, 3):
		for dc: int in range(0, 3):
			if _hash01(SALT_TEMPLECRACK, ix + 90, y1 - dr - dc) < 0.55:
				_put(data, base_bx, base_by, ix + idir * dc, y1 - dr, Blocks.FLESH_STONE)


## A temple-shell block: mostly STONE, with the occasional glowing Aetherium vein.
func _temple_block(bx: int, by: int) -> int:
	return Blocks.AETHERIUM_ORE if _hash01(SALT_TEMPLEGLOW, bx + 300, by) < 0.08 else Blocks.STONE


# ── Abandoned colony district ("underground city") ────────────────────────────

## Returns the colony district at lattice cell `gi`, or {} if none spawns there. A
## row of small connected dwellings carved deep in the rock — the Aethel colonists'
## quarters, left behind.
func _city_at(gi: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(gi) * 49979693) ^ (_seed * 122949829) ^ 0xC17
	if rng.randf() >= CITY_SPAWN_CHANCE:
		return {}
	var num_rooms := rng.randi_range(CITY_MIN_ROOMS, CITY_MAX_ROOMS)
	var hh := rng.randi_range(CITY_MIN_H, CITY_MAX_H)
	var step := CITY_ROOM_W + 1
	var total_w := num_rooms * step + 1
	var margin := 24
	var cx := gi * CITY_LATTICE + rng.randi_range(margin, CITY_LATTICE - margin)
	var x0 := cx - total_w / 2
	var x1 := x0 + total_w - 1
	if x0 < 8 or x1 >= WorldGenerator.WORLD_WIDTH - 8:
		return {}
	var y0 := rng.randi_range(CITY_BAND_TOP, CITY_BAND_BOT)   # interior top row
	var y1 := y0 + hh - 1
	if y1 + 2 >= WorldGenerator.WORLD_HEIGHT - 22:
		return {}
	return { "x0": x0, "x1": x1, "y0": y0, "y1": y1, "cx": cx, "num_rooms": num_rooms }


func _stamp_city(c: Dictionary, base_bx: int, base_by: int, data: PackedByteArray,
		walls: Array[Vector3i], chests: Array[Vector2i]) -> void:
	var x0 := int(c["x0"]); var x1 := int(c["x1"])
	var y0 := int(c["y0"]); var y1 := int(c["y1"]); var num_rooms := int(c["num_rooms"])
	var step := CITY_ROOM_W + 1

	# 1) Carve the whole district + warm wood backing (lived-in dwellings).
	for col: int in range(x0 + 1, x1):
		for row: int in range(y0, y1 + 1):
			_put(data, base_bx, base_by, col, row, Blocks.AIR)
			if _in_chunk(base_bx, base_by, col, row):
				walls.append(Vector3i(col, row, WALL_WOOD))

	# 2) Outer STONE shell (floor + ceiling + end walls), with the odd crack.
	for col: int in range(x0, x1 + 1):
		for row: int in [y0 - 1, y1 + 1]:
			if _hash01(SALT_CITYCRACK, col, row) >= 0.05:
				_put(data, base_bx, base_by, col, row, Blocks.STONE)
	for row: int in range(y0 - 1, y1 + 2):
		for col: int in [x0, x1]:
			if _hash01(SALT_CITYCRACK, col, row) >= 0.05:
				_put(data, base_bx, base_by, col, row, Blocks.STONE)

	# 2b) A built PLANK floor along the whole district — warmer + more "lived-in"
	#     than the bare stone shell, so the dwellings read as homes, not caves.
	for col: int in range(x0 + 1, x1):
		_put(data, base_bx, base_by, col, y1 + 1, Blocks.PLANK)

	# 3) Interior dividing walls between dwellings, each with a 2-tall doorway and a
	#    lit WINDOW set in at eye level (warm facade glow down the street).
	for k: int in range(1, num_rooms):
		var wx := x0 + k * step
		var win_row := (y0 + y1) / 2
		for row: int in range(y0, y1 + 1):
			if row >= y1 - 1:
				_put(data, base_bx, base_by, wx, row, Blocks.DOOR_OPEN)
			elif row == win_row:
				_put(data, base_bx, base_by, wx, row, Blocks.WINDOW)
			elif _hash01(SALT_CITYCRACK, wx, row) >= 0.07:
				_put(data, base_bx, base_by, wx, row, Blocks.STONE)

	# 4) Furnish each dwelling (the end rooms hold loot chests; the rest, the colony's
	#    crafting stations) + a ceiling glow-lamp in alternating rooms.
	for r: int in range(0, num_rooms):
		var rxc := x0 + 1 + r * step + CITY_ROOM_W / 2
		var furn := Blocks.CHEST
		if r != 0 and r != num_rooms - 1:
			match r % 5:
				0: furn = Blocks.WORKBENCH
				1: furn = Blocks.FURNACE
				2: furn = Blocks.ANVIL
				3: furn = Blocks.ALCHEMY_TABLE
				_: furn = Blocks.CAMPFIRE
		_put(data, base_bx, base_by, rxc, y1, furn)
		if furn == Blocks.CHEST and _in_chunk(base_bx, base_by, rxc, y1):
			chests.append(Vector2i(rxc, y1))
		# A ceiling lamp in EVERY dwelling (alternating cool crystal / warm lamp) so the
		# district reads as a lit settlement instead of a row of dark rooms.
		_put(data, base_bx, base_by, rxc, y0,
			Blocks.GLOW_CRYSTAL if r % 2 == 0 else Blocks.TORCH_BLOCK)

	# 5) The Corrupção Primal creeping into one end dwelling + Aetherium ceiling veins.
	var crm := (x1 - 2) if _hash01(SALT_CITYDECOR, x0, y1) < 0.5 else (x0 + 2)
	for dr: int in range(0, 3):
		if _hash01(SALT_CITYDECOR, crm, y1 - dr) < 0.6:
			_put(data, base_bx, base_by, crm, y1 - dr, Blocks.FLESH_STONE)
	for col: int in range(x0 + 1, x1):
		if _hash01(SALT_CITYDECOR, col + 50, y0 - 1) < 0.06:
			_put(data, base_bx, base_by, col, y0 - 1, Blocks.AETHERIUM_ORE)


# ── Mid-depth crystal geode (small lined pocket) ──────────────────────────────

## Returns the geode at lattice cell `gi`, or {} if none. A small round hollow at a
## mid-depth row; pure function of (gi, world-seed).
func _geode_at(gi: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(gi) * 99991) ^ (_seed * 2654435761) ^ 0x6EDE
	if rng.randf() >= GEODE_SPAWN_CHANCE:
		return {}
	var r := rng.randi_range(GEODE_MIN_R, GEODE_MAX_R)
	var margin := 12
	var cx := gi * GEODE_LATTICE + rng.randi_range(margin, GEODE_LATTICE - margin)
	if cx - r - 2 < 6 or cx + r + 2 >= WorldGenerator.WORLD_WIDTH - 6:
		return {}
	var cy := rng.randi_range(GEODE_BAND_TOP, GEODE_BAND_BOT)
	if cy + r + 2 >= WorldGenerator.WORLD_HEIGHT - 22:
		return {}
	return { "cx": cx, "cy": cy, "r": r }


func _stamp_geode(g: Dictionary, base_bx: int, base_by: int, data: PackedByteArray,
		walls: Array[Vector3i]) -> void:
	var cx := int(g["cx"]); var cy := int(g["cy"]); var r := int(g["r"])
	var rf := float(r)

	# 1) Hollow the disc to AIR + dark deep-rock backing (so it reads as a pocket).
	for col: int in range(cx - r - 1, cx + r + 2):
		for row: int in range(cy - r - 1, cy + r + 2):
			if Vector2(col - cx, row - cy).length() <= rf + 0.5:
				_put(data, base_bx, base_by, col, row, Blocks.AIR)
				if _in_chunk(base_bx, base_by, col, row):
					walls.append(Vector3i(col, row, WALL_DEEP))

	# 2) OBSIDIAN shell ring, veined with the odd Aetherium glint.
	for col: int in range(cx - r - 2, cx + r + 3):
		for row: int in range(cy - r - 2, cy + r + 3):
			var d := Vector2(col - cx, row - cy).length()
			if d > rf + 0.5 and d <= rf + 1.6:
				var mat := Blocks.AETHERIUM_ORE if _hash01(SALT_GEODE_SHELL, col, row) < 0.16 else Blocks.OBSIDIAN
				_put(data, base_bx, base_by, col, row, mat)

	# 3) ~5 glow-crystals studding the inner wall (cyan light; count kept low for perf).
	for off: Vector2i in [Vector2i(0, -r + 1), Vector2i(-r + 1, 0), Vector2i(r - 1, 0),
			Vector2i(-1, r - 1), Vector2i(1, r - 1)]:
		_put(data, base_bx, base_by, cx + off.x, cy + off.y, Blocks.GLOW_CRYSTAL)

	# 4) An Aetherium seam across the pocket floor — the reward for breaking in.
	for dx: int in [-1, 0, 1]:
		_put(data, base_bx, base_by, cx + dx, cy + r, Blocks.AETHERIUM_ORE)


# ── Act-II silicon garden (bioluminescent flora cavern) ───────────────────────

## Returns the garden at lattice cell `gi`, or {} if none. A wide low cavern in the
## Act-II silicon band; pure function of (gi, world-seed).
func _garden_at(gi: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(gi) * 22571) ^ (_seed * 2246822519) ^ 0x6A2D
	if rng.randf() >= GARDEN_SPAWN_CHANCE:
		return {}
	var half_w := rng.randi_range(GARDEN_MIN_HALFW, GARDEN_MAX_HALFW)
	var hh := rng.randi_range(GARDEN_MIN_H, GARDEN_MAX_H)
	var margin := 20
	var cx := gi * GARDEN_LATTICE + rng.randi_range(margin, GARDEN_LATTICE - margin)
	var x0 := cx - half_w
	var x1 := cx + half_w
	if x0 < 6 or x1 >= WorldGenerator.WORLD_WIDTH - 6:
		return {}
	var y0 := rng.randi_range(GARDEN_BAND_TOP, GARDEN_BAND_BOT)   # interior top row
	var y1 := y0 + hh - 1
	if y1 + 2 >= WorldGenerator.WORLD_HEIGHT - 22:
		return {}
	var chest_col := cx + rng.randi_range(-2, 2)
	return { "x0": x0, "x1": x1, "y0": y0, "y1": y1, "cx": cx, "chest_col": chest_col }


func _stamp_garden(g: Dictionary, base_bx: int, base_by: int, data: PackedByteArray,
		walls: Array[Vector3i], chests: Array[Vector2i]) -> void:
	var x0 := int(g["x0"]); var x1 := int(g["x1"])
	var y0 := int(g["y0"]); var y1 := int(g["y1"]); var cx := int(g["cx"])
	var chest_col := int(g["chest_col"])

	# 1) Carve the cavern + silicon-tech backing.
	for col: int in range(x0, x1 + 1):
		for row: int in range(y0, y1 + 1):
			_put(data, base_bx, base_by, col, row, Blocks.AIR)
			if _in_chunk(base_bx, base_by, col, row):
				walls.append(Vector3i(col, row, WALL_SILICON))

	# 2) SILICON_STONE shell (floor/ceiling/walls), Aetherium-veined, the odd breach.
	for col: int in range(x0 - 1, x1 + 2):
		for row: int in range(y0 - 1, y1 + 2):
			if col > x0 - 1 and col < x1 + 1 and row > y0 - 1 and row < y1 + 1:
				continue                                   # interior (carved)
			if _hash01(SALT_GARDEN_SHELL, col, row) < 0.07:
				continue                                   # breach open to the rock
			var mat := Blocks.AETHERIUM_ORE if _hash01(SALT_GARDEN_SHELL, col + 300, row) < 0.12 else Blocks.SILICON_STONE
			_put(data, base_bx, base_by, col, row, mat)

	# 3) Floor flora: LEAVES shrubs (1-2 tall) interleaved with cyan glow-flowers.
	for col: int in range(x0 + 1, x1):
		var h := _hash01(SALT_GARDEN_FLORA, col, y1)
		if h < 0.34:
			_put(data, base_bx, base_by, col, y1, Blocks.LEAVES)
			if h < 0.16:
				_put(data, base_bx, base_by, col, y1 - 1, Blocks.LEAVES)
		elif h < 0.46:
			_put(data, base_bx, base_by, col, y1, Blocks.GLOW_CRYSTAL)

	# 4) Hanging vines from the ceiling (LEAVES) for a canopy feel.
	for col: int in range(x0 + 2, x1 - 1):
		if _hash01(SALT_GARDEN_FLORA, col, y0) < 0.18:
			_put(data, base_bx, base_by, col, y0, Blocks.LEAVES)

	# 5) A few ceiling glow-crystals for ambient cyan light (count kept modest).
	for fx: int in [x0 + 2, cx, x1 - 2]:
		_put(data, base_bx, base_by, fx, y0, Blocks.GLOW_CRYSTAL)

	# 6) The Corrupção Primal creeping up one corner.
	var ix := x0 if _hash01(SALT_GARDEN_SHELL, cx, y1) < 0.5 else x1
	var idir := 1 if ix == x0 else -1
	for dr: int in range(0, 3):
		for dc: int in range(0, 2):
			if _hash01(SALT_GARDEN_FLORA, ix + 70, y1 - dr - dc) < 0.5:
				_put(data, base_bx, base_by, ix + idir * dc, y1 - dr, Blocks.FLESH_STONE)

	# 7) A chest tucked among the flora (placed last so it isn't overgrown; registered).
	_put(data, base_bx, base_by, chest_col, y1, Blocks.CHEST)
	if _in_chunk(base_bx, base_by, chest_col, y1):
		chests.append(Vector2i(chest_col, y1))


# ── Act-III abyss flesh chamber (deep biomechanical hollow) ───────────────────

## Returns the flesh chamber at lattice cell `gi`, or {} if none. A deep hollow in
## the Act-III band; pure function of (gi, world-seed).
func _flesh_at(gi: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(gi) * 15485863) ^ (_seed * 32452843) ^ 0x5A13
	if rng.randf() >= FLESH_SPAWN_CHANCE:
		return {}
	var half_w := rng.randi_range(FLESH_MIN_HALFW, FLESH_MAX_HALFW)
	var hh := rng.randi_range(FLESH_MIN_H, FLESH_MAX_H)
	var margin := 20
	var cx := gi * FLESH_LATTICE + rng.randi_range(margin, FLESH_LATTICE - margin)
	var x0 := cx - half_w
	var x1 := cx + half_w
	if x0 < 6 or x1 >= WorldGenerator.WORLD_WIDTH - 6:
		return {}
	var y0 := rng.randi_range(FLESH_BAND_TOP, FLESH_BAND_BOT)   # interior top row
	var y1 := y0 + hh - 1
	if y1 + 2 >= WorldGenerator.WORLD_HEIGHT - 22:
		return {}
	var chest_col := cx + rng.randi_range(-2, 2)
	return { "x0": x0, "x1": x1, "y0": y0, "y1": y1, "cx": cx, "chest_col": chest_col }


func _stamp_flesh(g: Dictionary, base_bx: int, base_by: int, data: PackedByteArray,
		walls: Array[Vector3i], chests: Array[Vector2i]) -> void:
	var x0 := int(g["x0"]); var x1 := int(g["x1"])
	var y0 := int(g["y0"]); var y1 := int(g["y1"]); var cx := int(g["cx"])
	var chest_col := int(g["chest_col"])

	# 1) Carve the chamber + dark deep-rock backing.
	for col: int in range(x0, x1 + 1):
		for row: int in range(y0, y1 + 1):
			_put(data, base_bx, base_by, col, row, Blocks.AIR)
			if _in_chunk(base_bx, base_by, col, row):
				walls.append(Vector3i(col, row, WALL_DEEP))

	# 2) FLESH_STONE shell, veined with red HELLSTONE + infected cyan Aetherium; breaches.
	for col: int in range(x0 - 1, x1 + 2):
		for row: int in range(y0 - 1, y1 + 2):
			if col > x0 - 1 and col < x1 + 1 and row > y0 - 1 and row < y1 + 1:
				continue                                   # interior (carved)
			if _hash01(SALT_FLESH_SHELL, col, row) < 0.07:
				continue                                   # breach open to the rock
			var hv := _hash01(SALT_FLESH_SHELL, col + 300, row)
			var mat := Blocks.FLESH_STONE
			if hv < 0.12:
				mat = Blocks.HELLSTONE                     # red-glow vein
			elif hv < 0.18:
				mat = Blocks.AETHERIUM_ORE                 # infected cyan vein
			_put(data, base_bx, base_by, col, row, mat)

	# 3) Floor growths: fleshy nodules (1-2 tall) + the odd red HELLSTONE pustule.
	for col: int in range(x0 + 1, x1):
		var h := _hash01(SALT_FLESH_GROW, col, y1)
		if h < 0.30:
			_put(data, base_bx, base_by, col, y1, Blocks.FLESH_STONE)
			if h < 0.13:
				_put(data, base_bx, base_by, col, y1 - 1, Blocks.FLESH_STONE)
		elif h < 0.40:
			_put(data, base_bx, base_by, col, y1, Blocks.HELLSTONE)

	# 4) Hanging fleshy growths from the ceiling.
	for col: int in range(x0 + 2, x1 - 1):
		if _hash01(SALT_FLESH_GROW, col, y0) < 0.20:
			_put(data, base_bx, base_by, col, y0, Blocks.FLESH_STONE)

	# 5) A little light in the red gloom: two infected (cyan) glow-crystals on the
	#    ceiling + a red HELLSTONE glow over the centre.
	_put(data, base_bx, base_by, x0 + 2, y0, Blocks.GLOW_CRYSTAL)
	_put(data, base_bx, base_by, x1 - 2, y0, Blocks.GLOW_CRYSTAL)
	_put(data, base_bx, base_by, cx, y0, Blocks.HELLSTONE)

	# 6) Deep-loot chest, placed last so growths don't bury it (registered).
	_put(data, base_bx, base_by, chest_col, y1, Blocks.CHEST)
	if _in_chunk(base_bx, base_by, chest_col, y1):
		chests.append(Vector2i(chest_col, y1))


# ── Helpers ───────────────────────────────────────────────────────────────────

## ── Surface abandoned camp (a scavenger's last shelter) ──────────────────────

## Returns the camp at lattice cell `gi`, or {} if none. A small surface shelter
## on fairly flat ground, clear of the town. Pure function of (gi, world-seed).
func _camp_at(gi: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(gi) * 48271) ^ (_seed * 2891336453) ^ 0xCA77
	if rng.randf() >= CAMP_SPAWN_CHANCE:
		return {}
	var half_w := rng.randi_range(CAMP_MIN_HALFW, CAMP_MAX_HALFW)
	var margin := 10
	var cx := gi * CAMP_LATTICE + rng.randi_range(margin, CAMP_LATTICE - margin)
	var left := cx - half_w
	var right := cx + half_w
	if left - 3 < 6 or right + 3 >= WorldGenerator.WORLD_WIDTH - 6:
		return {}
	if absi(cx - WorldGenerator.WORLD_WIDTH / 2) < TOWN_EXCLUSION:
		return {}
	# Never stack on the other surface set-pieces (cottage ruins / ship wrecks):
	# their lattices don't coordinate with this one, so reject overlapping sites.
	var hc := floori(float(cx) / float(HOUSE_LATTICE))
	for hgi: int in [hc - 1, hc, hc + 1]:
		var h := _house_at(hgi)
		if not h.is_empty() and absi(int(h["cx"]) - cx) < 16:
			return {}
	var sc := floori(float(cx) / float(SHIP_LATTICE))
	for sgi: int in [sc - 1, sc, sc + 1]:
		var sh := _ship_at(sgi)
		if not sh.is_empty() and absi(int(sh["cx"]) - cx) < 22:
			return {}
	# Need fairly flat ground under the footprint (+ the fire/grave to each side).
	var smin := 1000000
	var smax := -1000000
	for bx: int in range(left - 3, right + 4):
		var s := _gen.get_surface_row(bx)
		if s < smin: smin = s
		if s > smax: smax = s
	if smax - smin > CAMP_MAX_SLOPE:
		return {}
	var fire_right := rng.randf() < 0.5
	return { "left": left, "right": right, "cx": cx, "base_y": smin, "fire_right": fire_right }


func _stamp_camp(c: Dictionary, base_bx: int, base_by: int, data: PackedByteArray,
		walls: Array[Vector3i], chests: Array[Vector2i]) -> void:
	var left := int(c["left"]); var right := int(c["right"])
	var base_y := int(c["base_y"]); var fire_right := bool(c["fire_right"])
	var roof_y := base_y - CAMP_ROOF_H

	# 1) Clear overhanging terrain/trees above the camp (incl. the fire/grave columns).
	for col: int in range(left - 3, right + 4):
		for ry: int in range(roof_y - 1, _gen.get_surface_row(col)):
			_put(data, base_bx, base_by, col, ry, Blocks.AIR)

	# 2) Flat PLANK canopy roof + a one-tile overhang each side.
	for col: int in range(left - 1, right + 2):
		_put(data, base_bx, base_by, col, roof_y, Blocks.PLANK)

	# 3) WOOD corner posts, stilted down to each post column's ground.
	for px: int in [left, right]:
		for ry: int in range(roof_y + 1, _gen.get_surface_row(px)):
			_put(data, base_bx, base_by, px, ry, Blocks.WOOD)

	# 4) Canvas back-wall (WALL_WOOD) under the canopy, so it reads as a shelter.
	for col: int in range(left, right + 1):
		for ry: int in range(roof_y + 1, base_y):
			if _in_chunk(base_bx, base_by, col, ry):
				walls.append(Vector3i(col, ry, WALL_WOOD))

	# 5) Supply cache under the canopy: a CHEST (registered) + a POT on the ground.
	var cs_col := left + 1
	var cs_row := _gen.get_surface_row(cs_col) - 1
	_put(data, base_bx, base_by, cs_col, cs_row, Blocks.CHEST)
	if _in_chunk(base_bx, base_by, cs_col, cs_row):
		chests.append(Vector2i(cs_col, cs_row))
	var pot_col := right - 1
	if pot_col != cs_col:
		_put(data, base_bx, base_by, pot_col, _gen.get_surface_row(pot_col) - 1, Blocks.POT)

	# 6) A dead campfire on a scorched (ASH) patch, just in front of the shelter.
	var fire_x := (right + 3) if fire_right else (left - 3)
	_put(data, base_bx, base_by, fire_x, _gen.get_surface_row(fire_x) - 1, Blocks.CAMPFIRE)
	for ax: int in [fire_x - 1, fire_x, fire_x + 1]:
		if _hash01(SALT_CAMP_SCATTER, ax, base_y) < 0.8:
			_put(data, base_bx, base_by, ax, _gen.get_surface_row(ax), Blocks.ASH)

	# 7) A simple planted memorial on the far side — a marker post crowned with a
	#    sprig of leaves. The camper who never left. (A 4-block cross read as a blob
	#    at this tile scale; a post + sprig reads cleaner and adds a spot of green.)
	var grave_x := (left - 3) if fire_right else (right + 3)
	var gsurf := _gen.get_surface_row(grave_x)
	_put(data, base_bx, base_by, grave_x, gsurf - 1, Blocks.WOOD)
	_put(data, base_bx, base_by, grave_x, gsurf - 2, Blocks.WOOD)
	_put(data, base_bx, base_by, grave_x, gsurf - 3, Blocks.LEAVES)


## ── Mid-depth fossil dig-site (petrified skeleton pocket) ─────────────────────

## Returns the fossil dig-site at lattice cell `gi`, or {} if none. A mid-depth
## pocket; pure function of (gi, world-seed).
func _fossil_at(gi: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(gi) * 27644437) ^ (_seed * 50331653) ^ 0xF055
	if rng.randf() >= FOSSIL_SPAWN_CHANCE:
		return {}
	var half_w := rng.randi_range(FOSSIL_MIN_HALFW, FOSSIL_MAX_HALFW)
	var hh := rng.randi_range(FOSSIL_MIN_H, FOSSIL_MAX_H)
	var margin := 20
	var cx := gi * FOSSIL_LATTICE + rng.randi_range(margin, FOSSIL_LATTICE - margin)
	var x0 := cx - half_w
	var x1 := cx + half_w
	if x0 < 6 or x1 >= WorldGenerator.WORLD_WIDTH - 6:
		return {}
	var y0 := rng.randi_range(FOSSIL_BAND_TOP, FOSSIL_BAND_BOT)   # interior top row
	var y1 := y0 + hh - 1
	if y1 + 3 >= WorldGenerator.WORLD_HEIGHT - 22:
		return {}
	var face_right := rng.randf() < 0.5
	return { "x0": x0, "x1": x1, "y0": y0, "y1": y1, "cx": cx, "face_right": face_right }


func _stamp_fossil(f: Dictionary, base_bx: int, base_by: int, data: PackedByteArray,
		walls: Array[Vector3i]) -> void:
	var x0 := int(f["x0"]); var x1 := int(f["x1"])
	var y0 := int(f["y0"]); var y1 := int(f["y1"])
	var face_right := bool(f["face_right"])

	# 1) Carve the pocket + dark deep-rock backing (the pale bones pop against it).
	for col: int in range(x0, x1 + 1):
		for row: int in range(y0, y1 + 1):
			_put(data, base_bx, base_by, col, row, Blocks.AIR)
			if _in_chunk(base_bx, base_by, col, row):
				walls.append(Vector3i(col, row, WALL_DEEP))

	# 2) STONE shell ring (floor/ceiling/walls), the odd crack + a few loose bone
	#    chips embedded in the rock, so the whole pocket reads as a fossil bed.
	for col: int in range(x0 - 1, x1 + 2):
		for row: int in range(y0 - 1, y1 + 2):
			if col > x0 - 1 and col < x1 + 1 and row > y0 - 1 and row < y1 + 1:
				continue                                   # interior (carved)
			if _hash01(SALT_FOSSIL_SHELL, col, row) < 0.05:
				continue                                   # breach open to the rock
			var sm := Blocks.STONE
			if _hash01(SALT_FOSSIL_BONE, col, row) < 0.06:
				sm = Blocks.FOSSIL                          # loose bone chip in the wall
			_put(data, base_bx, base_by, col, row, sm)

	# 3) The petrified skeleton, laid along the floor (exposed spine + ribs sunk into
	#    the stone) — built deterministically so it reads as one creature.
	_stamp_skeleton(f, base_bx, base_by, data)

	# 4) Aethel survey kit: a wall data-terminal (the dig log) + two lamp crystals on
	#    the ceiling, so the site reads as a half-finished excavation, and is lit.
	var term_col := (x1 + 1) if face_right else (x0 - 1)
	_put(data, base_bx, base_by, term_col, (y0 + y1) / 2, Blocks.DATA_TERMINAL)
	_put(data, base_bx, base_by, x0 + 1, y0, Blocks.GLOW_CRYSTAL)
	_put(data, base_bx, base_by, x1 - 1, y0, Blocks.GLOW_CRYSTAL)


## Lays the petrified skeleton along the dig-site floor. dir/skull_x let it face
## either way; offsets are measured from the skull so the shape stays coherent.
func _stamp_skeleton(f: Dictionary, base_bx: int, base_by: int, data: PackedByteArray) -> void:
	var x0 := int(f["x0"]); var x1 := int(f["x1"]); var y0 := int(f["y0"]); var y1 := int(f["y1"])
	var face_right := bool(f["face_right"])
	var dir := 1 if face_right else -1
	var skull_x := (x0 + 1) if face_right else (x1 - 1)
	var floor_y := y1                                   # spine rests on the chamber floor
	var body_len := x1 - x0 - 2                         # tail-tip offset from the skull
	var ceil_room := y1 - y0                            # air rows above the spine

	# Spine backbone resting on the floor (skull base → tail).
	for o: int in range(2, body_len):
		_put(data, base_bx, base_by, skull_x + dir * o, floor_y, Blocks.FOSSIL)

	# Skull: a raised cranium dome with a hollow eye socket + a jaw line, so the head
	# reads distinctly from the ribcage. Shape (X = bone, . = socket):
	#   dome  X X .   /   face  X . X   /   jaw  X X X
	_put(data, base_bx, base_by, skull_x,           floor_y,     Blocks.FOSSIL)   # jaw back
	_put(data, base_bx, base_by, skull_x,           floor_y - 1, Blocks.FOSSIL)   # cheek
	_put(data, base_bx, base_by, skull_x,           floor_y - 2, Blocks.FOSSIL)   # dome back
	_put(data, base_bx, base_by, skull_x + dir,     floor_y - 2, Blocks.FOSSIL)   # dome top
	# eye socket at (skull_x + dir, floor_y - 1) is left as dark backing
	_put(data, base_bx, base_by, skull_x + dir,     floor_y,     Blocks.FOSSIL)   # jaw
	_put(data, base_bx, base_by, skull_x + dir * 2, floor_y - 1, Blocks.FOSSIL)   # brow/snout
	_put(data, base_bx, base_by, skull_x + dir * 2, floor_y,     Blocks.FOSSIL)   # snout

	# Ribcage: ribs arch UP from the spine into the open pocket, rounded (taller in
	# the middle), so the cage is fully visible instead of buried in the floor.
	var mid := body_len / 2
	var rib_cap := mini(ceil_room - 1, 3)
	var o2 := 3
	while o2 <= body_len - 2:
		var closeness := 1.0 - absf(float(o2 - mid)) / maxf(1.0, float(mid))
		var rib_h := 1 + int(round(closeness * float(rib_cap)))
		for k: int in range(1, rib_h + 1):
			_put(data, base_bx, base_by, skull_x + dir * o2, floor_y - k, Blocks.FOSSIL)
		o2 += 2

	# Tail: a short low taper trailing past the spine end along the floor.
	_put(data, base_bx, base_by, skull_x + dir * body_len, floor_y, Blocks.FOSSIL)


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

## Blocks.gd — Autoload singleton
## Central registry for all block types: IDs, colors, physics, mining data.
##
## Each DATA entry carries everything the world/mining systems need:
##   name      — display name
##   color     — base tint (textures add detail on top)
##   hardness  — base "hits"; mine time = hardness / (tool_speed * 5)   (-1 = unbreakable)
##   solid     — blocks movement + gets a collision polygon
##   light     — light emission level (0–15), used later by Light2D glow
##   min_tier  — minimum pickaxe tier required (see TIER_*)
##   tool      — preferred tool: "pickaxe" | "axe" | "any"
##   drop      — item id dropped when broken ("" = nothing)
##   emissive  — true if the tile should glow (torch, lava, hellstone)
extends Node

# ── Block ID constants ────────────────────────────────────────────────────────
const AIR            = 0
const DIRT           = 1
const GRASS          = 2
const STONE          = 3
const SAND           = 4
const WOOD           = 5
const LEAVES         = 6
const COPPER_ORE     = 7
const IRON_ORE       = 8
const GOLD_ORE       = 9
const COAL           = 10
const DEEPSTONE      = 11
const HELLSTONE      = 12
const BEDROCK        = 13
const WATER          = 14
const TORCH_BLOCK    = 15
const CHEST          = 16
const PLANK          = 17
const OBSIDIAN       = 18
const ASH            = 19
const WORKBENCH      = 20
const FURNACE        = 21
const ANVIL          = 22
const ALCHEMY_TABLE  = 23
const LAVA           = 24
const LIFE_CRYSTAL   = 25   # --- ADDED: progression ---
# --- ADDED: World & Exploration wave ---
const SILVER_ORE     = 26   # ore tier between iron and gold
const POT            = 27   # breakable pot → rolls loot table instead of dropping itself
# --- ADDED: Combat & Classes wave ---
const CAMPFIRE       = 28   # placeable warm light; grants a "cozy fire" regen buff when near
# --- ADDED: Bosses & Hardmode wave ---
# Two hardmode-only ore tiers above silver/gold. They only generate after the
# flesh-wall boss enables hardmode (WorldGenerator gates on Progression.hardmode).
const MITHRIL_ORE    = 29   # tier above gold; needs a gold pickaxe (tier 3)
const ADAMANTITE_ORE = 30   # top tier; needs a mithril pickaxe (tier 4)
# --- ADDED: Doors wave ---
# A door is one tile with two states. CLOSED is a solid wooden door that seals a
# room (counts as enclosure for is_valid_house). When the player or an NPC steps
# within ~1.5 tiles the door manager swaps the cell to DOOR_OPEN, a NON-solid
# open doorframe you can walk straight through; it closes again once nobody is
# near. Huts use a door instead of a sealed plank wall so no mining is needed.
const DOOR_CLOSED    = 31   # solid; passable only by mining (auto-opens near actors)
const DOOR_OPEN      = 32   # non-solid open doorway frame; walk straight through
# --- ADDED: O Eco de Core-9 wave ---
# Story content + depth-themed décor. Aetherium is the narrative mineral: a raw
# cyan ore found broadly underground, and a rarer brighter PURE form only in the
# Abismo Senciente. DATA_TERMINAL is a minable recovered data chip (quest item).
# SILICON_STONE / FLESH_STONE are non-ore décor that re-skin plain stone in the
# Jardins de Silício and Abismo biome bands (placed by WorldGenerator).
const AETHERIUM_ORE      = 33   # cyan glowing ore; drops aetherium_raw
const PURE_AETHERIUM_ORE = 34   # brighter, deeper, harder ore; drops aetherium_pure
const DATA_TERMINAL      = 35   # emissive minable data chip; drops data_terminal
const SILICON_STONE      = 36   # Jardins de Silício décor stone (circuit traces)
const FLESH_STONE        = 37   # Abismo Senciente décor stone (metallic-red veins)
const GLOW_CRYSTAL       = 38   # non-solid glowing Aetherium crystal cluster (cave décor)
# --- ADDED: structures wave --- salvageable wreck-hull plating (Wrecked Ship structure)
const METAL_HULL         = 39   # riveted metal plate; the crashed-ship hull
# --- ADDED: structures wave (mine rails) ---
const RAIL               = 40   # non-solid mine-cart track laid on a floor (décor)
const MINECART           = 41   # non-solid ore-cart prop; salvages to scrap ore
# --- ADDED: movement-feel wave --- walk-through tree trunk (Terraria-style: you
# pass freely through trees and chop them, instead of bonking into a solid pole).
const TREE_TRUNK         = 42   # non-solid trunk; chops for wood like WOOD
# --- ADDED: village-polish wave --- warm lit window pane for huts (solid wall +
# emissive glow so cottages read as cosy lived-in homes, not dark plank crates).
const WINDOW             = 43   # solid, glows warm; counts as a wall for housing
# Terracotta roof shingle — a distinct warm-red roof material so cottage roofs read
# as roofs (unified colour) instead of more brown plank blending into the walls.
const ROOF               = 44   # solid décor shingle for hut roofs
# --- ADDED: fossils wave --- petrified bone of an ancient Core-9 creature, found
# embedded in mid-depth rock (the fossil dig-site structure). Mines to bone_fragment.
const FOSSIL             = 45   # pale petrified bone in dark matrix; sturdy
# --- ADDED: surface biomes wave --- snow surface/subsurface for the Tundra biome.
const SNOW               = 46   # soft white snow; the Tundra surface + a few rows below
# --- ADDED: surface biomes wave (Zona Corrompida) --- a Core-9 surface-infection biome.
# CORRUPT_GRASS is the diseased violet topsoil; CORRUPT_LEAVES is the dark canopy of the
# twisted infected trees. The subsurface reuses FLESH_STONE so the surface scar reads as
# the same flesh-corruption that pervades the deep Abismo.
const CORRUPT_GRASS      = 47   # diseased violet topsoil of the corruption scar
const CORRUPT_LEAVES     = 48   # dark violet canopy of twisted corrupted trees
# --- ADDED: surface biomes wave (Selva) --- lush jungle topsoil; denser/taller trees.
const JUNGLE_GRASS       = 49   # deep saturated jungle topsoil
# --- ADDED: Terraria-style trees --- a planted sapling that grows into a full tree over
# time (placed from an acorn onto a grass-type top; ChunkManager runs the growth tick).
const SAPLING            = 50   # non-solid young sprout; matures into a tree
# --- ADDED: foraging wave --- a forageable surface berry bush. Non-solid décor that
# sits on grass; mined instantly by hand and drops an edible "berry" (renewable-feeling
# surface food source). Placed sparsely by WorldGenerator in temperate biomes.
const BERRY_BUSH         = 51   # non-solid leafy bush with red berries; drops "berry"
# --- ADDED: surface flora wave --- common, purely-decorative ground cover that makes the
# surface feel alive: tufts of tall grass and clusters of wildflowers on temperate grass.
# Non-solid, instantly cleared, drops nothing (ambience, not a resource).
const TALL_GRASS         = 52   # non-solid grass tuft
const FLOWER             = 53   # non-solid mixed-colour wildflower cluster
# --- ADDED: farming wave --- a plantable crop. Plant a "semente" (places CROP_SEEDLING on
# soil); it matures into CROP_RIPE over time (ChunkManager._tick_crops) and is harvested
# (mined) for "tuberculo" food. Renewable surface activity; seeds come from wildflowers.
const CROP_SEEDLING      = 54   # young planted crop (drops the seed back if cleared)
const CROP_RIPE          = 55   # mature crop, harvest for food
# --- ADDED: beehive wave --- a wild beehive hanging under forest/jungle canopies; mine it
# for "honey" (food). Non-solid décor; bees buzz nearby (ambient Animal "bee").
const BEEHIVE            = 56   # non-solid hive; drops "honey"
# --- ADDED: ladder wave --- a climbable wooden ladder. Non-solid décor: you can
# climb it (Blocks.is_climbable) and a placed block may overwrite decorative
# foliage it sits on (Blocks.is_replaceable). Hand-craftable from wood.
const LADDER             = 57   # non-solid climbable wooden ladder; drops "ladder"
# --- ADDED: desert + furniture + alien-biome wave ---
# CACTUS is a solid desert plant (contact damage handled elsewhere). BED and
# RAIN_COLLECTOR are non-solid furniture/utility props. ALIEN_* are a new eerie
# teal/violet biome terrain set; ALIEN_CRYSTAL is its glowing emissive crystal.
const CACTUS             = 58   # solid desert plant; drops "cactus"
const BED                = 59   # non-solid furniture; drops "bed"
const RAIN_COLLECTOR     = 60   # non-solid barrel/basin; drops "rain_collector"
const ALIEN_GRASS        = 61   # solid alien topsoil (teal)
const ALIEN_DIRT         = 62   # solid alien subsoil (violet-grey)
const ALIEN_STONE        = 63   # solid alien stone
const ALIEN_CRYSTAL      = 64   # solid glowing alien crystal; drops "alien_crystal"

const BLOCK_SIZE := 16  # pixels per block tile

# ── Pickaxe tiers (mirror Items.PICK_TIER) ────────────────────────────────────
const TIER_STARTER := 0
const TIER_COPPER  := 1
const TIER_IRON    := 2
const TIER_GOLD    := 3
# --- ADDED: Bosses & Hardmode wave --- hardmode pickaxe tiers
const TIER_MITHRIL    := 4   # mithril pickaxe; can mine mithril + adamantite
const TIER_ADAMANTITE := 5

# ── Block definitions ─────────────────────────────────────────────────────────
const DATA: Dictionary = {
	AIR:           { "name": "Ar",            "color": Color(0,0,0,0),          "hardness": 0,  "solid": false, "light": 0, "min_tier": 0, "tool": "any",     "drop": "",             "emissive": false },
	DIRT:          { "name": "Terra",          "color": Color("#6e4a2b"),         "hardness": 3,  "solid": true,  "light": 0, "min_tier": 0, "tool": "pickaxe", "drop": "dirt",         "emissive": false },
	GRASS:         { "name": "Grama",          "color": Color("#5c8038"),         "hardness": 3,  "solid": true,  "light": 0, "min_tier": 0, "tool": "pickaxe", "drop": "dirt",         "emissive": false },
	STONE:         { "name": "Pedra",          "color": Color("#6b6f79"),         "hardness": 8,  "solid": true,  "light": 0, "min_tier": 0, "tool": "pickaxe", "drop": "stone",        "emissive": false },
	SAND:          { "name": "Areia",          "color": Color("#ccba6c"),         "hardness": 2,  "solid": true,  "light": 0, "min_tier": 0, "tool": "pickaxe", "drop": "sand",         "emissive": false },
	WOOD:          { "name": "Madeira",        "color": Color("#634425"),         "hardness": 6,  "solid": true,  "light": 0, "min_tier": 0, "tool": "axe",     "drop": "wood",         "emissive": false },
	LEAVES:        { "name": "Folhas",         "color": Color("#45702f"),         "hardness": 1,  "solid": false, "light": 0, "min_tier": 0, "tool": "axe",     "drop": "leaves",       "emissive": false },
	COPPER_ORE:    { "name": "Minério de Cobre","color": Color("#c47030"),        "hardness": 8,  "solid": true,  "light": 0, "min_tier": 0, "tool": "pickaxe", "drop": "copper_ore",   "emissive": false },
	IRON_ORE:      { "name": "Minério de Ferro","color": Color("#a07850"),        "hardness": 14, "solid": true,  "light": 0, "min_tier": 1, "tool": "pickaxe", "drop": "iron_ore",     "emissive": false },
	GOLD_ORE:      { "name": "Minério de Ouro", "color": Color("#d4a800"),        "hardness": 18, "solid": true,  "light": 0, "min_tier": 2, "tool": "pickaxe", "drop": "gold_ore",     "emissive": false },
	COAL:          { "name": "Carvão",         "color": Color("#3a3a3a"),         "hardness": 10, "solid": true,  "light": 0, "min_tier": 0, "tool": "pickaxe", "drop": "coal_ore",     "emissive": false },
	DEEPSTONE:     { "name": "Pedra Profunda", "color": Color("#383b49"),         "hardness": 12, "solid": true,  "light": 0, "min_tier": 1, "tool": "pickaxe", "drop": "stone",        "emissive": false },
	HELLSTONE:     { "name": "Pedra Infernal", "color": Color("#cc3300"),         "hardness": 22, "solid": true,  "light": 6, "min_tier": 3, "tool": "pickaxe", "drop": "hellstone",    "emissive": true  },
	BEDROCK:       { "name": "Rocha-Mãe",      "color": Color("#202020"),         "hardness": -1, "solid": true,  "light": 0, "min_tier": 0, "tool": "any",     "drop": "",             "emissive": false },
	WATER:         { "name": "Água",           "color": Color(0.2,0.4,0.9,0.55), "hardness": 0,  "solid": false, "light": 0, "min_tier": 0, "tool": "any",     "drop": "",             "emissive": false },
	TORCH_BLOCK:   { "name": "Tocha",          "color": Color("#ffaa22"),         "hardness": 1,  "solid": false, "light": 12,"min_tier": 0, "tool": "any",     "drop": "torch",        "emissive": true  },
	CHEST:         { "name": "Baú",            "color": Color("#c89040"),         "hardness": 3,  "solid": true,  "light": 0, "min_tier": 0, "tool": "axe",     "drop": "chest",        "emissive": false },
	PLANK:         { "name": "Tábua",          "color": Color("#957140"),         "hardness": 4,  "solid": true,  "light": 0, "min_tier": 0, "tool": "axe",     "drop": "plank",        "emissive": false },
	OBSIDIAN:      { "name": "Obsidiana",      "color": Color("#1a0a2e"),         "hardness": 25, "solid": true,  "light": 0, "min_tier": 3, "tool": "pickaxe", "drop": "obsidian",     "emissive": false },
	ASH:           { "name": "Cinzas",         "color": Color("#4a3a3a"),         "hardness": 5,  "solid": true,  "light": 0, "min_tier": 0, "tool": "pickaxe", "drop": "ash",          "emissive": false },
	WORKBENCH:     { "name": "Bancada",        "color": Color("#a06030"),         "hardness": 8,  "solid": true,  "light": 0, "min_tier": 0, "tool": "axe",     "drop": "workbench",    "emissive": false },
	FURNACE:       { "name": "Fornalha",       "color": Color("#666666"),         "hardness": 10, "solid": true,  "light": 4, "min_tier": 0, "tool": "pickaxe", "drop": "furnace",      "emissive": true  },
	ANVIL:         { "name": "Bigorna",        "color": Color("#444458"),         "hardness": 12, "solid": true,  "light": 0, "min_tier": 0, "tool": "pickaxe", "drop": "anvil",        "emissive": false },
	ALCHEMY_TABLE: { "name": "Mesa de Alquimia","color": Color("#9955dd"),        "hardness": 10, "solid": true,  "light": 5, "min_tier": 0, "tool": "axe",     "drop": "alchemy_table","emissive": true  },
	LAVA:          { "name": "Lava",           "color": Color("#ff5500",0.85),   "hardness": 0,  "solid": false, "light": 10,"min_tier": 0, "tool": "any",     "drop": "",             "emissive": true  },
	# --- ADDED: progression ---
	LIFE_CRYSTAL:  { "name": "Cristal de Vida","color": Color("#ff3a6a"),         "hardness": 8,  "solid": true,  "light": 8, "min_tier": 0, "tool": "pickaxe", "drop": "life_crystal", "emissive": true  },
	# --- ADDED: World & Exploration wave ---
	# Silver ore: tier between iron (14) and gold (18); needs an iron pickaxe (tier 2) to mine.
	SILVER_ORE:    { "name": "Minério de Prata","color": Color("#c4c8d0"),        "hardness": 16, "solid": true,  "light": 0, "min_tier": 2, "tool": "pickaxe", "drop": "silver_ore",   "emissive": false },
	# Pot: fragile; breaks in 1 hit. Its "drop" is handled specially (loot roll) in Player._do_mine.
	POT:           { "name": "Pote",           "color": Color("#b8884a"),         "hardness": 1,  "solid": false, "light": 0, "min_tier": 0, "tool": "any",     "drop": "",             "emissive": false },
	# --- ADDED: Combat & Classes wave ---
	# Campfire: non-solid warm light source. Emissive → Lighting auto-spawns a glow.
	# Player detects nearby campfires and refreshes a cozy-fire regen buff.
	CAMPFIRE:      { "name": "Fogueira",       "color": Color("#ff7722"),         "hardness": 3,  "solid": false, "light": 9, "min_tier": 0, "tool": "any",     "drop": "campfire",     "emissive": true  },
	# --- ADDED: Bosses & Hardmode wave ---
	# Hardmode ores (above gold). Mithril needs a gold pickaxe (tier 3); adamantite
	# needs a mithril pickaxe (tier 4). Faintly emissive so they pop in caves.
	MITHRIL_ORE:    { "name": "Minério de Mithril",    "color": Color("#3fe0c0"), "hardness": 24, "solid": true, "light": 2, "min_tier": 3, "tool": "pickaxe", "drop": "mithril_ore",    "emissive": true },
	ADAMANTITE_ORE: { "name": "Minério de Adamantita", "color": Color("#ff5a8a"), "hardness": 30, "solid": true, "light": 3, "min_tier": 4, "tool": "pickaxe", "drop": "adamantite_ore", "emissive": true },
	# --- ADDED: Doors wave ---
	# Wooden door. CLOSED is solid (seals a room); OPEN is non-solid so actors pass.
	# No drop: there is no registered "door" item, and the door's purpose is the
	# auto-open mechanic on huts, not a player-carried block. Mining one just clears
	# it (and the door manager then stops tracking that cell).
	DOOR_CLOSED:   { "name": "Porta",          "color": Color("#7a5526"),         "hardness": 4,  "solid": true,  "light": 0, "min_tier": 0, "tool": "axe",     "drop": "",             "emissive": false },
	DOOR_OPEN:     { "name": "Porta (Aberta)", "color": Color("#7a5526"),         "hardness": 4,  "solid": false, "light": 0, "min_tier": 0, "tool": "axe",     "drop": "",             "emissive": false },
	# --- ADDED: O Eco de Core-9 wave ---
	# Aetherium ores glow cyan. Raw sits between iron (14) and gold (18) hardness and
	# needs an iron pickaxe (tier 2). Pure is harder and deeper, gated to gold (tier 3).
	# Data terminal is a soft-glowing minable chip. Silicon/Flesh stone are décor
	# re-skins of plain stone (drop "stone" like deepstone), faintly themed.
	AETHERIUM_ORE:      { "name": "Minério de Aetherium",      "color": Color("#34e0e8"), "hardness": 16, "solid": true,  "light": 5, "min_tier": 2, "tool": "pickaxe", "drop": "aetherium_raw",  "emissive": true  },
	PURE_AETHERIUM_ORE: { "name": "Aetherium Puro",            "color": Color("#bdf6ff"), "hardness": 26, "solid": true,  "light": 8, "min_tier": 3, "tool": "pickaxe", "drop": "aetherium_pure", "emissive": true  },
	DATA_TERMINAL:      { "name": "Terminal de Dados",         "color": Color("#1a2e22"), "hardness": 10, "solid": true,  "light": 6, "min_tier": 1, "tool": "pickaxe", "drop": "data_terminal",  "emissive": true  },
	SILICON_STONE:      { "name": "Pedra de Silício",          "color": Color("#5a6660"), "hardness": 9,  "solid": true,  "light": 0, "min_tier": 1, "tool": "pickaxe", "drop": "stone",          "emissive": false },
	FLESH_STONE:        { "name": "Pedra de Carne",            "color": Color("#5a2a30"), "hardness": 12, "solid": true,  "light": 0, "min_tier": 1, "tool": "pickaxe", "drop": "stone",          "emissive": false },
	GLOW_CRYSTAL:       { "name": "Cristal de Aetherium",      "color": Color("#3fe8ff"), "hardness": 6,  "solid": false, "light": 9, "min_tier": 0, "tool": "pickaxe", "drop": "aetherium_raw",  "emissive": true  },
	# --- ADDED: structures wave --- wreck-hull plating; salvages to scrap (iron_ore).
	# min_tier 0 so the STARTER pickaxe can salvage the crashed-ship hull (the ship is an
	# early surface structure; gating it to an iron pickaxe locked players out of it).
	METAL_HULL:         { "name": "Casco Metálico",           "color": Color("#7a828c"), "hardness": 16, "solid": true,  "light": 0, "min_tier": 0, "tool": "pickaxe", "drop": "iron_ore",       "emissive": false },
	# --- ADDED: structures wave (mine rails) --- non-solid track + salvageable ore cart.
	RAIL:               { "name": "Trilho",                   "color": Color("#6a6a72"), "hardness": 3,  "solid": false, "light": 0, "min_tier": 0, "tool": "pickaxe", "drop": "",               "emissive": false },
	MINECART:           { "name": "Vagão de Minério",         "color": Color("#5a5a64"), "hardness": 4,  "solid": false, "light": 0, "min_tier": 0, "tool": "pickaxe", "drop": "iron_ore",       "emissive": false },
	# --- ADDED: movement-feel wave --- non-solid so you walk through forests freely.
	TREE_TRUNK:         { "name": "Tronco",                   "color": Color("#634425"), "hardness": 6,  "solid": false, "light": 0, "min_tier": 0, "tool": "axe",     "drop": "wood",           "emissive": false },
	# --- ADDED: village-polish wave --- lit window; solid wall that glows warm.
	WINDOW:             { "name": "Janela",                   "color": Color("#ffd98a"), "hardness": 4,  "solid": true,  "light": 4, "min_tier": 0, "tool": "axe",     "drop": "",               "emissive": true  },
	# --- ADDED: village-polish wave --- terracotta roof shingle.
	ROOF:               { "name": "Telhado",                  "color": Color("#b0492b"), "hardness": 4,  "solid": true,  "light": 0, "min_tier": 0, "tool": "axe",     "drop": "",               "emissive": false },
	# --- ADDED: fossils wave --- sturdy petrified bone; sits between stone (8) and iron
	# ore (14) in hardness, gated to a copper pickaxe (tier 1). Drops bone_fragment.
	FOSSIL:             { "name": "Fóssil",                   "color": Color("#d8cba0"), "hardness": 13, "solid": true,  "light": 0, "min_tier": 1, "tool": "pickaxe", "drop": "bone_fragment",  "emissive": false },
	# --- ADDED: surface biomes wave --- soft snow (Tundra). Stable (NOT a falling block).
	SNOW:               { "name": "Neve",                     "color": Color("#e9f1fb"), "hardness": 2,  "solid": true,  "light": 0, "min_tier": 0, "tool": "pickaxe", "drop": "snow",           "emissive": false },
	# --- ADDED: surface biomes wave (Zona Corrompida) ---
	CORRUPT_GRASS:      { "name": "Solo Corrompido",          "color": Color("#5e3a73"), "hardness": 3,  "solid": true,  "light": 0, "min_tier": 0, "tool": "pickaxe", "drop": "dirt",           "emissive": false },
	CORRUPT_LEAVES:     { "name": "Folhagem Corrompida",      "color": Color("#3a2150"), "hardness": 1,  "solid": false, "light": 0, "min_tier": 0, "tool": "axe",     "drop": "leaves",         "emissive": false },
	# --- ADDED: surface biomes wave (Selva) ---
	JUNGLE_GRASS:       { "name": "Grama da Selva",           "color": Color("#3f7a2a"), "hardness": 3,  "solid": true,  "light": 0, "min_tier": 0, "tool": "pickaxe", "drop": "dirt",           "emissive": false },
	# --- ADDED: Terraria-style trees ---
	SAPLING:            { "name": "Muda",                     "color": Color("#5fae3c"), "hardness": 1,  "solid": false, "light": 0, "min_tier": 0, "tool": "axe",     "drop": "acorn",          "emissive": false },
	# --- ADDED: foraging wave --- forageable berry bush. Non-solid décor, hardness 0 so
	# it pops instantly by hand (any tool); drops one edible "berry". Green foliage tint
	# with red fruit drawn on top in ChunkManager._make_block_image.
	BERRY_BUSH:         { "name": "Arbusto de Frutas",        "color": Color("#3f7a32"), "hardness": 0,  "solid": false, "light": 0, "min_tier": 0, "tool": "any",     "drop": "berry",          "emissive": false },
	# --- ADDED: surface flora wave --- purely-decorative ground cover (no drop), hardness 0
	# so it clears instantly and never blocks movement. Art drawn in ChunkManager.
	TALL_GRASS:         { "name": "Capim Alto",              "color": Color("#4f9438"), "hardness": 0,  "solid": false, "light": 0, "min_tier": 0, "tool": "any",     "drop": "",               "emissive": false },
	# Wildflowers drop a seed when cleared — the renewable bootstrap for farming.
	FLOWER:             { "name": "Flores Silvestres",       "color": Color("#5fae3c"), "hardness": 0,  "solid": false, "light": 0, "min_tier": 0, "tool": "any",     "drop": "semente",        "emissive": false },
	# --- ADDED: farming wave --- crop stages. Non-solid, hardness 0 (clear/harvest instantly).
	CROP_SEEDLING:      { "name": "Muda de Cultivo",         "color": Color("#6fae4a"), "hardness": 0,  "solid": false, "light": 0, "min_tier": 0, "tool": "any",     "drop": "semente",        "emissive": false },
	CROP_RIPE:          { "name": "Cultivo Maduro",          "color": Color("#8fbf4a"), "hardness": 0,  "solid": false, "light": 0, "min_tier": 0, "tool": "any",     "drop": "tuberculo",      "emissive": false },
	# --- ADDED: beehive wave --- wild hive; hardness 1 so it takes a couple hits, drops honey.
	BEEHIVE:            { "name": "Colmeia",                 "color": Color("#d2a23a"), "hardness": 1,  "solid": false, "light": 0, "min_tier": 0, "tool": "any",     "drop": "honey",          "emissive": false },
	# --- ADDED: ladder wave --- non-solid climbable wooden ladder; pops fast (hardness 1), drops itself.
	LADDER:             { "name": "Escada",                  "color": Color("#9a6a32"), "hardness": 1,  "solid": false, "light": 0, "min_tier": 0, "tool": "any",     "drop": "ladder",         "emissive": false },
	# --- ADDED: desert + furniture + alien-biome wave ---
	# Cactus: solid desert plant; contact damage is handled by the Player/Survival
	# agents — this entry is just the block. Mines fast (hardness 1) with any tool.
	CACTUS:             { "name": "Cacto",                   "color": Color("#4f8a3a"), "hardness": 1,  "solid": true,  "light": 0, "min_tier": 0, "tool": "any",     "drop": "cactus",         "emissive": false },
	# Bed: non-solid furniture (sets spawn / sleep — handled elsewhere); drops itself.
	BED:                { "name": "Cama",                    "color": Color("#b04a4a"), "hardness": 1,  "solid": false, "light": 0, "min_tier": 0, "tool": "any",     "drop": "bed",            "emissive": false },
	# Rain collector: non-solid barrel/basin that gathers water (logic handled elsewhere).
	RAIN_COLLECTOR:     { "name": "Coletor de Chuva",        "color": Color("#7a6a4a"), "hardness": 1,  "solid": false, "light": 0, "min_tier": 0, "tool": "any",     "drop": "rain_collector", "emissive": false },
	# Alien biome terrain (eerie teal/violet). Grass/dirt mine like their normal
	# counterparts (hardness 3); alien stone matches stone (8) and needs no tier,
	# but ALIEN_STONE is gated to a copper pickaxe (min_tier 1) like deepstone décor.
	ALIEN_GRASS:        { "name": "Grama Alienígena",        "color": Color("#2fae9a"), "hardness": 3,  "solid": true,  "light": 0, "min_tier": 0, "tool": "pickaxe", "drop": "alien_grass",    "emissive": false },
	ALIEN_DIRT:         { "name": "Terra Alienígena",        "color": Color("#4a3a6a"), "hardness": 3,  "solid": true,  "light": 0, "min_tier": 0, "tool": "pickaxe", "drop": "alien_dirt",     "emissive": false },
	ALIEN_STONE:        { "name": "Pedra Alienígena",        "color": Color("#3a4a6e"), "hardness": 8,  "solid": true,  "light": 0, "min_tier": 1, "tool": "pickaxe", "drop": "alien_stone",    "emissive": false },
	# Alien crystal: solid, glowing. Sits like a soft cave light (light 10); needs a
	# copper pickaxe (min_tier 1) and drops alien_crystal.
	ALIEN_CRYSTAL:      { "name": "Cristal Alienígena",      "color": Color("#7fffd8"), "hardness": 2,  "solid": true,  "light": 10,"min_tier": 1, "tool": "pickaxe", "drop": "alien_crystal",  "emissive": true  },
}

# Blocks that don't block light
const TRANSPARENT := [AIR, WATER, LEAVES, CORRUPT_LEAVES, TORCH_BLOCK, LAVA, POT, CAMPFIRE, DOOR_OPEN, GLOW_CRYSTAL, RAIL, MINECART, TREE_TRUNK, SAPLING, BERRY_BUSH, TALL_GRASS, FLOWER, CROP_SEEDLING, CROP_RIPE, BEEHIVE, LADDER, BED, RAIN_COLLECTOR]


func _field(id: int, key: String, fallback):
	if DATA.has(id):
		return DATA[id].get(key, fallback)
	return fallback


func block_name(id: int) -> String:      return _field(id, "name", "Unknown")
func get_color(id: int) -> Color:         return _field(id, "color", Color.MAGENTA)
func get_hardness(id: int) -> int:        return _field(id, "hardness", 1)
func is_solid(id: int) -> bool:           return _field(id, "solid", false)
func get_light_emission(id: int) -> int:  return _field(id, "light", 0)
func get_min_tier(id: int) -> int:        return _field(id, "min_tier", 0)
func get_tool(id: int) -> String:         return _field(id, "tool", "any")
func get_drop(id: int) -> String:         return _field(id, "drop", "")
func is_emissive(id: int) -> bool:        return _field(id, "emissive", false)

# --- ADDED: ladder wave ---
## True for tiles the player can climb (ladders). Movement code uses this to let
## the player ascend/descend instead of treating the tile as ground.
func is_climbable(id: int) -> bool:       return id == LADDER

## True for purely-decorative foliage that a placed block may overwrite (so you
## can drop a block onto tall grass / wildflowers without clearing them first).
func is_replaceable(id: int) -> bool:     return id == TALL_GRASS or id == FLOWER


func is_breakable(id: int) -> bool:
	return get_hardness(id) > 0

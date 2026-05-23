## Items.gd — Autoload singleton
## Single source of truth for every item: tools, weapons, blocks, consumables,
## materials, armor, accessories, mounts, potions — plus crafting recipes and
## a procedural icon generator (cached Texture2D per item).
extends Node

# ── Item types ────────────────────────────────────────────────────────────────
const TYPE_TOOL       := "tool"
const TYPE_WEAPON     := "weapon"
const TYPE_BLOCK      := "block"
const TYPE_CONSUMABLE := "consumable"
const TYPE_SPECIAL    := "special"
const TYPE_LIGHT      := "light"
const TYPE_MATERIAL   := "material"

# ── Pickaxe tiers ─────────────────────────────────────────────────────────────
const PICK_STARTER := 0
const PICK_COPPER  := 1
const PICK_IRON    := 2
const PICK_GOLD    := 3

# ── Item registry ─────────────────────────────────────────────────────────────
# Common fields: id, name, type, stack, color, bg.
# Optional: mine_speed, damage, pick_tier, tool_kind, block_id, heal, slot,
#           defense, mine_bonus, move_bonus, maxhp_bonus, buff_id, mount_type, lore.
var ITEMS: Dictionary = {}

# ── Crafting recipes ──────────────────────────────────────────────────────────
# id → { station, materials:{item:qty}, yield }   station "" = hand crafting
var RECIPES: Dictionary = {}

# ── Enemy drop tables ─────────────────────────────────────────────────────────
# enemy kind → Array of { id, min, max, chance }
var DROP_TABLES: Dictionary = {}

var _icon_cache: Dictionary = {}


func _ready() -> void:
	_build_items()
	_build_recipes()
	_build_drops()


# ── Drop rolling ──────────────────────────────────────────────────────────────

func _build_drops() -> void:
	DROP_TABLES = {
		"slime":  [ {"id": "coin", "min": 1, "max": 3, "chance": 1.0},
					{"id": "health_potion", "min": 1, "max": 1, "chance": 0.04} ],
		"zombie": [ {"id": "coin", "min": 2, "max": 5, "chance": 1.0},
					{"id": "health_potion", "min": 1, "max": 1, "chance": 0.06} ],
		"bat":    [ {"id": "coin", "min": 1, "max": 2, "chance": 1.0},
					{"id": "crystal_fragment", "min": 1, "max": 1, "chance": 0.30} ],
		"crystal_spider": [ {"id": "coin", "min": 3, "max": 5, "chance": 1.0},
						{"id": "crystal_fragment", "min": 1, "max": 2, "chance": 0.50} ],
		"cyber_infiltrator": [ {"id": "coin", "min": 4, "max": 7, "chance": 1.0},
						{"id": "wire", "min": 1, "max": 2, "chance": 0.40},
						{"id": "iron_ore", "min": 1, "max": 2, "chance": 0.20} ],
		"caster": [ {"id": "coin", "min": 4, "max": 8, "chance": 1.0},
						{"id": "crystal_fragment", "min": 1, "max": 2, "chance": 0.45},
						{"id": "wire", "min": 1, "max": 2, "chance": 0.30} ],
		"fire_demon": [ {"id": "coin", "min": 6, "max": 10, "chance": 1.0},
						{"id": "hellstone", "min": 1, "max": 2, "chance": 0.30},
						{"id": "ash", "min": 1, "max": 3, "chance": 0.50} ],
		"scrap_sentinel": [ {"id": "coin", "min": 10, "max": 15, "chance": 1.0},
						{"id": "advanced_iron", "min": 1, "max": 2, "chance": 0.30},
						{"id": "iron_ore", "min": 2, "max": 4, "chance": 0.50} ],
		# Bosses
		"probe": [ {"id": "coin", "min": 25, "max": 35, "chance": 1.0},
				   {"id": "advanced_iron", "min": 10, "max": 15, "chance": 1.0},
				   {"id": "lore_tablet", "min": 1, "max": 2, "chance": 1.0} ],
		"golem": [ {"id": "coin", "min": 45, "max": 60, "chance": 1.0},
				   {"id": "brass_fragment", "min": 15, "max": 25, "chance": 1.0},
				   {"id": "gold_ore", "min": 20, "max": 30, "chance": 1.0},
				   {"id": "lore_tablet", "min": 2, "max": 3, "chance": 1.0} ],
		"eye": [ {"id": "coin", "min": 90, "max": 120, "chance": 1.0},
				 {"id": "light_artifact", "min": 1, "max": 1, "chance": 1.0} ],
	}


## Rolls a kind's drop table → Array of [item_id, count].
func roll_drops(kind: String) -> Array:
	var out := []
	var table: Array = DROP_TABLES.get(kind, [])
	for entry in table:
		if randf() <= float(entry["chance"]):
			out.append([entry["id"], randi_range(int(entry["min"]), int(entry["max"]))])
	return out


# ── Public API ────────────────────────────────────────────────────────────────

func get_item(id: String) -> Dictionary:
	return ITEMS.get(id, {})


func item_name(id: String) -> String:
	return ITEMS.get(id, {}).get("name", id)


func stack_size(id: String) -> int:
	return ITEMS.get(id, {}).get("stack", 99)


# --- ADDED: gamefeel ---
# ── Rarity tiers ──────────────────────────────────────────────────────────────
# Terraria-style rarity ladder. Derived from existing item data (no per-item
# edits): tools/weapons scale with pick_tier or damage, potions are blue,
# boss/lore/special items are orange/pink, blocks are gray/white, etc.
const RARITY_GRAY        := -1   # junk / coins
const RARITY_WHITE       := 0    # common blocks, starter gear
const RARITY_BLUE        := 1    # potions, low-tier gear
const RARITY_GREEN       := 2    # copper tier, accessories
const RARITY_ORANGE      := 3    # iron tier, summon items
const RARITY_LIGHT_RED   := 4    # gold tier
const RARITY_PINK        := 5    # special mounts, advanced materials
const RARITY_LIGHT_PURPLE:= 6    # lore / progression specials
const RARITY_LIME        := 7    # high-end (plasma / energy)
const RARITY_YELLOW       := 8   # boss artifacts
const RARITY_CYAN         := 9   # top-tier / endgame

const RARITY_COLORS := {
	RARITY_GRAY:         Color("#828282"),
	RARITY_WHITE:        Color("#ffffff"),
	RARITY_BLUE:         Color("#9696ff"),
	RARITY_GREEN:        Color("#96ff96"),
	RARITY_ORANGE:       Color("#ffb432"),
	RARITY_LIGHT_RED:    Color("#ff6464"),
	RARITY_PINK:         Color("#ff96ff"),
	RARITY_LIGHT_PURPLE: Color("#d2a0ff"),
	RARITY_LIME:         Color("#82ff32"),
	RARITY_YELLOW:       Color("#ffff32"),
	RARITY_CYAN:         Color("#3cd7ff"),
}


## Derives a rarity tier (int) for an item from its existing data fields.
func get_rarity(id: String) -> int:
	var d: Dictionary = ITEMS.get(id, {})
	if d.is_empty():
		return RARITY_WHITE
	var type: String = d.get("type", "")

	# Junk / currency
	if id == "coin":
		return RARITY_GRAY

	# Tools (pickaxes/axes/grapple) scale with pick tier
	if type == TYPE_TOOL:
		match int(d.get("pick_tier", 0)):
			PICK_STARTER: return RARITY_WHITE
			PICK_COPPER:  return RARITY_GREEN
			PICK_IRON:    return RARITY_ORANGE
			PICK_GOLD:    return RARITY_LIGHT_RED
		return RARITY_WHITE

	# Weapons scale with damage bands
	if type == TYPE_WEAPON:
		var dmg := int(d.get("damage", 0))
		if dmg >= 50: return RARITY_LIME       # plasma / energy staff
		if dmg >= 40: return RARITY_LIGHT_RED  # gold tier
		if dmg >= 28: return RARITY_ORANGE     # iron tier
		if dmg >= 20: return RARITY_GREEN      # copper tier
		return RARITY_WHITE                    # stone / starter

	# Potions / consumables → blue
	if type == TYPE_CONSUMABLE:
		return RARITY_BLUE

	# Blocks & light → white (placeable common); workstations a touch rarer
	if type == TYPE_BLOCK or type == TYPE_LIGHT:
		if d.has("station"):
			return RARITY_GREEN
		return RARITY_WHITE

	# Materials → green by default, brighter for advanced ones
	if type == TYPE_MATERIAL:
		match id:
			"advanced_iron", "brass_fragment": return RARITY_PINK
			"wire": return RARITY_GREEN
		return RARITY_WHITE

	# Specials: lore items, mounts, armor, accessories, boss artifacts
	if type == TYPE_SPECIAL:
		if id == "light_artifact":
			return RARITY_CYAN
		if d.has("lore"):
			return RARITY_LIGHT_PURPLE     # lore / progression
		if d.has("mount_type"):
			return RARITY_PINK             # mounts
		if d.get("slot", "") == "accessory":
			return RARITY_LIME             # accessories pop
		if d.has("slot"):                  # armor → tier by defense
			var defense := int(d.get("defense", 0))
			if defense >= 6: return RARITY_LIGHT_RED
			if defense >= 4: return RARITY_ORANGE
			return RARITY_GREEN
		if id == "grappling_hook":
			return RARITY_BLUE
		return RARITY_ORANGE               # generic special (summons etc.)

	return RARITY_WHITE


## Name-text color for an item's rarity tier.
func rarity_color(id: String) -> Color:
	return RARITY_COLORS.get(get_rarity(id), Color.WHITE)


func is_block(id: String) -> bool:
	return ITEMS.get(id, {}).get("type", "") == TYPE_BLOCK \
		or ITEMS.get(id, {}).get("type", "") == TYPE_LIGHT


func block_id_of(id: String) -> int:
	return ITEMS.get(id, {}).get("block_id", -1)


## Can a held tool (item id) mine the given block id (tier gate)?
func can_mine_tier(tool_id: String, block_id: int) -> bool:
	var required := Blocks.get_min_tier(block_id)
	if required <= 0:
		return true
	var tier := int(ITEMS.get(tool_id, {}).get("pick_tier", 0))
	return tier >= required


## Returns a cached 16×16 icon texture for an item.
func get_icon(id: String) -> Texture2D:
	if _icon_cache.has(id):
		return _icon_cache[id]
	var tex := _make_icon(id)
	_icon_cache[id] = tex
	return tex


# ── Icon generation (32×32, real silhouettes) ─────────────────────────────────

const ICON_S := 32
const HANDLE := Color("#5a3a1a")
const HANDLE_LT := Color("#7a5226")

func _make_icon(id: String) -> Texture2D:
	var def: Dictionary = ITEMS.get(id, {})
	var col : Color = def.get("color", Color.MAGENTA)
	var bg  : Color = def.get("bg", Color(0.1, 0.1, 0.1))
	var lite : Color = col.lightened(0.4)
	var type : String = def.get("type", TYPE_MATERIAL)
	var kind : String = def.get("tool_kind", "")

	var img := Image.create(ICON_S, ICON_S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	if type == TYPE_WEAPON and def.get("ranged", false):
		_draw_staff(img, col, bg, lite)
	elif type == TYPE_WEAPON:
		_draw_sword(img, col, bg, lite)
	elif kind == "pickaxe":
		_draw_pickaxe(img, col, bg, lite)
	elif kind == "axe":
		_draw_axe(img, col, bg, lite)
	elif kind == "grapple":   # --- ADDED: gamefeel ---
		_draw_grapple(img, col, bg, lite)
	elif type == TYPE_BLOCK or type == TYPE_LIGHT:
		_draw_cube(img, col, bg, lite)
	elif type == TYPE_CONSUMABLE:
		_draw_potion(img, col, bg, lite)
	elif id == "coin":
		_draw_coin(img, col, bg, lite)
	else:
		_draw_gem(img, col, bg, lite)

	_outline(img)
	return ImageTexture.create_from_image(img)


# ── Raster helpers ─────────────────────────────────────────────────────────────

func _setp(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < ICON_S and y < ICON_S:
		img.set_pixel(x, y, c)

func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in range(h):
		for i in range(w):
			_setp(img, x + i, y + j, c)

func _tline(img: Image, x0: int, y0: int, x1: int, y1: int, th: int, c: Color) -> void:
	var steps := maxi(absi(x1 - x0), absi(y1 - y0))
	if steps == 0: steps = 1
	for i in range(steps + 1):
		var t := float(i) / steps
		_rect(img, int(round(lerpf(x0, x1, t))) - th / 2, int(round(lerpf(y0, y1, t))) - th / 2, th, th, c)

func _disc(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(cy - r, cy + r + 1):
		for x in range(cx - r, cx + r + 1):
			if (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r:
				_setp(img, x, y, c)

func _outline(img: Image) -> void:
	var marks := []
	for y in range(ICON_S):
		for x in range(ICON_S):
			if img.get_pixel(x, y).a < 0.5:
				for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
					var nx: int = x + d[0]
					var ny: int = y + d[1]
					if nx >= 0 and ny >= 0 and nx < ICON_S and ny < ICON_S and img.get_pixel(nx, ny).a > 0.5:
						marks.append(Vector2i(x, y))
						break
	for m in marks:
		img.set_pixel(m.x, m.y, Color(0, 0, 0, 0.92))


# ── Item shapes ────────────────────────────────────────────────────────────────

func _draw_pickaxe(img: Image, col: Color, bg: Color, lite: Color) -> void:
	_tline(img, 12, 28, 20, 9, 3, HANDLE)        # handle
	_tline(img, 13, 26, 19, 11, 1, HANDLE_LT)    # handle highlight
	_tline(img, 5, 14, 19, 8, 3, col)            # pick head left
	_tline(img, 19, 8, 27, 15, 3, col)           # pick head right
	_tline(img, 6, 13, 18, 8, 1, lite)

func _draw_axe(img: Image, col: Color, bg: Color, lite: Color) -> void:
	_tline(img, 14, 29, 18, 7, 3, HANDLE)        # handle
	_tline(img, 15, 27, 17, 9, 1, HANDLE_LT)
	# blade wedge on the right of the head
	for y in range(7, 21):
		var spread := 9 - absi(y - 13)
		if spread > 0:
			_rect(img, 18, y, spread + 4, 1, col)
	_tline(img, 19, 9, 24, 13, 1, lite)          # blade shine

func _draw_sword(img: Image, col: Color, bg: Color, lite: Color) -> void:
	# Blade (tip at top, widening down)
	for y in range(4, 23):
		var hw := clampi((y - 4) / 4 + 1, 1, 3)
		_rect(img, 16 - hw, y, hw * 2, 1, col)
		_setp(img, 16, y, lite)                  # fuller / shine
	_rect(img, 9, 23, 14, 2, bg)                 # crossguard
	_rect(img, 14, 25, 4, 5, HANDLE)             # grip
	_disc(img, 16, 31, 2, bg)                    # pommel

func _draw_staff(img: Image, col: Color, bg: Color, lite: Color) -> void:
	_tline(img, 8, 26, 21, 9, 3, HANDLE)         # wooden shaft
	_tline(img, 8, 26, 21, 9, 1, HANDLE_LT)      # shaft highlight
	_disc(img, 23, 7, 5, bg)                     # orb halo
	_disc(img, 23, 7, 4, col)                    # glowing orb
	_disc(img, 22, 6, 2, lite)                   # orb shine

func _draw_cube(img: Image, col: Color, bg: Color, lite: Color) -> void:
	_rect(img, 6, 9, 21, 18, col)                # front face
	_rect(img, 6, 9, 21, 4, lite)                # top light band
	_rect(img, 6, 23, 21, 4, bg)                 # bottom shadow
	_rect(img, 23, 9, 4, 18, bg.lerp(col, 0.5))  # right side

func _draw_potion(img: Image, col: Color, bg: Color, lite: Color) -> void:
	_disc(img, 16, 21, 9, col)                   # liquid bulb
	_disc(img, 13, 19, 3, lite)                  # shine
	_rect(img, 13, 7, 6, 9, Color(0.8, 0.85, 0.9, 0.5))  # glass neck
	_rect(img, 13, 5, 6, 3, HANDLE)              # cork

func _draw_coin(img: Image, col: Color, bg: Color, lite: Color) -> void:
	_disc(img, 16, 16, 10, bg)
	_disc(img, 16, 16, 8, col)
	_disc(img, 13, 13, 3, lite)                  # shine

func _draw_grapple(img: Image, col: Color, bg: Color, lite: Color) -> void:   # --- ADDED: gamefeel ---
	_tline(img, 16, 30, 16, 13, 1, HANDLE)       # rope/chain trailing down
	_tline(img, 16, 13, 16, 9, 3, col)           # hook shaft
	# Three curved claws fanning out from the head
	_tline(img, 16, 11, 9, 6, 2, col)            # left claw
	_tline(img, 9, 6, 8, 11, 2, col)             # left claw tip
	_tline(img, 16, 11, 23, 6, 2, col)           # right claw
	_tline(img, 23, 6, 24, 11, 2, col)           # right claw tip
	_tline(img, 16, 9, 16, 3, 2, col)            # center claw
	_disc(img, 16, 13, 2, lite)                  # ring shine

func _draw_gem(img: Image, col: Color, bg: Color, lite: Color) -> void:
	for y in range(ICON_S):
		for x in range(ICON_S):
			var d := absi(x - 16) + absi(y - 16)
			if d <= 10:
				_setp(img, x, y, col if d > 4 else lite)
	_tline(img, 16, 6, 10, 16, 1, lite)          # facet edges


# ── Registry data ─────────────────────────────────────────────────────────────

func _add(d: Dictionary) -> void:
	ITEMS[d["id"]] = d


func _build_items() -> void:
	# ---- Pickaxes / Axes ----
	_add({ "id": "pickaxe",        "name": "Picareta Inicial", "type": TYPE_TOOL, "stack": 1, "mine_speed": 1.0, "damage": 5,  "pick_tier": PICK_STARTER, "tool_kind": "pickaxe", "color": Color("#8899aa"), "bg": Color("#556677") })
	_add({ "id": "axe",            "name": "Machado Inicial",  "type": TYPE_TOOL, "stack": 1, "mine_speed": 1.0, "damage": 6,  "pick_tier": PICK_STARTER, "tool_kind": "axe",     "color": Color("#9aaa88"), "bg": Color("#556644") })
	_add({ "id": "copper_axe",     "name": "Machado de Cobre", "type": TYPE_TOOL, "stack": 1, "mine_speed": 1.6, "damage": 9,  "pick_tier": PICK_COPPER,  "tool_kind": "axe",     "color": Color("#c47030"), "bg": Color("#8a4a20") })
	_add({ "id": "iron_axe",       "name": "Machado de Ferro", "type": TYPE_TOOL, "stack": 1, "mine_speed": 2.2, "damage": 13, "pick_tier": PICK_IRON,    "tool_kind": "axe",     "color": Color("#a07850"), "bg": Color("#705030") })
	_add({ "id": "copper_pickaxe", "name": "Picareta de Cobre","type": TYPE_TOOL, "stack": 1, "mine_speed": 1.6, "damage": 8,  "pick_tier": PICK_COPPER,  "tool_kind": "pickaxe", "color": Color("#c47030"), "bg": Color("#8a4a20") })
	_add({ "id": "iron_pickaxe",   "name": "Picareta de Ferro","type": TYPE_TOOL, "stack": 1, "mine_speed": 2.2, "damage": 12, "pick_tier": PICK_IRON,    "tool_kind": "pickaxe", "color": Color("#a07850"), "bg": Color("#705030") })
	_add({ "id": "gold_pickaxe",   "name": "Picareta de Ouro", "type": TYPE_TOOL, "stack": 1, "mine_speed": 3.0, "damage": 15, "pick_tier": PICK_GOLD,    "tool_kind": "pickaxe", "color": Color("#d4a800"), "bg": Color("#a08000") })

	# ---- Swords ----
	_add({ "id": "sword",        "name": "Espada de Pedra",  "type": TYPE_WEAPON, "stack": 1, "damage": 15, "knockback": 6,  "attack_speed": 0.40, "color": Color("#888888"), "bg": Color("#445566") })
	_add({ "id": "copper_sword", "name": "Espada de Cobre",  "type": TYPE_WEAPON, "stack": 1, "damage": 22, "knockback": 7,  "attack_speed": 0.35, "color": Color("#c47030"), "bg": Color("#8a4a20") })
	_add({ "id": "iron_sword",   "name": "Espada de Ferro",  "type": TYPE_WEAPON, "stack": 1, "damage": 32, "knockback": 8,  "attack_speed": 0.30, "color": Color("#a0a0a0"), "bg": Color("#606060") })
	_add({ "id": "gold_sword",   "name": "Espada de Ouro",   "type": TYPE_WEAPON, "stack": 1, "damage": 42, "knockback": 9,  "attack_speed": 0.28, "color": Color("#d4a800"), "bg": Color("#a08000") })
	_add({ "id": "plasma_sword", "name": "Espada de Plasma", "type": TYPE_WEAPON, "stack": 1, "damage": 55, "knockback": 12, "attack_speed": 0.22, "color": Color("#44ddff"), "bg": Color("#2288aa") })

	# ---- Ranged weapons (ammo-less energy shots) ----
	_add({ "id": "bow",          "name": "Arco de Caça",      "type": TYPE_WEAPON, "stack": 1, "damage": 16, "attack_speed": 0.45, "ranged": true, "proj_speed": 360.0, "proj_color": Color(0.85, 0.95, 1.0), "color": Color("#b07a3a"), "bg": Color("#7a4f20") })
	_add({ "id": "energy_staff", "name": "Cajado de Energia", "type": TYPE_WEAPON, "stack": 1, "damage": 30, "attack_speed": 0.40, "ranged": true, "proj_speed": 440.0, "proj_color": Color(0.4, 1.0, 1.0),   "color": Color("#44ddff"), "bg": Color("#2288aa") })

	# ---- Blocks ----
	_add({ "id": "dirt",       "name": "Terra",     "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.DIRT,       "color": Color("#7a5230"), "bg": Color("#5a3a20") })
	_add({ "id": "grass",      "name": "Grama",     "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.GRASS,      "color": Color("#4a8f2a"), "bg": Color("#3a6f1a") })
	_add({ "id": "stone",      "name": "Pedra",     "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.STONE,      "color": Color("#6e6e6e"), "bg": Color("#4e4e4e") })
	_add({ "id": "sand",       "name": "Areia",     "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.SAND,       "color": Color("#c8b560"), "bg": Color("#a89540") })
	_add({ "id": "coal_ore",   "name": "Carvão",    "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.COAL,       "color": Color("#3a3a3a"), "bg": Color("#1a1a1a") })
	_add({ "id": "copper_ore", "name": "Cobre",     "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.COPPER_ORE, "color": Color("#c47030"), "bg": Color("#8a4a20") })
	_add({ "id": "iron_ore",   "name": "Ferro",     "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.IRON_ORE,   "color": Color("#a07850"), "bg": Color("#806040") })
	_add({ "id": "gold_ore",   "name": "Ouro",      "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.GOLD_ORE,   "color": Color("#d4a800"), "bg": Color("#b48800") })
	_add({ "id": "obsidian",   "name": "Obsidiana", "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.OBSIDIAN,   "color": Color("#1a0a2e"), "bg": Color("#0d0518") })
	_add({ "id": "ash",        "name": "Cinzas",    "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.ASH,        "color": Color("#4a3a3a"), "bg": Color("#2a1a1a") })
	_add({ "id": "hellstone",  "name": "Pedra Infernal", "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.HELLSTONE, "color": Color("#cc3300"), "bg": Color("#882200") })
	_add({ "id": "wood",       "name": "Madeira",   "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.WOOD,       "color": Color("#6e4a22"), "bg": Color("#3e2a14") })
	_add({ "id": "leaves",     "name": "Folhas",    "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.LEAVES,     "color": Color("#3a7a2a"), "bg": Color("#1e3e14") })
	_add({ "id": "plank",      "name": "Tábua",     "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.PLANK,      "color": Color("#a07840"), "bg": Color("#7a5a30") })
	_add({ "id": "chest",      "name": "Baú",       "type": TYPE_BLOCK, "stack": 50, "block_id": Blocks.CHEST,      "color": Color("#c89040"), "bg": Color("#8a6020") })

	# ---- Workstations ----
	_add({ "id": "workbench", "name": "Bancada de Trabalho", "type": TYPE_BLOCK, "stack": 50, "block_id": Blocks.WORKBENCH,     "station": "workbench", "color": Color("#a06030"), "bg": Color("#6a4020") })
	_add({ "id": "furnace",   "name": "Fornalha",            "type": TYPE_BLOCK, "stack": 50, "block_id": Blocks.FURNACE,       "station": "furnace",   "color": Color("#666666"), "bg": Color("#333333") })
	_add({ "id": "anvil",     "name": "Bigorna",             "type": TYPE_BLOCK, "stack": 50, "block_id": Blocks.ANVIL,         "station": "anvil",     "color": Color("#444458"), "bg": Color("#22222e") })
	_add({ "id": "alchemy_table", "name": "Mesa de Alquimia","type": TYPE_BLOCK, "stack": 10, "block_id": Blocks.ALCHEMY_TABLE, "station": "alchemy",   "color": Color("#9955dd"), "bg": Color("#4a2080") })

	# ---- Light ----
	_add({ "id": "torch", "name": "Tocha", "type": TYPE_LIGHT, "stack": 99, "block_id": Blocks.TORCH_BLOCK, "color": Color("#ffaa22"), "bg": Color("#cc8800") })

	# ---- Consumables ----
	_add({ "id": "health_potion", "name": "Poção de Vida", "type": TYPE_CONSUMABLE, "stack": 30, "heal": 50, "color": Color("#ff4466"), "bg": Color("#aa2244") })
	_add({ "id": "coin",          "name": "Moeda",         "type": TYPE_MATERIAL,   "stack": 999, "color": Color("#ffdd44"), "bg": Color("#aa9922") })

	# ---- Boss summon items ----
	_add({ "id": "old_battery",  "name": "Bateria Velha",      "type": TYPE_SPECIAL, "stack": 1, "color": Color("#55aa55"), "bg": Color("#337733"), "lore": "Uma célula de energia antiga. Pulsa com uma frequência familiar nas Cavernas..." })
	_add({ "id": "mech_heart",   "name": "Coração Mecânico",   "type": TYPE_SPECIAL, "stack": 1, "color": Color("#cc8844"), "bg": Color("#886622"), "lore": "O coração pulsante de uma máquina ancestral." })
	_add({ "id": "deep_invoker", "name": "Invocador Profundo", "type": TYPE_SPECIAL, "stack": 1, "color": Color("#ff2244"), "bg": Color("#aa1133"), "lore": "Um artefato proibido que sussurra no escuro." })

	# ---- Boss drops / progression materials ----
	_add({ "id": "advanced_iron",   "name": "Ferro Avançado",      "type": TYPE_MATERIAL, "stack": 30, "color": Color("#b0c0d0"), "bg": Color("#708090") })
	_add({ "id": "brass_fragment",  "name": "Fragmento de Latão",  "type": TYPE_MATERIAL, "stack": 30, "color": Color("#ccaa44"), "bg": Color("#aa8822") })
	_add({ "id": "lore_tablet",     "name": "Tabuleta Antiga",     "type": TYPE_SPECIAL,  "stack": 5,  "color": Color("#8888cc"), "bg": Color("#5555aa"), "lore": "Registros da civilização antes do Cataclismo de Silício." })
	_add({ "id": "light_artifact",  "name": "Artefato de Luz",     "type": TYPE_SPECIAL,  "stack": 1,  "color": Color("#ffffff"), "bg": Color("#aaddff"), "lore": "A essência purificada do Núcleo." })
	_add({ "id": "crystal_fragment","name": "Fragmento de Cristal","type": TYPE_SPECIAL,  "stack": 10, "color": Color("#aa44ff"), "bg": Color("#7722cc") })

	# ---- Crafting materials ----
	_add({ "id": "wire", "name": "Fio Elétrico", "type": TYPE_MATERIAL, "stack": 50, "color": Color("#44cc44"), "bg": Color("#228822") })
	_add({ "id": "trap", "name": "Armadilha",    "type": TYPE_SPECIAL,  "stack": 10, "color": Color("#cc4444"), "bg": Color("#882222") })

	# ---- Armor ----
	_add({ "id": "copper_helmet", "name": "Elmo de Cobre",    "type": TYPE_SPECIAL, "stack": 1, "slot": "head",  "defense": 2, "color": Color("#c47030"), "bg": Color("#8a4a20") })
	_add({ "id": "copper_chest",  "name": "Peitoral de Cobre","type": TYPE_SPECIAL, "stack": 1, "slot": "chest", "defense": 3, "color": Color("#c47030"), "bg": Color("#8a4a20") })
	_add({ "id": "copper_legs",   "name": "Grevas de Cobre",  "type": TYPE_SPECIAL, "stack": 1, "slot": "legs",  "defense": 2, "color": Color("#c47030"), "bg": Color("#8a4a20") })
	_add({ "id": "iron_helmet",   "name": "Elmo de Ferro",    "type": TYPE_SPECIAL, "stack": 1, "slot": "head",  "defense": 4, "mine_bonus": 0.1,  "color": Color("#a0a0a0"), "bg": Color("#606060") })
	_add({ "id": "iron_chest",    "name": "Peitoral de Ferro","type": TYPE_SPECIAL, "stack": 1, "slot": "chest", "defense": 5, "color": Color("#a0a0a0"), "bg": Color("#606060") })
	_add({ "id": "iron_legs",     "name": "Grevas de Ferro",  "type": TYPE_SPECIAL, "stack": 1, "slot": "legs",  "defense": 3, "move_bonus": 0.05, "color": Color("#a0a0a0"), "bg": Color("#606060") })
	_add({ "id": "gold_helmet",   "name": "Elmo de Ouro",     "type": TYPE_SPECIAL, "stack": 1, "slot": "head",  "defense": 6, "mine_bonus": 0.2,  "color": Color("#d4a800"), "bg": Color("#a08000") })
	_add({ "id": "gold_chest",    "name": "Peitoral de Ouro", "type": TYPE_SPECIAL, "stack": 1, "slot": "chest", "defense": 8, "maxhp_bonus": 20,  "color": Color("#d4a800"), "bg": Color("#a08000") })
	_add({ "id": "gold_legs",     "name": "Grevas de Ouro",   "type": TYPE_SPECIAL, "stack": 1, "slot": "legs",  "defense": 5, "move_bonus": 0.1,  "color": Color("#d4a800"), "bg": Color("#a08000") })

	# ---- Accessories ----
	_add({ "id": "speed_boots", "name": "Botas de Vento",       "type": TYPE_SPECIAL, "stack": 1, "slot": "accessory", "move_bonus": 0.15, "color": Color("#88ccff"), "bg": Color("#4488aa") })
	_add({ "id": "miner_charm", "name": "Amuleto do Minerador", "type": TYPE_SPECIAL, "stack": 1, "slot": "accessory", "mine_bonus": 0.25, "color": Color("#ffcc44"), "bg": Color("#aa8822") })

	# ---- Potions ----
	_add({ "id": "potion_speed",   "name": "Elixir Veloz",        "type": TYPE_CONSUMABLE, "stack": 20, "buff_id": "alchemy_swift",  "color": Color("#44ffcc"), "bg": Color("#228866") })
	_add({ "id": "potion_defense", "name": "Elixir de Escudo",    "type": TYPE_CONSUMABLE, "stack": 20, "buff_id": "alchemy_shield", "color": Color("#4488ff"), "bg": Color("#224488") })
	_add({ "id": "potion_mining",  "name": "Elixir do Minerador", "type": TYPE_CONSUMABLE, "stack": 20, "buff_id": "mine_haste",     "color": Color("#aaff44"), "bg": Color("#558822") })
	_add({ "id": "potion_regen",   "name": "Elixir de Cura",      "type": TYPE_CONSUMABLE, "stack": 20, "buff_id": "alchemy_regen",  "color": Color("#ff88cc"), "bg": Color("#882244") })

	# ---- Alchemy ingredients ----
	_add({ "id": "herb_green",  "name": "Erva Verde",     "type": TYPE_MATERIAL, "stack": 50, "color": Color("#44dd44"), "bg": Color("#226622") })
	_add({ "id": "herb_blue",   "name": "Erva Azul",      "type": TYPE_MATERIAL, "stack": 50, "color": Color("#4488ff"), "bg": Color("#224488") })
	_add({ "id": "herb_red",    "name": "Erva Vermelha",  "type": TYPE_MATERIAL, "stack": 50, "color": Color("#ff4444"), "bg": Color("#882222") })
	_add({ "id": "mushroom",    "name": "Cogumelo",       "type": TYPE_MATERIAL, "stack": 50, "color": Color("#ddbb88"), "bg": Color("#886644") })
	_add({ "id": "glowing_sap", "name": "Seiva Brilhante","type": TYPE_MATERIAL, "stack": 30, "color": Color("#ffee44"), "bg": Color("#886600") })

	# ---- Mounts ----
	_add({ "id": "log_cart",      "name": "Carrinho de Tronco", "type": TYPE_SPECIAL, "stack": 1, "mount_type": "log_cart", "color": Color("#8a5c2a"), "bg": Color("#5a3a14") })
	_add({ "id": "slime_saddle",  "name": "Sela de Slime",      "type": TYPE_SPECIAL, "stack": 1, "mount_type": "slime",    "color": Color("#88dd88"), "bg": Color("#446644") })
	_add({ "id": "batwing_mount", "name": "Asa de Morcego",     "type": TYPE_SPECIAL, "stack": 1, "mount_type": "bat",      "color": Color("#9944bb"), "bg": Color("#551177") })
	_add({ "id": "golem_saddle",  "name": "Sela do Golem",      "type": TYPE_SPECIAL, "stack": 1, "mount_type": "golem",    "color": Color("#cc8844"), "bg": Color("#886622") })

	# --- ADDED: gamefeel ---
	# Grappling hook — iconic mobility tool. Fires toward the cursor, anchors on a
	# solid block, and reels the player in. Handled by scripts/GrapplingHook.gd.
	_add({ "id": "grappling_hook", "name": "Gancho de Escalada", "type": TYPE_SPECIAL, "stack": 1, "tool_kind": "grapple", "color": Color("#bcbcc8"), "bg": Color("#5a5a6a") })

	# --- ADDED: progression ---
	# Permanent upgrade crystals (used from the inventory; apply once, then consumed).
	_add({ "id": "life_crystal", "name": "Cristal de Vida", "type": TYPE_SPECIAL, "stack": 99, "block_id": Blocks.LIFE_CRYSTAL, "color": Color("#ff3a6a"), "bg": Color("#aa1133"), "lore": "Aumenta permanentemente a vida máxima em 20." })
	_add({ "id": "mana_crystal", "name": "Cristal de Mana", "type": TYPE_SPECIAL, "stack": 99, "color": Color("#4488ff"), "bg": Color("#224488"), "lore": "Aumenta permanentemente a mana máxima em 20." })
	# Fallen Stars rain at night; craft into a Mana Crystal at the workbench.
	_add({ "id": "fallen_star", "name": "Estrela Cadente", "type": TYPE_MATERIAL, "stack": 50, "color": Color("#fff2a0"), "bg": Color("#ccaa44") })
	# Smelted metal bars (parallel path; existing ore recipes left untouched).
	_add({ "id": "copper_bar", "name": "Barra de Cobre", "type": TYPE_MATERIAL, "stack": 99, "color": Color("#d98a4a"), "bg": Color("#8a4a20") })
	_add({ "id": "iron_bar",   "name": "Barra de Ferro", "type": TYPE_MATERIAL, "stack": 99, "color": Color("#c0c0c8"), "bg": Color("#707078") })
	_add({ "id": "gold_bar",   "name": "Barra de Ouro",  "type": TYPE_MATERIAL, "stack": 99, "color": Color("#e8c020"), "bg": Color("#a08000") })


func _build_recipes() -> void:
	# Hand crafting (station "")
	RECIPES["torch"]     = { "station": "", "materials": { "coal_ore": 1, "dirt": 1 }, "yield": 1 }
	RECIPES["plank"]     = { "station": "", "materials": { "wood": 1 }, "yield": 4 }
	RECIPES["workbench"] = { "station": "", "materials": { "plank": 10 }, "yield": 1 }
	RECIPES["chest"]     = { "station": "", "materials": { "plank": 8 }, "yield": 1 }
	RECIPES["log_cart"]  = { "station": "", "materials": { "wood": 8 }, "yield": 1 }
	RECIPES["herb_green"]= { "station": "", "materials": { "leaves": 3 }, "yield": 1 }
	RECIPES["mushroom"]  = { "station": "", "materials": { "dirt": 4, "coal_ore": 1 }, "yield": 1 }

	# Workbench
	RECIPES["axe"]            = { "station": "workbench", "materials": { "wood": 8, "stone": 3 }, "yield": 1 }
	RECIPES["furnace"]        = { "station": "workbench", "materials": { "stone": 20, "coal_ore": 5, "plank": 4 }, "yield": 1 }
	RECIPES["copper_pickaxe"] = { "station": "workbench", "materials": { "copper_ore": 12, "stone": 5 }, "yield": 1 }
	RECIPES["copper_sword"]   = { "station": "workbench", "materials": { "copper_ore": 10, "stone": 3 }, "yield": 1 }
	RECIPES["bow"]            = { "station": "workbench", "materials": { "wood": 14, "plank": 6, "wire": 2 }, "yield": 1 }
	RECIPES["copper_axe"]     = { "station": "workbench", "materials": { "copper_ore": 10, "stone": 3 }, "yield": 1 }
	RECIPES["health_potion"]  = { "station": "workbench", "materials": { "crystal_fragment": 1, "coal_ore": 3 }, "yield": 1 }
	RECIPES["old_battery"]    = { "station": "workbench", "materials": { "copper_ore": 10, "coal_ore": 5, "wire": 3 }, "yield": 1 }
	RECIPES["copper_helmet"]  = { "station": "workbench", "materials": { "copper_ore": 10 }, "yield": 1 }
	RECIPES["copper_chest"]   = { "station": "workbench", "materials": { "copper_ore": 15 }, "yield": 1 }
	RECIPES["copper_legs"]    = { "station": "workbench", "materials": { "copper_ore": 12 }, "yield": 1 }
	RECIPES["alchemy_table"]  = { "station": "workbench", "materials": { "plank": 20, "crystal_fragment": 3, "coal_ore": 5 }, "yield": 1 }
	RECIPES["slime_saddle"]   = { "station": "workbench", "materials": { "plank": 15, "coal_ore": 5 }, "yield": 1 }

	# Furnace
	RECIPES["anvil"]        = { "station": "furnace", "materials": { "iron_ore": 10, "stone": 5 }, "yield": 1 }
	RECIPES["iron_pickaxe"] = { "station": "furnace", "materials": { "iron_ore": 15, "copper_ore": 5 }, "yield": 1 }
	RECIPES["iron_sword"]   = { "station": "furnace", "materials": { "iron_ore": 12, "copper_ore": 3 }, "yield": 1 }
	RECIPES["iron_axe"]     = { "station": "furnace", "materials": { "iron_ore": 10, "copper_ore": 3 }, "yield": 1 }
	RECIPES["iron_helmet"]  = { "station": "furnace", "materials": { "iron_ore": 12 }, "yield": 1 }
	RECIPES["iron_chest"]   = { "station": "furnace", "materials": { "iron_ore": 18 }, "yield": 1 }
	RECIPES["iron_legs"]    = { "station": "furnace", "materials": { "iron_ore": 15 }, "yield": 1 }

	# Anvil
	RECIPES["gold_pickaxe"] = { "station": "anvil", "materials": { "gold_ore": 18, "iron_ore": 8 }, "yield": 1 }
	RECIPES["gold_sword"]   = { "station": "anvil", "materials": { "gold_ore": 15, "iron_ore": 5 }, "yield": 1 }
	RECIPES["gold_helmet"]  = { "station": "anvil", "materials": { "gold_ore": 15, "iron_ore": 5 }, "yield": 1 }
	RECIPES["gold_chest"]   = { "station": "anvil", "materials": { "gold_ore": 22, "iron_ore": 8 }, "yield": 1 }
	RECIPES["gold_legs"]    = { "station": "anvil", "materials": { "gold_ore": 18, "iron_ore": 6 }, "yield": 1 }
	RECIPES["mech_heart"]   = { "station": "anvil", "materials": { "iron_ore": 15, "gold_ore": 10, "advanced_iron": 3 }, "yield": 1 }
	RECIPES["deep_invoker"] = { "station": "anvil", "materials": { "obsidian": 20, "hellstone": 10, "brass_fragment": 5, "crystal_fragment": 3 }, "yield": 1 }
	RECIPES["plasma_sword"] = { "station": "anvil", "materials": { "hellstone": 15, "advanced_iron": 8, "crystal_fragment": 5 }, "yield": 1 }
	RECIPES["energy_staff"] = { "station": "anvil", "materials": { "gold_ore": 10, "crystal_fragment": 4, "advanced_iron": 3 }, "yield": 1 }
	RECIPES["batwing_mount"]= { "station": "anvil", "materials": { "iron_ore": 10, "crystal_fragment": 2 }, "yield": 1 }
	RECIPES["golem_saddle"] = { "station": "anvil", "materials": { "gold_ore": 12, "brass_fragment": 3, "advanced_iron": 2 }, "yield": 1 }

	# Alchemy
	RECIPES["potion_speed"]   = { "station": "alchemy", "materials": { "herb_green": 3, "mushroom": 1 }, "yield": 1 }
	RECIPES["potion_defense"] = { "station": "alchemy", "materials": { "herb_blue": 3, "stone": 5 }, "yield": 1 }
	RECIPES["potion_mining"]  = { "station": "alchemy", "materials": { "herb_red": 2, "coal_ore": 3 }, "yield": 1 }
	RECIPES["potion_regen"]   = { "station": "alchemy", "materials": { "herb_green": 2, "herb_red": 1, "crystal_fragment": 1 }, "yield": 1 }

	# --- ADDED: gamefeel ---
	RECIPES["grappling_hook"] = { "station": "anvil", "materials": { "iron_ore": 12 }, "yield": 1 }

	# --- ADDED: progression ---
	# Mana Crystal from Fallen Stars at the workbench.
	RECIPES["mana_crystal"] = { "station": "workbench", "materials": { "fallen_star": 5 }, "yield": 1 }
	# Smelting: ore -> bar at the furnace (3 ore -> 1 bar). Parallel path; existing
	# tool/armor recipes still use raw ore and could later migrate to bars.
	RECIPES["copper_bar"] = { "station": "furnace", "materials": { "copper_ore": 3 }, "yield": 1 }
	RECIPES["iron_bar"]   = { "station": "furnace", "materials": { "iron_ore": 3 }, "yield": 1 }
	RECIPES["gold_bar"]   = { "station": "furnace", "materials": { "gold_ore": 3 }, "yield": 1 }

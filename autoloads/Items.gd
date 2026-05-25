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
# --- ADDED: Combat & Classes wave ---
const TYPE_AMMO       := "ammo"   # arrows / bullets consumed by ranged weapons

# ── Pickaxe tiers ─────────────────────────────────────────────────────────────
const PICK_STARTER := 0
const PICK_COPPER  := 1
const PICK_IRON    := 2
const PICK_GOLD    := 3
# --- ADDED: Bosses & Hardmode wave --- hardmode pickaxe tiers (mirror Blocks.TIER_*)
const PICK_MITHRIL    := 4
const PICK_ADAMANTITE := 5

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
						{"id": "ash", "min": 1, "max": 3, "chance": 0.50},
						{"id": "demon_soul", "min": 1, "max": 1, "chance": 0.18} ],
		"scrap_sentinel": [ {"id": "coin", "min": 10, "max": 15, "chance": 1.0},
						{"id": "advanced_iron", "min": 1, "max": 2, "chance": 0.30},
						{"id": "iron_ore", "min": 2, "max": 4, "chance": 0.50},
						{"id": "demon_soul", "min": 1, "max": 1, "chance": 0.15} ],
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
		# --- ADDED: Bosses & Hardmode wave --- endgame flesh-wall boss.
		"flesh_wall": [ {"id": "coin", "min": 150, "max": 220, "chance": 1.0},
						{"id": "demon_soul", "min": 8, "max": 14, "chance": 1.0},
						{"id": "world_essence", "min": 3, "max": 5, "chance": 1.0},
						{"id": "hellstone", "min": 15, "max": 25, "chance": 1.0} ],
		# Optional legendary boss: always drops the unique Lâmina do Eco + rich mats.
		"echo_prime": [ {"id": "coin", "min": 200, "max": 320, "chance": 1.0},
						{"id": "echo_blade", "min": 1, "max": 1, "chance": 1.0},
						{"id": "echo_staff", "min": 1, "max": 1, "chance": 1.0},
						{"id": "aetherium_pure", "min": 3, "max": 6, "chance": 1.0},
						{"id": "world_essence", "min": 1, "max": 2, "chance": 1.0},
						{"id": "crystal_fragment", "min": 5, "max": 10, "chance": 1.0} ],
		# --- ADDED: Surface animals wave --- passive fauna hunted for resources.
		# Sheep yield raw meat (food) + wool; birds yield feathers (-> arrows).
		"sheep": [ {"id": "carne", "min": 1, "max": 2, "chance": 1.0},
					{"id": "wool", "min": 1, "max": 3, "chance": 1.0} ],
		"bird":  [ {"id": "feather", "min": 1, "max": 3, "chance": 1.0},
					{"id": "carne", "min": 1, "max": 1, "chance": 0.35} ],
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


# --- ADDED: NPCs, Housing & Economy wave ───────────────────────────────────────
## Coin value of one unit of an item. An explicit per-item "value" wins; otherwise
## a sensible price is DERIVED from the item's type + rarity so every item the
## player can carry is sellable to a shop NPC. Coins themselves are worth nothing
## (they ARE the currency). The returned value is what a shop PAYS the player when
## buying an item from them (sell price). Shop buy prices live on the shop entries.
func sell_value(id: String) -> int:
	var d: Dictionary = ITEMS.get(id, {})
	if d.is_empty() or id == "coin":
		return 0
	if d.has("value"):
		return maxi(0, int(d["value"]))
	var type: String = d.get("type", "")
	# Rarity gives a coarse base; type refines it.
	var base := 2
	match get_rarity(id):
		RARITY_GRAY:         base = 1
		RARITY_WHITE:        base = 2
		RARITY_BLUE:         base = 8
		RARITY_GREEN:        base = 14
		RARITY_ORANGE:       base = 28
		RARITY_LIGHT_RED:    base = 45
		RARITY_PINK:         base = 60
		RARITY_LIGHT_PURPLE: base = 70
		RARITY_LIME:         base = 90
		RARITY_YELLOW:       base = 120
		RARITY_CYAN:         base = 160
	# Bulk-stacking commodities (blocks, ores, ammo, materials) are cheap per unit.
	if type == TYPE_BLOCK or type == TYPE_LIGHT or type == TYPE_AMMO:
		base = maxi(1, base / 4)
	elif type == TYPE_MATERIAL:
		base = maxi(1, base / 2)
	return base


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
			PICK_MITHRIL:    return RARITY_LIME
			PICK_ADAMANTITE: return RARITY_CYAN
		return RARITY_WHITE

	# Weapons scale with damage bands
	if type == TYPE_WEAPON:
		var dmg := int(d.get("damage", 0))
		if dmg >= 65: return RARITY_CYAN       # legendary echo weapons (endgame top tier)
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

	# Rarity backing: a soft radial wash of the item's rarity color behind the
	# silhouette. Common items (gray/white) get nothing; rarer items get a
	# stronger glow so tier reads instantly even when two items share a shape
	# (e.g. iron vs silver sword) or a muted metal color.
	var rarity := get_rarity(id)
	if rarity >= RARITY_GREEN:
		var rc: Color = RARITY_COLORS.get(rarity, Color.WHITE)
		var strength := 0.16 + 0.035 * float(rarity - RARITY_GREEN)
		_rarity_backing(img, rc, minf(strength, 0.34))

	if id == "torch":
		_draw_torch(img)
	elif id == "campfire":
		_draw_campfire(img)
	# --- ADDED: Surface animals wave --- distinct icons for the new animal loot.
	elif id == "wool":
		_draw_wool(img, col, bg, lite)
	elif id == "feather" or id == "feather_arrow":
		_draw_feather(img, col, bg, lite, id == "feather_arrow")
	elif id == "carne" or id == "carne_assada":
		_draw_meat(img, col, bg, lite)
	# --- ADDED: fishing wave --- fish/boot/rod silhouettes.
	elif id == "peixe" or id == "peixe_assado" or id == "peixe_dourado":
		_draw_fish(img, col, bg, lite)
	elif id == "bota_velha":
		_draw_boot(img, col, bg, lite)
	elif id == "fishing_rod":
		_draw_rod(img, col, bg, lite)
	elif id == "tuberculo":
		_draw_tuber(img, col, bg, lite)
	elif id == "cantil":
		_draw_canteen(img, col, bg, lite)
	elif id == "honey" or id == "geleia":
		_draw_honey(img, col, bg, lite)
	elif id == "ensopado":
		_draw_bowl(img, col, bg, lite)
	elif id == "bone_fragment":
		_draw_bone(img, col, bg, lite)
	# --- ADDED: unique icons for materials that used to fall back to the generic gem ---
	elif id == "mushroom":
		_draw_mushroom(img, col, bg, lite)
	elif id == "fallen_star":
		_draw_star(img, col, bg, lite)
	elif id == "herb_green" or id == "herb_blue" or id == "herb_red":
		_draw_herb(img, col, bg, lite)
	elif id == "wire":
		_draw_wire(img, col, bg, lite)
	elif id == "demon_soul" or id == "world_essence":
		_draw_soul(img, col, bg, lite)
	elif id == "lore_tablet":
		_draw_tablet(img, col, bg, lite)
	elif id == "light_artifact":
		_draw_orb(img, col, bg, lite)
	elif id == "advanced_iron" or id == "brass_fragment":
		_draw_scrap(img, col, bg, lite)
	elif id == "recall_mirror":
		_draw_mirror(img, col, bg, lite)
	elif id == "old_battery":
		_draw_battery(img, col, bg, lite)
	elif id == "data_terminal":
		_draw_chip(img, col, bg, lite)
	elif id == "mech_heart":
		_draw_heart(img, col, bg, lite)
	elif id == "ladder":
		_draw_ladder(img, col, bg, lite)
	elif id == "chest":
		_draw_chest(img, col, bg, lite)
	elif id == "workbench" or id == "furnace" or id == "anvil" or id == "alchemy_table":
		_draw_station(id, img, col, bg, lite)
	elif id.ends_with("_ore"):
		_draw_ore(img, col, bg, lite)
	elif id.ends_with("_bar"):
		_draw_bar(img, col, bg, lite)
	elif type == TYPE_WEAPON and def.get("ranged", false):
		_draw_staff(img, col, bg, lite)
	elif type == TYPE_WEAPON:
		_draw_sword(img, col, bg, lite)
	elif kind == "pickaxe":
		_draw_pickaxe(img, col, bg, lite)
	elif kind == "axe":
		_draw_axe(img, col, bg, lite)
	elif kind == "grapple":   # --- ADDED: gamefeel ---
		_draw_grapple(img, col, bg, lite)
	elif def.has("slot"):     # armour / accessory → a worn-gear silhouette
		_draw_armor(str(def.get("slot", "")), img, col, bg, lite)
	elif type == TYPE_BLOCK or type == TYPE_LIGHT:
		_draw_block(id, img, col, bg, lite)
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

## Soft radial rarity glow centred in the icon, drawn UNDER the silhouette.
## `peak` is the alpha at the centre, falling off to 0 at the edges.
func _rarity_backing(img: Image, c: Color, peak: float) -> void:
	var cx := ICON_S / 2
	var cy := ICON_S / 2
	var maxd := float(ICON_S) * 0.55
	for y in range(ICON_S):
		for x in range(ICON_S):
			var d := sqrt(float((x - cx) * (x - cx) + (y - cy) * (y - cy)))
			var t := clampf(1.0 - d / maxd, 0.0, 1.0)
			var a := peak * t * t
			if a > 0.01:
				img.set_pixel(x, y, Color(c.r, c.g, c.b, a))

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


# --- ADDED: fishing wave ---
## A side-view fish facing left: an oval body with a lighter back, a fanned tail on the
## right, a small dorsal fin, an eye + gill line near the head.
func _draw_fish(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var cx := 15
	var cy := 16
	var rx := 7.0
	var ry := 5.0
	for y in range(cy - 6, cy + 7):
		for x in range(cx - 8, cx + 9):
			var nx := (float(x) - cx) / rx
			var ny := (float(y) - cy) / ry
			if nx * nx + ny * ny <= 1.0:
				_setp(img, x, y, lite if y <= cy - 2 else col)
	for i in range(0, 6):                          # tail fan (right)
		var h := i + 1
		_rect(img, cx + 6 + i, cy - h, 1, h * 2, col)
	_tline(img, cx - 2, cy - 6, cx + 3, cy - 8, 1, bg.lerp(col, 0.6))   # dorsal fin
	_tline(img, cx - 1, cy - 3, cx - 1, cy + 3, 1, bg.lerp(col, 0.4))   # gill line
	_disc(img, cx - 4, cy - 1, 1, Color(0.08, 0.08, 0.10))             # eye
	_setp(img, cx - 4, cy - 2, Color(1, 1, 1, 0.85))                   # eye glint


## A worn L-shaped boot: a vertical shaft with a cuff highlight and a horizontal foot
## with a darker sole. A couple of worn patches sell the "old junk" read.
func _draw_boot(img: Image, col: Color, bg: Color, lite: Color) -> void:
	_rect(img, 12, 7, 7, 14, col)        # shaft
	_rect(img, 12, 7, 7, 3, lite)        # cuff highlight
	_rect(img, 6, 18, 13, 7, col)        # foot
	_rect(img, 6, 23, 14, 2, bg)         # sole shadow
	_setp(img, 9, 20, bg)                # worn patches
	_setp(img, 14, 12, bg)


## A fishing rod: a diagonal pole (bottom-left → top-right) with a grip wrap, a thin line
## drooping from the tip, and a classic red-over-white bobber at the end of the line.
func _draw_rod(img: Image, col: Color, bg: Color, lite: Color) -> void:
	_tline(img, 6, 27, 25, 6, 2, col)                              # pole
	_tline(img, 7, 26, 24, 7, 1, lite)                             # pole highlight
	_rect(img, 4, 24, 4, 5, HANDLE)                                # grip wrap
	_tline(img, 25, 6, 24, 14, 1, Color(0.85, 0.9, 0.95, 0.85))    # line (upper)
	_tline(img, 24, 14, 22, 21, 1, Color(0.85, 0.9, 0.95, 0.85))   # line (lower)
	var bx := 22                                                   # bobber
	var by := 22
	for y in range(by - 3, by + 4):
		for x in range(bx - 3, bx + 4):
			if (x - bx) * (x - bx) + (y - by) * (y - by) <= 9:
				_setp(img, x, y, Color("#e0413a") if y < by else Color(0.92, 0.96, 1.0))


## A harvested root crop: a round orange body with a couple of green leaves sprouting up.
func _draw_tuber(img: Image, col: Color, bg: Color, lite: Color) -> void:
	_disc(img, 16, 21, 6, col)                 # root body
	_disc(img, 14, 19, 2, lite)                # highlight
	_disc(img, 19, 24, 3, bg)                  # shaded underside
	var grn := Color("#5fae3c")
	_tline(img, 16, 15, 12, 8, 2, grn)         # left leaf
	_tline(img, 16, 15, 20, 8, 2, grn)         # right leaf
	_tline(img, 16, 15, 16, 6, 2, grn.lightened(0.14))   # centre leaf


## A little jar of honey: a rounded golden body with a glass shine + a lid.
func _draw_honey(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var lid := Color("#b5801c")
	_rect(img, 9, 12, 14, 13, col)             # jar body
	_disc(img, 16, 24, 7, col)                 # rounded bottom
	_rect(img, 11, 13, 3, 11, lite)            # left glass shine
	_rect(img, 8, 8, 16, 4, lid)               # lid
	_rect(img, 8, 8, 16, 1, lid.lightened(0.25))
	_rect(img, 9, 11, 14, 1, lid.darkened(0.2))
	_setp(img, 17, 12, col.lightened(0.15))    # a drizzle drip
	_setp(img, 17, 13, col)


## A reusable canteen: a rounded flask body (water-blue) wrapped in a leather strap,
## with a screw cap on top and a glass-shine highlight. `col` = water/metal body,
## `bg` = leather (strap + cap).
func _draw_canteen(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var leather := bg
	var leather_lt := bg.lightened(0.22)
	var cap := bg.darkened(0.18)
	_disc(img, 16, 19, 9, col)                   # rounded flask body
	_rect(img, 8, 12, 16, 11, col)               # squared shoulders of the flask
	_rect(img, 10, 12, 3, 12, lite)              # left glass/metal shine
	_disc(img, 12, 15, 2, lite)                  # top sheen
	_rect(img, 7, 16, 18, 3, leather)            # leather strap across the body
	_rect(img, 7, 16, 18, 1, leather_lt)         # strap highlight
	_setp(img, 11, 17, leather.darkened(0.25))   # stitch marks
	_setp(img, 16, 17, leather.darkened(0.25))
	_setp(img, 21, 17, leather.darkened(0.25))
	_rect(img, 13, 6, 6, 6, cap)                 # screw cap / spout
	_rect(img, 13, 6, 6, 1, leather_lt)          # cap top highlight
	_rect(img, 12, 11, 8, 2, cap.darkened(0.12)) # cap collar


## A bowl of hot stew: a ceramic bowl, a steaming broth fill (the item colour), a couple
## of chunks bobbing in it, and a little rising-steam wisp.
func _draw_bowl(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var bowl := Color("#cfd2d8")
	_disc(img, 16, 21, 9, bg.darkened(0.1))    # bowl shadow/base
	_disc(img, 16, 20, 9, bowl)                # ceramic bowl
	_rect(img, 7, 12, 18, 4, col)              # broth surface
	_disc(img, 16, 16, 8, col)                 # broth fill (rounded)
	_setp(img, 12, 14, col.lightened(0.18))    # broth shine
	_disc(img, 13, 15, 1, lite.darkened(0.1))  # chunks bobbing
	_disc(img, 19, 16, 1, bg)
	_setp(img, 16, 8, Color(1, 1, 1, 0.35))    # steam wisp
	_setp(img, 17, 6, Color(1, 1, 1, 0.25))
	_setp(img, 15, 5, Color(1, 1, 1, 0.18))

func _draw_bone(img: Image, col: Color, bg: Color, lite: Color) -> void:
	# A classic bone: a shaft running corner-to-corner with a twin knob at each end.
	var dark := bg.lerp(col, 0.35)
	_disc(img, 8, 25, 3, col)                    # lower-left knob pair
	_disc(img, 12, 28, 3, col)
	_disc(img, 24, 7, 3, col)                    # upper-right knob pair
	_disc(img, 20, 4, 3, col)
	_tline(img, 10, 26, 22, 6, 4, col)           # shaft
	_tline(img, 11, 24, 21, 7, 1, lite)          # top-edge shine
	_disc(img, 12, 29, 1, dark)                  # soft underside shading
	_disc(img, 9, 27, 1, dark)


## Material-distinct block icon: a shaded cube base + a per-material surface, so
## wood / stone / sand / dirt / etc. read as themselves instead of identical cubes.
func _draw_block(id: String, img: Image, col: Color, bg: Color, lite: Color) -> void:
	if id == "leaves":
		_block_leaves(img, col, lite)
		return
	if id == "acorn":
		# A little nut: rounded body, a darker scaly cap, and a short stem — reads as a
		# seed, not a block cube (it plants a sapling).
		var body := Color("#a8702f")
		var cap := Color("#5a3a18")
		_disc(img, 16, 20, 6, body)
		_disc(img, 17, 22, 4, body.darkened(0.22))
		_disc(img, 16, 13, 5, cap)
		_rect(img, 11, 12, 11, 3, cap)
		_rect(img, 15, 6, 2, 5, Color("#43290f"))
		_setp(img, 14, 18, body.lightened(0.30))
		_setp(img, 15, 18, body.lightened(0.18))
		return
	if id == "semente":
		# A few pale seeds — reads as something you plant, not a block cube.
		var sd := Color("#cbb074")
		_disc(img, 13, 19, 2, sd)
		_disc(img, 19, 21, 2, sd.darkened(0.14))
		_disc(img, 16, 14, 2, sd.lightened(0.10))
		_setp(img, 12, 18, sd.lightened(0.30))
		_setp(img, 18, 20, sd.lightened(0.22))
		return
	_draw_cube(img, col, bg, lite)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var dk := col.darkened(0.34)
	var dk2 := col.darkened(0.55)
	var lt := col.lightened(0.32)
	match id:
		"wood":                                   # vertical grain + a knot (raw log)
			for gx: int in [9, 13, 17, 21, 25]:
				for y in range(13, 24):
					_setp(img, gx, y, dk)
			_disc(img, 15, 18, 2, dk2)
			_disc(img, 15, 18, 1, dk)
		"plank":                                  # horizontal boards + nail studs
			for sy: int in [13, 18, 23]:
				for x in range(6, 27):
					_setp(img, x, sy, dk)
			for nx: int in [9, 23]:
				_setp(img, nx, 15, dk2)
				_setp(img, nx, 21, dk2)
		"stone":                                  # cracks + mica flecks
			_icrack(img, rng, 11, 14, dk2, 6)
			_icrack(img, rng, 19, 17, dk2, 5)
			for _i in range(6):
				_setp(img, rng.randi_range(8, 25), rng.randi_range(11, 24), lt)
		"dirt":                                   # pebbles + specks
			for _i in range(8):
				_disc(img, rng.randi_range(8, 24), rng.randi_range(12, 24), 1, dk)
			for _i in range(3):
				_setp(img, rng.randi_range(8, 24), rng.randi_range(12, 24), lt)
		"snow":                                   # sparkle flecks + faint blue shadows
			for _i in range(7):
				_setp(img, rng.randi_range(8, 25), rng.randi_range(10, 22), lt)
			for _i in range(4):
				_setp(img, rng.randi_range(8, 25), rng.randi_range(18, 25), dk)
		"grass":                                  # green sod cap + blades
			_rect(img, 6, 9, 21, 4, Color("#5c8038"))
			_rect(img, 6, 9, 21, 1, Color("#76a850"))
			for x in range(6, 27, 2):
				for k in range(rng.randi_range(1, 3)):
					_setp(img, x, 8 - k, Color("#6fa048"))
		"sand":                                   # fine grain speckle
			for _i in range(16):
				_setp(img, rng.randi_range(7, 25), rng.randi_range(11, 24), dk if rng.randf() < 0.5 else lt)
		"obsidian":                               # violet facets + glossy sheen
			for _i in range(4):
				var ox := rng.randi_range(8, 21)
				var oy := rng.randi_range(11, 21)
				_tline(img, ox, oy, ox + 3, oy + 4, 1, Color("#6a3aa0"))
			_tline(img, 10, 12, 19, 22, 1, Color(0.78, 0.78, 0.95, 0.7))
		"ash":                                    # soot + glowing embers
			for _i in range(9):
				_setp(img, rng.randi_range(7, 25), rng.randi_range(11, 24), dk2)
			_setp(img, 12, 19, Color("#ff6a14"))
			_setp(img, 20, 15, Color("#ff8a2a"))
		"hellstone":                              # glowing molten cracks
			_icrack(img, rng, 11, 13, Color(1.0, 0.6, 0.15), 6)
			_icrack(img, rng, 18, 18, Color(1.0, 0.4, 0.1), 5)
		_:
			pass                                  # any other block: the plain shaded cube


## A small jagged crack/vein stroke for block-icon detail.
func _icrack(img: Image, rng: RandomNumberGenerator, x: int, y: int, c: Color, steps: int) -> void:
	var cx := x
	var cy := y
	for _s in range(steps):
		_setp(img, cx, cy, c)
		cx += rng.randi_range(-1, 1)
		cy += rng.randi_range(0, 1)


## A rounded leafy clump (not a cube) for the leaves block.
func _block_leaves(img: Image, col: Color, lite: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for y in range(7, 27):
		for x in range(6, 27):
			var dx := float(x - 16)
			var dy := float(y - 17)
			if dx * dx + dy * dy * 1.1 <= 95.0:
				var r := rng.randf()
				if r < 0.12:
					continue                      # gaps between leaves
				_setp(img, x, y, lite if r < 0.34 else col)
	_disc(img, 12, 21, 2, col.darkened(0.25))
	_disc(img, 21, 13, 2, col.darkened(0.2))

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


# --- ADDED: unique material icons (were generic gems) ─────────────────────────

## A capped mushroom: domed cap with pale spots over a stubby stem.
func _draw_mushroom(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var stem := Color("#ece4cc")
	_rect(img, 13, 16, 6, 11, stem)              # stem
	_rect(img, 13, 16, 2, 11, stem.darkened(0.20))   # shaded side
	_disc(img, 16, 26, 3, stem)                  # base bulb
	_setp(img, 18, 18, stem.darkened(0.28))
	for y in range(6, 18):                        # domed cap (flattened ellipse, top half)
		for x in range(4, 29):
			var dx := float(x - 16)
			var dy := float(y - 17) * 1.7
			if dx * dx + dy * dy <= 144.0 and y <= 17:
				_setp(img, x, y, col)
	_rect(img, 5, 16, 23, 2, col.darkened(0.22)) # gills under the cap rim
	_disc(img, 12, 11, 2, lite)                  # cap highlight
	for p: Vector2i in [Vector2i(11, 13), Vector2i(20, 12), Vector2i(16, 9), Vector2i(23, 15)]:
		_disc(img, p.x, p.y, 1, lite)            # spots


## A four-point sparkle: bright diamond core with tapering spokes.
func _draw_star(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var faint := col.darkened(0.12)
	_tline(img, 16, 3, 16, 29, 1, col)           # vertical spoke
	_tline(img, 3, 16, 29, 16, 1, col)           # horizontal spoke
	_tline(img, 8, 8, 24, 24, 1, faint)          # diagonal spokes (dimmer)
	_tline(img, 24, 8, 8, 24, 1, faint)
	for y in range(ICON_S):                       # diamond core
		for x in range(ICON_S):
			var d := absi(x - 16) + absi(y - 16)
			if d <= 6:
				_setp(img, x, y, col if d > 3 else lite)
	_disc(img, 14, 14, 1, Color.WHITE)           # glint


## A leafy herb sprig: a stem with paired leaves and a top bud (color-driven).
func _draw_herb(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var stem := Color("#4f6f2a")
	_tline(img, 16, 29, 15, 11, 2, stem)         # main stem
	for ly: int in [24, 19, 14]:
		_disc(img, 11, ly, 3, col)               # left leaf
		_disc(img, 21, ly - 2, 3, col)           # right leaf
		_setp(img, 10, ly - 1, lite)
		_setp(img, 22, ly - 3, lite)
	_disc(img, 16, 9, 3, col)                    # top bud
	_disc(img, 15, 8, 1, lite)


## A coil of electrical cable with a bare copper end.
func _draw_wire(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var dk := col.darkened(0.34)
	for i in range(3):                            # three stacked loops -> a coil
		var cy := 11 + i * 5
		for ang in range(0, 360, 6):
			var a := deg_to_rad(float(ang))
			var px := int(round(16.0 + cos(a) * 8.0))
			var py := int(round(float(cy) + sin(a) * 3.0))
			_setp(img, px, py, col if sin(a) < 0.0 else dk)
	_tline(img, 22, 9, 27, 5, 1, Color("#d98a4a"))   # bare copper lead
	_disc(img, 27, 5, 1, Color("#f0b878"))


## A floating soul/essence wisp: glowing teardrop body with a rising tail + motes.
func _draw_soul(img: Image, col: Color, bg: Color, lite: Color) -> void:
	_disc(img, 16, 17, 7, col.darkened(0.18))    # outer glow
	_disc(img, 16, 16, 5, col)                   # body
	_disc(img, 14, 14, 2, lite)                  # inner light
	_setp(img, 15, 13, Color.WHITE)
	_tline(img, 16, 10, 17, 4, 1, col)           # rising wisp tail
	_tline(img, 17, 6, 15, 3, 1, lite)
	_disc(img, 24, 21, 1, col)                   # orbiting motes
	_disc(img, 8, 13, 1, col)


## An inscribed stone tablet with a rounded top and engraved glyph lines.
func _draw_tablet(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var edge := col.darkened(0.32)
	_disc(img, 12, 10, 3, col)                   # rounded top corners
	_disc(img, 19, 10, 3, col)
	_rect(img, 9, 10, 14, 17, col)               # slab body
	_rect(img, 9, 10, 14, 2, edge)               # top shade
	_rect(img, 9, 10, 1, 17, lite)               # left-edge highlight
	for gy: int in [14, 18, 22]:                 # engraved glyph lines
		_rect(img, 12, gy, 8, 1, edge)
	_setp(img, 13, 16, lite)
	_setp(img, 17, 20, lite)


## A radiant relic orb with a soft halo and short rays.
func _draw_orb(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var halo := Color("#aaddff")
	_disc(img, 16, 16, 11, Color(halo.r, halo.g, halo.b, 0.45))   # halo
	_disc(img, 16, 16, 8, col)                   # core
	_disc(img, 13, 13, 3, Color.WHITE)           # highlight
	for ang in range(0, 360, 45):                # rays
		var a := deg_to_rad(float(ang))
		var x0 := int(round(16.0 + cos(a) * 10.0))
		var y0 := int(round(16.0 + sin(a) * 10.0))
		var x1 := int(round(16.0 + cos(a) * 14.0))
		var y1 := int(round(16.0 + sin(a) * 14.0))
		_tline(img, x0, y0, x1, y1, 1, halo)


## A riveted, bent metal plate (steel/brass scrap), color-driven.
func _draw_scrap(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var dk := col.darkened(0.34)
	var lt := col.lightened(0.26)
	_rect(img, 8, 11, 14, 8, col)                # upper plate
	_rect(img, 12, 16, 13, 7, col)               # lower plate (offset -> bent look)
	_rect(img, 8, 11, 14, 2, lt)                 # top bevel highlight
	_rect(img, 12, 21, 13, 2, dk)                # bottom shade
	_rect(img, 8, 11, 2, 8, lt)                  # left bevel
	for p: Vector2i in [Vector2i(11, 14), Vector2i(19, 14), Vector2i(15, 19), Vector2i(22, 19)]:
		_disc(img, p.x, p.y, 1, dk)              # rivets
		_setp(img, p.x, p.y - 1, lt)


## A hand mirror: reflective glass in a gold ring on a short handle.
func _draw_mirror(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var frame := Color("#caa24a")
	var frame_d := Color("#8a6a22")
	_tline(img, 16, 30, 16, 22, 3, frame)        # handle
	_setp(img, 17, 29, frame_d)
	_disc(img, 16, 14, 9, frame)                 # frame ring
	_disc(img, 16, 14, 7, frame_d)
	_disc(img, 16, 14, 6, col)                   # glass
	_tline(img, 12, 10, 18, 18, 2, lite)         # reflection streak
	_disc(img, 13, 11, 1, Color.WHITE)


## A battery cell: a cased body with a terminal cap and a charge symbol.
func _draw_battery(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var case_d := col.darkened(0.32)
	_rect(img, 10, 8, 12, 20, col)               # body
	_rect(img, 10, 8, 3, 20, col.lightened(0.22))    # left highlight
	_rect(img, 10, 24, 12, 4, case_d)            # base shade
	_rect(img, 13, 5, 6, 3, Color("#c4c4cc"))    # terminal cap
	_rect(img, 14, 12, 4, 2, lite)               # + symbol
	_rect(img, 15, 11, 2, 4, lite)
	_rect(img, 13, 19, 6, 2, case_d)             # charge bars
	_rect(img, 13, 22, 6, 2, case_d)


## A microchip: a die with pin rows on all four sides and a glowing core.
func _draw_chip(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var board := Color("#16331f")
	var pin := Color("#c9c070")
	_rect(img, 10, 10, 12, 12, board)            # chip die
	for i in range(3):
		var o := 11 + i * 4
		_rect(img, o, 7, 2, 3, pin)              # top pins
		_rect(img, o, 22, 2, 3, pin)             # bottom pins
		_rect(img, 7, o, 3, 2, pin)              # left pins
		_rect(img, 22, o, 3, 2, pin)             # right pins
	_rect(img, 13, 13, 6, 6, col)                # glowing core
	_setp(img, 14, 14, lite)
	_tline(img, 16, 13, 16, 10, 1, col)          # a circuit trace


## A mechanical heart: a heart silhouette with a central valve/pipe.
func _draw_heart(img: Image, col: Color, bg: Color, lite: Color) -> void:
	_disc(img, 12, 13, 5, col)                   # left lobe
	_disc(img, 20, 13, 5, col)                   # right lobe
	for y in range(13, 27):                       # tapering point
		var hw := int(round(8.0 * (1.0 - float(y - 13) / 14.0)))
		_rect(img, 16 - hw, y, hw * 2, 1, col)
	_disc(img, 13, 11, 2, lite)                  # highlight
	_disc(img, 16, 15, 2, col.darkened(0.36))    # central bolt
	_setp(img, 16, 15, lite)
	_tline(img, 16, 14, 16, 8, 1, Color("#c0c0c8"))  # valve pipe


# --- ADDED: Surface animals wave --- icons for the new animal loot. ────────────

## A fluffy ball of wool: overlapping pale discs with a soft shaded underside.
func _draw_wool(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var dk := bg.lerp(col, 0.45)
	_disc(img, 16, 18, 9, dk)                    # shadow base
	for p: Vector2i in [Vector2i(12, 15), Vector2i(20, 15), Vector2i(16, 13), Vector2i(12, 20), Vector2i(20, 20), Vector2i(16, 19)]:
		_disc(img, p.x, p.y, 5, col)             # puffs of fleece
	_disc(img, 13, 13, 2, lite)                  # top highlight
	_disc(img, 16, 22, 3, dk)                    # belly shade


## A single feather: a curved quill shaft with barbs fanning off each side. When
## `as_arrow`, a stone arrowhead + bound fletching turn it into an arrow.
func _draw_feather(img: Image, col: Color, bg: Color, lite: Color, as_arrow: bool) -> void:
	if as_arrow:
		_tline(img, 6, 26, 24, 8, 2, HANDLE)     # wooden shaft
		_tline(img, 7, 25, 23, 9, 1, HANDLE_LT)  # shaft highlight
		# arrowhead at the tip (upper-right)
		_tline(img, 24, 8, 20, 8, 2, Color("#9aa0aa"))
		_tline(img, 24, 8, 24, 12, 2, Color("#9aa0aa"))
		_disc(img, 24, 8, 2, Color("#c0c6d0"))
		# fletching: two feather vanes near the nock (lower-left)
		_tline(img, 8, 24, 11, 20, 2, col)
		_tline(img, 6, 26, 9, 22, 2, lite)
		return
	var shaft := bg.lerp(col, 0.4)
	_tline(img, 10, 27, 21, 7, 1, shaft)         # quill shaft, tip up-right
	# barbs fanning off both sides of the shaft
	for i in range(8):
		var t := float(i) / 7.0
		var sx := int(round(lerpf(11, 20, t)))
		var sy := int(round(lerpf(26, 8, t)))
		var spread := int(round(lerpf(5.0, 1.5, t)))
		_tline(img, sx, sy, sx - spread, sy + 1, 1, col)        # left vane
		_tline(img, sx, sy, sx + spread, sy + 2, 1, col if i % 2 == 0 else lite)  # right vane
	_setp(img, 20, 8, lite)                      # tip glint


## A meaty drumstick/cut: a rounded flesh body on a little bone nub.
func _draw_meat(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var bone := Color("#e8e0cc")
	_tline(img, 9, 25, 14, 19, 3, bone)          # bone handle (lower-left)
	_disc(img, 8, 26, 2, bone)                   # knuckle knob
	_disc(img, 18, 15, 8, bg.lerp(col, 0.6))     # flesh shadow
	_disc(img, 18, 14, 7, col)                   # meat body
	_disc(img, 15, 11, 3, lite)                  # sheen
	_disc(img, 21, 18, 2, col.darkened(0.2))     # shaded underside


# ── Distinct silhouettes for placeables / light / worn gear ───────────────────
# (so torch, chest, stations and armour don't all read as the same colored cube).

const FLAME_OUT := Color("#ff6a14")
const FLAME_MID := Color("#ff9f33")
const FLAME_HOT := Color("#ffe070")

func _draw_torch(img: Image) -> void:
	_rect(img, 14, 13, 4, 17, HANDLE)            # wooden handle
	_rect(img, 15, 13, 1, 17, HANDLE_LT)         # handle highlight
	_disc(img, 16, 11, 6, FLAME_OUT)             # flame teardrop
	_disc(img, 16, 10, 4, FLAME_MID)
	_disc(img, 16, 9, 2, FLAME_HOT)
	_setp(img, 16, 4, FLAME_HOT)                 # licking tip
	_setp(img, 16, 5, FLAME_MID)

func _draw_campfire(img: Image, _c: Color = Color.WHITE, _b: Color = Color.WHITE, _l: Color = Color.WHITE) -> void:
	_tline(img, 7, 27, 25, 22, 3, HANDLE)        # crossed logs
	_tline(img, 7, 22, 25, 27, 3, HANDLE_LT)
	_disc(img, 16, 17, 6, FLAME_OUT)             # flame
	_disc(img, 16, 16, 4, FLAME_MID)
	_disc(img, 16, 15, 2, FLAME_HOT)
	_setp(img, 16, 9, FLAME_HOT)

# --- ADDED: ladder wave ---
## A small wooden ladder: two vertical rails with a bright left-edge highlight and
## four evenly-spaced rungs in a darker wood tone.
func _draw_ladder(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var rung := bg.lerp(col, 0.55)
	_rect(img, 9, 5, 3, 23, col)                 # left rail
	_rect(img, 20, 5, 3, 23, col)                # right rail
	_rect(img, 9, 5, 1, 23, lite)                # left rail highlight
	_rect(img, 20, 5, 1, 23, lite)               # right rail highlight
	for ry: int in [9, 14, 19, 24]:              # rungs
		_rect(img, 11, ry, 10, 2, rung)
		_rect(img, 11, ry, 10, 1, rung.lightened(0.18))

func _draw_chest(img: Image, col: Color, bg: Color, lite: Color) -> void:
	_rect(img, 6, 16, 20, 11, col)               # body
	_rect(img, 5, 10, 22, 7, col.lightened(0.10))# domed lid
	_rect(img, 5, 16, 22, 1, bg)                 # lid seam
	_rect(img, 6, 10, 20, 1, lite)               # top shine
	_rect(img, 9, 10, 1, 17, bg)                 # iron bands
	_rect(img, 22, 10, 1, 17, bg)
	_rect(img, 15, 14, 3, 6, Color("#ffd24a"))   # lock plate
	_setp(img, 16, 16, bg)                       # keyhole

func _draw_station(id: String, img: Image, col: Color, bg: Color, lite: Color) -> void:
	match id:
		"furnace":
			_rect(img, 7, 8, 18, 19, bg.lerp(col, 0.5))   # stone body
			_rect(img, 7, 8, 18, 2, lite)                 # top edge
			_rect(img, 11, 14, 10, 10, Color("#160f0f"))  # arched mouth
			_disc(img, 16, 21, 4, FLAME_OUT)              # fire within
			_disc(img, 16, 22, 2, FLAME_HOT)
		"anvil":
			_rect(img, 9, 23, 14, 5, bg)                  # base
			_rect(img, 13, 15, 6, 8, col.darkened(0.1))   # waist
			_rect(img, 6, 9, 21, 6, col)                  # top face
			_rect(img, 7, 9, 19, 1, lite)                 # top shine
			_tline(img, 25, 12, 30, 10, 3, col)           # horn
		"alchemy_table":
			_rect(img, 6, 23, 20, 3, col)                 # tabletop
			_rect(img, 8, 26, 2, 4, bg)
			_rect(img, 22, 26, 2, 4, bg)
			_disc(img, 16, 18, 4, Color("#9a6cff"))       # bubbling flask
			_rect(img, 15, 10, 2, 6, Color(0.82, 0.86, 0.92, 0.6))  # glass neck
			_disc(img, 14, 17, 1, Color(1, 1, 1, 0.7))    # shine
		_:
			_rect(img, 5, 16, 22, 3, col)                 # workbench top
			_rect(img, 7, 19, 2, 9, bg)                   # legs
			_rect(img, 23, 19, 2, 9, bg)
			_rect(img, 5, 16, 22, 1, lite)                # top shine
			_tline(img, 12, 16, 21, 9, 2, Color("#cfd6dd"))  # saw blade
			_disc(img, 11, 15, 2, Color("#7f6a4a"))       # saw handle

func _draw_armor(slot: String, img: Image, col: Color, bg: Color, lite: Color) -> void:
	match slot:
		"head":
			for y in range(7, 21):
				for x in range(8, 25):
					var dx := float(x - 16)
					var dy := float(y - 14)
					if dx * dx + dy * dy * 1.35 <= 60.0:
						_setp(img, x, y, col)
			_rect(img, 10, 17, 13, 4, col)        # neck guard
			_rect(img, 11, 14, 11, 2, bg)         # visor slit
			_rect(img, 11, 9, 11, 1, lite)        # crest shine
		"chest":
			_rect(img, 10, 9, 13, 16, col)        # torso plate
			_rect(img, 7, 10, 3, 8, col)          # left pauldron
			_rect(img, 23, 10, 3, 8, col)         # right pauldron
			_rect(img, 10, 9, 13, 2, lite)        # top shine
			_tline(img, 16, 11, 16, 24, 1, bg)    # center seam
			_rect(img, 10, 23, 13, 2, bg)         # waist band
		"legs":
			_rect(img, 9, 8, 14, 4, col)          # belt
			_rect(img, 9, 12, 6, 17, col)         # left greave
			_rect(img, 17, 12, 6, 17, col)        # right greave
			_rect(img, 9, 8, 14, 1, lite)
			_rect(img, 15, 12, 2, 17, bg)         # leg gap
		_:
			_disc(img, 16, 20, 7, col)            # accessory ring
			_disc(img, 16, 20, 4, bg)
			_disc(img, 16, 10, 3, lite)           # set gemstone


# ── Registry data ─────────────────────────────────────────────────────────────

## Raw ore: a rough grey rock lump with the metal glinting through, instead of a
## flat coloured cube — so "copper ore" reads as a mined chunk.
func _draw_ore(img: Image, col: Color, bg: Color, lite: Color) -> void:
	var rock := Color(0.40, 0.40, 0.45)
	var rock_d := Color(0.23, 0.23, 0.28)
	var rock_l := Color(0.56, 0.56, 0.61)
	_disc(img, 16, 18, 9, rock_d)            # shadow base
	_disc(img, 16, 17, 8, rock)              # lump body
	_disc(img, 22, 20, 4, rock_d)            # lower-right nub
	_disc(img, 22, 19, 3, rock)
	_disc(img, 12, 14, 4, rock_l)            # top-left lit facet
	# Embedded mineral in the ore colour + bright glints.
	for p: Vector2i in [Vector2i(14, 16), Vector2i(18, 15), Vector2i(16, 20), Vector2i(20, 21), Vector2i(13, 21)]:
		_disc(img, p.x, p.y, 1, col)
	_setp(img, 18, 15, lite)
	_setp(img, 16, 20, lite)
	_setp(img, 12, 13, Color(1, 1, 1, 0.9))  # specular sparkle


## Refined bar/ingot: a trapezoid front face + a lighter top slab so metal bars
## read as ingots, not gems.
func _draw_bar(img: Image, col: Color, bg: Color, lite: Color) -> void:
	for y in range(15, 26):                  # trapezoid front, wider at the base
		var t := float(y - 15) / 10.0
		var half := int(round(lerpf(8.0, 10.0, t)))
		_rect(img, 16 - half, y, half * 2, 1, col)
		_setp(img, 16 - half, y, bg)         # left edge shade
		_setp(img, 16 + half - 1, y, bg)     # right edge shade
	_rect(img, 6, 24, 20, 2, bg)             # grounded base shadow
	_rect(img, 8, 12, 16, 3, lite)           # top slab (lit face)
	_rect(img, 8, 12, 16, 1, lite.lightened(0.25))
	_rect(img, 8, 15, 16, 1, col.lerp(lite, 0.45))   # bevel between faces
	_tline(img, 11, 23, 19, 16, 1, lite.lightened(0.1))   # diagonal sheen


func _add(d: Dictionary) -> void:
	ITEMS[d["id"]] = d


func _build_items() -> void:
	# ---- Pickaxes / Axes ----
	_add({ "id": "pickaxe",        "name": "Picareta Inicial", "type": TYPE_TOOL, "stack": 1, "mine_speed": 1.0, "damage": 5,  "pick_tier": PICK_STARTER, "tool_kind": "pickaxe", "color": Color("#8899aa"), "bg": Color("#556677") })
	_add({ "id": "axe",            "name": "Machado Inicial",  "type": TYPE_TOOL, "stack": 1, "mine_speed": 1.0, "damage": 6,  "pick_tier": PICK_STARTER, "tool_kind": "axe",     "color": Color("#9aaa88"), "bg": Color("#556644") })
	_add({ "id": "copper_axe",     "name": "Machado de Cobre", "type": TYPE_TOOL, "stack": 1, "mine_speed": 1.6, "damage": 9,  "pick_tier": PICK_COPPER,  "tool_kind": "axe",     "color": Color("#d97a32"), "bg": Color("#8a4a20") })
	_add({ "id": "iron_axe",       "name": "Machado de Ferro", "type": TYPE_TOOL, "stack": 1, "mine_speed": 2.2, "damage": 13, "pick_tier": PICK_IRON,    "tool_kind": "axe",     "color": Color("#b09070"), "bg": Color("#705030") })
	_add({ "id": "copper_pickaxe", "name": "Picareta de Cobre","type": TYPE_TOOL, "stack": 1, "mine_speed": 1.6, "damage": 8,  "pick_tier": PICK_COPPER,  "tool_kind": "pickaxe", "color": Color("#d97a32"), "bg": Color("#8a4a20") })
	_add({ "id": "iron_pickaxe",   "name": "Picareta de Ferro","type": TYPE_TOOL, "stack": 1, "mine_speed": 2.2, "damage": 12, "pick_tier": PICK_IRON,    "tool_kind": "pickaxe", "color": Color("#b09070"), "bg": Color("#705030") })
	_add({ "id": "gold_pickaxe",   "name": "Picareta de Ouro", "type": TYPE_TOOL, "stack": 1, "mine_speed": 3.0, "damage": 15, "pick_tier": PICK_GOLD,    "tool_kind": "pickaxe", "color": Color("#f0c020"), "bg": Color("#a08000") })
	# --- ADDED: World & Exploration wave --- silver tier interpolated between iron (2.2/12) and gold (3.0/15)
	_add({ "id": "silver_pickaxe", "name": "Picareta de Prata","type": TYPE_TOOL, "stack": 1, "mine_speed": 2.6, "damage": 14, "pick_tier": PICK_IRON,    "tool_kind": "pickaxe", "color": Color("#cfe2ec"), "bg": Color("#7a96a8") })
	# --- ADDED: Bosses & Hardmode wave --- hardmode pickaxes (above gold).
	_add({ "id": "mithril_pickaxe",    "name": "Picareta de Mithril",    "type": TYPE_TOOL, "stack": 1, "mine_speed": 3.6, "damage": 18, "pick_tier": PICK_MITHRIL,    "tool_kind": "pickaxe", "color": Color("#3fe0c0"), "bg": Color("#1f8f7a") })
	_add({ "id": "adamantite_pickaxe", "name": "Picareta de Adamantita", "type": TYPE_TOOL, "stack": 1, "mine_speed": 4.2, "damage": 22, "pick_tier": PICK_ADAMANTITE, "tool_kind": "pickaxe", "color": Color("#ff5a8a"), "bg": Color("#aa2a55") })

	# ---- Swords ----
	_add({ "id": "sword",        "name": "Espada de Pedra",  "type": TYPE_WEAPON, "stack": 1, "damage": 15, "knockback": 6,  "attack_speed": 0.40, "color": Color("#8a8d92"), "bg": Color("#4a4d52") })
	_add({ "id": "copper_sword", "name": "Espada de Cobre",  "type": TYPE_WEAPON, "stack": 1, "damage": 22, "knockback": 7,  "attack_speed": 0.35, "color": Color("#d97a32"), "bg": Color("#8a4a20") })
	_add({ "id": "iron_sword",   "name": "Espada de Ferro",  "type": TYPE_WEAPON, "stack": 1, "damage": 32, "knockback": 8,  "attack_speed": 0.30, "color": Color("#aeb2bb"), "bg": Color("#5e626b") })
	# --- ADDED: fossils wave --- a crude bone blade lashed to a haft: a heavy, high-
	# knockback early-mid weapon, the combat payoff for fossil-dig bone_fragment.
	_add({ "id": "bone_blade",   "name": "Lâmina de Osso",   "type": TYPE_WEAPON, "stack": 1, "damage": 26, "knockback": 10, "attack_speed": 0.40, "color": Color("#e6dcc0"), "bg": Color("#8a7d5c") })
	_add({ "id": "gold_sword",   "name": "Espada de Ouro",   "type": TYPE_WEAPON, "stack": 1, "damage": 42, "knockback": 9,  "attack_speed": 0.28, "color": Color("#f0c020"), "bg": Color("#a08000") })
	# --- ADDED: World & Exploration wave --- silver sword between iron (32) and gold (42)
	_add({ "id": "silver_sword",  "name": "Espada de Prata",  "type": TYPE_WEAPON, "stack": 1, "damage": 37, "knockback": 8,  "attack_speed": 0.29, "color": Color("#cfe2ec"), "bg": Color("#7a96a8") })
	_add({ "id": "plasma_sword", "name": "Espada de Plasma", "type": TYPE_WEAPON, "stack": 1, "damage": 55, "knockback": 12, "attack_speed": 0.22, "color": Color("#44ddff"), "bg": Color("#2288aa") })
	# --- ADDED: Bosses & Hardmode wave --- hardmode swords (above gold/silver).
	_add({ "id": "mithril_sword",    "name": "Espada de Mithril",    "type": TYPE_WEAPON, "stack": 1, "damage": 48, "knockback": 10, "attack_speed": 0.26, "color": Color("#3fe0c0"), "bg": Color("#1f8f7a") })
	_add({ "id": "adamantite_sword", "name": "Espada de Adamantita", "type": TYPE_WEAPON, "stack": 1, "damage": 62, "knockback": 13, "attack_speed": 0.22, "color": Color("#ff5a8a"), "bg": Color("#aa2a55") })
	# Legendary drops from the optional Eco Primordial boss — one per playstyle.
	_add({ "id": "echo_blade", "name": "Lâmina do Eco", "type": TYPE_WEAPON, "stack": 1, "damage": 82, "knockback": 15, "attack_speed": 0.17, "color": Color("#8af0ff"), "bg": Color("#2a8aa0"), "lore": "Forjada do primeiro eco senciente de Core-9. Vibra com a memória do mundo." })
	_add({ "id": "echo_staff", "name": "Cajado do Eco", "type": TYPE_WEAPON, "stack": 1, "damage": 66, "attack_speed": 0.20, "ranged": true, "magic": true, "mana_cost": 11, "proj_speed": 540.0, "proj_color": Color(0.55, 1.0, 1.0), "color": Color("#8af0ff"), "bg": Color("#2a8aa0"), "lore": "Canaliza o eco do núcleo vivo em lanças de luz." })

	# ---- Ranged weapons (now consume ammo) ----
	# --- ADDED: Combat & Classes wave --- ammo_type names the ammo_kind a weapon needs.
	_add({ "id": "bow",          "name": "Arco de Caça",      "type": TYPE_WEAPON, "stack": 1, "damage": 16, "attack_speed": 0.45, "ranged": true, "ammo_type": "arrow",  "proj_speed": 360.0, "proj_color": Color(0.85, 0.95, 1.0), "color": Color("#b07a3a"), "bg": Color("#7a4f20") })
	_add({ "id": "iron_bow",     "name": "Arco de Ferro",     "type": TYPE_WEAPON, "stack": 1, "damage": 24, "attack_speed": 0.38, "ranged": true, "ammo_type": "arrow",  "proj_speed": 420.0, "proj_color": Color(0.85, 0.95, 1.0), "color": Color("#aeb2bb"), "bg": Color("#5e626b") })
	_add({ "id": "musket",       "name": "Mosquete",          "type": TYPE_WEAPON, "stack": 1, "damage": 35, "attack_speed": 0.55, "ranged": true, "ammo_type": "bullet", "proj_speed": 620.0, "proj_color": Color(1.0, 0.95, 0.7),  "color": Color("#8a6a40"), "bg": Color("#5a4528") })
	# --- ADDED: Bosses & Hardmode wave --- hardmode repeater (fast bullet weapon).
	_add({ "id": "adamantite_repeater", "name": "Repetidor de Adamantita", "type": TYPE_WEAPON, "stack": 1, "damage": 48, "attack_speed": 0.30, "ranged": true, "ammo_type": "bullet", "proj_speed": 720.0, "proj_color": Color(1.0, 0.7, 0.85), "color": Color("#ff5a8a"), "bg": Color("#aa2a55") })

	# ---- Magic weapons (consume mana) ----
	# --- ADDED: Combat & Classes wave --- magic:true + mana_cost. energy_staff is now magic.
	_add({ "id": "energy_staff", "name": "Cajado de Energia", "type": TYPE_WEAPON, "stack": 1, "damage": 30, "attack_speed": 0.40, "ranged": true, "magic": true, "mana_cost": 6,  "proj_speed": 440.0, "proj_color": Color(0.4, 1.0, 1.0),  "color": Color("#44ddff"), "bg": Color("#2288aa") })
	_add({ "id": "spark_wand",   "name": "Varinha de Faísca", "type": TYPE_WEAPON, "stack": 1, "damage": 20, "attack_speed": 0.30, "ranged": true, "magic": true, "mana_cost": 4,  "proj_speed": 480.0, "proj_color": Color(1.0, 0.9, 0.4),  "color": Color("#ffcc44"), "bg": Color("#aa8822") })
	_add({ "id": "frost_staff",  "name": "Cajado de Gelo",    "type": TYPE_WEAPON, "stack": 1, "damage": 42, "attack_speed": 0.45, "ranged": true, "magic": true, "mana_cost": 9,  "proj_speed": 400.0, "proj_color": Color(0.6, 0.9, 1.0),  "color": Color("#88ccff"), "bg": Color("#4488cc") })
	# --- ADDED: Bosses & Hardmode wave --- hardmode magic staff (mithril-tier).
	_add({ "id": "mithril_staff", "name": "Cajado de Mithril", "type": TYPE_WEAPON, "stack": 1, "damage": 52, "attack_speed": 0.38, "ranged": true, "magic": true, "mana_cost": 10, "proj_speed": 500.0, "proj_color": Color(0.3, 1.0, 0.85), "color": Color("#3fe0c0"), "bg": Color("#1f8f7a") })

	# ---- Blocks ----
	_add({ "id": "dirt",       "name": "Terra",     "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.DIRT,       "color": Color("#7a5230"), "bg": Color("#5a3a20") })
	_add({ "id": "grass",      "name": "Grama",     "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.GRASS,      "color": Color("#4a8f2a"), "bg": Color("#3a6f1a") })
	_add({ "id": "stone",      "name": "Pedra",     "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.STONE,      "color": Color("#6e6e6e"), "bg": Color("#4e4e4e") })
	_add({ "id": "sand",       "name": "Areia",     "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.SAND,       "color": Color("#c8b560"), "bg": Color("#a89540") })
	_add({ "id": "snow",       "name": "Neve",      "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.SNOW,       "color": Color("#e9f1fb"), "bg": Color("#9fb8d0") })
	_add({ "id": "coal_ore",   "name": "Carvão",    "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.COAL,       "color": Color("#3a3a3a"), "bg": Color("#1a1a1a") })
	_add({ "id": "copper_ore", "name": "Cobre",     "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.COPPER_ORE, "color": Color("#c47030"), "bg": Color("#8a4a20") })
	_add({ "id": "iron_ore",   "name": "Ferro",     "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.IRON_ORE,   "color": Color("#a07850"), "bg": Color("#806040") })
	_add({ "id": "gold_ore",   "name": "Ouro",      "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.GOLD_ORE,   "color": Color("#d4a800"), "bg": Color("#b48800") })
	# --- ADDED: World & Exploration wave ---
	_add({ "id": "silver_ore", "name": "Prata",     "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.SILVER_ORE, "color": Color("#c4c8d0"), "bg": Color("#808890") })
	# --- ADDED: Bosses & Hardmode wave --- hardmode ore blocks.
	_add({ "id": "mithril_ore",    "name": "Mithril",    "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.MITHRIL_ORE,    "color": Color("#3fe0c0"), "bg": Color("#1f8f7a") })
	_add({ "id": "adamantite_ore", "name": "Adamantita", "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.ADAMANTITE_ORE, "color": Color("#ff5a8a"), "bg": Color("#aa2a55") })
	_add({ "id": "obsidian",   "name": "Obsidiana", "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.OBSIDIAN,   "color": Color("#1a0a2e"), "bg": Color("#0d0518") })
	_add({ "id": "ash",        "name": "Cinzas",    "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.ASH,        "color": Color("#4a3a3a"), "bg": Color("#2a1a1a") })
	_add({ "id": "hellstone",  "name": "Pedra Infernal", "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.HELLSTONE, "color": Color("#cc3300"), "bg": Color("#882200") })
	_add({ "id": "wood",       "name": "Madeira",   "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.WOOD,       "color": Color("#6e4a22"), "bg": Color("#3e2a14") })
	_add({ "id": "leaves",     "name": "Folhas",    "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.LEAVES,     "color": Color("#3a7a2a"), "bg": Color("#1e3e14") })
	# --- ADDED: Terraria-style trees --- plant an acorn on a grass-type top to grow a tree.
	_add({ "id": "acorn",      "name": "Bolota",    "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.SAPLING,    "color": Color("#8a5a2a"), "bg": Color("#5a3a18") })
	_add({ "id": "plank",      "name": "Tábua",     "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.PLANK,      "color": Color("#a07840"), "bg": Color("#7a5a30") })
	# --- ADDED: ladder wave --- climbable wooden ladder; cheap hand-craft from wood.
	_add({ "id": "ladder",     "name": "Escada",    "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.LADDER,     "color": Color("#9a6a32"), "bg": Color("#5e4020") })
	_add({ "id": "chest",      "name": "Baú",       "type": TYPE_BLOCK, "stack": 50, "block_id": Blocks.CHEST,      "color": Color("#c89040"), "bg": Color("#8a6020") })
	# --- ADDED: desert + furniture + alien-biome wave ---
	# Placeable blocks for the new content. Cactus is a desert plant; bed +
	# rain collector are crafted furniture; the alien_* trio + alien_crystal are
	# the new biome terrain (drops match Blocks.<X>.drop so mining returns them).
	_add({ "id": "cactus",         "name": "Cacto",             "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.CACTUS,         "color": Color("#4f8a3a"), "bg": Color("#2f5a22") })
	_add({ "id": "bed",            "name": "Cama",              "type": TYPE_BLOCK, "stack": 10, "block_id": Blocks.BED,            "color": Color("#b04a4a"), "bg": Color("#702a2a") })
	_add({ "id": "rain_collector", "name": "Coletor de Chuva",  "type": TYPE_BLOCK, "stack": 10, "block_id": Blocks.RAIN_COLLECTOR, "color": Color("#7a6a4a"), "bg": Color("#4a3e28") })
	_add({ "id": "alien_grass",    "name": "Grama Alienígena",  "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.ALIEN_GRASS,    "color": Color("#2fae9a"), "bg": Color("#1a6e60") })
	_add({ "id": "alien_dirt",     "name": "Terra Alienígena",  "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.ALIEN_DIRT,     "color": Color("#4a3a6a"), "bg": Color("#2e2444") })
	_add({ "id": "alien_stone",    "name": "Pedra Alienígena",  "type": TYPE_BLOCK, "stack": 99, "block_id": Blocks.ALIEN_STONE,    "color": Color("#3a4a6e"), "bg": Color("#222e46") })

	# ---- Workstations ----
	_add({ "id": "workbench", "name": "Bancada de Trabalho", "type": TYPE_BLOCK, "stack": 50, "block_id": Blocks.WORKBENCH,     "station": "workbench", "color": Color("#a06030"), "bg": Color("#6a4020") })
	_add({ "id": "furnace",   "name": "Fornalha",            "type": TYPE_BLOCK, "stack": 50, "block_id": Blocks.FURNACE,       "station": "furnace",   "color": Color("#666666"), "bg": Color("#333333") })
	_add({ "id": "anvil",     "name": "Bigorna",             "type": TYPE_BLOCK, "stack": 50, "block_id": Blocks.ANVIL,         "station": "anvil",     "color": Color("#444458"), "bg": Color("#22222e") })
	_add({ "id": "alchemy_table", "name": "Mesa de Alquimia","type": TYPE_BLOCK, "stack": 10, "block_id": Blocks.ALCHEMY_TABLE, "station": "alchemy",   "color": Color("#9955dd"), "bg": Color("#4a2080") })

	# ---- Light ----
	_add({ "id": "torch", "name": "Tocha", "type": TYPE_LIGHT, "stack": 99, "block_id": Blocks.TORCH_BLOCK, "color": Color("#ffaa22"), "bg": Color("#cc8800") })
	# --- ADDED: Combat & Classes wave --- campfire: placeable warm light + cozy regen aura.
	_add({ "id": "campfire", "name": "Fogueira", "type": TYPE_LIGHT, "stack": 30, "block_id": Blocks.CAMPFIRE, "color": Color("#ff7722"), "bg": Color("#aa4400") })

	# ---- Consumables ----
	_add({ "id": "health_potion", "name": "Poção de Vida", "type": TYPE_CONSUMABLE, "stack": 30, "heal": 50, "color": Color("#ff4466"), "bg": Color("#aa2244") })
	# --- ADDED: Surface animals wave --- food hunted from sheep. Raw meat heals a
	# little (eaten via the same heal path as potions); cooking it at the furnace
	# turns it into a roast that heals more. Mirrors Terraria's hunt-and-cook loop.
	_add({ "id": "carne",        "name": "Carne Crua",   "type": TYPE_CONSUMABLE, "stack": 30, "heal": 15, "color": Color("#d76a72"), "bg": Color("#8a3a40") })
	_add({ "id": "carne_assada", "name": "Carne Assada",  "type": TYPE_CONSUMABLE, "stack": 30, "heal": 40, "color": Color("#b5703a"), "bg": Color("#73431e") })
	# --- ADDED: foraging wave --- wild berries foraged from surface berry bushes
	# (Blocks.BERRY_BUSH). Eaten via the same heal path as carne/potions; a light snack
	# that heals a little, so the surface offers a renewable-feeling food source.
	_add({ "id": "berry",        "name": "Fruta Silvestre", "type": TYPE_CONSUMABLE, "stack": 30, "heal": 12, "color": Color("#d23a4a"), "bg": Color("#7a1f2a") })
	# --- ADDED: fishing wave --- catches from the fishing rod. Raw fish heals a little and
	# cooks at a furnace into a roast (mirrors the carne→carne_assada loop); the golden fish
	# is a rare, valuable catch; the old boot is flavourful junk you'll reel up now and then.
	_add({ "id": "peixe",         "name": "Peixe Cru",     "type": TYPE_CONSUMABLE, "stack": 30, "heal": 14, "value": 4,  "color": Color("#8fb8cc"), "bg": Color("#3a5a6a") })
	_add({ "id": "peixe_assado",  "name": "Peixe Assado",  "type": TYPE_CONSUMABLE, "stack": 30, "heal": 35, "value": 9,  "color": Color("#c8893f"), "bg": Color("#7a4f20") })
	_add({ "id": "peixe_dourado", "name": "Peixe Dourado", "type": TYPE_CONSUMABLE, "stack": 20, "heal": 45, "value": 30, "color": Color("#ffd23f"), "bg": Color("#a07d10"), "lore": "Um peixe lendário que reluz como ouro vivo." })
	_add({ "id": "bota_velha",    "name": "Bota Velha",    "type": TYPE_MATERIAL,   "stack": 30, "value": 1,  "color": Color("#6a4a2a"), "bg": Color("#3a2616"), "lore": "Alguém perdeu isto no fundo da água. Que decepção." })
	# --- ADDED: farming wave --- plant the seed (places a crop on soil); it matures and is
	# harvested for an edible tuber. Seeds drop from wildflowers, so farming is renewable.
	_add({ "id": "semente",       "name": "Semente",       "type": TYPE_BLOCK,      "stack": 99, "block_id": Blocks.CROP_SEEDLING, "color": Color("#7a6a3a"), "bg": Color("#4a3e22") })
	_add({ "id": "tuberculo",     "name": "Tubérculo",     "type": TYPE_CONSUMABLE, "stack": 30, "heal": 25, "value": 6, "color": Color("#e0913a"), "bg": Color("#8a521c") })
	# --- ADDED: beehive wave --- mined from wild hives; a sweet snack that heals.
	_add({ "id": "honey",         "name": "Mel",           "type": TYPE_CONSUMABLE, "stack": 30, "heal": 18, "value": 5, "color": Color("#f0b22a"), "bg": Color("#9a6e12") })
	# --- ADDED: cooking wave --- cooked dishes that tie the foraged/hunted foods together:
	# a hearty stew (the big surface heal) and a sweet jam. Crafted at a furnace.
	_add({ "id": "ensopado",      "name": "Ensopado",      "type": TYPE_CONSUMABLE, "stack": 10, "heal": 70, "value": 14, "color": Color("#c2702e"), "bg": Color("#6a3c16") })
	_add({ "id": "geleia",        "name": "Geleia",        "type": TYPE_CONSUMABLE, "stack": 20, "heal": 35, "value": 9,  "color": Color("#d23a5a"), "bg": Color("#7a1f33") })
	_add({ "id": "coin",          "name": "Moeda",         "type": TYPE_MATERIAL,   "stack": 999, "color": Color("#ffdd44"), "bg": Color("#aa9922") })

	# ---- Ammo ----
	# --- ADDED: Combat & Classes wave --- ammo_kind matches a weapon's ammo_type.
	# proj_bonus adds flat damage on top of the weapon's damage; proj_color tints the shot.
	_add({ "id": "wooden_arrow", "name": "Flecha de Madeira", "type": TYPE_AMMO, "stack": 99, "ammo_kind": "arrow",  "proj_bonus": 0, "proj_speed": 0.0,   "proj_color": Color(0.85, 0.7, 0.45), "color": Color("#8a5c2a"), "bg": Color("#5a3a14") })
	_add({ "id": "iron_arrow",   "name": "Flecha de Ferro",   "type": TYPE_AMMO, "stack": 99, "ammo_kind": "arrow",  "proj_bonus": 5, "proj_speed": 60.0,  "proj_color": Color(0.9, 0.95, 1.0),  "color": Color("#b8c0cc"), "bg": Color("#708090") })
	# --- ADDED: Surface animals wave --- feathered arrow: fletched from bird feathers
	# (+wood). Flies a touch faster/straighter than the plain wooden arrow. Any bow
	# fires it (ammo_kind "arrow"), so feathers feed the ranged loop.
	_add({ "id": "feather_arrow", "name": "Flecha Emplumada", "type": TYPE_AMMO, "stack": 99, "ammo_kind": "arrow",  "proj_bonus": 2, "proj_speed": 40.0,  "proj_color": Color(0.92, 0.96, 1.0), "color": Color("#cfd8e2"), "bg": Color("#7a8898") })
	_add({ "id": "bullet",       "name": "Bala",              "type": TYPE_AMMO, "stack": 99, "ammo_kind": "bullet", "proj_bonus": 7, "proj_speed": 120.0, "proj_color": Color(1.0, 0.95, 0.7),  "color": Color("#d0c060"), "bg": Color("#8a7a30") })

	# ---- Boss summon items ----
	_add({ "id": "old_battery",  "name": "Bateria Velha",      "type": TYPE_SPECIAL, "stack": 1, "color": Color("#55aa55"), "bg": Color("#337733"), "lore": "Uma célula de energia antiga. Pulsa com uma frequência familiar nas Cavernas..." })
	_add({ "id": "mech_heart",   "name": "Coração Mecânico",   "type": TYPE_SPECIAL, "stack": 1, "color": Color("#cc8844"), "bg": Color("#886622"), "lore": "O coração pulsante de uma máquina ancestral." })
	_add({ "id": "deep_invoker", "name": "Invocador Profundo", "type": TYPE_SPECIAL, "stack": 1, "color": Color("#ff2244"), "bg": Color("#aa1133"), "lore": "Um artefato proibido que sussurra no escuro." })
	# --- ADDED: Bosses & Hardmode wave --- endgame summon. Only works in the
	# underworld; on the boss's death the world enters hardmode.
	_add({ "id": "flesh_idol", "name": "Ídolo de Carne", "type": TYPE_SPECIAL, "stack": 1, "color": Color("#c0394b"), "bg": Color("#6e1822"), "lore": "Pulsa quente nas profundezas. Usá-lo no Inferno desperta o Devorador de Mundos — e muda o mundo para sempre." })
	# Summons the optional legendary boss (post-hardmode: needs Aetherium Puro + Essência).
	_add({ "id": "echo_core", "name": "Núcleo Primordial", "type": TYPE_SPECIAL, "stack": 1, "color": Color("#8af0ff"), "bg": Color("#2a6a8a"), "lore": "Um fragmento do primeiro Aetherium desperto. Usá-lo invoca o Eco Primordial." })

	# ---- Boss drops / progression materials ----
	_add({ "id": "advanced_iron",   "name": "Ferro Avançado",      "type": TYPE_MATERIAL, "stack": 30, "color": Color("#b0c0d0"), "bg": Color("#708090") })
	_add({ "id": "brass_fragment",  "name": "Fragmento de Latão",  "type": TYPE_MATERIAL, "stack": 30, "color": Color("#ccaa44"), "bg": Color("#aa8822") })
	_add({ "id": "lore_tablet",     "name": "Tabuleta Antiga",     "type": TYPE_SPECIAL,  "stack": 5,  "color": Color("#8888cc"), "bg": Color("#5555aa"), "lore": "Registros da civilização antes do Cataclismo de Silício." })
	# value 0 → unsellable: it is the single victory key (World._check_victory needs
	# one carried to the surface), drops only once from the eye boss, and has no recipe;
	# selling it would otherwise soft-lock the run.
	_add({ "id": "light_artifact",  "name": "Artefato de Luz",     "type": TYPE_SPECIAL,  "stack": 1,  "value": 0, "color": Color("#ffffff"), "bg": Color("#aaddff"), "lore": "A essência purificada do Núcleo." })
	_add({ "id": "crystal_fragment","name": "Fragmento de Cristal","type": TYPE_SPECIAL,  "stack": 10, "color": Color("#aa44ff"), "bg": Color("#7722cc") })
	# --- ADDED: Bosses & Hardmode wave --- boss-gated materials.
	# demon_soul drops from underworld enemies / the flesh-wall; used to forge the
	# flesh idol and as a hardmode crafting reagent. world_essence drops from the
	# flesh-wall itself and gates the very top-tier hardmode gear.
	_add({ "id": "demon_soul",    "name": "Alma Demoníaca",   "type": TYPE_MATERIAL, "stack": 30, "color": Color("#ff7733"), "bg": Color("#aa3311") })
	_add({ "id": "world_essence", "name": "Essência do Mundo", "type": TYPE_SPECIAL,  "stack": 10, "color": Color("#ff5577"), "bg": Color("#aa1133"), "lore": "O coração desperto do mundo. Forja apenas o equipamento mais poderoso." })
	# --- ADDED: O Eco de Core-9 wave --- Aetherium line + recovered data chip. Quests
	# reference these exact ids. Raw glows cyan; pure is a brighter cyan-white fragment.
	_add({ "id": "aetherium_raw",  "name": "Aetherium Bruto", "type": TYPE_MATERIAL, "stack": 99, "color": Color("#34e0e8"), "bg": Color("#0e6a72") })
	_add({ "id": "aetherium_pure", "name": "Aetherium Puro",  "type": TYPE_MATERIAL, "stack": 99, "color": Color("#bdf6ff"), "bg": Color("#3aa6c0") })
	_add({ "id": "data_terminal",  "name": "Terminal de Dados","type": TYPE_SPECIAL,  "stack": 10, "color": Color("#46e87a"), "bg": Color("#155a2c"), "lore": "Um chip de dados recuperado das profundezas. Ainda guarda os ecos do Núcleo." })
	# --- ADDED: fossils wave --- petrified bone chipped from a fossil dig-site. The
	# remains of the great creatures that roamed Core-9 long before the colony came.
	_add({ "id": "bone_fragment", "name": "Fragmento Fóssil", "type": TYPE_MATERIAL, "stack": 99, "color": Color("#e6dcc0"), "bg": Color("#8a7d5c"), "lore": "Osso petrificado de uma criatura primordial de Core-9. Resistiu a eras — e à Corrupção." })
	# --- ADDED: alien-biome wave --- glowing crystal mined from the alien biome (Blocks.ALIEN_CRYSTAL).
	_add({ "id": "alien_crystal", "name": "Cristal Alienígena", "type": TYPE_MATERIAL, "stack": 99, "color": Color("#7fffd8"), "bg": Color("#1f8f7a"), "lore": "Um cristal que pulsa com uma luz que não é deste mundo." })

	# ---- Crafting materials ----
	_add({ "id": "wire", "name": "Fio Elétrico", "type": TYPE_MATERIAL, "stack": 50, "color": Color("#44cc44"), "bg": Color("#228822") })
	# --- ADDED: Surface animals wave --- loot hunted from passive surface fauna.
	# Wool (from sheep) and feathers (from birds) are stacking craft materials;
	# feathers craft into wooden arrows (mirror of the wood->arrow recipe).
	_add({ "id": "wool",    "name": "Lã",   "type": TYPE_MATERIAL, "stack": 99, "color": Color("#ece8de"), "bg": Color("#b8b2a4") })
	_add({ "id": "feather", "name": "Pena", "type": TYPE_MATERIAL, "stack": 99, "color": Color("#e8eef4"), "bg": Color("#9fb0c0") })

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
	# --- ADDED: Bosses & Hardmode wave --- hardmode armor sets (above gold).
	_add({ "id": "mithril_helmet", "name": "Elmo de Mithril",    "type": TYPE_SPECIAL, "stack": 1, "slot": "head",  "defense": 8,  "mine_bonus": 0.25, "color": Color("#3fe0c0"), "bg": Color("#1f8f7a") })
	_add({ "id": "mithril_chest",  "name": "Peitoral de Mithril","type": TYPE_SPECIAL, "stack": 1, "slot": "chest", "defense": 11, "maxhp_bonus": 30,  "color": Color("#3fe0c0"), "bg": Color("#1f8f7a") })
	_add({ "id": "mithril_legs",   "name": "Grevas de Mithril",  "type": TYPE_SPECIAL, "stack": 1, "slot": "legs",  "defense": 7,  "move_bonus": 0.12, "color": Color("#3fe0c0"), "bg": Color("#1f8f7a") })
	_add({ "id": "adamantite_helmet", "name": "Elmo de Adamantita",    "type": TYPE_SPECIAL, "stack": 1, "slot": "head",  "defense": 11, "crit_bonus": 0.06, "color": Color("#ff5a8a"), "bg": Color("#aa2a55") })
	_add({ "id": "adamantite_chest",  "name": "Peitoral de Adamantita","type": TYPE_SPECIAL, "stack": 1, "slot": "chest", "defense": 15, "maxhp_bonus": 45,  "color": Color("#ff5a8a"), "bg": Color("#aa2a55") })
	_add({ "id": "adamantite_legs",   "name": "Grevas de Adamantita",  "type": TYPE_SPECIAL, "stack": 1, "slot": "legs",  "defense": 10, "move_bonus": 0.18, "color": Color("#ff5a8a"), "bg": Color("#aa2a55") })
	# --- ADDED: fossils wave --- early-tier BONE armor set from fossil-dig bone_fragment;
	# ~copper-tier defense with a survival lean (chest +maxhp), the "endured the Corrupção"
	# resilience theme. Completes the fossil gear tree (material → accessory + weapon + armor).
	_add({ "id": "bone_helmet", "name": "Elmo Primal",     "type": TYPE_SPECIAL, "stack": 1, "slot": "head",  "defense": 2, "color": Color("#e6dcc0"), "bg": Color("#8a7d5c") })
	_add({ "id": "bone_chest",  "name": "Peitoral Primal", "type": TYPE_SPECIAL, "stack": 1, "slot": "chest", "defense": 3, "maxhp_bonus": 15, "color": Color("#e6dcc0"), "bg": Color("#8a7d5c") })
	_add({ "id": "bone_legs",   "name": "Grevas Primais",  "type": TYPE_SPECIAL, "stack": 1, "slot": "legs",  "defense": 2, "color": Color("#e6dcc0"), "bg": Color("#8a7d5c") })

	# ---- Accessories ----
	_add({ "id": "speed_boots", "name": "Botas de Vento",       "type": TYPE_SPECIAL, "stack": 1, "slot": "accessory", "move_bonus": 0.15, "color": Color("#88ccff"), "bg": Color("#4488aa") })
	_add({ "id": "miner_charm", "name": "Amuleto do Minerador", "type": TYPE_SPECIAL, "stack": 1, "slot": "accessory", "mine_bonus": 0.25, "color": Color("#ffcc44"), "bg": Color("#aa8822") })
	# --- ADDED: Combat & Classes wave --- new accessories use new aggregation fields
	# (mana_bonus, mana_regen_bonus, crit_bonus, jump_bonus, regen) wired into Player/Equipment.
	_add({ "id": "mana_band",     "name": "Bracelete Arcano",   "type": TYPE_SPECIAL, "stack": 1, "slot": "accessory", "mana_bonus": 20, "mana_regen_bonus": 1.5, "color": Color("#6688ff"), "bg": Color("#3344aa") })
	_add({ "id": "lucky_charm",   "name": "Trevo da Sorte",     "type": TYPE_SPECIAL, "stack": 1, "slot": "accessory", "crit_bonus": 0.10, "color": Color("#44dd66"), "bg": Color("#229944") })
	_add({ "id": "cloud_anklet",  "name": "Tornozeleira da Nuvem","type": TYPE_SPECIAL, "stack": 1, "slot": "accessory", "jump_bonus": 0.30, "move_bonus": 0.05, "color": Color("#cce8ff"), "bg": Color("#88aacc") })
	_add({ "id": "vitality_band", "name": "Amuleto da Vitalidade","type": TYPE_SPECIAL, "stack": 1, "slot": "accessory", "maxhp_bonus": 25, "regen": 1.0, "color": Color("#ff5577"), "bg": Color("#aa2244") })
	_add({ "id": "iron_shield",   "name": "Escudo de Ferro",    "type": TYPE_SPECIAL, "stack": 1, "slot": "accessory", "defense": 4, "color": Color("#9aa0aa"), "bg": Color("#5a6066") })
	# --- ADDED: Bosses & Hardmode wave --- endgame accessory forged from world essence.
	_add({ "id": "world_emblem", "name": "Emblema do Mundo", "type": TYPE_SPECIAL, "stack": 1, "slot": "accessory", "defense": 4, "crit_bonus": 0.12, "move_bonus": 0.10, "maxhp_bonus": 20, "color": Color("#ff5577"), "bg": Color("#aa1133") })
	# Aetherium accessory — a crafting payoff for the now-abundant Aetherium from geodes/
	# gardens/flesh chambers, so the sentient ore is worth hauling up beyond the quests.
	_add({ "id": "aetherium_core", "name": "Núcleo de Aetherium", "type": TYPE_SPECIAL, "stack": 1, "slot": "accessory", "mana_bonus": 30, "mana_regen_bonus": 1.5, "crit_bonus": 0.06, "color": Color("#34e0e8"), "bg": Color("#0e6a72"), "lore": "Um fragmento do minério senciente. Pulsa com a energia do Núcleo — e amplia a sua." })
	# --- ADDED: fossils wave --- bone accessory: a survival payoff for the bone_fragment
	# mined from fossil dig-sites (resilience of the creatures that endured the Corrupção).
	_add({ "id": "primal_totem", "name": "Totem Primal", "type": TYPE_SPECIAL, "stack": 1, "slot": "accessory", "defense": 5, "maxhp_bonus": 20, "regen": 1.0, "color": Color("#e6dcc0"), "bg": Color("#8a7d5c"), "lore": "Osso da era primordial de Core-9. Quem o carrega herda a resiliência das criaturas que sobreviveram à Corrupção." })

	# ---- Potions ----
	_add({ "id": "potion_speed",   "name": "Elixir Veloz",        "type": TYPE_CONSUMABLE, "stack": 20, "buff_id": "alchemy_swift",  "color": Color("#44ffcc"), "bg": Color("#228866") })
	_add({ "id": "potion_defense", "name": "Elixir de Escudo",    "type": TYPE_CONSUMABLE, "stack": 20, "buff_id": "alchemy_shield", "color": Color("#4488ff"), "bg": Color("#224488") })
	_add({ "id": "potion_mining",  "name": "Elixir do Minerador", "type": TYPE_CONSUMABLE, "stack": 20, "buff_id": "mine_haste",     "color": Color("#aaff44"), "bg": Color("#558822") })
	_add({ "id": "potion_regen",   "name": "Elixir de Cura",      "type": TYPE_CONSUMABLE, "stack": 20, "buff_id": "alchemy_regen",  "color": Color("#ff88cc"), "bg": Color("#882244") })
	# --- ADDED: Combat & Classes wave --- class/combat potions linked to new buffs.
	_add({ "id": "potion_archery",  "name": "Poção de Arquearia", "type": TYPE_CONSUMABLE, "stack": 20, "buff_id": "archery",     "color": Color("#caff66"), "bg": Color("#6a8a22") })
	_add({ "id": "potion_magic",    "name": "Poção de Magia",     "type": TYPE_CONSUMABLE, "stack": 20, "buff_id": "magic_power", "color": Color("#aa66ff"), "bg": Color("#5522aa") })
	_add({ "id": "potion_ironskin", "name": "Poção Pele de Ferro","type": TYPE_CONSUMABLE, "stack": 20, "buff_id": "ironskin",    "color": Color("#cccccc"), "bg": Color("#777777") })
	_add({ "id": "potion_lifeforce","name": "Poção Vital",        "type": TYPE_CONSUMABLE, "stack": 20, "buff_id": "lifeforce",   "color": Color("#ff5577"), "bg": Color("#aa1133") })

	# ---- Alchemy ingredients ----
	_add({ "id": "herb_green",  "name": "Erva Verde",     "type": TYPE_MATERIAL, "stack": 50, "color": Color("#44dd44"), "bg": Color("#226622") })
	_add({ "id": "herb_blue",   "name": "Erva Azul",      "type": TYPE_MATERIAL, "stack": 50, "color": Color("#4488ff"), "bg": Color("#224488") })
	_add({ "id": "herb_red",    "name": "Erva Vermelha",  "type": TYPE_MATERIAL, "stack": 50, "color": Color("#ff4444"), "bg": Color("#882222") })
	_add({ "id": "mushroom",    "name": "Cogumelo",       "type": TYPE_MATERIAL, "stack": 50, "color": Color("#ddbb88"), "bg": Color("#886644") })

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
	_add({ "id": "life_crystal", "name": "Cristal de Vida", "type": TYPE_SPECIAL, "stack": 99, "color": Color("#ff3a6a"), "bg": Color("#aa1133"), "lore": "Aumenta permanentemente a vida máxima em 20." })
	_add({ "id": "mana_crystal", "name": "Cristal de Mana", "type": TYPE_SPECIAL, "stack": 99, "color": Color("#4488ff"), "bg": Color("#224488"), "lore": "Aumenta permanentemente a mana máxima em 20." })
	# --- ADDED: recall item --- a reusable Magic-Mirror-style warp back to the surface spawn.
	_add({ "id": "recall_mirror", "name": "Espelho de Retorno", "type": TYPE_SPECIAL, "stack": 1, "color": Color("#bfeaff"), "bg": Color("#5a8aa8"), "lore": "Um caco espelhado da Aethel. Use-o para voltar à superfície num lampejo de luz." })
	# --- ADDED: fishing wave --- a reusable rod. Like the recall mirror it isn't consumed:
	# USE it (tecla de usar) while near surface water to cast a line and reel in a catch.
	_add({ "id": "fishing_rod", "name": "Vara de Pesca", "type": TYPE_SPECIAL, "stack": 1, "fishing": true, "color": Color("#9a6a32"), "bg": Color("#5a3a18"), "lore": "Use perto da água para lançar a linha e fisgar peixes." })
	# --- ADDED: desert + survival wave --- a reusable canteen. NOT consumed on use:
	# the drinking/hydration effect is handled by the Player/Survival agents, which
	# detect the "canteen" flag. Refilled at water (logic handled elsewhere).
	_add({ "id": "cantil", "name": "Cantil", "type": TYPE_CONSUMABLE, "stack": 1, "canteen": true, "color": Color("#5a86b0"), "bg": Color("#6a4a2a"), "lore": "Um cantil de couro. Encha-o com água para matar a sede em viagem." })
	# Fallen Stars rain at night; craft into a Mana Crystal at the workbench.
	_add({ "id": "fallen_star", "name": "Estrela Cadente", "type": TYPE_MATERIAL, "stack": 50, "color": Color("#fff2a0"), "bg": Color("#ccaa44") })
	# Smelted metal bars (parallel path; existing ore recipes left untouched).
	_add({ "id": "copper_bar", "name": "Barra de Cobre", "type": TYPE_MATERIAL, "stack": 99, "color": Color("#d98a4a"), "bg": Color("#8a4a20") })
	_add({ "id": "iron_bar",   "name": "Barra de Ferro", "type": TYPE_MATERIAL, "stack": 99, "color": Color("#c0c0c8"), "bg": Color("#707078") })
	_add({ "id": "gold_bar",   "name": "Barra de Ouro",  "type": TYPE_MATERIAL, "stack": 99, "color": Color("#e8c020"), "bg": Color("#a08000") })
	# --- ADDED: World & Exploration wave ---
	_add({ "id": "silver_bar", "name": "Barra de Prata", "type": TYPE_MATERIAL, "stack": 99, "color": Color("#d0d4dc"), "bg": Color("#808890") })
	# --- ADDED: Bosses & Hardmode wave --- hardmode bars.
	_add({ "id": "mithril_bar",    "name": "Barra de Mithril",    "type": TYPE_MATERIAL, "stack": 99, "color": Color("#5fffe0"), "bg": Color("#1f8f7a") })
	_add({ "id": "adamantite_bar", "name": "Barra de Adamantita", "type": TYPE_MATERIAL, "stack": 99, "color": Color("#ff7aa5"), "bg": Color("#aa2a55") })


func _build_recipes() -> void:
	# Hand crafting (station "")
	RECIPES["torch"]     = { "station": "", "materials": { "coal_ore": 1, "dirt": 1 }, "yield": 1 }
	RECIPES["plank"]     = { "station": "", "materials": { "wood": 1 }, "yield": 4 }
	RECIPES["workbench"] = { "station": "", "materials": { "plank": 10 }, "yield": 1 }
	RECIPES["chest"]     = { "station": "", "materials": { "plank": 8 }, "yield": 1 }
	RECIPES["ladder"]    = { "station": "", "materials": { "wood": 1 }, "yield": 4 }
	RECIPES["log_cart"]  = { "station": "", "materials": { "wood": 8 }, "yield": 1 }
	RECIPES["herb_green"]= { "station": "", "materials": { "leaves": 3 }, "yield": 1 }
	RECIPES["herb_blue"] = { "station": "", "materials": { "leaves": 4 }, "yield": 1 }
	RECIPES["herb_red"]  = { "station": "", "materials": { "leaves": 6 }, "yield": 1 }
	RECIPES["mushroom"]  = { "station": "", "materials": { "dirt": 4, "coal_ore": 1 }, "yield": 1 }

	# Workbench
	RECIPES["axe"]            = { "station": "workbench", "materials": { "wood": 8, "stone": 3 }, "yield": 1 }
	RECIPES["furnace"]        = { "station": "workbench", "materials": { "stone": 20, "coal_ore": 5, "plank": 4 }, "yield": 1 }
	RECIPES["copper_pickaxe"] = { "station": "workbench", "materials": { "copper_ore": 12, "stone": 5 }, "yield": 1 }
	RECIPES["copper_sword"]   = { "station": "workbench", "materials": { "copper_ore": 10, "stone": 3 }, "yield": 1 }
	RECIPES["bone_blade"]     = { "station": "workbench", "materials": { "bone_fragment": 12, "wood": 8 }, "yield": 1 }
	RECIPES["bone_helmet"]    = { "station": "workbench", "materials": { "bone_fragment": 8 }, "yield": 1 }
	RECIPES["bone_chest"]     = { "station": "workbench", "materials": { "bone_fragment": 14 }, "yield": 1 }
	RECIPES["bone_legs"]      = { "station": "workbench", "materials": { "bone_fragment": 10 }, "yield": 1 }
	RECIPES["bow"]            = { "station": "workbench", "materials": { "wood": 14, "plank": 6, "wire": 2 }, "yield": 1 }
	# --- ADDED: Combat & Classes wave --- arrows + campfire at the workbench.
	RECIPES["wooden_arrow"]   = { "station": "workbench", "materials": { "wood": 1 }, "yield": 5 }
	# --- ADDED: Surface animals wave --- fletch feathers (+wood) into arrows at the
	# workbench, mirroring the wood->arrow recipe (the feather payoff for hunting birds).
	RECIPES["feather_arrow"]  = { "station": "workbench", "materials": { "feather": 1, "wood": 1 }, "yield": 5 }
	RECIPES["campfire"]       = { "station": "workbench", "materials": { "wood": 8, "torch": 3 }, "yield": 1 }
	RECIPES["spark_wand"]     = { "station": "workbench", "materials": { "wood": 8, "crystal_fragment": 1, "coal_ore": 3 }, "yield": 1 }
	RECIPES["copper_axe"]     = { "station": "workbench", "materials": { "copper_ore": 10, "stone": 3 }, "yield": 1 }
	RECIPES["health_potion"]  = { "station": "workbench", "materials": { "crystal_fragment": 1, "coal_ore": 3 }, "yield": 1 }
	RECIPES["old_battery"]    = { "station": "workbench", "materials": { "copper_ore": 10, "coal_ore": 5, "wire": 3 }, "yield": 1 }
	RECIPES["copper_helmet"]  = { "station": "workbench", "materials": { "copper_ore": 10 }, "yield": 1 }
	RECIPES["copper_chest"]   = { "station": "workbench", "materials": { "copper_ore": 15 }, "yield": 1 }
	RECIPES["copper_legs"]    = { "station": "workbench", "materials": { "copper_ore": 12 }, "yield": 1 }
	RECIPES["alchemy_table"]  = { "station": "workbench", "materials": { "plank": 20, "crystal_fragment": 3, "coal_ore": 5 }, "yield": 1 }
	RECIPES["slime_saddle"]   = { "station": "workbench", "materials": { "plank": 15, "coal_ore": 5 }, "yield": 1 }
	# --- ADDED: desert + furniture + survival wave --- bed (wood + wool), rain
	# collector (wood + iron bar), and the reusable canteen (iron bar).
	RECIPES["bed"]            = { "station": "workbench", "materials": { "wood": 15, "wool": 3 }, "yield": 1 }
	RECIPES["rain_collector"] = { "station": "workbench", "materials": { "wood": 10, "iron_bar": 2 }, "yield": 1 }
	RECIPES["cantil"]         = { "station": "workbench", "materials": { "iron_bar": 3 }, "yield": 1 }

	# Furnace
	RECIPES["anvil"]        = { "station": "furnace", "materials": { "iron_ore": 10, "stone": 5 }, "yield": 1 }
	RECIPES["iron_pickaxe"] = { "station": "furnace", "materials": { "iron_ore": 15, "copper_ore": 5 }, "yield": 1 }
	RECIPES["iron_sword"]   = { "station": "furnace", "materials": { "iron_ore": 12, "copper_ore": 3 }, "yield": 1 }
	RECIPES["iron_axe"]     = { "station": "furnace", "materials": { "iron_ore": 10, "copper_ore": 3 }, "yield": 1 }
	RECIPES["iron_helmet"]  = { "station": "furnace", "materials": { "iron_ore": 12 }, "yield": 1 }
	RECIPES["iron_chest"]   = { "station": "furnace", "materials": { "iron_ore": 18 }, "yield": 1 }
	RECIPES["iron_legs"]    = { "station": "furnace", "materials": { "iron_ore": 15 }, "yield": 1 }
	# --- ADDED: Combat & Classes wave --- iron arrows + bullets smelted at the furnace.
	RECIPES["iron_arrow"]   = { "station": "furnace", "materials": { "iron_bar": 1, "wood": 1 }, "yield": 5 }
	RECIPES["bullet"]       = { "station": "furnace", "materials": { "iron_bar": 1 }, "yield": 10 }
	# --- ADDED: Surface animals wave --- cook raw meat into a roast at the furnace
	# (the hunt-and-cook payoff: roast heals more than raw).
	RECIPES["carne_assada"] = { "station": "furnace", "materials": { "carne": 1 }, "yield": 1 }
	# --- ADDED: fishing wave --- craft the rod at a workbench; cook raw fish at a furnace.
	RECIPES["fishing_rod"]  = { "station": "workbench", "materials": { "wood": 10, "wire": 3 }, "yield": 1 }
	RECIPES["peixe_assado"] = { "station": "furnace", "materials": { "peixe": 1 }, "yield": 1 }
	# --- ADDED: cooking wave --- combine the foraged/hunted foods into cooked dishes.
	RECIPES["ensopado"]     = { "station": "furnace", "materials": { "carne": 1, "tuberculo": 1, "peixe": 1 }, "yield": 1 }
	RECIPES["geleia"]       = { "station": "furnace", "materials": { "berry": 3, "honey": 1 }, "yield": 1 }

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
	# --- ADDED: Combat & Classes wave --- ranged/magic weapons + accessories at the anvil.
	RECIPES["iron_bow"]      = { "station": "anvil", "materials": { "iron_bar": 6, "wood": 8 }, "yield": 1 }
	RECIPES["musket"]        = { "station": "anvil", "materials": { "iron_bar": 10, "wire": 3 }, "yield": 1 }
	RECIPES["frost_staff"]   = { "station": "anvil", "materials": { "gold_ore": 8, "crystal_fragment": 5, "silver_bar": 4 }, "yield": 1 }
	RECIPES["mana_band"]     = { "station": "anvil", "materials": { "gold_ore": 6, "crystal_fragment": 3 }, "yield": 1 }
	RECIPES["lucky_charm"]   = { "station": "anvil", "materials": { "gold_ore": 8, "crystal_fragment": 2 }, "yield": 1 }
	RECIPES["cloud_anklet"]  = { "station": "anvil", "materials": { "silver_bar": 4, "fallen_star": 3 }, "yield": 1 }
	RECIPES["vitality_band"] = { "station": "anvil", "materials": { "gold_ore": 10, "crystal_fragment": 3 }, "yield": 1 }
	RECIPES["iron_shield"]   = { "station": "anvil", "materials": { "iron_bar": 8 }, "yield": 1 }
	RECIPES["aetherium_core"]= { "station": "anvil", "materials": { "aetherium_raw": 12, "crystal_fragment": 4 }, "yield": 1 }
	RECIPES["primal_totem"]  = { "station": "anvil", "materials": { "bone_fragment": 15, "iron_bar": 4, "crystal_fragment": 2 }, "yield": 1 }
	RECIPES["batwing_mount"]= { "station": "anvil", "materials": { "iron_ore": 10, "crystal_fragment": 2 }, "yield": 1 }
	RECIPES["golem_saddle"] = { "station": "anvil", "materials": { "gold_ore": 12, "brass_fragment": 3, "advanced_iron": 2 }, "yield": 1 }

	# Alchemy
	RECIPES["potion_speed"]   = { "station": "alchemy", "materials": { "herb_green": 3, "mushroom": 1 }, "yield": 1 }
	RECIPES["potion_defense"] = { "station": "alchemy", "materials": { "herb_blue": 3, "stone": 5 }, "yield": 1 }
	RECIPES["potion_mining"]  = { "station": "alchemy", "materials": { "herb_red": 2, "coal_ore": 3 }, "yield": 1 }
	RECIPES["potion_regen"]   = { "station": "alchemy", "materials": { "herb_green": 2, "herb_red": 1, "crystal_fragment": 1 }, "yield": 1 }
	# --- ADDED: Combat & Classes wave --- combat/class buff potions.
	RECIPES["potion_archery"]  = { "station": "alchemy", "materials": { "herb_green": 2, "wood": 5 }, "yield": 1 }
	RECIPES["potion_magic"]    = { "station": "alchemy", "materials": { "herb_blue": 2, "crystal_fragment": 1 }, "yield": 1 }
	RECIPES["potion_ironskin"] = { "station": "alchemy", "materials": { "herb_blue": 2, "iron_ore": 3 }, "yield": 1 }
	RECIPES["potion_lifeforce"]= { "station": "alchemy", "materials": { "herb_red": 3, "mushroom": 2, "crystal_fragment": 1 }, "yield": 1 }

	# --- ADDED: gamefeel ---
	RECIPES["grappling_hook"] = { "station": "anvil", "materials": { "iron_ore": 12 }, "yield": 1 }
	RECIPES["recall_mirror"]  = { "station": "anvil", "materials": { "iron_bar": 5, "crystal_fragment": 3 }, "yield": 1 }

	# --- ADDED: progression ---
	# Mana Crystal from Fallen Stars at the workbench.
	RECIPES["mana_crystal"] = { "station": "workbench", "materials": { "fallen_star": 5 }, "yield": 1 }
	# Smelting: ore -> bar at the furnace (3 ore -> 1 bar). Parallel path; existing
	# tool/armor recipes still use raw ore and could later migrate to bars.
	RECIPES["copper_bar"] = { "station": "furnace", "materials": { "copper_ore": 3 }, "yield": 1 }
	RECIPES["iron_bar"]   = { "station": "furnace", "materials": { "iron_ore": 3 }, "yield": 1 }
	RECIPES["gold_bar"]   = { "station": "furnace", "materials": { "gold_ore": 3 }, "yield": 1 }
	# --- ADDED: World & Exploration wave --- silver smelts at the furnace like the others
	RECIPES["silver_bar"] = { "station": "furnace", "materials": { "silver_ore": 3 }, "yield": 1 }
	# Silver tools at the anvil from silver bars (tier between iron and gold).
	RECIPES["silver_pickaxe"] = { "station": "anvil", "materials": { "silver_bar": 5, "iron_ore": 3 }, "yield": 1 }
	RECIPES["silver_sword"]   = { "station": "anvil", "materials": { "silver_bar": 4, "iron_ore": 2 }, "yield": 1 }

	# --- ADDED: Bosses & Hardmode wave ───────────────────────────────────────
	# Endgame summon: forge the Flesh Idol from hellish materials (pre-hardmode).
	RECIPES["flesh_idol"] = { "station": "anvil", "materials": { "hellstone": 25, "obsidian": 15, "demon_soul": 5, "crystal_fragment": 5 }, "yield": 1 }
	# Endgame mats (aetherium_pure / world_essence are deep + post-hardmode) gate this naturally.
	RECIPES["echo_core"] = { "station": "anvil", "materials": { "aetherium_pure": 5, "world_essence": 2, "demon_soul": 3, "crystal_fragment": 8 }, "yield": 1 }
	# Hardmode ore smelting (furnace): ore -> bar.
	RECIPES["mithril_bar"]    = { "station": "furnace", "materials": { "mithril_ore": 3 }, "yield": 1 }
	RECIPES["adamantite_bar"] = { "station": "furnace", "materials": { "adamantite_ore": 3 }, "yield": 1 }
	# Hardmode tools / weapons (anvil). Mithril needs gold pickaxe to mine; adamantite needs mithril.
	RECIPES["mithril_pickaxe"]    = { "station": "anvil", "materials": { "mithril_bar": 8, "gold_ore": 4 }, "yield": 1 }
	RECIPES["mithril_sword"]      = { "station": "anvil", "materials": { "mithril_bar": 7 }, "yield": 1 }
	RECIPES["mithril_staff"]      = { "station": "anvil", "materials": { "mithril_bar": 6, "crystal_fragment": 6 }, "yield": 1 }
	RECIPES["adamantite_pickaxe"] = { "station": "anvil", "materials": { "adamantite_bar": 10, "mithril_bar": 4 }, "yield": 1 }
	RECIPES["adamantite_sword"]   = { "station": "anvil", "materials": { "adamantite_bar": 9, "demon_soul": 3 }, "yield": 1 }
	RECIPES["adamantite_repeater"]= { "station": "anvil", "materials": { "adamantite_bar": 8, "demon_soul": 2 }, "yield": 1 }
	# Hardmode armor (anvil).
	RECIPES["mithril_helmet"] = { "station": "anvil", "materials": { "mithril_bar": 12 }, "yield": 1 }
	RECIPES["mithril_chest"]  = { "station": "anvil", "materials": { "mithril_bar": 18 }, "yield": 1 }
	RECIPES["mithril_legs"]   = { "station": "anvil", "materials": { "mithril_bar": 15 }, "yield": 1 }
	RECIPES["adamantite_helmet"] = { "station": "anvil", "materials": { "adamantite_bar": 14, "demon_soul": 2 }, "yield": 1 }
	RECIPES["adamantite_chest"]  = { "station": "anvil", "materials": { "adamantite_bar": 20, "demon_soul": 3 }, "yield": 1 }
	RECIPES["adamantite_legs"]   = { "station": "anvil", "materials": { "adamantite_bar": 16, "demon_soul": 2 }, "yield": 1 }
	# Endgame accessory from world essence (anvil).
	RECIPES["world_emblem"] = { "station": "anvil", "materials": { "world_essence": 3, "adamantite_bar": 6 }, "yield": 1 }

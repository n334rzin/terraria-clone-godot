## Equipment.gd
## Five gear slots (head, chest, legs, accessory1, accessory2) and the derived
## stat totals they grant. Equipping pulls an item out of the inventory; the
## previously-worn item goes back in.

class_name Equipment
extends RefCounted

# --- ADDED: Combat & Classes wave --- third accessory slot ("accessory3").
const SLOTS := ["head", "chest", "legs", "accessory1", "accessory2", "accessory3"]

var worn : Dictionary = {}     # slot_key → item_id ("" = empty)
var _inventory : Inventory


func _init(inv: Inventory) -> void:
	_inventory = inv
	for s in SLOTS:
		worn[s] = ""


# ── Equip / unequip ───────────────────────────────────────────────────────────

## Equip an item (must currently be in the inventory). Returns true on success.
func equip(item_id: String) -> bool:
	var def := Items.get_item(item_id)
	var slot_kind: String = def.get("slot", "")
	if slot_kind == "":
		return false
	if _inventory.count_item(item_id) <= 0:
		return false

	var slot_key := slot_kind
	if slot_kind == "accessory":
		# --- ADDED: Combat & Classes wave --- fill first empty accessory slot (1→2→3).
		slot_key = "accessory3"
		for acc in ["accessory1", "accessory2", "accessory3"]:
			if worn[acc] == "":
				slot_key = acc
				break

	# Swap: remove new from inventory, return old to inventory
	_inventory.remove_item(item_id, 1)
	var old: String = worn[slot_key]
	if old != "":
		_inventory.add_item(old, 1)
	worn[slot_key] = item_id

	Events.equipment_changed.emit()
	Events.toast.emit("Equipado: " + Items.item_name(item_id), Color("#aaccff"))
	return true


func unequip(slot_key: String) -> void:
	var id: String = worn.get(slot_key, "")
	if id == "":
		return
	worn[slot_key] = ""
	_inventory.add_item(id, 1)
	Events.equipment_changed.emit()


# ── Derived totals ────────────────────────────────────────────────────────────

func _sum(field: String) -> float:
	var total := 0.0
	for s in SLOTS:
		if worn[s] != "":
			total += float(Items.get_item(worn[s]).get(field, 0))
	return total


# ── Worn-armour appearance ──────────────────────────────────────────────────
## Plating colours for the head/chest/legs pieces currently worn, so the Player
## can layer armour onto the HeroSprite. Returns a kit fragment with only the
## fields whose slot is filled (a missing key = that region stays the bare body):
##   { "helmet": Color, "chest_armor": Color, "legs_armor": Color }
## The colour is taken from each piece's own item "color", so every tier
## (copper/iron/gold/mithril/adamantite/bone…) tints correctly with no tier table.
func armor_kit() -> Dictionary:
	var kit := {}
	var map := { "head": "helmet", "chest": "chest_armor", "legs": "legs_armor" }
	for slot: String in map:
		var id: String = worn.get(slot, "")
		if id == "":
			continue
		var def := Items.get_item(id)
		var col: Color = def.get("color", Color(0.66, 0.66, 0.66))
		col.a = 1.0   # the base body shows only where no piece is worn
		kit[map[slot]] = col
	return kit


func total_defense() -> int:    return int(_sum("defense"))
func max_hp_bonus() -> int:     return int(_sum("maxhp_bonus"))
func move_bonus() -> float:     return _sum("move_bonus")
func mine_bonus() -> float:     return _sum("mine_bonus")
# --- ADDED: Combat & Classes wave --- new accessory effect aggregations.
func mana_bonus() -> int:        return int(_sum("mana_bonus"))
func mana_regen_bonus() -> float: return _sum("mana_regen_bonus")
func crit_bonus() -> float:      return _sum("crit_bonus")
func jump_bonus() -> float:      return _sum("jump_bonus")
func regen_bonus() -> float:     return _sum("regen")

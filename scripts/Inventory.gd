## Inventory.gd
## Item storage: a hotbar (first HOTBAR_SIZE slots) + backpack (the rest).
## Slots are Dictionaries: { "id": String, "count": int }.  Empty slot id == "".
## Mutations emit Events.inventory_changed so any UI can refresh.

class_name Inventory
extends RefCounted

const HOTBAR_SIZE   := 10
const BACKPACK_SIZE := 30
const TOTAL_SIZE    := HOTBAR_SIZE + BACKPACK_SIZE

var slots: Array = []          # Array[Dictionary]
var selected: int = 0          # selected hotbar slot (0..HOTBAR_SIZE-1)


func _init() -> void:
	for _i in range(TOTAL_SIZE):
		slots.append({ "id": "", "count": 0 })


# ── Queries ───────────────────────────────────────────────────────────────────

func get_slot(i: int) -> Dictionary:
	if i < 0 or i >= slots.size():
		return { "id": "", "count": 0 }
	return slots[i]


func selected_item() -> String:
	# Defensive: `selected` may briefly fall outside the slot range (e.g. restored
	# from a save before the hotbar UI re-clamps it). Mirror get_slot()'s guard so
	# callers just see "" (empty hand) instead of an out-of-bounds crash.
	if selected < 0 or selected >= slots.size():
		return ""
	return slots[selected]["id"]


func count_item(id: String) -> int:
	var total := 0
	for s in slots:
		if s["id"] == id:
			total += s["count"]
	return total


func has_materials(materials: Dictionary) -> bool:
	for id in materials:
		if count_item(id) < int(materials[id]):
			return false
	return true


# ── Mutations ─────────────────────────────────────────────────────────────────

func set_selected(i: int) -> void:
	i = clampi(i, 0, HOTBAR_SIZE - 1)
	if i == selected:
		return
	selected = i
	Events.selected_slot_changed.emit(i)


## Cycle hotbar selection by `dir` (+1 / -1), wrapping around.
func scroll_selected(dir: int) -> void:
	set_selected(wrapi(selected + dir, 0, HOTBAR_SIZE))


## Adds items, stacking where possible. Returns the leftover count that didn't fit.
func add_item(id: String, count: int) -> int:
	if id == "" or count <= 0:
		return 0
	# Guard against a malformed item def reporting a non-positive stack size, which
	# would otherwise let "fill empty slots" write a count <= 0 (a phantom slot that
	# reads as occupied but holds nothing).
	var max_stack: int = maxi(Items.stack_size(id), 1)
	var remaining := count

	# 1) Top up existing stacks
	for s in slots:
		if remaining <= 0:
			break
		if s["id"] == id and s["count"] < max_stack:
			var space: int = max_stack - int(s["count"])
			var moved: int = mini(space, remaining)
			s["count"] += moved
			remaining -= moved

	# 2) Fill empty slots
	for s in slots:
		if remaining <= 0:
			break
		if s["id"] == "":
			var moved := mini(max_stack, remaining)
			s["id"]    = id
			s["count"] = moved
			remaining -= moved

	if remaining != count:
		Events.inventory_changed.emit()
	return remaining


## Removes up to `count` of an item. Returns true if the full amount was removed.
func remove_item(id: String, count: int) -> bool:
	if count_item(id) < count:
		return false
	var remaining := count
	for s in slots:
		if remaining <= 0:
			break
		if s["id"] == id:
			var taken: int = mini(int(s["count"]), remaining)
			s["count"] -= taken
			remaining  -= taken
			if s["count"] <= 0:
				s["id"] = ""
	Events.inventory_changed.emit()
	return true


## Moves the stack from slot `a` into slot `b`: merges if same item, swaps otherwise.
## Used by the inventory UI so the player can reorganize and drop items onto the
## hotbar (the first HOTBAR_SIZE slots).
func move_slot(a: int, b: int) -> void:
	if a == b or a < 0 or b < 0 or a >= slots.size() or b >= slots.size():
		return
	var sa: Dictionary = slots[a]
	if sa["id"] == "":
		return
	var sb: Dictionary = slots[b]
	if sb["id"] == sa["id"]:
		# Same item → merge up to the stack cap, leaving any remainder in a.
		var max_stack := Items.stack_size(sa["id"])
		var space : int = max_stack - int(sb["count"])
		var moved : int = mini(space, int(sa["count"]))
		if moved > 0:
			sb["count"] += moved
			sa["count"] -= moved
			if sa["count"] <= 0:
				sa["id"] = ""
				sa["count"] = 0
	else:
		# Different items (or b empty) → swap.
		slots[a] = sb
		slots[b] = sa
	Events.inventory_changed.emit()


## Consumes one unit from a specific slot (e.g. placing a block). Returns true if consumed.
func consume_slot(i: int, amount: int = 1) -> bool:
	if i < 0 or i >= slots.size():
		return false
	var s = slots[i]
	if s["id"] == "" or s["count"] < amount:
		return false
	s["count"] -= amount
	if s["count"] <= 0:
		s["id"] = ""
	Events.inventory_changed.emit()
	return true


## Consumes a recipe's materials. Assumes has_materials() was already checked.
func consume_materials(materials: Dictionary) -> void:
	for id in materials:
		remove_item(id, int(materials[id]))

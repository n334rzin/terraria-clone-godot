## ChestStorage.gd
## Per-chest item storage keyed by block position. Owned by World, shared with
## ChestUI. Each chest holds SLOTS stacks; contents persist in the save file and
## spill out as drops when the chest block is broken.

class_name ChestStorage
extends RefCounted

const SLOTS := 20

var stores : Dictionary = {}   # Vector2i → Array[{ id, count }]


func _new_slots() -> Array:
	var a := []
	for _i in range(SLOTS):
		a.append({ "id": "", "count": 0 })
	return a


func ensure(pos: Vector2i) -> Array:
	if not stores.has(pos):
		stores[pos] = _new_slots()
	return stores[pos]


func get_slots(pos: Vector2i) -> Array:
	return stores.get(pos, [])


## Removes a chest's store and returns its contents as [[id, count], ...] to drop.
func discard(pos: Vector2i) -> Array:
	var contents := []
	for s in stores.get(pos, []):
		if s["id"] != "" and int(s["count"]) > 0:
			contents.append([s["id"], int(s["count"])])
	stores.erase(pos)
	return contents


## Adds an item into a chest, stacking like the player inventory. Returns leftover.
func add(pos: Vector2i, id: String, count: int) -> int:
	if id == "" or count <= 0:
		return 0
	var arr := ensure(pos)
	# Clamp to >= 1 so a malformed item def (non-positive stack) can't write an
	# empty slot a count <= 0, which would read as occupied-but-empty.
	var max_stack: int = maxi(Items.stack_size(id), 1)
	var rem := count
	for s in arr:
		if rem <= 0: break
		if s["id"] == id and int(s["count"]) < max_stack:
			var moved: int = mini(max_stack - int(s["count"]), rem)
			s["count"] += moved
			rem -= moved
	for s in arr:
		if rem <= 0: break
		if s["id"] == "":
			var moved := mini(max_stack, rem)
			s["id"] = id
			s["count"] = moved
			rem -= moved
	return rem


# ── Save / load ───────────────────────────────────────────────────────────────

func to_data() -> Array:
	var out := []
	for pos in stores:
		var items := []
		for s in stores[pos]:
			items.append({ "id": s["id"], "count": int(s["count"]) })
		out.append({ "x": pos.x, "y": pos.y, "slots": items })
	return out


func from_data(data: Array) -> void:
	stores.clear()
	for entry in data:
		if not (entry is Dictionary) or not entry.has("x") or not entry.has("y"):
			continue
		var pos := Vector2i(int(entry["x"]), int(entry["y"]))
		var arr := _new_slots()
		var items: Array = entry.get("slots", [])
		for i in range(mini(items.size(), SLOTS)):
			if items[i] is Dictionary:
				arr[i]["id"]    = items[i].get("id", "")
				arr[i]["count"] = int(items[i].get("count", 0))
		stores[pos] = arr

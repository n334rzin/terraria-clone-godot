## Fishing.gd
## Surface fishing: USE the Vara de Pesca (fishing_rod) near water to cast a line. A
## bobber drops onto the nearest water surface, bobs for a few seconds, then a fish
## bites (the bobber dips + a toast) and the catch is reeled in automatically a beat
## later. Using the rod again mid-cast reels the empty line back in early.
##
## Loot is weighted: mostly common fish, some flavourful junk (an old boot), the odd
## rare golden fish, and occasionally a few coins. Driven by Events.fishing_cast, which
## Player emits when the held item has "fishing": true.

class_name Fishing
extends Node2D

const SEARCH_W := 7      # horizontal blocks to either side to look for water
const SEARCH_UP := 2     # blocks above the player to consider
const SEARCH_DOWN := 7   # blocks below
const WALK_AWAY := 13.0  # blocks; reel in automatically if the player wanders this far
const BITE_MIN := 2.5
const BITE_MAX := 6.0
const CATCH_DELAY := 0.55  # seconds between the bite and the auto-reel

var _player
var _cm
var _inventory
var _drop

var _active   : bool = false
var _bite     : bool = false
var _wait_t   : float = 0.0    # countdown to the bite
var _catch_t  : float = 0.0    # countdown from bite → auto-reel
var _bobber   : Bobber = null
var _line     : Line2D = null


func setup(player, chunk_manager, inventory, drop_manager) -> void:
	_player    = player
	_cm        = chunk_manager
	_inventory = inventory
	_drop      = drop_manager


func _ready() -> void:
	Events.fishing_cast.connect(_on_cast)


## The rod's USE action: cast if idle, otherwise reel in (catching if a fish is on).
func _on_cast() -> void:
	if _player == null or _cm == null:
		return
	if _active:
		if _bite:
			_catch()
		else:
			Events.toast.emit("Você recolheu a linha.", Color("#bcd0e0"))
		_clear()
		return
	var spot := _find_water()
	if spot == Vector2.INF:
		Events.toast.emit("Não há água por perto para pescar.", Color("#9fb3cc"))
		return
	_active = true
	_bite = false
	_wait_t = randf_range(BITE_MIN, BITE_MAX)
	_spawn_bobber(spot)
	Events.toast.emit("Linha lançada... aguarde uma fisgada.", Color("#9fc8e0"))


func _process(dt: float) -> void:
	if not _active or _player == null:
		return
	# Reel in automatically if the player walks off (the line can't stretch forever).
	if _bobber != null and _player.global_position.distance_to(_bobber.global_position) > WALK_AWAY * Blocks.BLOCK_SIZE:
		Events.toast.emit("Você se afastou — a linha se soltou.", Color("#9fb3cc"))
		_clear()
		return
	# Keep the line drawn from the player's hands to the bobber.
	if _line != null and _bobber != null:
		var hand: Vector2 = _player.global_position + Vector2(_player.W * 0.5, _player.H * 0.35)
		_line.points = PackedVector2Array([hand, _bobber.global_position])
	if not _bite:
		_wait_t -= dt
		if _wait_t <= 0.0:
			_bite = true
			_catch_t = CATCH_DELAY
			if _bobber != null:
				_bobber.bite = true
			Events.toast.emit("Algo mordeu a isca!", Color("#ffe066"))
			if _bobber != null:
				Events.floating_text.emit(_bobber.global_position + Vector2(0, -10), "!", Color("#ffe066"))
	else:
		_catch_t -= dt
		if _catch_t <= 0.0:
			_catch()
			_clear()


## Nearest water-surface cell around the player (a WATER cell whose cell above isn't
## water), returned as a world position at the waterline. Vector2.INF if none in range.
func _find_water() -> Vector2:
	var bs := Blocks.BLOCK_SIZE
	var pbx := floori(_player.global_position.x / bs)
	var pby := floori(_player.global_position.y / bs)
	var best := Vector2.INF
	var best_d := 1.0e20
	for dy in range(-SEARCH_UP, SEARCH_DOWN + 1):
		for dx in range(-SEARCH_W, SEARCH_W + 1):
			var bx := pbx + dx
			var by := pby + dy
			var here: int = _cm.get_block(bx, by)
			if here != Blocks.WATER:
				continue
			var above: int = _cm.get_block(bx, by - 1)
			if above == Blocks.WATER:
				continue   # not the surface of the pool
			var c := Vector2((float(bx) + 0.5) * bs, float(by) * bs)
			var d: float = _player.global_position.distance_to(c)
			if d < best_d:
				best_d = d
				best = c
	return best


func _spawn_bobber(pos: Vector2) -> void:
	_line = Line2D.new()
	_line.width = 1.0
	_line.default_color = Color(0.85, 0.9, 0.95, 0.8)
	_line.z_index = 2
	add_child(_line)
	_bobber = Bobber.new()
	_bobber.global_position = pos
	_bobber.z_index = 2
	add_child(_bobber)


func _clear() -> void:
	_active = false
	_bite = false
	if _bobber != null:
		_bobber.queue_free()
		_bobber = null
	if _line != null:
		_line.queue_free()
		_line = null


## Weighted catch roll. Mostly fish; some junk; a rare golden fish; sometimes coins.
func _roll_catch() -> Dictionary:
	var r := randf()
	if r < 0.58:
		return { "id": "peixe", "count": 1 }
	elif r < 0.80:
		return { "id": "bota_velha", "count": 1 }
	elif r < 0.92:
		return { "id": "peixe_dourado", "count": 1 }
	return { "id": "coin", "count": randi_range(5, 15) }


func _catch() -> void:
	var loot := _roll_catch()
	var id: String = loot["id"]
	var count: int = loot["count"]
	var leftover: int = _inventory.add_item(id, count) if _inventory != null else count
	# Pack full? Spill the remainder into the world at the bobber so the catch isn't lost.
	if leftover > 0 and _drop != null and _bobber != null:
		_drop.spawn(id, leftover, _bobber.global_position)
	var nm: String = Items.item_name(id)
	var label: String = nm if count <= 1 else "%s x%d" % [nm, count]
	Events.toast.emit("Você fisgou: %s!" % label, Items.rarity_color(id))
	if _bobber != null:
		Events.floating_text.emit(_bobber.global_position + Vector2(0, -10), label, Items.rarity_color(id))


# ── Bobber ───────────────────────────────────────────────────────────────────────
## A little red-over-white float that bobs on the waterline and dips when a fish bites,
## with an expanding ripple ring so the cast reads clearly against the water.
class Bobber extends Node2D:
	var bite : bool = false
	var _t   : float = 0.0

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var fy : float = sin(_t * 3.0) * 1.3
		if bite:
			fy = 2.6 + sin(_t * 22.0) * 0.8   # a fast, deeper dip when something's on
		# ripple ring at the waterline, expanding + fading on a 1s loop
		var rp : float = fmod(_t, 1.0)
		draw_arc(Vector2.ZERO, 4.0 + rp * 4.0, 0.0, TAU, 18, Color(0.82, 0.92, 1.0, 0.45 * (1.0 - rp)), 1.0, true)
		# float: white lower disc + a red top cap + a thin antenna
		draw_circle(Vector2(0.0, fy), 2.6, Color(0.93, 0.96, 1.0))
		draw_rect(Rect2(-2.6, fy - 2.6, 5.2, 2.6), Color("#e0413a"))
		draw_line(Vector2(0.0, fy - 3.0), Vector2(0.0, fy - 7.0), Color(0.85, 0.9, 0.95, 0.85), 1.0)

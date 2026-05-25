## DroppedItem.gd  (+ DropManager)
## A physical item lying in the world: gravity, block collision, magnetism
## toward the player, and pickup into the inventory. Rare items get a glow.
##
## DropManager is the container/spawner. World creates one and wires it to the
## chunk manager, player and inventory.

class_name DroppedItem
extends Node2D

const GRAVITY        := 600.0
const WATER_RISE     := 70.0     # --- gamefeel --- buoyant rise speed toward the surface
const WATER_ACCEL    := 500.0    # how fast the item eases to its in-water target velocity
const FRICTION       := 0.86
const MAGNET_RADIUS  := 56.0
const MAGNET_FORCE   := 900.0
const PICKUP_RADIUS  := 14.0
const PICKUP_DELAY   := 0.45     # seconds before it can be collected
const LIFETIME       := 90.0
const HALF           := 5.0      # half visual size for collision

var item_id : String = ""
var count   : int = 1

var _vx : float = 0.0
var _vy : float = 0.0
var _age  : float = 0.0
var _bob  : float = 0.0

var _mgr : DropManager
var _sprite : Sprite2D
var _count_label : Label
var _name_label : Label   # --- ADDED: gamefeel --- rarity-tinted floating name


func setup(mgr: DropManager, id: String, amount: int, pos: Vector2, vx: float, vy: float) -> void:
	_mgr     = mgr
	item_id  = id
	count    = amount
	global_position = pos
	_vx = vx
	_vy = vy


func _ready() -> void:
	_bob = randf() * TAU
	# Sit on the entity layer (z2) like enemies/animals, in front of world tiles
	# (z0). Otherwise loot at the default z0 gets hidden behind any enemy (z2).
	z_index = 2

	_sprite = Sprite2D.new()
	_sprite.texture = Items.get_icon(item_id)
	_sprite.scale   = Vector2(0.7, 0.7)   # 16px icon → ~11px
	add_child(_sprite)

	# Glow for rare items (special/material with lore)
	var def := Items.get_item(item_id)
	if def.get("type", "") == Items.TYPE_SPECIAL or def.has("lore"):
		var glow := PointLight2D.new()
		glow.texture = _make_glow_texture(def.get("color", Color.WHITE))
		glow.energy  = 0.8
		glow.texture_scale = 0.6
		add_child(glow)

	if count > 1:
		_count_label = Label.new()
		_count_label.text = str(count)
		_count_label.add_theme_font_size_override("font_size", 8)
		_count_label.add_theme_color_override("font_color", Color.WHITE)
		_count_label.position = Vector2(2, -2)
		add_child(_count_label)

	# --- ADDED: gamefeel --- floating name tag, tinted by item rarity.
	_name_label = Label.new()
	_name_label.text = Items.item_name(item_id)
	_name_label.add_theme_font_size_override("font_size", 8)
	_name_label.add_theme_color_override("font_color", Items.rarity_color(item_id))
	_name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_name_label.add_theme_constant_override("outline_size", 3)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.position = Vector2(-26, -16)
	_name_label.size = Vector2(52, 12)
	_name_label.modulate.a = 0.0   # fades in only when the player is near
	add_child(_name_label)


func _process(dt: float) -> void:
	_age += dt
	if _age >= LIFETIME:
		queue_free()
		return

	# Fade out in the last 8 seconds
	if _age > LIFETIME - 8.0:
		modulate.a = (LIFETIME - _age) / 8.0

	# Burn up in lava — items shouldn't float on a lava lake.
	if _mgr and _mgr.chunk_manager:
		var lbs := Blocks.BLOCK_SIZE
		if _mgr.chunk_manager.get_block(
				floori(global_position.x / lbs), floori(global_position.y / lbs)) == Blocks.LAVA:
			Events.hit_fx.emit(global_position, Color(1.0, 0.55, 0.15))
			queue_free()
			return

	var player = _mgr.player if _mgr else null

	# ── Name tag fade ─────────────────────────────────────────────────────────
	# Reveal the rarity-tinted name only while the player is close (it was created
	# at alpha 0 and nothing was driving it, so the tag never showed). Ease in/out
	# so it doesn't pop, and skip it during the end-of-life fade so it doesn't
	# linger brighter than the item itself.
	if _name_label:
		var label_target := 0.0
		if player != null and _age <= LIFETIME - 8.0:
			var label_dist: float = player.global_position.distance_to(global_position)
			if label_dist < MAGNET_RADIUS + 28.0:
				label_target = 1.0
		_name_label.modulate.a = move_toward(_name_label.modulate.a, label_target, dt * 6.0)

	# ── Magnetism ────────────────────────────────────────────────────────────
	var magnetized := false
	if player != null and _age >= PICKUP_DELAY:
		var to_player: Vector2 = player.global_position - global_position
		var dist := to_player.length()
		if dist < MAGNET_RADIUS and dist > 0.1:
			var pull := (1.0 - dist / MAGNET_RADIUS)
			_vx += (to_player.x / dist) * MAGNET_FORCE * pull * dt
			_vy += (to_player.y / dist) * MAGNET_FORCE * pull * dt
			magnetized = true

		# ── Pickup ─────────────────────────────────────────────────────────────
		if dist < PICKUP_RADIUS:
			var leftover := _mgr.inventory.add_item(item_id, count)
			if leftover <= 0:
				Events.item_pickup.emit()
				if item_id == "coin":   # --- ADDED: UX polish wave (audio hook) ---
					AudioManager.play_sfx("coin")
				queue_free()
				return
			count = leftover
			if _count_label: _count_label.text = str(count)

	# ── Gravity + integration ──────────────────────────────────────────────────
	# In water, items are buoyant: they rise to the surface and bob there instead of
	# sinking (move_toward keeps it frame-rate independent, unlike a per-frame multiply).
	var in_water := false
	if _mgr and _mgr.chunk_manager:
		var bs := Blocks.BLOCK_SIZE
		in_water = _mgr.chunk_manager.get_block(
			floori(global_position.x / bs), floori(global_position.y / bs)) == Blocks.WATER
	if not magnetized:
		if in_water:
			var bs2 := Blocks.BLOCK_SIZE
			var submerged: bool = _mgr.chunk_manager.get_block(
				floori(global_position.x / bs2), floori((global_position.y - HALF - 2.0) / bs2)) == Blocks.WATER
			var target_vy := (-WATER_RISE if submerged else 0.0)   # rise, then settle at surface
			_vy = move_toward(_vy, target_vy, WATER_ACCEL * dt)
			_vx = move_toward(_vx, 0.0, WATER_ACCEL * dt)
		else:
			_vy += GRAVITY * dt
	var nx := global_position.x + _vx * dt
	var ny := global_position.y + _vy * dt

	# Collide with solid blocks (simple AABB vs grid)
	if not magnetized and _mgr and _mgr.chunk_manager:
		var cm = _mgr.chunk_manager
		# Vertical
		var foot_block := Vector2i(floori(nx / Blocks.BLOCK_SIZE), floori((ny + HALF) / Blocks.BLOCK_SIZE))
		if _vy > 0 and Blocks.is_solid(cm.get_block(foot_block.x, foot_block.y)):
			ny = foot_block.y * Blocks.BLOCK_SIZE - HALF
			_vy = 0.0
			_vx *= FRICTION
		# Horizontal
		var side_block := Vector2i(floori((nx + signf(_vx) * HALF) / Blocks.BLOCK_SIZE), floori(global_position.y / Blocks.BLOCK_SIZE))
		if absf(_vx) > 1.0 and Blocks.is_solid(cm.get_block(side_block.x, side_block.y)):
			nx = global_position.x
			_vx = 0.0

	global_position = Vector2(nx, ny)

	# Bobbing on the sprite
	_bob += dt * 4.0
	if _sprite:
		_sprite.position.y = sin(_bob) * 1.5


func _make_glow_texture(color: Color) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(color.r, color.g, color.b, 0.9))
	grad.set_color(1, Color(color.r, color.g, color.b, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to   = Vector2(1.0, 0.5)
	gt.width  = 48
	gt.height = 48
	return gt


# ══════════════════════════════════════════════════════════════════════════════
# DropManager — spawns and parents dropped items
# ══════════════════════════════════════════════════════════════════════════════

class DropManager extends Node2D:
	var chunk_manager
	var player
	var inventory: Inventory
	var audio   # optional, may be null

	func setup(cm, plyr, inv: Inventory, aud = null) -> void:
		chunk_manager = cm
		player        = plyr
		inventory     = inv
		audio         = aud

	## Spawn `count` of an item at world position, with a little scatter.
	func spawn(item_id: String, count: int, pos: Vector2) -> void:
		if item_id == "" or count <= 0:
			return
		var d := DroppedItem.new()
		var vx := randf_range(-40.0, 40.0)
		var vy := randf_range(-120.0, -60.0)
		d.setup(self, item_id, count, pos, vx, vy)
		add_child(d)

	## Player-thrown drop: tossed FORWARD (dir = -1/+1) and given a longer pickup grace so
	## it travels away and doesn't immediately magnetise back into the inventory.
	func toss(item_id: String, count: int, pos: Vector2, dir: float) -> void:
		if item_id == "" or count <= 0:
			return
		var d := DroppedItem.new()
		d.setup(self, item_id, count, pos, (dir if dir != 0.0 else 1.0) * 115.0, -95.0)
		d._age = -1.2   # ~1.6s before it can be re-collected (PICKUP_DELAY is 0.45)
		add_child(d)

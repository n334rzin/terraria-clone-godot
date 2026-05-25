## Animal.gd  (+ AnimalManager)
## A PASSIVE surface critter the player can hunt for resources. Unlike Enemy it
## never attacks: it wanders slowly when idle and FLEES from the player (and
## flat-out bolts when struck). Takes melee/ranged damage, dies, and drops loot.
##   • "sheep" — a grazing ground walker. Drops raw meat (food) + wool.
##   • "bird"  — a small flapping flyer. Drops feathers (craft into arrows).
##
## It joins the "enemies" group so the player's existing melee sweep
## (Player.gd) and projectiles (Projectile.gd) can hit it via take_damage(); it
## carries NONE of Enemy's contact-damage / chase behaviour, so it stays
## harmless. AnimalManager (bottom of file) spawns a sparse, capped population on
## the surface near the player and despawns far ones.

class_name Animal
extends CharacterBody2D

const GRAVITY := 700.0

var kind     : String = "sheep"
var hp       : int = 16
var max_hp   : int = 16
var speed    : float = 34.0      # gentle wander pace
var flies    : bool = false
var _color   : Color = Color("#e6e2d8")
var w        : int = 16
var h        : int = 12

var _player
var _mgr                          # AnimalManager
var _flash   : float = 0.0
var _anim    : float = 0.0        # animation phase
var _dead    : bool  = false

# Wander/flee state ───────────────────────────────────────────────────────────
const FLEE_BLOCKS := 7.0          # starts fleeing when the player is this close (blocks)
var _flee_timer : float = 0.0     # keeps bolting for a moment after a scare / hit
var _wander_dir : float = 0.0     # -1 / 0 / +1 idle stroll direction
var _wander_cd  : float = 0.0     # time until the idle stroll re-rolls
var _face       : float = 1.0     # last horizontal facing (for the _draw look dir)

# Gator ambush-bite state ──────────────────────────────────────────────────────
# The gator is the one animal that's DANGEROUS up close: instead of fleeing it
# lunges and snaps when the player wanders into range, then settles back to
# basking. It's still NOT a full enemy — it never chases across the map.
const GATOR_BITE_BLOCKS := 1.6    # player must be this close (blocks) for a snap
const GATOR_BITE_DMG    := 12     # contact damage per snap
var _bite_cd   : float = 0.0      # cooldown between snaps
var _snap_t    : float = 0.0      # >0 while the jaw is mid-snap (drives the _draw mouth gape)


func setup(mgr, animal_kind: String, pos: Vector2) -> void:
	_mgr  = mgr
	kind  = animal_kind
	global_position = pos
	_configure()


func _configure() -> void:
	match kind:
		"bird":
			hp = 10; speed = 64.0; flies = true
			_color = Color("#d98a55"); w = 12; h = 9
		"critter":
			hp = 6; speed = 80.0; flies = false        # quick little ground bug (beetle)
			_color = Color("#6b4a2a"); w = 9; h = 6
		"butterfly":
			hp = 4; speed = 40.0; flies = true         # fluttery flyer — pure ambiance
			_color = Color("#e87ad0"); w = 9; h = 9
		"frog":
			hp = 8; speed = 30.0; flies = false         # squat water's-edge hopper — ambiance
			_color = Color("#5aa84a"); w = 12; h = 8
		"gator":
			hp = 46; speed = 22.0; flies = false         # long, slow reptile that basks at the water's edge
			_color = Color("#3f6b3a"); w = 30; h = 11    # DANGEROUS up close: snaps at the player (see _contact_bite)
		"bee":
			hp = 4; speed = 52.0; flies = true          # tiny buzzing flyer — ambiance near hives/flowers
			_color = Color("#f2c12a"); w = 8; h = 7
		_: # sheep
			hp = 18; speed = 34.0; flies = false
			_color = Color("#ece8de"); w = 18; h = 13
	max_hp = hp


func _ready() -> void:
	# Share the "enemies" group so the player's melee sweep + projectiles can land
	# hits on us through their existing target loops — but we never attack back.
	add_to_group("enemies")
	add_to_group("animals")
	# Render in front of the world foreground (trees/blocks at z0) instead of behind
	# tree trunks/canopies; matches Enemy and sits just under the player (z3).
	z_index = 2
	# Same collision setup as Enemy: live on layer 2, mask only the world/player
	# (layer 1), so animals pass THROUGH each other instead of stacking.
	collision_layer = 2
	collision_mask  = 1
	var shape := RectangleShape2D.new()
	shape.size = Vector2(w, h)
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	_wander_cd = randf_range(0.6, 2.2)
	_anim = randf() * TAU


func _physics_process(dt: float) -> void:
	_flash = maxf(0.0, _flash - dt)
	_flee_timer = maxf(0.0, _flee_timer - dt)
	_bite_cd = maxf(0.0, _bite_cd - dt)
	_snap_t = maxf(0.0, _snap_t - dt)
	_anim += dt

	if _player == null and _mgr:
		_player = _mgr.player

	# The gator is an ambush predator: it doesn't flee like the other critters, it
	# basks/patrols its shore and snaps at anything that gets too close. Handled in
	# its own path so the shared flee/wander logic below stays untouched.
	if kind == "gator":
		_gator_physics(dt)
		return

	var player_ok: bool = is_instance_valid(_player) and not _player.is_dead
	var fleeing := false
	if player_ok:
		var dx: float = global_position.x - _player.global_position.x
		var dist: float = global_position.distance_to(_player.global_position)
		if _flee_timer > 0.0 or dist < FLEE_BLOCKS * Blocks.BLOCK_SIZE:
			fleeing = true
			# Run directly away from the player along x; a flyer also climbs away.
			var away := signf(dx)
			if away == 0.0:
				away = 1.0
			_face = away
			if flies:
				var avec: Vector2 = (global_position - _player.global_position)
				if avec.length() < 0.01:
					avec = Vector2(away, -1.0)
				velocity = avec.normalized() * speed * 1.6
			else:
				velocity.x = away * speed * 1.7
				velocity.y += GRAVITY * dt
				# Hop over an obstacle in the escape path instead of grinding into it.
				if is_on_floor() and is_on_wall():
					velocity.y = -240.0

	if not fleeing:
		# Idle wander: re-roll a slow stroll direction (or a pause) periodically.
		_wander_cd -= dt
		if _wander_cd <= 0.0:
			_wander_cd = randf_range(1.2, 3.4)
			var r := randf()
			_wander_dir = 0.0 if r < 0.4 else (1.0 if r < 0.7 else -1.0)
		if _wander_dir != 0.0:
			_face = _wander_dir
		if flies:
			# Drift on a gentle sine bob so the bird hovers around its spot.
			velocity.x = _wander_dir * speed * 0.5
			velocity.y = sin(_anim * 3.0) * 18.0
		else:
			velocity.x = move_toward(velocity.x, _wander_dir * speed, speed * 3.0 * dt)
			velocity.y += GRAVITY * dt
			# Don't walk off into a wall during a stroll — just turn around.
			if is_on_wall():
				_wander_dir = -_wander_dir

	move_and_slide()
	queue_redraw()


## True if there's surface water within a couple of cells of where the gator stands.
## Used to keep it hugging its shoreline (it reverses rather than wander off into dry
## land). Mirrors AnimalManager._water_near but works from a live world position.
func _water_nearby() -> bool:
	if _mgr == null or _mgr.chunk_manager == null:
		return true   # no world to sample — don't fight the wander
	var bx: int = floori(global_position.x / Blocks.BLOCK_SIZE)
	var by: int = floori(global_position.y / Blocks.BLOCK_SIZE)
	for dy: int in range(-1, 3):
		for dx: int in range(-3, 4):
			if _mgr.chunk_manager.get_block(bx + dx, by + dy) == Blocks.WATER:
				return true
	return false


## Gator AI: a slow shoreline basker that snaps at the player up close but never
## gives chase. It patrols left/right hugging the water and lunges a short step when
## it bites, then settles back down — an ambush predator tied to its pond.
func _gator_physics(dt: float) -> void:
	var player_ok: bool = is_instance_valid(_player) and not _player.is_dead
	var biting := false
	if player_ok:
		var dist: float = global_position.distance_to(_player.global_position)
		# In snap range → face the player, lunge a touch, and bite on cooldown.
		if dist < GATOR_BITE_BLOCKS * Blocks.BLOCK_SIZE:
			biting = true
			var tdx: float = _player.global_position.x - global_position.x
			_face = signf(tdx) if tdx != 0.0 else _face
			# A brief forward lunge into the snap (NOT a sustained chase).
			velocity.x = move_toward(velocity.x, _face * speed * 2.4, speed * 8.0 * dt)
			_contact_bite()

	if not biting:
		# Bask & patrol: re-roll a slow stroll/pause, but turn back at the water's edge
		# so it stays near its pond instead of marching inland.
		_wander_cd -= dt
		if _wander_cd <= 0.0:
			_wander_cd = randf_range(1.8, 4.2)   # long lazy basks
			var r := randf()
			_wander_dir = 0.0 if r < 0.6 else (1.0 if r < 0.8 else -1.0)
		if _wander_dir != 0.0:
			_face = _wander_dir
		# Drifting away from water? steer back toward it.
		if _wander_dir != 0.0 and not _water_nearby():
			_wander_dir = -_wander_dir
			_face = _wander_dir
		velocity.x = move_toward(velocity.x, _wander_dir * speed, speed * 2.0 * dt)
		if is_on_wall():
			_wander_dir = -_wander_dir

	velocity.y += GRAVITY * dt   # gator is grounded — settles onto the bank / pond floor
	move_and_slide()
	queue_redraw()


## A close-contact snap: deals a chunk of damage to the player on a short cooldown
## with a little knockback, and flares the jaw-gape (_snap_t) for the draw. This keeps
## the gator dangerous without making it a full chasing enemy. Mirrors Enemy._contact_damage.
func _contact_bite() -> void:
	if not is_instance_valid(_player) or _player.is_dead or _bite_cd > 0.0:
		return
	if global_position.distance_to(_player.global_position) < (w * 0.5 + 10.0):
		_player.take_damage(GATOR_BITE_DMG)
		_bite_cd = 1.1          # slow, deliberate snaps — not a rapid-fire enemy
		_snap_t = 0.25          # jaw gapes for a quarter second
		Events.hit_stop.emit(0.05)
		Events.camera_shake.emit(3.5)
		var kdir := signf(_player.global_position.x - global_position.x)
		if kdir == 0.0:
			kdir = 1.0
		_player.apply_knockback(Vector2(kdir * 150.0, -120.0))


func take_damage(amount: int, from_pos: Vector2 = Vector2.ZERO, crit: bool = false) -> void:
	if _dead:
		return
	hp -= amount
	_flash = 0.12
	Events.hit_fx.emit(global_position, _color)
	Events.damage_number.emit(global_position + Vector2(0, -h * 0.5), amount,
		Color("#ff8a3d") if crit else Color("#ffe066"))
	Events.hit_stop.emit(0.05)
	Events.camera_shake.emit(2.5)
	# A hit sends it bolting (and physically knocks it back).
	_flee_timer = 4.0
	var kdir := signf(global_position.x - from_pos.x)
	if kdir == 0.0:
		kdir = 1.0
	_face = kdir
	velocity.x = kdir * clampf(160.0 + float(amount) * 5.0, 160.0, 320.0)
	if not flies:
		velocity.y = -150.0
	if hp <= 0:
		Events.hit_stop.emit(0.1)
		Events.camera_shake.emit(4.0)
		Events.hit_fx.emit(global_position, _color)
		_die()


func _die() -> void:
	_dead = true
	if _mgr and _mgr.drop_manager:
		for d in Items.roll_drops(kind):
			_mgr.drop_manager.spawn(d[0], d[1], global_position)
		# The gator has no entry in Items' shared DROP_TABLES (that file is owned by
		# another agent), so hook its modest loot up here: a big reptile butchers into
		# a few "carne" (raw meat). Uses the same existing item id the sheep/bird drop,
		# so it resolves to a real, edible/craftable item with no Items.gd change.
		if kind == "gator":
			_mgr.drop_manager.spawn("carne", randi_range(2, 4), global_position)
	# Reuse the kill event (loot/audio/feedback). "sheep"/"bird" match no quest or
	# boss kind, so this grants only the small default kill-XP — fitting for a hunt.
	Events.enemy_killed.emit(kind)
	queue_free()


# ── Procedural pixel-art (matches Enemy's chunky _draw style via Art) ───────────

func _draw() -> void:
	# Soft contact shadow for the grounded grazer (the bird flies — no shadow).
	if not flies:
		Art.ellipse(self, Vector2(0, h * 0.5 - 0.5), w * 0.46, h * 0.12, Color(0, 0, 0, 0.22))

	var c := _color if _flash <= 0.0 else Color(2.0, 2.0, 2.1)   # bright flash
	var dark := c.darkened(0.4)
	var lite := c.lightened(0.35)

	match kind:
		"bird":      _draw_bird(c, dark, lite)
		"butterfly": _draw_butterfly(c, dark, lite)
		"critter":   _draw_critter(c, dark, lite)
		"frog":      _draw_frog(c, dark, lite)
		"bee":       _draw_bee(c, dark, lite)
		"gator":     _draw_gator(c, dark, lite)
		_:           _draw_sheep(c, dark, lite)

	_draw_hp_bar()


func _draw_hp_bar() -> void:
	if hp >= max_hp or hp <= 0:
		return
	var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
	var bw := maxf(float(w), 16.0)
	var x := -bw * 0.5
	var y := -h * 0.5 - 8.0
	draw_rect(Rect2(x - 1.0, y - 1.0, bw + 2.0, 5.0), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(x, y, bw, 3.0), Color(0.2, 0.04, 0.04))
	var col := Color(0.95, 0.25, 0.25).lerp(Color(0.35, 0.95, 0.4), ratio)
	draw_rect(Rect2(x, y, bw * ratio, 3.0), col)


## A fluffy grazing sheep: woolly cloud body, a little down-tilted head, stubby
## legs that shuffle as it walks. The legs animate only when actually moving.
func _draw_sheep(c: Color, dark: Color, lite: Color) -> void:
	var moving := absf(velocity.x) > 4.0
	var step := (sin(_anim * 12.0) * 1.6) if moving else 0.0
	var hd := _face                                   # head faces travel direction
	# legs (front + back pairs), dark slate hooves
	var leg := dark.darkened(0.25)
	for sx: float in [-1.0, 1.0]:
		var hipx := sx * w * 0.26
		Art.limb(self, Vector2(hipx, h * 0.12), Vector2(hipx + step * sx, h * 0.5), 2.0, leg)
	# woolly body — overlapping puffs read as fleece
	Art.ellipse(self, Vector2(0, 0.0), w * 0.46, h * 0.40, dark)        # silhouette
	Art.ellipse(self, Vector2(0, -h * 0.06), w * 0.42, h * 0.36, c)     # lit fleece
	for puff: Vector2 in [Vector2(-0.26, -0.18), Vector2(0.0, -0.26), Vector2(0.26, -0.16), Vector2(-0.12, 0.06), Vector2(0.16, 0.04)]:
		Art.ellipse(self, Vector2(puff.x * w, puff.y * h), w * 0.17, h * 0.17, c)
	Art.ellipse(self, Vector2(-w * 0.18, -h * 0.22), w * 0.12, h * 0.1, lite)  # highlight
	# head — a darker muzzle peeking out the front
	var hx := hd * w * 0.42
	var hy := -h * 0.04
	Art.ellipse(self, Vector2(hx, hy), w * 0.16, h * 0.2, dark.darkened(0.1))
	Art.ellipse(self, Vector2(hx, hy - h * 0.12), w * 0.13, h * 0.12, c)   # woolly forelock
	# ear + eye
	Art.ellipse(self, Vector2(hx - hd * w * 0.02, hy + h * 0.02), w * 0.05, h * 0.06, dark.darkened(0.2))
	Art.eye(self, Vector2(hx + hd * w * 0.04, hy - h * 0.02), 1.1, Vector2(hd, 0.2))


## A small bird: rounded body, a head with a beak, and wings that flap as it
## flies. Tail fans out behind the travel direction.
func _draw_bird(c: Color, dark: Color, lite: Color) -> void:
	var hd := _face
	var flap := sin(_anim * 18.0) * h * 0.55
	# wings sweeping off each side of the body
	for sx: float in [-1.0, 1.0]:
		var tip := Vector2(sx * w * 0.7, -flap * 0.6 - 1.0)
		Art.limb(self, Vector2(sx * w * 0.12, -1.0), tip, 1.6, c)
		Art.limb(self, tip, Vector2(sx * w * 0.5, h * 0.16), 1.1, dark)
	# tail trailing opposite the facing
	Art.limb(self, Vector2(0, h * 0.06), Vector2(-hd * w * 0.5, h * 0.2), 1.6, dark)
	# body + head
	Art.ellipse(self, Vector2(0, 0.5), w * 0.34, h * 0.42, dark)     # silhouette
	Art.ellipse(self, Vector2(0, 0.0), w * 0.3, h * 0.38, c)         # lit body
	Art.ellipse(self, Vector2(-w * 0.1, -h * 0.12), w * 0.1, h * 0.12, lite)  # highlight
	var hx := hd * w * 0.26
	var hy := -h * 0.22
	Art.ellipse(self, Vector2(hx, hy), w * 0.2, h * 0.24, c)         # head
	# beak (a little triangle poking forward)
	_beak(Vector2(hx + hd * w * 0.18, hy), hd)
	Art.eye(self, Vector2(hx + hd * w * 0.06, hy - h * 0.02), 1.0, Vector2(hd, 0.0))


## Small forward-pointing beak triangle, rasterized on the Art pixel grid.
func _beak(at: Vector2, dir: float) -> void:
	var beak := Color("#f2c24a")
	draw_rect(Rect2(at.x - (1.0 if dir < 0.0 else 0.0) * 4.0, at.y - 1.0, 4.0, 2.0), beak)
	draw_rect(Rect2(at.x + dir * 3.0 - 1.0, at.y - 0.5, 2.0, 1.0), beak.darkened(0.15))


## A little ground beetle: domed shell with a seam, a tiny head + antenna, scurrying legs.
func _draw_critter(c: Color, dark: Color, lite: Color) -> void:
	var moving := absf(velocity.x) > 4.0
	var step := (sin(_anim * 22.0) * 1.0) if moving else 0.0
	# scurrying legs
	for lx: float in [-0.32, 0.0, 0.32]:
		draw_line(Vector2(lx * w, h * 0.28), Vector2(lx * w + step, h * 0.6), dark.darkened(0.2), 1.0)
	# domed shell
	Art.ellipse(self, Vector2(0, 0), w * 0.5, h * 0.55, dark)
	Art.ellipse(self, Vector2(0, -h * 0.08), w * 0.42, h * 0.42, c)
	draw_line(Vector2(0, -h * 0.42), Vector2(0, h * 0.32), dark.darkened(0.25), 1.0)   # seam
	Art.ellipse(self, Vector2(-w * 0.16, -h * 0.2), w * 0.1, h * 0.12, lite)            # shine
	# head + antenna toward facing
	var hx := _face * w * 0.5
	Art.ellipse(self, Vector2(hx, h * 0.02), w * 0.16, h * 0.3, dark.darkened(0.1))
	draw_line(Vector2(hx, -h * 0.2), Vector2(hx + _face * 3.0, -h * 0.7), dark, 1.0)


## A fluttering butterfly: a thin body and two pairs of wings that open/close with the flap.
func _draw_butterfly(c: Color, dark: Color, lite: Color) -> void:
	var wopen := 0.45 + 0.55 * absf(sin(_anim * 22.0))   # wings open ↔ close
	draw_line(Vector2(0, -h * 0.42), Vector2(0, h * 0.42), dark.darkened(0.2), 1.2)   # body
	for sx: float in [-1.0, 1.0]:
		var ux := sx * w * 0.34 * wopen
		var lx := sx * w * 0.3 * wopen
		Art.ellipse(self, Vector2(ux, -h * 0.16), w * 0.32 * wopen, h * 0.3, c)        # upper wing
		Art.ellipse(self, Vector2(lx, h * 0.2), w * 0.26 * wopen, h * 0.24, c.darkened(0.12))  # lower wing
		Art.ellipse(self, Vector2(ux, -h * 0.16), w * 0.09 * wopen + 0.5, h * 0.09, lite)      # wing spot
	# tiny antennae
	for sx: float in [-1.0, 1.0]:
		draw_line(Vector2(0, -h * 0.42), Vector2(sx * 2.0, -h * 0.62), dark, 1.0)


## A squat little frog: rounded green body, folded hind legs, two bulgy eyes on top
## and a wide mouth line. Lives at the water's edge — pure ambiance.
func _draw_frog(c: Color, dark: Color, lite: Color) -> void:
	var hd := _face
	# folded hind legs at the sides (drawn under the body)
	for sx: float in [-1.0, 1.0]:
		Art.ellipse(self, Vector2(sx * w * 0.4, h * 0.18), w * 0.16, h * 0.18, dark.darkened(0.12))
	# squat body
	Art.ellipse(self, Vector2(0, h * 0.06), w * 0.5, h * 0.42, dark)
	Art.ellipse(self, Vector2(0, -h * 0.02), w * 0.44, h * 0.36, c)
	Art.ellipse(self, Vector2(-w * 0.16, -h * 0.10), w * 0.12, h * 0.12, lite)   # highlight
	# wide mouth
	draw_line(Vector2(-w * 0.24, h * 0.08), Vector2(w * 0.24, h * 0.08), dark.darkened(0.2), 1.0)
	# two bulgy eyes on top
	for sx: float in [-1.0, 1.0]:
		Art.ellipse(self, Vector2(sx * w * 0.18, -h * 0.34), w * 0.13, h * 0.18, c.lightened(0.10))
		Art.eye(self, Vector2(sx * w * 0.18, -h * 0.36), 1.0, Vector2(hd, -0.3))


## A long, low alligator: a dark-green elongated snout + body with a ridged (bumpy) back,
## a long tapering tail, short splayed legs, a lighter belly, and a slit eye + nostril.
## The snout points along its facing; it gapes open during a snap (_snap_t). It bathes at
## the water's edge and is dangerous up close.
func _draw_gator(c: Color, dark: Color, lite: Color) -> void:
	var hd := _face                                       # +1 head/snout to the right
	var moving := absf(velocity.x) > 4.0
	var step := (sin(_anim * 9.0) * 1.4) if moving else 0.0
	var belly := Color("#cac39a")                         # pale underside
	var ridge := dark.darkened(0.28)                      # near-black dorsal scutes
	var sway := sin(_anim * 2.2) * h * 0.10               # lazy tail sway

	# Tail: a chain of shrinking blobs trailing BEHIND the head (the -hd side).
	for i: int in range(1, 6):
		var t := float(i) / 5.0
		var tx := -hd * w * (0.42 + t * 0.55)
		var ty := h * 0.04 + sway * t
		Art.ellipse(self, Vector2(tx, ty), lerpf(w * 0.16, w * 0.03, t), lerpf(h * 0.30, h * 0.06, t), dark)

	# Short splayed legs (front + rear), feet shuffle a touch when moving.
	for sx: float in [-1.0, 1.0]:
		var lx := sx * w * 0.26
		Art.limb(self, Vector2(lx, h * 0.18), Vector2(lx + sx * w * 0.10 + step * sx, h * 0.52), 2.2, dark.darkened(0.12))

	# Main body — a long low loaf, lit on top with a pale belly under the front.
	Art.ellipse(self, Vector2(-hd * w * 0.04, h * 0.04), w * 0.44, h * 0.42, dark)   # silhouette
	Art.ellipse(self, Vector2(-hd * w * 0.04, -h * 0.04), w * 0.40, h * 0.34, c)     # lit back
	Art.ellipse(self, Vector2(hd * w * 0.06, h * 0.20), w * 0.30, h * 0.12, belly)   # belly

	# Snout: a long low jaw reaching forward. When snapping, the lower jaw drops to gape.
	var gape := h * 0.34 if _snap_t > 0.0 else 0.0
	Art.ellipse(self, Vector2(hd * w * 0.50, -h * 0.02), w * 0.30, h * 0.24, c)            # upper snout
	Art.ellipse(self, Vector2(hd * w * 0.46, h * 0.14 + gape), w * 0.26, h * 0.14, dark)   # lower jaw
	if _snap_t > 0.0:
		# dark open maw between the jaws
		Art.ellipse(self, Vector2(hd * w * 0.48, h * 0.06 + gape * 0.5), w * 0.18, gape * 0.6 + 1.0, Color(0.12, 0.05, 0.06))
		# a couple of little teeth on the upper jaw
		for tx2: float in [0.34, 0.5, 0.66]:
			draw_rect(Rect2(hd * w * tx2 - 0.5, h * 0.06, 1.0, 1.6), Color(0.95, 0.96, 0.9))
	else:
		# closed mouth line down the snout
		draw_line(Vector2(hd * w * 0.22, h * 0.06), Vector2(hd * w * 0.78, h * 0.06), ridge, 1.0)

	# Ridged back: a row of dorsal scutes (bumps) from shoulders down the tail.
	for k: int in range(0, 6):
		var rt := float(k) / 5.0
		var rx := lerpf(-hd * w * 0.30, -hd * w * 0.92, rt)
		var ry := -h * 0.30 + sway * rt * 0.6
		Art.ellipse(self, Vector2(rx, ry), maxf(w * (0.07 - rt * 0.045), 1.0), h * (0.13 - rt * 0.06), ridge)

	# Brow bump + slit eye sitting high on the head, and a nostril at the snout tip.
	var ex := hd * w * 0.30
	Art.ellipse(self, Vector2(ex, -h * 0.30), w * 0.08, h * 0.20, c.lightened(0.06))   # raised brow
	Art.ellipse(self, Vector2(ex, -h * 0.32), w * 0.05, h * 0.13, Color(0.86, 0.78, 0.32))  # yellow eye
	draw_line(Vector2(ex, -h * 0.40), Vector2(ex, -h * 0.24), Color(0.05, 0.05, 0.05), 1.0) # vertical slit pupil
	draw_rect(Rect2(hd * w * 0.74 - 1.0, -h * 0.10, 2.0, 1.6), ridge)                  # nostril at the tip


## A tiny buzzing bee: a fuzzy yellow body with black stripes, fast-flicking translucent
## wings, and a little head toward its travel direction. Pure ambiance.
func _draw_bee(c: Color, dark: Color, lite: Color) -> void:
	var flap := absf(sin(_anim * 40.0))                 # fast wingbeat
	var stripe := Color("#2a2218")
	for sx: float in [-1.0, 1.0]:                        # translucent wings flicking up
		Art.ellipse(self, Vector2(sx * w * 0.28, -h * 0.34 - flap * 1.6), w * 0.26, h * 0.18, Color(0.9, 0.95, 1.0, 0.5))
	Art.ellipse(self, Vector2(0, 0), w * 0.44, h * 0.42, c)          # fuzzy body
	for sxx: float in [-1.6, 0.6]:                       # black stripes
		draw_line(Vector2(sxx, -h * 0.36), Vector2(sxx, h * 0.36), stripe, 1.2)
	Art.ellipse(self, Vector2(_face * w * 0.42, -h * 0.04), w * 0.2, h * 0.26, stripe)   # head
	Art.eye(self, Vector2(_face * w * 0.44, -h * 0.06), 0.7, Vector2(_face, 0.0))


# ══════════════════════════════════════════════════════════════════════════════
# AnimalManager — spawns a sparse, capped surface population near the player
# ══════════════════════════════════════════════════════════════════════════════

class AnimalManager extends Node2D:
	const MAX_ANIMALS    := 8        # cap of live critters at once (busier surface)
	const SPAWN_INTERVAL := 7.0      # seconds between spawn attempts
	const GRACE_PERIOD   := 6.0      # brief calm right after the world loads
	const DESPAWN_BLOCKS := 60       # cull animals beyond this many blocks away
	const SPAWN_MIN      := 16       # spawn this..max blocks horizontally off the player
	const SPAWN_MAX      := 26

	var chunk_manager
	var player
	var generator : WorldGenerator
	var drop_manager

	var _timer : float = GRACE_PERIOD

	func setup(cm, plyr, gen: WorldGenerator, dm) -> void:
		chunk_manager = cm
		player        = plyr
		generator     = gen
		drop_manager  = dm

	func _process(dt: float) -> void:
		if not is_instance_valid(player) or player.is_dead:
			return
		_timer -= dt
		if _timer <= 0.0:
			_timer = SPAWN_INTERVAL
			_try_spawn()
		_despawn_far()

	func _animal_count() -> int:
		return get_tree().get_nodes_in_group("animals").size()

	## True if there's surface water within a few cells of (bx, surf) — used to seed
	## frogs along ponds/shores instead of out in dry fields.
	func _water_near(bx: int, surf: int) -> bool:
		for dy in range(-1, 5):
			for dx in range(-4, 5):
				if chunk_manager.get_block(bx + dx, surf + dy) == Blocks.WATER:
					return true
		return false

	func _try_spawn() -> void:
		if _animal_count() >= MAX_ANIMALS:
			return
		# Only populate the SURFACE: animals graze in the open air near the player's
		# depth, not deep underground (that's the hostile mobs' territory).
		var pbx := floori(player.global_position.x / Blocks.BLOCK_SIZE)
		var pby := floori(player.global_position.y / Blocks.BLOCK_SIZE)
		var dir := 1 if randf() < 0.5 else -1
		var bx  := pbx + dir * randi_range(SPAWN_MIN, SPAWN_MAX)
		if bx < 2 or bx >= WorldGenerator.WORLD_WIDTH - 2:
			return
		var surf := generator.get_surface_row(bx)
		# The player must be near the surface too, else don't spawn surface fauna.
		if pby - surf > 12:
			return
		# Need open air just above solid ground to drop the critter in.
		if chunk_manager.get_block(bx, surf - 1) != Blocks.AIR:
			return
		# Weighted surface roster: lots of small ambient life (bugs/butterflies) plus the
		# huntable sheep/bird. The little ones make the surface feel busy and alive. Near
		# water, frogs take over the roll so ponds/shores have their own resident critter —
		# and, more rarely, a gator: the dangerous apex basker that lurks at the shoreline.
		var animal_kind := "critter"
		if _water_near(bx, surf) and randf() < 0.55:
			# Mostly frogs; a slice of the water rolls produce the rarer gator instead.
			animal_kind = "gator" if randf() < 0.22 else "frog"
		else:
			var r := randf()
			if r < 0.26:    animal_kind = "critter"
			elif r < 0.46:  animal_kind = "butterfly"
			elif r < 0.62:  animal_kind = "bee"
			elif r < 0.84:  animal_kind = "sheep"
			else:           animal_kind = "bird"
		var by := surf - 1
		if animal_kind == "bird" or animal_kind == "butterfly" or animal_kind == "bee":
			by = surf - randi_range(3, 6)   # flyers spawn a little above the ground
			if chunk_manager.get_block(bx, by) != Blocks.AIR:
				by = surf - 1
		_spawn(animal_kind, bx, by)

	func _spawn(animal_kind: String, bx: int, by: int) -> void:
		# Instantiate via runtime load, not the `Animal` class_name: a freshly-added
		# class_name isn't in the headless CLI's global class cache, so `Animal.new()`
		# fails to compile there (the project's CLI-safe pattern — see Enemy/EnemyManager).
		var a = (load("res://scripts/Animal.gd") as GDScript).new()
		var pos := Vector2(bx * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5,
						   by * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5)
		a.setup(self, animal_kind, pos)
		add_child(a)

	func _despawn_far() -> void:
		if not is_instance_valid(player):
			return
		var limit := DESPAWN_BLOCKS * Blocks.BLOCK_SIZE
		for a in get_tree().get_nodes_in_group("animals"):
			if is_instance_valid(a) and a.global_position.distance_to(player.global_position) > limit:
				a.queue_free()

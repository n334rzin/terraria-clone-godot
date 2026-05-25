## Enemy.gd
## CharacterBody2D enemy. Collides with the world TileMap like the player.
##   • "slime" — ground walker that hops toward the player.
##   • "bat"   — flyer that homes straight at the player (no gravity).
## Deals contact damage, takes melee damage + knockback, drops loot on death.

class_name Enemy
extends CharacterBody2D

const GRAVITY := 700.0
# Flyer homing/spread tuning (bat, fire_demon). Inside FLY_HOVER_RADIUS the homing
# speed ramps toward 0 so they hover beside the player instead of overshooting +
# snapping back; FLY_SEP_WEIGHT keeps the anti-stacking nudge a gentle fraction of
# speed so it can never reverse the homing velocity. Grounded enemies ignore both.
const FLY_HOVER_RADIUS := 24.0
const FLY_SEP_WEIGHT    := 0.4

# --- ADDED: line-of-sight aggro ---
# An enemy only chases when the player is within DETECT_RANGE *and* it has a clear
# line of sight (no solid block between the two centres). LOS_GRACE keeps the chase
# alive briefly after sight is lost (so it doesn't stutter when LOS flickers behind a
# pillar / the player ducks a corner — it pursues the last-known direction for a beat,
# then gives up). LOS_STEP is the raycast sample stride (~half a block).
const DETECT_RANGE := 320.0   # ~20 blocks; beyond this it never notices the player
const LOS_GRACE    := 0.8     # seconds of pursuit after sight is lost
const LOS_STEP     := 8.0     # Blocks.BLOCK_SIZE * 0.5 — raycast sampling stride

var kind     : String = "slime"
var hp       : int = 30
var max_hp   : int = 30
var damage   : int = 8
var speed    : float = 60.0
var flies    : bool = false
var _color   : Color = Color("#4a8f2a")
var w        : int = 14
var h        : int = 12

var _player
var _mgr               # EnemyManager
var _cm                # cached chunk manager (from _mgr) for line-of-sight block reads
# --- ADDED: line-of-sight aggro state ---
var _aggro      : bool  = false      # actively chasing (in range + has/recently-had LOS)
var _has_los    : bool  = false      # clear sight to the player THIS frame (vs. grace pursuit)
var _seen_timer : float = 0.0        # counts down from LOS_GRACE; >0 means "seen recently"
var _last_seen_dir : float = 1.0     # last-known horizontal direction to the player
var _flash   : float = 0.0
var _hit_cd  : float = 0.0   # contact-damage cooldown
var _hitstun : float = 0.0   # staggered after a hit — AI doesn't steer, so knockback carries
var _anim    : float = 0.0   # animation phase
var ranged   : bool  = false # fires hostile projectiles instead of charging
var _shoot_cd: float = 0.0
var _dead    : bool  = false
# --- ADDED: charger --- a melee beast that telegraphs then dashes. State machine driven
# in _charge_handle: approach → windup (brace) → explosive dash → cooldown.
var charges     : bool  = false
var _charge_cd  : float = 0.0
var _windup_t   : float = 0.0
var _dash_t     : float = 0.0
var _charge_dir : float = 1.0
var daylight_safe : bool = false   # survives the dawn cleanup (helmeted raiders, spiders)

var _use_sprite : bool = false
var _sprite     : AnimatedSprite2D

# Humanoid enemies reuse the protagonist's body (HeroSprite) as CORRUPTED
# colonists/security: cohesive with the cast yet clearly hostile (glowing eyes /
# red visor / decayed palette). Preloaded (CLI-safe). Other kinds keep their
# procedural biomech _draw art.
const HERO_SPRITE := preload("res://scripts/HeroSprite.gd")
const ENEMY_KITS := {
	"zombie":            { "suit": Color("#3a4a30"), "scarf": Color("#33402b"), "accent": Color("#7ce0a0"), "face": true,  "pack": false, "skin": Color("#74805a"), "hair": Color("#2a2618"), "eye_glow": Color(1.5, 2.8, 1.6) },
	"cyber_infiltrator": { "suit": Color("#2c333d"), "scarf": Color("#6a1f2c"), "accent": Color("#ff4a4a"), "face": false, "pack": false, "visor": Color(2.0, 0.45, 0.45) },
	"caster":            { "suit": Color("#3a2450"), "scarf": Color("#5a2a6a"), "accent": Color("#e060ff"), "face": false, "pack": false, "visor": Color(1.7, 0.5, 2.3) },
	# A steel-helmeted raider: the visor reads as a closed helm, so it doesn't burn in
	# daylight (daylight_safe). Roams the surface by day.
	"armored_zombie":    { "suit": Color("#3a4248"), "scarf": Color("#2a2e33"), "accent": Color("#8fb0c0"), "face": false, "pack": false, "visor": Color(1.3, 1.5, 1.7) },
}


func setup(mgr, enemy_kind: String, pos: Vector2) -> void:
	_mgr  = mgr
	kind  = enemy_kind
	global_position = pos
	_configure()


var _on_hit_buff : String = ""   # buff applied to the player on contact

func _configure() -> void:
	match kind:
		"bat":
			hp = 18; damage = 6; speed = 92.0; flies = true
			_color = Color("#9944bb"); w = 12; h = 10
		"zombie":
			hp = 45; damage = 12; speed = 70.0; flies = false
			_color = Color("#6a8f4a"); w = 14; h = 26
		"crystal_spider":
			hp = 35; damage = 9; speed = 84.0; flies = false
			_color = Color("#aa44ff"); w = 16; h = 12
			_on_hit_buff = "slow"
			daylight_safe = true                # spiders prowl by day too
		"cyber_infiltrator":
			hp = 50; damage = 11; speed = 78.0; flies = false
			_color = Color("#44aaff"); w = 14; h = 24
		"armored_zombie":
			hp = 64; damage = 14; speed = 66.0; flies = false
			_color = Color("#6a7a86"); w = 14; h = 26
			daylight_safe = true                # the helmet shields it from the sun
		"fire_demon":
			hp = 70; damage = 16; speed = 72.0; flies = true
			_color = Color("#ff5522"); w = 16; h = 18
			_on_hit_buff = "burn"
		"scrap_sentinel":
			hp = 120; damage = 20; speed = 50.0; flies = false
			_color = Color("#8899aa"); w = 20; h = 22
		"caster":
			hp = 40; damage = 10; speed = 46.0; flies = false; ranged = true
			_color = Color("#cc55ff"); w = 14; h = 22
		"charger":
			hp = 56; damage = 18; speed = 70.0; flies = false; charges = true
			_color = Color("#c2562e"); w = 22; h = 14   # low, wide beast — telegraphs + lunges
		_: # slime
			hp = 30; damage = 8; speed = 62.0; flies = false
			_color = Color("#4a8f2a"); w = 14; h = 12
	# --- ADDED: Bosses & Hardmode wave ---
	# Hardmode makes every enemy meaningfully tougher: ~80% more HP, ~45% more
	# damage, and a touch faster. Tinted slightly red so the danger reads visually.
	if Progression.hardmode:
		hp     = int(round(hp * 1.8))
		damage = int(round(damage * 1.45))
		speed *= 1.12
		_color = _color.lerp(Color("#ff3344"), 0.28)
	max_hp = hp


func _ready() -> void:
	add_to_group("enemies")
	# Render in front of the world foreground (trees/blocks at z0) so we never get
	# drawn behind a tree trunk/canopy; one below the player (z3) keeps them on top.
	z_index = 2
	# Collide with the WORLD + player (layer 1) but NOT with other enemies: enemies sit on
	# their own layer (2) and don't mask it, so they pass THROUGH each other instead of
	# standing on each other's heads and piling into vertical towers.
	collision_layer = 2
	collision_mask  = 1
	var shape := RectangleShape2D.new()
	shape.size = Vector2(w, h)
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	if ENEMY_KITS.has(kind):
		_setup_enemy_sprite()


## Humanoid enemies render as a HeroSprite (corrupted-colonist kit) instead of the
## procedural _draw art, so they match the cast while reading as threats.
func _setup_enemy_sprite() -> void:
	var parts := HERO_SPRITE.compose(ENEMY_KITS[kind])
	if parts.is_empty():
		return
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var defs := { "idle": ["idle"], "walk": ["walk1", "walk2"], "attack": ["mine1", "mine2"] }
	for an in defs:
		frames.add_animation(an)
		frames.set_animation_loop(an, an != "attack")
		frames.set_animation_speed(an, 9.0)
		for pose in defs[an]:
			frames.add_frame(an, parts[pose])
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames  = frames
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var disp := float(h) + 10.0
	var s := disp / float(parts["h"])
	_sprite.scale    = Vector2(s, s)
	_sprite.position = Vector2(0, h * 0.5 - disp * 0.5 + 1.0)   # feet at the box bottom
	_sprite.play("idle")
	add_child(_sprite)
	_use_sprite = true


func _update_enemy_sprite() -> void:
	var an := "walk" if absf(velocity.x) > 8.0 else "idle"
	if _sprite.animation != an:
		_sprite.play(an)
	if absf(velocity.x) > 4.0:
		_sprite.flip_h = velocity.x < 0.0
	_sprite.modulate = Color(2.2, 1.3, 1.3) if _flash > 0.0 else Color(1, 1, 1)


func _physics_process(dt: float) -> void:
	_flash  = max(0.0, _flash - dt)
	_hit_cd = max(0.0, _hit_cd - dt)
	_hitstun = max(0.0, _hitstun - dt)
	_anim  += dt

	if _player == null and _mgr:
		_player = _mgr.player
	if _cm == null and _mgr:
		_cm = _mgr.chunk_manager   # cache the world-block source for line-of-sight checks
	# is_instance_valid (not just == null) so a FREED player reference (e.g. the world
	# subtree torn down on "back to menu") can't slip through to _player.is_dead and error.
	var player_ok: bool = is_instance_valid(_player) and not _player.is_dead

	# Line-of-sight aggro: decide whether we're actively chasing this frame. When the
	# player is out of range / behind a wall (past the grace window) _aggro is false and
	# the movement branches below idle/slow instead of homing through the terrain.
	_update_aggro(dt, player_ok)

	if _hitstun > 0.0:
		# Staggered: don't steer — let the hit's knockback actually fling it back
		# (gravity still pulls grounded enemies down). This is what makes a hit land.
		if not flies:
			velocity.y += GRAVITY * dt
	elif player_ok and _aggro:
		if ranged:
			velocity.y += GRAVITY * dt
			var dxp: float = _player.global_position.x - global_position.x
			var dist: float = absf(dxp)
			# Kite: back off if too close, close in if too far, else hold and fire.
			if dist < 80.0:
				velocity.x = -signf(dxp) * speed
			elif dist > 200.0:
				velocity.x = signf(dxp) * speed
			else:
				velocity.x = move_toward(velocity.x, 0.0, speed * dt)
			# Hop when pinned against terrain so the caster doesn't get stuck.
			if is_on_wall() and is_on_floor():
				velocity.y = -240.0
			_handle_shoot(dt)
		elif flies:
			if not _has_los:
				# Grace pursuit (just lost sight): coast in the last-seen direction and
				# ease the vertical drift out, instead of re-homing on the hidden target
				# and flying into the wall it slipped behind.
				velocity.x = _last_seen_dir * speed
				velocity.y = move_toward(velocity.y, 0.0, speed * dt)
			else:
				# Home toward the player, but EASE the speed down inside a small hover
				# radius so we settle next to them instead of flying at full speed THROUGH
				# the target and snapping back every frame (that overshoot, fighting with the
				# separation nudge, was the jitter/seizure). Outside the radius: full speed.
				var dir: Vector2 = _player.global_position - global_position
				var fdist: float = dir.length()
				if fdist > 0.001:
					var ramp: float = clampf(fdist / FLY_HOVER_RADIUS, 0.0, 1.0)
					velocity = (dir / fdist) * speed * ramp
				else:
					velocity = Vector2.ZERO
		else:
			velocity.y += GRAVITY * dt
			var dxp2: float = _player.global_position.x - global_position.x
			var dyp2: float = _player.global_position.y - global_position.y
			# A charger runs its telegraph→dash state machine (overrides movement while
			# winding up / dashing); otherwise it walks in like a normal grounded enemy.
			# Advance until ADJACENT, then hold — don't keep charging into the player's exact
			# column, so a pack lines up around the player instead of all piling on one spot.
			# BUT if the player is well BELOW us, keep advancing toward their column so we
			# stride off the ledge and DROP down to them (otherwise the stop-at-adjacent
			# parks us on the edge above and we never come down to attack).
			if charges and _charge_handle(dxp2, dyp2, dt):
				pass
			elif not _has_los:
				# Grace pursuit (just lost sight): keep walking toward the LAST-KNOWN
				# direction rather than steering by the now-hidden live position, so it
				# doesn't curve through the wall — it presses on the way it last saw them.
				velocity.x = _last_seen_dir * speed
			elif absf(dxp2) > 13.0 or dyp2 > 20.0:
				velocity.x = signf(dxp2) * speed
			else:
				velocity.x = move_toward(velocity.x, 0.0, speed * 2.0 * dt)
			# Hop if blocked or the target is above
			if is_on_floor() and (is_on_wall() or _player.global_position.y < global_position.y - 10):
				velocity.y = -260.0
	else:
		# Idle: not chasing (no target, or the player is out of range / behind a wall past
		# the grace window). Grounded enemies fall and ease to a halt; flyers ease BOTH axes
		# to a gentle hover instead of homing through terrain or drifting off on stale velocity.
		if not flies:
			velocity.y += GRAVITY * dt
		else:
			velocity.y = move_toward(velocity.y, 0.0, speed * dt)
		velocity.x = move_toward(velocity.x, 0.0, speed * dt)

	# Spread out: nudge away from enemies crowding the same spot so they fan out around
	# the player instead of piling into one overlapping clump (works with the no-stack
	# collision change). Skipped while staggered so a hit's knockback still reads.
	if _hitstun <= 0.0:
		if flies:
			# Flyers get only a GENTLE spread nudge (<= FLY_SEP_WEIGHT*speed) so two bats
			# drift apart instead of the push exceeding and REVERSING the homing velocity
			# every frame. Capped at a fraction of the current homing speed too, so when
			# they've eased to a hover near the player the nudge can't fling them around.
			var sep: float = _separation_push() * speed * FLY_SEP_WEIGHT
			var cap: float = absf(velocity.x) + speed * FLY_SEP_WEIGHT
			velocity.x += clampf(sep, -cap, cap)
		else:
			velocity.x += _separation_push() * speed * 0.9

	move_and_slide()
	_contact_damage()
	if _use_sprite:
		_update_enemy_sprite()
	queue_redraw()


## True if no solid block sits between this enemy's centre and the player's centre.
## Steps along the line in ~half-block increments and samples the chunk manager; the
## first solid cell blocks sight. With no chunk manager (shouldn't happen post-setup)
## we fall back to "can see" so behaviour is never WORSE than the old wallhack. Unloaded
## chunks read as AIR (get_block returns Blocks.AIR), which is fine — there's no wall there.
func _has_los_to_player() -> bool:
	if not is_instance_valid(_player):
		return false
	if _cm == null:
		return true
	var from: Vector2 = global_position
	var to: Vector2 = _player.global_position
	var seg: Vector2 = to - from
	var dist: float = seg.length()
	if dist <= LOS_STEP:
		return true                              # essentially on top of us — trivially visible
	var steps: int = int(ceil(dist / LOS_STEP))
	var inv: float = 1.0 / float(steps)
	# Sample interior points only (skip endpoints): the enemy's own cell and the player's
	# cell don't count as occluders, so standing on/near a solid floor never blinds it.
	for i: int in range(1, steps):
		var p: Vector2 = from + seg * (float(i) * inv)
		var bx: int = floori(p.x / Blocks.BLOCK_SIZE)
		var by: int = floori(p.y / Blocks.BLOCK_SIZE)
		var b: int = _cm.get_block(bx, by)
		if Blocks.is_solid(b):
			return false
	return true


## Decides whether the enemy is actively chasing this frame (sets _aggro). Aggro turns ON
## when the player is within DETECT_RANGE and currently visible; once on, a LOS_GRACE timer
## keeps it on through brief sight losses (pursuing _last_seen_dir), then it drops. A charger
## mid telegraph→dash stays aggroed so its lunge always finishes once committed.
func _update_aggro(dt: float, player_ok: bool) -> void:
	_seen_timer = maxf(0.0, _seen_timer - dt)
	if not player_ok:
		_aggro = false
		_seen_timer = 0.0
		return
	var dist: float = global_position.distance_to(_player.global_position)
	_has_los = dist <= DETECT_RANGE and _has_los_to_player()
	if _has_los:
		_seen_timer = LOS_GRACE                  # refresh the grace window every frame we see them
		var dxp: float = _player.global_position.x - global_position.x
		if absf(dxp) > 0.5:
			_last_seen_dir = signf(dxp)
	# Aggro persists while we can see them OR within the grace window after losing sight.
	_aggro = _seen_timer > 0.0
	# A charger that has already committed (winding up or dashing) must keep aggro so the
	# state machine isn't cut off mid-lunge if LOS flickers behind a wall during the dash.
	if charges and (_windup_t > 0.0 or _dash_t > 0.0):
		_aggro = true


## A small horizontal steer away from enemies crowding the same spot (so a pack fans out
## instead of overlapping at one point). Returns ~-1..1. O(n²) over the enemy group, fine
## for the handful that are ever active at once.
func _separation_push() -> float:
	var push := 0.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == self or not is_instance_valid(e):
			continue
		var off: Vector2 = global_position - (e as Node2D).global_position
		if absf(off.x) < 20.0 and absf(off.y) < 20.0:
			if absf(off.x) > 0.5:
				push += signf(off.x)
			else:
				push += 1.0 if (get_instance_id() & 1) else -1.0   # break exact overlaps
	return clampf(push, -1.0, 1.0)


## Charger state machine. Returns true while it OWNS velocity.x (winding up / dashing) so
## the caller skips the normal walk. approach → windup (brace, telegraph) → explosive dash
## → cooldown. The windup gives the player a beat to dodge the lunge.
func _charge_handle(dxp: float, dyp: float, dt: float) -> bool:
	_charge_cd = maxf(0.0, _charge_cd - dt)
	if _dash_t > 0.0:
		_dash_t -= dt
		velocity.x = _charge_dir * speed * 3.4          # explosive lunge
		return true
	if _windup_t > 0.0:
		_windup_t -= dt
		velocity.x = move_toward(velocity.x, 0.0, speed * 5.0 * dt)   # brace (telegraph)
		if _windup_t <= 0.0:
			_charge_dir = signf(dxp) if absf(dxp) > 0.5 else _charge_dir
			_dash_t = 0.32
		return true
	# Off cooldown + player roughly level and in range → wind up a charge.
	if _charge_cd <= 0.0 and absf(dxp) < 130.0 and absf(dyp) < 26.0:
		_windup_t = 0.42
		_charge_cd = 2.8
		return true
	return false


func _handle_shoot(dt: float) -> void:
	_shoot_cd -= dt
	if _shoot_cd > 0.0 or not is_instance_valid(_player):
		return
	var to_player: Vector2 = _player.global_position - global_position
	if to_player.length() > 340.0:
		return
	_shoot_cd = randf_range(1.6, 2.4)
	var cm = _mgr.chunk_manager if _mgr else null
	var proj := Projectile.new()
	# Slow shot so it reads as telegraphed and is dodgeable.
	proj.setup(global_position, to_player.normalized() * 200.0, damage, cm, Color(1.0, 0.5, 1.0), true)
	get_parent().add_child(proj)
	Events.hit_fx.emit(global_position, _color)


func _contact_damage() -> void:
	if not is_instance_valid(_player) or _player.is_dead or _hit_cd > 0.0:
		return
	if global_position.distance_to(_player.global_position) < (w * 0.5 + 12.0):
		var hp_before: int = _player.hp
		_player.take_damage(damage)
		_hit_cd = 0.6
		# Apply on-hit debuff only if the hit actually landed (not i-frames)
		if _on_hit_buff != "" and _player.buffs and _player.hp < hp_before:
			_player.buffs.apply(_on_hit_buff)
		# Knock the player back
		var kdir := signf(_player.global_position.x - global_position.x)
		_player.apply_knockback(Vector2(kdir * 160.0, -120.0))


func take_damage(amount: int, from_pos: Vector2 = Vector2.ZERO, crit: bool = false) -> void:
	if _dead:
		return   # already dying — avoid double-counting kills/XP from same-frame hits
	hp -= amount
	_flash = 0.12
	Events.hit_fx.emit(global_position, _color)
	Events.damage_number.emit(global_position + Vector2(0, -h * 0.5), amount,
		Color("#ff8a3d") if crit else Color("#ffe066"))
	# Juice: a brief hitstop + small shake so the strike lands with weight.
	Events.hit_stop.emit(0.08 if crit else 0.05)
	Events.camera_shake.emit(4.0 if crit else 2.5)
	var kdir := signf(global_position.x - from_pos.x)
	if kdir == 0.0:
		kdir = 1.0
	# Knockback + hitstun scale with the hit, so a heavy blow flings + staggers the
	# enemy noticeably. The stagger is the key: _physics_process stops steering while
	# _hitstun is active, so the knockback actually carries instead of being erased by
	# the chase-AI on the very next frame (that was why hits felt weightless).
	velocity.x = kdir * clampf(150.0 + float(amount) * 6.0, 150.0, 340.0)
	if not flies:
		velocity.y = -165.0
	_hitstun = clampf(0.09 + float(amount) * 0.004, 0.09, 0.22)
	if hp <= 0:
		Events.hit_stop.emit(0.12)           # a juicier freeze on the kill
		Events.camera_shake.emit(5.5)        # a bigger pop on the kill
		Events.hit_fx.emit(global_position, _color)
		_die()


func _die() -> void:
	_dead = true
	if _mgr and _mgr.drop_manager:
		for d in Items.roll_drops(kind):
			_mgr.drop_manager.spawn(d[0], d[1], global_position)
		# Lua Corrompida: the corruption seeps into every kill — a bonus crystal shard,
		# so the harder night also pays out better ("gain something new").
		if _mgr._corrupt_moon and randf() < 0.35:
			_mgr.drop_manager.spawn("crystal_fragment", 1, global_position)
	Events.enemy_killed.emit(kind)
	queue_free()


## Cyan Aetherium-infection accent — the corruption's signature glow. HDR so it blooms.
const AETHER := Color(0.25, 2.2, 2.7)
const RUST   := Color(0.34, 0.18, 0.11)   # oxidised fused metal

func _draw() -> void:
	# Soft contact shadow on the ground so grounded creatures read as planted, not
	# floating cut-outs (skip the bat — it flies, a shadow under it looks wrong).
	if kind != "bat":
		Art.ellipse(self, Vector2(0, h * 0.5 - 0.5), w * 0.46, h * 0.12, Color(0, 0, 0, 0.22))

	# Humanoid enemies are drawn by their AnimatedSprite (HeroSprite); only the
	# remaining procedural creatures draw their body here.
	if _use_sprite:
		_draw_hp_bar()
		return

	var c := _color if _flash <= 0.0 else Color(2.0, 2.0, 2.2)   # bright flash, tame bloom
	var dark := c.darkened(0.45)
	var lite := c.lightened(0.4)
	var face := Vector2(signf(velocity.x) if absf(velocity.x) > 1.0 else 1.0, 0.15)

	match kind:
		"bat":              _draw_bat(c, dark, lite)
		"crystal_spider":   _draw_spider(c, dark, lite, face)
		"fire_demon":       _draw_demon(c, dark, lite, face)
		"scrap_sentinel":   _draw_sentinel(c, dark, lite, face)
		"charger":          _draw_charger(c, dark, lite, face)
		"cyber_infiltrator":_draw_humanoid(c, dark, lite, face, Color(0.3, 2.4, 2.8), true)
		"caster":           _draw_humanoid(c, dark, lite, face, Color(2.6, 0.6, 2.8), true)
		"zombie":           _draw_humanoid(c, dark, lite, face, Color(2.4, 0.5, 0.5), false)
		_:                  _draw_slime(c, dark, lite, face)

	_draw_hp_bar()


func _draw_hp_bar() -> void:
	if hp >= max_hp or hp <= 0:
		return
	var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
	var bw := maxf(float(w), 16.0)
	var x := -bw * 0.5
	var y := -h * 0.5 - 8.0
	draw_rect(Rect2(x - 1.0, y - 1.0, bw + 2.0, 5.0), Color(0, 0, 0, 0.7))   # border / backdrop
	draw_rect(Rect2(x, y, bw, 3.0), Color(0.2, 0.04, 0.04))                  # empty track
	var col := Color(0.95, 0.25, 0.25).lerp(Color(0.35, 0.95, 0.4), ratio)  # red → green
	draw_rect(Rect2(x, y, bw * ratio, 3.0), col)


## A low, wide charging beast: bulky body, three stubby legs, a lowered head with two
## forward tusks, and a glowing eye that flares red while it winds up the lunge (the tell).
func _draw_charger(c: Color, dark: Color, lite: Color, face: Vector2) -> void:
	var fx := face.x
	var winding := _windup_t > 0.0
	var dashing := _dash_t > 0.0
	for sx: float in [-0.6, 0.0, 0.6]:                 # three stubby legs (streak back mid-dash)
		var legx := sx * w * 0.42
		Art.limb(self, Vector2(legx, h * 0.16), Vector2(legx + fx * (2.5 if dashing else 0.0), h * 0.5), 2.4, dark.darkened(0.2))
	Art.ellipse(self, Vector2(0, 0), w * 0.46, h * 0.42, dark)              # bulky body
	Art.ellipse(self, Vector2(0, -h * 0.06), w * 0.40, h * 0.34, c)
	Art.ellipse(self, Vector2(-fx * w * 0.16, -h * 0.16), w * 0.13, h * 0.12, lite)   # back highlight
	var hx := fx * w * 0.42                              # lowered head toward facing
	var hy := h * 0.06
	Art.ellipse(self, Vector2(hx, hy), w * 0.2, h * 0.32, c.darkened(0.08))
	Art.limb(self, Vector2(hx, hy - h * 0.18), Vector2(hx + fx * w * 0.32, hy - h * 0.28), 1.8, lite)   # tusks
	Art.limb(self, Vector2(hx, hy + h * 0.12), Vector2(hx + fx * w * 0.32, hy + h * 0.02), 1.8, lite)
	var eye := Color(2.8, 0.55, 0.3) if (winding or dashing) else Color(1.7, 0.7, 0.35)
	Art.ellipse(self, Vector2(hx, hy - h * 0.06), w * 0.06, h * 0.09, eye)  # glowing eye (flares on the tell)


func _draw_slime(c: Color, dark: Color, lite: Color, face: Vector2) -> void:
	var squash := 1.0 + 0.14 * sin(_anim * 8.0)
	var bw := w * 0.62 * squash
	var bh := h * 0.55 / squash
	var cy := h * 0.5 - bh   # rest on the ground
	# Aetherium leak puddling beneath the body
	Art.ellipse(self, Vector2(0, h * 0.5 - 1.0), bw * 1.05, bh * 0.3, Color(AETHER.r, AETHER.g, AETHER.b, 0.16))
	Art.ellipse(self, Vector2(0, cy), bw, bh, dark)                                 # silhouette base
	Art.ellipse(self, Vector2(0, cy - bh * 0.12), bw * 0.94, bh * 0.84, c)          # lit dome
	Art.ellipse(self, Vector2(0, cy + bh * 0.45), bw * 0.96, bh * 0.5, dark)        # belly shade
	# Embedded rusted scrap shards suspended in the ooze
	Art.ellipse(self, Vector2(bw * 0.42, cy + bh * 0.1), 1.4, 1.0, RUST)
	Art.ellipse(self, Vector2(-bw * 0.1, cy + bh * 0.35), 1.2, 1.0, RUST)
	_poly(PackedVector2Array([
		Vector2(bw * 0.05, cy + bh * 0.2), Vector2(bw * 0.22, cy - bh * 0.05),
		Vector2(bw * 0.3, cy + bh * 0.3)]), RUST.lightened(0.15))
	# Glistening Aetherium core glowing through the translucent membrane
	Art.glow_eye(self, Vector2(0, cy + bh * 0.05), 1.6, AETHER)
	Art.ellipse(self, Vector2(-bw * 0.28, cy - bh * 0.45), bw * 0.32, bh * 0.22, Color(1, 1, 1, 0.5))  # gloss
	Art.glow_eye(self, Vector2(-bw * 0.3, cy - bh * 0.15), 1.5, Color(2.8, 0.45, 0.4))
	Art.glow_eye(self, Vector2(bw * 0.3, cy - bh * 0.15), 1.5, Color(2.8, 0.45, 0.4))
	draw_arc(Vector2(0, cy + bh * 0.22), bw * 0.32, 0.25, PI - 0.25, 9, Color(0.05, 0.04, 0.06), 1.4)  # jagged maw


## Safe polygon fill: properly triangulates (so concave shapes keep their form)
## and silently skips a polygon the triangulator rejects, instead of spamming
## "Invalid polygon data, triangulation failed" for a degenerate creature shape.
func _poly(pts: PackedVector2Array, col: Color) -> void:
	var n := pts.size()
	if n < 3:
		return
	# Pixel-rasterized polygon fill (even-odd ray cast) on the same coarse PX grid
	# Art uses. We deliberately DON'T call draw_colored_polygon: its triangulator
	# emits "Invalid polygon data, triangulation failed" on the self-intersecting
	# shapes our ANIMATED creatures make (the flapping bat membrane). Filling with
	# draw_rect cells can never trip triangulation AND keeps the chunky pixel look.
	var px := Art.PX
	var minx := pts[0].x
	var maxx := pts[0].x
	var miny := pts[0].y
	var maxy := pts[0].y
	for p in pts:
		minx = minf(minx, p.x)
		maxx = maxf(maxx, p.x)
		miny = minf(miny, p.y)
		maxy = maxf(maxy, p.y)
	var gx := floorf(minx / px) * px
	while gx <= maxx:
		var gy := floorf(miny / px) * px
		while gy <= maxy:
			var cx := gx + px * 0.5
			var cy := gy + px * 0.5
			var inside := false
			var j := n - 1
			for i in range(n):
				var vi := pts[i]
				var vj := pts[j]
				if ((vi.y > cy) != (vj.y > cy)) and (cx < (vj.x - vi.x) * (cy - vi.y) / (vj.y - vi.y) + vi.x):
					inside = not inside
				j = i
			if inside:
				draw_rect(Rect2(gx, gy, px, px), col)
			gy += px
		gx += px


func _draw_bat(c: Color, dark: Color, lite: Color) -> void:
	var flap := sin(_anim * 16.0) * h * 0.5
	for sx in [-1.0, 1.0]:
		var tip := Vector2(sx * w * 0.95, -flap)
		var elbow := Vector2(sx * w * 0.5, -flap * 0.45 - 1.0)
		var shoulder := Vector2(sx * w * 0.2, 0)
		# membrane: dark webbing behind the strut bones
		_poly(PackedVector2Array([
			shoulder, elbow, tip, Vector2(sx * w * 0.45, h * 0.28), Vector2(sx * w * 0.18, h * 0.1)]),
			dark.darkened(0.2))
		Art.limb(self, shoulder, elbow, 1.4, c)              # upper wing bone
		Art.limb(self, elbow, tip, 1.1, c)                   # forearm bone
		Art.limb(self, elbow, Vector2(sx * w * 0.55, h * 0.25), 1.0, dark)   # finger strut
		# Aetherium veins glowing along the membrane
		Art.limb(self, shoulder, tip, 0.6, Color(AETHER.r, AETHER.g, AETHER.b, 0.7))
	Art.ellipse(self, Vector2(0, 0.5), w * 0.36, h * 0.46, dark)   # body silhouette
	Art.ellipse(self, Vector2(0, -0.5), w * 0.3, h * 0.4, c)       # lit body
	Art.ellipse(self, Vector2(-w * 0.12, -h * 0.2), w * 0.12, h * 0.14, lite)   # back highlight
	# ears with cyan-tipped infection
	_poly(PackedVector2Array([Vector2(-w * 0.2, -h * 0.3), Vector2(-w * 0.34, -h * 0.66), Vector2(-w * 0.05, -h * 0.36)]), c)
	_poly(PackedVector2Array([Vector2(w * 0.2, -h * 0.3), Vector2(w * 0.34, -h * 0.66), Vector2(w * 0.05, -h * 0.36)]), c)
	Art.ellipse(self, Vector2(-w * 0.3, -h * 0.6), 0.9, 0.9, AETHER)
	Art.ellipse(self, Vector2(w * 0.3, -h * 0.6), 0.9, 0.9, AETHER)
	# fangs
	_poly(PackedVector2Array([Vector2(-w * 0.1, h * 0.28), Vector2(-w * 0.16, h * 0.46), Vector2(-w * 0.02, h * 0.3)]), lite)
	_poly(PackedVector2Array([Vector2(w * 0.1, h * 0.28), Vector2(w * 0.16, h * 0.46), Vector2(w * 0.02, h * 0.3)]), lite)
	Art.glow_eye(self, Vector2(-w * 0.14, -h * 0.05), 1.3, Color(2.9, 0.35, 0.35))
	Art.glow_eye(self, Vector2(w * 0.14, -h * 0.05), 1.3, Color(2.9, 0.35, 0.35))


func _draw_spider(c: Color, dark: Color, lite: Color, face: Vector2) -> void:
	for sx in [-1.0, 1.0]:
		for li in range(3):
			var ly := -h * 0.18 + li * h * 0.22
			var knee := Vector2(sx * w * 0.48, ly - 2.5 + sin(_anim * 10.0 + li) * 1.5)
			var foot := Vector2(sx * w * 0.74, ly + 3.5)
			Art.limb(self, Vector2(sx * w * 0.18, ly), knee, 1.6, dark)    # femur
			Art.limb(self, knee, foot, 1.1, dark.darkened(0.2))            # tarsus
			Art.ellipse(self, knee, 1.0, 1.0, AETHER)                      # glowing joint
			_poly(PackedVector2Array([                       # crystal foot-spike
				foot, foot + Vector2(sx * 1.0, 2.5), foot + Vector2(sx * 2.0, 0.5)]), lite)
	Art.ellipse(self, Vector2(0, h * 0.08), w * 0.44, h * 0.42, dark)     # abdomen base
	Art.ellipse(self, Vector2(0, h * 0.02), w * 0.36, h * 0.34, c)        # carapace
	Art.ellipse(self, Vector2(-w * 0.12, h * 0.0), w * 0.12, h * 0.1, lite)   # carapace sheen
	# faceted Aetherium crystal cluster bursting from the back
	for dx: float in [-0.22, 0.0, 0.22]:
		var bx := dx * float(w)
		_poly(PackedVector2Array([
			Vector2(bx - 1.6, -h * 0.18), Vector2(bx + 1.6, -h * 0.18),
			Vector2(bx, -h * 0.46)]), AETHER)
		_poly(PackedVector2Array([
			Vector2(bx, -h * 0.18), Vector2(bx + 1.6, -h * 0.18),
			Vector2(bx, -h * 0.46)]), AETHER.darkened(0.4))   # facet shade
	Art.ellipse(self, Vector2(0, -h * 0.2), w * 0.28, h * 0.22, dark)     # cephalothorax / head
	# fangs / chelicerae
	_poly(PackedVector2Array([Vector2(-2.0, -h * 0.08), Vector2(-3.0, h * 0.06), Vector2(-0.5, -h * 0.06)]), dark.darkened(0.3))
	_poly(PackedVector2Array([Vector2(2.0, -h * 0.08), Vector2(3.0, h * 0.06), Vector2(0.5, -h * 0.06)]), dark.darkened(0.3))
	# four-eye cluster
	Art.glow_eye(self, Vector2(-2.4, -h * 0.2), 1.0, Color(2.4, 0.7, 2.9))
	Art.glow_eye(self, Vector2(2.4, -h * 0.2), 1.0, Color(2.4, 0.7, 2.9))
	Art.glow_eye(self, Vector2(-1.0, -h * 0.27), 0.7, Color(2.0, 0.6, 2.6))
	Art.glow_eye(self, Vector2(1.0, -h * 0.27), 0.7, Color(2.0, 0.6, 2.6))


func _draw_demon(c: Color, dark: Color, lite: Color, face: Vector2) -> void:
	var pulse := 0.85 + 0.15 * sin(_anim * 9.0)
	# layered fire aura — HDR so it blooms
	Art.ellipse(self, Vector2(0, 1), w * 0.68 * pulse, h * 0.66 * pulse, Color(2.4, 0.6, 0.1, 0.18))
	Art.ellipse(self, Vector2(0, -1), w * 0.5 * pulse, h * 0.5 * pulse, Color(3.0, 1.0, 0.2, 0.22))
	# flame tongues licking off the top
	for ti in range(3):
		var fx := (ti - 1) * w * 0.28
		var fl := h * (0.5 + 0.25 * sin(_anim * 12.0 + ti * 2.0))
		_poly(PackedVector2Array([
			Vector2(fx - 1.5, -h * 0.35), Vector2(fx + 1.5, -h * 0.35),
			Vector2(fx, -fl)]), Color(3.2, 1.1, 0.2, 0.7))
	Art.wing(self, Vector2(-w * 0.2, -2), Vector2(-w * 0.85, -h * 0.45 + sin(_anim * 8.0) * 3.0), 3, dark)
	Art.wing(self, Vector2(w * 0.2, -2), Vector2(w * 0.85, -h * 0.45 + sin(_anim * 8.0) * 3.0), 3, dark)
	Art.ellipse(self, Vector2(0, 0.5), w * 0.46, h * 0.48, dark)      # charred body silhouette
	Art.ellipse(self, Vector2(0, 0), w * 0.4, h * 0.42, c)            # body
	# cracked molten-core fissures glowing through the hide
	Art.limb(self, Vector2(-w * 0.15, -h * 0.15), Vector2(w * 0.05, h * 0.2), 0.7, Color(3.4, 1.2, 0.2))
	Art.limb(self, Vector2(w * 0.18, -h * 0.05), Vector2(w * 0.02, h * 0.25), 0.6, Color(3.4, 1.0, 0.15))
	Art.ellipse(self, Vector2(0, h * 0.05), w * 0.16, h * 0.16, Color(3.6, 1.4, 0.3))   # heart-core
	# jagged horns
	_poly(PackedVector2Array([Vector2(-w * 0.25, -h * 0.35), Vector2(-w * 0.46, -h * 0.7), Vector2(-w * 0.34, -h * 0.5), Vector2(-w * 0.08, -h * 0.4)]), dark)
	_poly(PackedVector2Array([Vector2(w * 0.25, -h * 0.35), Vector2(w * 0.46, -h * 0.7), Vector2(w * 0.34, -h * 0.5), Vector2(w * 0.08, -h * 0.4)]), dark)
	# snarling fanged maw
	_poly(PackedVector2Array([Vector2(-w * 0.16, h * 0.12), Vector2(w * 0.16, h * 0.12), Vector2(0, h * 0.3)]), Color(0.06, 0.02, 0.02))
	_poly(PackedVector2Array([Vector2(-w * 0.1, h * 0.12), Vector2(-w * 0.06, h * 0.24), Vector2(-w * 0.02, h * 0.12)]), lite)
	_poly(PackedVector2Array([Vector2(w * 0.1, h * 0.12), Vector2(w * 0.06, h * 0.24), Vector2(w * 0.02, h * 0.12)]), lite)
	Art.glow_eye(self, Vector2(-3, -2), 1.6, Color(3.6, 1.5, 0.2))
	Art.glow_eye(self, Vector2(3, -2), 1.6, Color(3.6, 1.5, 0.2))


func _draw_sentinel(c: Color, dark: Color, lite: Color, face: Vector2) -> void:
	var bob := sin(_anim * 6.0) * 1.0
	# hydraulic piston legs with rusted feet
	for sx in [-1.0, 1.0]:
		var hip := Vector2(sx * w * 0.26, h * 0.08 + bob)
		var foot := Vector2(sx * w * 0.32, h * 0.5)
		Art.limb(self, hip, foot, 3.2, dark)
		Art.limb(self, hip, foot, 1.4, lite)                          # piston shaft sheen
		Art.round_rect(self, Rect2(sx * w * 0.32 - 3.0, h * 0.46, 6.0, 4.0), 1.0, RUST)   # foot pad
	# bulky welded chassis
	Art.round_rect(self, Rect2(-w * 0.46, -h * 0.42 + bob, w * 0.92, h * 0.68), 3.0, dark)   # base hull
	Art.round_rect(self, Rect2(-w * 0.42, -h * 0.4 + bob, w * 0.84, h * 0.62), 2.5, c)        # armor
	Art.round_rect(self, Rect2(-w * 0.42, -h * 0.4 + bob, w * 0.84, h * 0.18), 2.5, lite)     # lit top plate
	# rusted patch / battle damage
	Art.ellipse(self, Vector2(w * 0.22, h * 0.05 + bob), w * 0.16, h * 0.12, RUST)
	Art.ellipse(self, Vector2(-w * 0.28, -h * 0.12 + bob), 1.6, 2.0, RUST.lightened(0.1))
	# plate seam + rivets
	draw_line(Vector2(-w * 0.42, -h * 0.05 + bob), Vector2(w * 0.42, -h * 0.05 + bob), dark.darkened(0.3), 1.0)
	for rx in [-0.34, -0.12, 0.12, 0.34]:
		Art.ellipse(self, Vector2(rx * w, -h * 0.28 + bob), 1.0, 1.0, lite)        # top rivets
		Art.ellipse(self, Vector2(rx * w, h * 0.12 + bob), 1.0, 1.0, dark.darkened(0.3))  # lower rivets
	# heavy shoulder bolts
	Art.ellipse(self, Vector2(-w * 0.42, -h * 0.22 + bob), 2.4, 2.4, dark.darkened(0.2))
	Art.ellipse(self, Vector2(w * 0.42, -h * 0.22 + bob), 2.4, 2.4, dark.darkened(0.2))
	Art.ellipse(self, Vector2(-w * 0.42, -h * 0.22 + bob), 1.0, 1.0, lite)
	Art.ellipse(self, Vector2(w * 0.42, -h * 0.22 + bob), 1.0, 1.0, lite)
	# Aetherium power conduit pulsing on the chest
	Art.limb(self, Vector2(0, -h * 0.32 + bob), Vector2(0, -h * 0.02 + bob), 0.8, Color(AETHER.r, AETHER.g, AETHER.b, 0.6))
	# recessed scanner slit + sweeping eye
	draw_rect(Rect2(-w * 0.3, -h * 0.14 + bob, w * 0.6, 4.0), Color(0.04, 0.04, 0.05))
	Art.glow_eye(self, Vector2(face.x * w * 0.18 * (0.4 + 0.6 * sin(_anim * 3.0)), -h * 0.1 + bob), 2.2, Color(3.2, 0.3, 0.3))


func _draw_humanoid(c: Color, dark: Color, lite: Color, face: Vector2, eye_col: Color, robot: bool) -> void:
	var step := sin(_anim * 9.0) * 2.0
	# legs (with a darker silhouette pass behind for depth)
	Art.limb(self, Vector2(-w * 0.18, h * 0.12), Vector2(-w * 0.18 + step, h * 0.5), 3.0, dark.darkened(0.25))
	Art.limb(self, Vector2(w * 0.18, h * 0.12), Vector2(w * 0.18 - step, h * 0.5), 3.0, dark.darkened(0.25))
	Art.limb(self, Vector2(-w * 0.18, h * 0.12), Vector2(-w * 0.18 + step, h * 0.5), 2.2, dark)
	Art.limb(self, Vector2(w * 0.18, h * 0.12), Vector2(w * 0.18 - step, h * 0.5), 2.2, dark)
	# reaching arm — zombie lunges with claws, robots hold a steadier arm
	var hand := Vector2(face.x * w * 0.55, -h * 0.05 - (0.0 if robot else 2.0))
	Art.limb(self, Vector2(0, -h * 0.05), hand, 2.4, dark)
	Art.limb(self, Vector2(0, -h * 0.05), hand, 1.6, c)
	# torso silhouette + body
	Art.round_rect(self, Rect2(-w * 0.34, -h * 0.2, w * 0.68, h * 0.4), 2.5, dark)
	Art.round_rect(self, Rect2(-w * 0.3, -h * 0.18, w * 0.6, h * 0.36), 2.5, c)

	if robot:
		# armored shoulder pauldrons
		Art.round_rect(self, Rect2(-w * 0.4, -h * 0.18, w * 0.16, h * 0.12), 1.5, lite)
		Art.round_rect(self, Rect2(w * 0.24, -h * 0.18, w * 0.16, h * 0.12), 1.5, lite)
		# chest panel seams + glowing power core
		draw_line(Vector2(0, -h * 0.16), Vector2(0, h * 0.16), dark.darkened(0.4), 1.0)
		draw_line(Vector2(-w * 0.28, -h * 0.02), Vector2(w * 0.28, -h * 0.02), dark.darkened(0.4), 1.0)
		Art.glow_eye(self, Vector2(0, -h * 0.02), 1.2, eye_col)
		# exposed infection wires snaking down the side
		Art.limb(self, Vector2(w * 0.28, -h * 0.12), Vector2(w * 0.2, h * 0.16), 0.7, Color(eye_col.r, eye_col.g, eye_col.b, 0.7))
		# blocky head + visor with brow ridge for menace
		Art.round_rect(self, Rect2(-w * 0.3, -h * 0.5, w * 0.6, h * 0.32), 2.0, dark)
		Art.round_rect(self, Rect2(-w * 0.27, -h * 0.48, w * 0.54, h * 0.28), 2.0, lite)
		_poly(PackedVector2Array([   # angled brow shadow
			Vector2(-w * 0.27, -h * 0.42), Vector2(w * 0.27, -h * 0.42),
			Vector2(w * 0.2, -h * 0.36), Vector2(-w * 0.2, -h * 0.36)]), dark.darkened(0.3))
		draw_rect(Rect2(-w * 0.22, -h * 0.4, w * 0.44, 2.5), eye_col)       # visor bar
		Art.ellipse(self, Vector2(face.x * w * 0.1, -h * 0.39), 1.0, 1.0, Color(1, 1, 1, 0.95))  # scanning glint
		# caster (ranged) channels energy in its raised hand
		if ranged:
			Art.glow_eye(self, hand, 1.8, eye_col)
			Art.ellipse(self, hand, 2.6, 2.6, Color(eye_col.r, eye_col.g, eye_col.b, 0.25))
	else:
		# ZOMBIE — corrupted rotting flesh
		# torn chest revealing cyan-infected ribs
		for ri in range(3):
			var ry := -h * 0.08 + ri * h * 0.08
			draw_line(Vector2(-w * 0.16, ry), Vector2(w * 0.16, ry), dark.darkened(0.35), 1.0)
		Art.ellipse(self, Vector2(0, h * 0.02), w * 0.08, h * 0.06, AETHER)   # exposed infected wound
		Art.ellipse(self, Vector2(w * 0.18, h * 0.1), 1.4, 1.6, dark.darkened(0.4))   # rot blotch
		# clawed reaching hand
		_poly(PackedVector2Array([hand, hand + Vector2(face.x * 2.0, -1.5), hand + Vector2(face.x * 3.0, 0.5)]), lite)
		# hunched, lolling head
		Art.ellipse(self, Vector2(face.x * w * 0.05, -h * 0.36), w * 0.3, h * 0.18, dark)
		Art.ellipse(self, Vector2(face.x * w * 0.05, -h * 0.37), w * 0.26, h * 0.15, lite)
		# sunken socket shadows behind the glow
		Art.ellipse(self, Vector2(face.x * w * 0.05 - w * 0.1, -h * 0.36), 1.6, 1.4, Color(0.05, 0.06, 0.04))
		Art.ellipse(self, Vector2(face.x * w * 0.05 + w * 0.1, -h * 0.36), 1.6, 1.4, Color(0.05, 0.06, 0.04))
		Art.glow_eye(self, Vector2(face.x * w * 0.05 - w * 0.1, -h * 0.36), 1.1, eye_col)
		Art.glow_eye(self, Vector2(face.x * w * 0.05 + w * 0.1, -h * 0.36), 1.1, eye_col)
		# gaping jaw
		draw_arc(Vector2(face.x * w * 0.05, -h * 0.28), w * 0.12, 0.1, PI - 0.1, 8, Color(0.05, 0.05, 0.04), 1.4)

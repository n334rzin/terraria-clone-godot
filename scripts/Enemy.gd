## Enemy.gd
## CharacterBody2D enemy. Collides with the world TileMap like the player.
##   • "slime" — ground walker that hops toward the player.
##   • "bat"   — flyer that homes straight at the player (no gravity).
## Deals contact damage, takes melee damage + knockback, drops loot on death.

class_name Enemy
extends CharacterBody2D

const GRAVITY := 700.0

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
var _flash   : float = 0.0
var _hit_cd  : float = 0.0   # contact-damage cooldown
var _anim    : float = 0.0   # animation phase
var ranged   : bool  = false # fires hostile projectiles instead of charging
var _shoot_cd: float = 0.0
var _sprite     : AnimatedSprite2D
var _use_sprite : bool = false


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
		"cyber_infiltrator":
			hp = 50; damage = 11; speed = 78.0; flies = false
			_color = Color("#44aaff"); w = 14; h = 24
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
		_: # slime
			hp = 30; damage = 8; speed = 62.0; flies = false
			_color = Color("#4a8f2a"); w = 14; h = 12
	max_hp = hp


func _ready() -> void:
	add_to_group("enemies")
	var shape := RectangleShape2D.new()
	shape.size = Vector2(w, h)
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	_setup_sprite()


func _setup_sprite() -> void:
	var idle := Image.load_from_file("res://assets/enemies/%s_idle.png" % kind)
	var m1 := Image.load_from_file("res://assets/enemies/%s_move1.png" % kind)
	var m2 := Image.load_from_file("res://assets/enemies/%s_move2.png" % kind)
	if idle == null or m1 == null or m2 == null:
		return   # fall back to procedural drawing
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("idle"); frames.set_animation_loop("idle", true); frames.set_animation_speed("idle", 4.0)
	frames.add_frame("idle", ImageTexture.create_from_image(idle))
	frames.add_animation("move"); frames.set_animation_loop("move", true); frames.set_animation_speed("move", 8.0)
	frames.add_frame("move", ImageTexture.create_from_image(m1))
	frames.add_frame("move", ImageTexture.create_from_image(m2))

	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames  = frames
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var target_h := float(h) * 1.9
	var s := target_h / float(idle.get_height())
	_sprite.scale = Vector2(s, s)
	# Ground enemies: feet at hitbox bottom; flyers: centred
	_sprite.position.y = 0.0 if flies else (h * 0.5 - target_h * 0.5)
	_sprite.play("idle")
	add_child(_sprite)
	_use_sprite = true


func _physics_process(dt: float) -> void:
	_flash  = max(0.0, _flash - dt)
	_hit_cd = max(0.0, _hit_cd - dt)
	_anim  += dt

	if _player == null and _mgr:
		_player = _mgr.player

	if _player and not _player.is_dead:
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
			if is_on_floor() and is_on_wall():
				velocity.y = -240.0
			_handle_shoot(dt)
		elif flies:
			var dir: Vector2 = _player.global_position - global_position
			velocity = dir.normalized() * speed
		else:
			velocity.y += GRAVITY * dt
			var dx: float = signf(_player.global_position.x - global_position.x)
			velocity.x = dx * speed
			# Hop if blocked or the target is above
			if is_on_floor() and (is_on_wall() or _player.global_position.y < global_position.y - 10):
				velocity.y = -260.0
	else:
		if not flies:
			velocity.y += GRAVITY * dt
		velocity.x = move_toward(velocity.x, 0.0, speed * dt)

	move_and_slide()
	_contact_damage()
	_update_enemy_sprite()
	queue_redraw()


func _update_enemy_sprite() -> void:
	if not _use_sprite:
		return
	var moving := flies or absf(velocity.x) > 4.0
	var anim := "move" if moving else "idle"
	if _sprite.animation != anim:
		_sprite.play(anim)
	if absf(velocity.x) > 1.0:
		_sprite.flip_h = velocity.x < 0.0
	# Hit flash: bright enough to read, but not so HDR-bright it blooms into a
	# giant glowing blob (Color(3,3,3) used to explode under the bloom pass).
	_sprite.modulate = Color(1.8, 1.8, 1.8) if _flash > 0.0 else Color.WHITE


func _handle_shoot(dt: float) -> void:
	_shoot_cd -= dt
	if _shoot_cd > 0.0 or _player == null:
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
	if _player == null or _player.is_dead or _hit_cd > 0.0:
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
	hp -= amount
	_flash = 0.12
	Events.hit_fx.emit(global_position, _color)
	Events.damage_number.emit(global_position + Vector2(0, -h * 0.5), amount,
		Color("#ff8a3d") if crit else Color("#ffe066"))
	var kdir := signf(global_position.x - from_pos.x)
	if kdir == 0.0:
		kdir = 1.0
	velocity.x = kdir * 150.0
	if not flies:
		velocity.y = -150.0
	if hp <= 0:
		_die()


func _die() -> void:
	if _mgr and _mgr.drop_manager:
		for d in Items.roll_drops(kind):
			_mgr.drop_manager.spawn(d[0], d[1], global_position)
	Events.enemy_killed.emit(kind)
	queue_free()


func _draw() -> void:
	if _use_sprite:
		_draw_hp_bar()
		return
	var c := _color if _flash <= 0.0 else Color(3, 3, 3)   # HDR white flash → bloom
	var dark := c.darkened(0.35)
	var lite := c.lightened(0.35)
	var face := Vector2(signf(velocity.x) if absf(velocity.x) > 1.0 else 1.0, 0.15)

	match kind:
		"bat":              _draw_bat(c, dark, lite)
		"crystal_spider":   _draw_spider(c, dark, lite, face)
		"fire_demon":       _draw_demon(c, dark, lite, face)
		"scrap_sentinel":   _draw_sentinel(c, dark, lite, face)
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


func _draw_slime(c: Color, dark: Color, lite: Color, face: Vector2) -> void:
	var squash := 1.0 + 0.14 * sin(_anim * 8.0)
	var bw := w * 0.62 * squash
	var bh := h * 0.55 / squash
	var cy := h * 0.5 - bh   # rest on the ground
	Art.ellipse(self, Vector2(0, cy), bw, bh, c)
	Art.ellipse(self, Vector2(0, cy + bh * 0.4), bw * 0.95, bh * 0.55, dark)        # belly shade
	Art.ellipse(self, Vector2(-bw * 0.25, cy - bh * 0.35), bw * 0.3, bh * 0.25, Color(1, 1, 1, 0.5))  # gloss
	Art.glow_eye(self, Vector2(-bw * 0.28, cy - bh * 0.1), 1.6, Color(2.6, 0.5, 0.5))
	Art.glow_eye(self, Vector2(bw * 0.28, cy - bh * 0.1), 1.6, Color(2.6, 0.5, 0.5))
	draw_arc(Vector2(0, cy + bh * 0.25), bw * 0.3, 0.2, PI - 0.2, 8, Color(0.1, 0.1, 0.12), 1.0)  # smile


func _draw_bat(c: Color, dark: Color, lite: Color) -> void:
	var flap := sin(_anim * 16.0) * h * 0.5
	Art.wing(self, Vector2(-w * 0.2, 0), Vector2(-w * 0.95, -flap), 4, dark)
	Art.wing(self, Vector2(w * 0.2, 0), Vector2(w * 0.95, -flap), 4, dark)
	Art.ellipse(self, Vector2.ZERO, w * 0.34, h * 0.42, c)
	# ears
	draw_colored_polygon(PackedVector2Array([Vector2(-w * 0.2, -h * 0.3), Vector2(-w * 0.32, -h * 0.6), Vector2(-w * 0.05, -h * 0.35)]), c)
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.2, -h * 0.3), Vector2(w * 0.32, -h * 0.6), Vector2(w * 0.05, -h * 0.35)]), c)
	Art.glow_eye(self, Vector2(-w * 0.14, -h * 0.05), 1.3, Color(2.8, 0.4, 0.4))
	Art.glow_eye(self, Vector2(w * 0.14, -h * 0.05), 1.3, Color(2.8, 0.4, 0.4))


func _draw_spider(c: Color, dark: Color, lite: Color, face: Vector2) -> void:
	for sx in [-1.0, 1.0]:
		for li in range(3):
			var ly := -h * 0.18 + li * h * 0.22
			var knee := Vector2(sx * w * 0.45, ly - 2.0 + sin(_anim * 10.0 + li) * 1.5)
			var foot := Vector2(sx * w * 0.7, ly + 3.0)
			Art.limb(self, Vector2(sx * w * 0.2, ly), knee, 1.4, dark)
			Art.limb(self, knee, foot, 1.2, dark)
	Art.ellipse(self, Vector2(0, h * 0.05), w * 0.42, h * 0.4, c)          # abdomen
	# crystal spikes
	for dx in [-0.2, 0.0, 0.2]:
		draw_colored_polygon(PackedVector2Array([
			Vector2(dx * w, -h * 0.2), Vector2(dx * w - 1.5, -h * 0.4), Vector2(dx * w + 1.5, -h * 0.4)]), lite)
	Art.ellipse(self, Vector2(0, -h * 0.18), w * 0.26, h * 0.2, dark)      # head
	Art.glow_eye(self, Vector2(-2, -h * 0.18), 1.0, Color(2.4, 0.7, 2.9))
	Art.glow_eye(self, Vector2(2, -h * 0.18), 1.0, Color(2.4, 0.7, 2.9))


func _draw_demon(c: Color, dark: Color, lite: Color, face: Vector2) -> void:
	var pulse := 0.85 + 0.15 * sin(_anim * 9.0)
	Art.ellipse(self, Vector2.ZERO, w * 0.6 * pulse, h * 0.6 * pulse, Color(c.r * 1.5, c.g * 0.6, 0.1, 0.3))  # fire aura
	Art.wing(self, Vector2(-w * 0.2, -2), Vector2(-w * 0.8, -h * 0.4 + sin(_anim * 8.0) * 3.0), 3, dark)
	Art.wing(self, Vector2(w * 0.2, -2), Vector2(w * 0.8, -h * 0.4 + sin(_anim * 8.0) * 3.0), 3, dark)
	Art.ellipse(self, Vector2.ZERO, w * 0.42, h * 0.45, c)
	# horns
	draw_colored_polygon(PackedVector2Array([Vector2(-w * 0.25, -h * 0.35), Vector2(-w * 0.4, -h * 0.65), Vector2(-w * 0.1, -h * 0.4)]), dark)
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.25, -h * 0.35), Vector2(w * 0.4, -h * 0.65), Vector2(w * 0.1, -h * 0.4)]), dark)
	Art.glow_eye(self, Vector2(-3, -2), 1.6, Color(3.4, 1.5, 0.2))
	Art.glow_eye(self, Vector2(3, -2), 1.6, Color(3.4, 1.5, 0.2))


func _draw_sentinel(c: Color, dark: Color, lite: Color, face: Vector2) -> void:
	var bob := sin(_anim * 6.0) * 1.0
	# legs
	Art.limb(self, Vector2(-w * 0.25, h * 0.1), Vector2(-w * 0.3, h * 0.5), 3.0, dark)
	Art.limb(self, Vector2(w * 0.25, h * 0.1), Vector2(w * 0.3, h * 0.5), 3.0, dark)
	Art.round_rect(self, Rect2(-w * 0.45, -h * 0.4 + bob, w * 0.9, h * 0.65), 3.0, c)  # chassis
	Art.round_rect(self, Rect2(-w * 0.45, -h * 0.4 + bob, w * 0.9, h * 0.2), 3.0, lite)  # top plate
	# shoulder bolts
	Art.ellipse(self, Vector2(-w * 0.4, -h * 0.2 + bob), 2.0, 2.0, dark)
	Art.ellipse(self, Vector2(w * 0.4, -h * 0.2 + bob), 2.0, 2.0, dark)
	# single scanning eye
	Art.glow_eye(self, Vector2(face.x * w * 0.12, -h * 0.1 + bob), 2.2, Color(3.0, 0.3, 0.3))


func _draw_humanoid(c: Color, dark: Color, lite: Color, face: Vector2, eye_col: Color, robot: bool) -> void:
	var step := sin(_anim * 9.0) * 2.0
	# legs
	Art.limb(self, Vector2(-w * 0.18, h * 0.12), Vector2(-w * 0.18 + step, h * 0.5), 2.6, dark)
	Art.limb(self, Vector2(w * 0.18, h * 0.12), Vector2(w * 0.18 - step, h * 0.5), 2.6, dark)
	# reaching arm (zombie) / arm
	Art.limb(self, Vector2(0, -h * 0.05), Vector2(face.x * w * 0.55, -h * 0.05 - (0.0 if robot else 2.0)), 2.2, c)
	# torso
	Art.round_rect(self, Rect2(-w * 0.32, -h * 0.18, w * 0.64, h * 0.36), 2.5, c)
	# head
	if robot:
		Art.round_rect(self, Rect2(-w * 0.28, -h * 0.5, w * 0.56, h * 0.3), 2.5, lite)
		draw_rect(Rect2(-w * 0.22, -h * 0.4, w * 0.44, 2.5), eye_col)   # visor bar
	else:
		Art.ellipse(self, Vector2(0, -h * 0.35), w * 0.3, h * 0.17, lite)
		Art.glow_eye(self, Vector2(-w * 0.12, -h * 0.36), 1.2, eye_col)
		Art.glow_eye(self, Vector2(w * 0.12, -h * 0.36), 1.2, eye_col)

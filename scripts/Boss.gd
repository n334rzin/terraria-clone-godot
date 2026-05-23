## Boss.gd
## Flying boss with high HP, contact damage, a telegraphed AoE pulse, and (for
## the Eye) a second phase. Summoned by the player from a special item.
##
## boss_id: "probe" | "golem" | "eye"

class_name Boss
extends CharacterBody2D

var boss_id  : String = "probe"
var boss_name: String = "Sentinela Probe"
var hp       : int = 400
var max_hp   : int = 400
var damage   : int = 14
var speed    : float = 70.0
var _color   : Color = Color("#88ccff")
var radius   : float = 26.0

var _player
var _mgr               # EnemyManager
var _flash   : float = 0.0
var _hit_cd  : float = 0.0
var _pulse_cd: float = 3.0
var _pulse_warn : float = 0.0
var _phase2  : bool = false
var _minion_cd : float = 4.0
var _dead    : bool = false


func setup(mgr, id: String, pos: Vector2) -> void:
	_mgr = mgr
	boss_id = id
	global_position = pos
	_configure()


func _configure() -> void:
	match boss_id:
		"golem":
			boss_name = "Golem de Latão"
			hp = 800; damage = 22; speed = 60.0; radius = 34.0
			_color = Color("#ccaa44")
		"eye":
			boss_name = "Olho do Invocador"
			hp = 1200; damage = 26; speed = 92.0; radius = 30.0
			_color = Color("#ff2244")
		_:
			boss_name = "Sentinela Probe"
			hp = 400; damage = 14; speed = 70.0; radius = 26.0
			_color = Color("#88ccff")
	max_hp = hp


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("bosses")
	var shape := CircleShape2D.new()
	shape.radius = radius
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	Events.boss_spawned.emit(boss_name, max_hp)
	Events.boss_health.emit(hp, max_hp)


func _physics_process(dt: float) -> void:
	_flash   = max(0.0, _flash - dt)
	_hit_cd  = max(0.0, _hit_cd - dt)
	if _player == null and _mgr:
		_player = _mgr.player
	if _player == null or _player.is_dead:
		queue_redraw()
		return

	# Hover toward the player (flying)
	var to: Vector2 = _player.global_position - global_position
	velocity = to.normalized() * speed
	move_and_slide()
	_contact_damage()

	# AoE pulse
	_pulse_cd -= dt
	if _pulse_warn > 0.0:
		_pulse_warn -= dt
		if _pulse_warn <= 0.0:
			_do_pulse()
	elif _pulse_cd <= 0.0:
		_pulse_cd = randf_range(3.5, 5.5)
		_pulse_warn = 0.8   # telegraph window

	# Eye phase 2: spawn minions
	if boss_id == "eye":
		if not _phase2 and hp < max_hp / 2:
			_phase2 = true
			speed *= 1.25
			Events.toast.emit("O Olho enfurece!", Color("#ff4466"))
		if _phase2:
			_minion_cd -= dt
			if _minion_cd <= 0.0:
				_minion_cd = 5.0
				# Respect the global cap so phase 2 doesn't bury the player in bats.
				if _mgr and _mgr._enemy_count() < EnemyManager.MAX_ENEMIES + 2:
					_mgr._spawn("bat", floori(global_position.x / Blocks.BLOCK_SIZE),
						floori(global_position.y / Blocks.BLOCK_SIZE) - 2)

	queue_redraw()


func _contact_damage() -> void:
	if _hit_cd > 0.0:
		return
	if global_position.distance_to(_player.global_position) < radius + 12.0:
		_player.take_damage(damage)
		_hit_cd = 0.8
		var kdir := signf(_player.global_position.x - global_position.x)
		_player.apply_knockback(Vector2(kdir * 220.0, -150.0))


func _do_pulse() -> void:
	if global_position.distance_to(_player.global_position) < radius + 60.0:
		_player.take_damage(int(damage * 1.4))


func take_damage(amount: int, _from_pos: Vector2 = Vector2.ZERO, crit: bool = false) -> void:
	if _dead:
		return
	hp -= amount
	_flash = 0.10
	Events.hit_fx.emit(global_position, _color)
	Events.damage_number.emit(global_position + Vector2(0, -28), amount,
		Color("#ff8a3d") if crit else Color("#ffe066"))
	Events.boss_health.emit(maxi(0, hp), max_hp)
	if hp <= 0:
		_die()


func _die() -> void:
	_dead = true
	if _mgr and _mgr.drop_manager:
		for d in Items.roll_drops(boss_id):
			_mgr.drop_manager.spawn(d[0], d[1], global_position)
	Progression.record_boss_killed()
	Events.boss_defeated.emit(boss_id)
	Events.toast.emit(boss_name + " derrotado!", Color("#ffe566"))
	queue_free()


func _draw() -> void:
	var look := Vector2.RIGHT
	if _player:
		look = (_player.global_position - global_position).normalized()
	match boss_id:
		"golem": _draw_golem(look)
		"eye":   _draw_eye(look)
		_:       _draw_probe(look)
	# White hit-flash overlay
	if _flash > 0.0:
		draw_circle(Vector2.ZERO, radius * 1.05, Color(1, 1, 1, 0.65))
	# Pulse telegraph ring (pulsing alpha so it reads as a warning)
	if _pulse_warn > 0.0:
		var wa := 0.35 + 0.4 * sin(Time.get_ticks_msec() * 0.02)
		draw_arc(Vector2.ZERO, radius + 60.0, 0, TAU, 48, Color(1, 0.3, 0.2, wa), 3.0)


# ── Boss artwork ────────────────────────────────────────────────────────────

## Sentinel Probe — a hovering reconnaissance drone with a scanning lens.
func _draw_probe(look: Vector2) -> void:
	var r := radius
	var hull := Color("#9fb6c8")
	var dark := Color("#586577")
	draw_circle(Vector2.ZERO, r * 1.6, Color(_color.r, _color.g, _color.b, 0.12))   # aura
	# saucer hull
	Art.ellipse(self, Vector2(0, 2), r, r * 0.62, hull)
	Art.ellipse(self, Vector2(0, r * 0.30), r * 0.9, r * 0.34, dark)
	# dome
	Art.ellipse(self, Vector2(0, -r * 0.30), r * 0.55, r * 0.45, hull.lightened(0.1))
	# side fins
	draw_colored_polygon(PackedVector2Array([
		Vector2(-r, 0), Vector2(-r * 1.4, -r * 0.25), Vector2(-r * 1.4, r * 0.15)]), dark)
	draw_colored_polygon(PackedVector2Array([
		Vector2(r, 0), Vector2(r * 1.4, -r * 0.25), Vector2(r * 1.4, r * 0.15)]), dark)
	# scanning lens that tracks the player (glows)
	var lens := Vector2(0, -r * 0.26)
	Art.glow_eye(self, lens, r * 0.30, _color)
	draw_circle(lens + look * r * 0.12, r * 0.12, Color("#0a1420"))
	# antenna
	draw_line(Vector2(0, -r * 0.72), Vector2(0, -r * 1.1), hull, 2.0)
	draw_circle(Vector2(0, -r * 1.1), 3.0, _color)


## Brass Golem — a bulky riveted automaton with a glowing furnace core.
func _draw_golem(look: Vector2) -> void:
	var r := radius
	var brass := Color("#caa14a")
	var dark := Color("#6e561f")
	var core := Color("#ff7a18")
	draw_circle(Vector2.ZERO, r * 1.5, Color(core.r, core.g, core.b, 0.10))   # heat aura
	# torso (rounded block)
	Art.round_rect(self, Rect2(-r * 0.85, -r * 0.8, r * 1.7, r * 1.7), r * 0.28, brass)
	# shoulder plates
	Art.round_rect(self, Rect2(-r * 1.05, -r * 0.7, r * 0.5, r * 0.7), 4.0, dark)
	Art.round_rect(self, Rect2(r * 0.55, -r * 0.7, r * 0.5, r * 0.7), 4.0, dark)
	# head
	Art.round_rect(self, Rect2(-r * 0.42, -r * 1.15, r * 0.84, r * 0.55), 5.0, brass.lightened(0.08))
	# glowing eyes (track player slightly)
	var ex := look.x * r * 0.06
	Art.glow_eye(self, Vector2(-r * 0.18 + ex, -r * 0.88), r * 0.10, core)
	Art.glow_eye(self, Vector2(r * 0.18 + ex, -r * 0.88), r * 0.10, core)
	# furnace core
	Art.glow_eye(self, Vector2(0, r * 0.05), r * 0.26, core)
	# rivets
	for rv in [Vector2(-r * 0.6, -r * 0.5), Vector2(r * 0.6, -r * 0.5),
			Vector2(-r * 0.6, r * 0.55), Vector2(r * 0.6, r * 0.55)]:
		draw_circle(rv, 2.2, dark)


## Eye of the Core — a great mechanical eye; opens a toothed maw in phase 2.
func _draw_eye(look: Vector2) -> void:
	var r := radius
	draw_circle(Vector2.ZERO, r * 1.7, Color(_color.r, _color.g, _color.b, 0.14))   # menace aura
	# metallic socket ring
	draw_circle(Vector2.ZERO, r * 1.12, Color("#3a2230"))
	# sclera
	draw_circle(Vector2.ZERO, r, Color("#f3e9e0"))
	# veins
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for _i in range(7):
		var a := rng.randf() * TAU
		var p0 := Vector2(cos(a), sin(a)) * r * 0.55
		var p1 := Vector2(cos(a), sin(a)) * r * 0.98
		draw_line(p0, p1, Color(0.7, 0.15, 0.2, 0.5), 1.5)
	# iris + pupil tracking the player
	var ipos := look * r * 0.34
	draw_circle(ipos, r * 0.48, _color.darkened(0.1))
	draw_circle(ipos, r * 0.30, Color("#1a0008"))
	draw_circle(ipos - look * r * 0.1 - Vector2(r * 0.08, r * 0.10), r * 0.10, Color(1, 1, 1, 0.85))
	# phase-2 toothed maw under the eye
	if _phase2:
		var maw := Rect2(-r * 0.7, r * 0.7, r * 1.4, r * 0.5)
		draw_rect(maw, Color("#220008"))
		for ti in range(6):
			var tx := maw.position.x + maw.size.x * (float(ti) + 0.5) / 6.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(tx - 3, maw.position.y), Vector2(tx + 3, maw.position.y),
				Vector2(tx, maw.position.y + 8)]), Color("#f3e9e0"))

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
				if _mgr:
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
	hp -= amount
	_flash = 0.10
	Events.hit_fx.emit(global_position, _color)
	Events.damage_number.emit(global_position + Vector2(0, -28), amount,
		Color("#ff8a3d") if crit else Color("#ffe066"))
	Events.boss_health.emit(maxi(0, hp), max_hp)
	if hp <= 0:
		_die()


func _die() -> void:
	if _mgr and _mgr.drop_manager:
		for d in Items.roll_drops(boss_id):
			_mgr.drop_manager.spawn(d[0], d[1], global_position)
	Progression.record_boss_killed()
	Events.boss_defeated.emit(boss_id)
	Events.toast.emit(boss_name + " derrotado!", Color("#ffe566"))
	queue_free()


func _draw() -> void:
	var c := _color if _flash <= 0.0 else Color.WHITE
	draw_circle(Vector2.ZERO, radius, c)
	draw_circle(Vector2.ZERO, radius * 0.5, c.darkened(0.3))
	# Pulse telegraph ring
	if _pulse_warn > 0.0:
		draw_arc(Vector2.ZERO, radius + 60.0, 0, TAU, 48, Color(1, 0.3, 0.2, 0.6), 2.0)

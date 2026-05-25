## Boss.gd
## Multi-phase bosses with distinct, TELEGRAPHED attack patterns. Each boss
## changes behaviour at 66% and 33% HP (faster, new attacks, more projectiles).
## Big attacks have a visible wind-up "tell" so fights stay readable and fair.
##
## Summoned by the player from a special item (see Player.SUMMON) or by the QA
## tour via EnemyManager.spawn_boss(id).
##
## boss_id: "probe" | "golem" | "eye" | "flesh_wall"
##   probe       — "Vigilante Enferrujado": derelict cargo drone, telegraphed
##                 dash + laser fan, gains a spread burst.
##   golem       — "Mãe-Placa": geothermal-fusion AI; ground-slam shockwave + embers.
##   eye         — "Diretor Infectado": corrupted Aethel Corp director; ring-bullet
##                 bursts, summons minions, dive attack.
##   flesh_wall  — endgame wall in the underworld; on death enables HARDMODE.

class_name Boss
extends CharacterBody2D

const GRAVITY := 700.0

var boss_id  : String = "probe"
var boss_name: String = "Vigilante Enferrujado"
var hp       : int = 400
var max_hp   : int = 400
var damage   : int = 14
var speed    : float = 70.0
var _color   : Color = Color("#88ccff")
var radius   : float = 26.0
var flies    : bool  = true     # most bosses hover; flesh_wall is a grounded slab

var _player
var _mgr               # EnemyManager
var _flash   : float = 0.0
var _hit_cd  : float = 0.0

# Phase tracking (1 = full hp, 2 = <66%, 3 = <33%).
var _phase   : int = 1
var _phase2  : bool = false   # kept for the eye's existing maw artwork toggle

# Generic attack scheduler: each boss runs its own _attack_<id>() routine.
var _atk_cd   : float = 2.0    # time until next attack chosen
var _windup   : float = 0.0    # >0 while telegraphing; fires when it hits 0
var _windup_t : float = 0.0    # total wind-up duration (for telegraph drawing)
var _pending  : String = ""    # which attack fires when _windup elapses
var _telecol  : Color = Color(1, 0.3, 0.2)   # telegraph colour for current attack

# Movement helpers
var _dash_v   : Vector2 = Vector2.ZERO
var _dash_t   : float = 0.0
var _minion_cd: float = 4.0
var _slam_cd  : float = 0.0    # golem slam recovery
var _dead     : bool = false


func setup(mgr, id: String, pos: Vector2) -> void:
	_mgr = mgr
	boss_id = id
	global_position = pos
	_configure()


func _configure() -> void:
	match boss_id:
		"golem":
			boss_name = "Mãe-Placa"
			hp = 800; damage = 22; speed = 58.0; radius = 42.0
			_color = Color("#3ad6b0"); flies = false   # glowing teal circuitry
		"eye":
			boss_name = "Diretor Infectado"
			hp = 1200; damage = 26; speed = 92.0; radius = 44.0
			_color = Color("#ff2a3a"); flies = true     # corrupted dark red
		"flesh_wall":
			boss_name = "Devorador de Mundos"
			hp = 2400; damage = 30; speed = 46.0; radius = 46.0
			_color = Color("#c0394b"); flies = true
		"echo_prime":
			boss_name = "Eco Primordial"
			hp = 4000; damage = 36; speed = 100.0; radius = 50.0
			_color = Color("#8af0ff"); flies = true     # crystalline Aetherium core
		_:
			boss_name = "Vigilante Enferrujado"
			hp = 400; damage = 14; speed = 72.0; radius = 38.0
			_color = Color("#ff4d24"); flies = true      # red scanner glow
	max_hp = hp


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("bosses")
	# Same render layer as regular enemies/animals (z2): in FRONT of world tiles
	# (trees/blocks at z0) and below the player (z3). Without this a boss draws
	# behind tree canopies and behind its own minions.
	z_index = 2
	var shape := CircleShape2D.new()
	shape.radius = radius
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	Events.boss_spawned.emit(boss_name, max_hp)
	Events.boss_health.emit(hp, max_hp)


func _physics_process(dt: float) -> void:
	_flash  = max(0.0, _flash - dt)
	_hit_cd = max(0.0, _hit_cd - dt)
	if _player == null and _mgr:
		_player = _mgr.player
	# is_instance_valid (not just == null) so a FREED player reference (world torn down
	# on "back to menu") can't reach _player.is_dead / _move's _player.global_position.
	if not is_instance_valid(_player) or _player.is_dead:
		queue_redraw()
		return

	_update_phase()
	_move(dt)
	_contact_damage()
	_run_attacks(dt)
	queue_redraw()


# ── Phases ──────────────────────────────────────────────────────────────────

## Phase up at 66% / 33%. Each escalation is announced and bumps speed.
func _update_phase() -> void:
	var frac := float(hp) / float(max_hp)
	var want := 1
	if frac < 0.33:
		want = 3
	elif frac < 0.66:
		want = 2
	if want > _phase:
		_phase = want
		_phase2 = _phase >= 2
		speed *= 1.18
		_atk_cd = minf(_atk_cd, 0.8)   # press the attack on escalation
		var msg := "%s entra em fúria!" % boss_name
		if _phase == 3:
			msg = "%s — forma final!" % boss_name
		Events.toast.emit(msg, _color.lightened(0.2))
		Events.camera_shake.emit(6.0)


# ── Movement ──────────────────────────────────────────────────────────────────

func _move(dt: float) -> void:
	# Active dash overrides steering.
	if _dash_t > 0.0:
		_dash_t -= dt
		velocity = _dash_v
		move_and_slide()
		return

	var to: Vector2 = _player.global_position - global_position
	match boss_id:
		"golem":
			# Grounded chaser: walk toward player, hop over walls, obey gravity.
			velocity.y += GRAVITY * dt
			velocity.x = signf(to.x) * speed
			if is_on_floor() and (is_on_wall() or to.y < -16.0):
				velocity.y = -300.0
		"flesh_wall":
			# Slowly advances toward the player like a moving wall; slight bob.
			velocity = to.normalized() * speed
		"eye":
			# Hover, but keep a little distance so it reads (orbit-ish approach).
			var dist := to.length()
			var desired: float = 70.0 if _phase < 3 else 40.0
			if dist > desired + 24.0:
				velocity = to.normalized() * speed
			elif dist < desired - 24.0:
				velocity = -to.normalized() * speed * 0.6
			else:
				velocity = to.normalized() * speed * 0.25
		"echo_prime":
			# Fast mid-range orbiter (like the eye, a touch closer/quicker).
			var distp := to.length()
			var wantp: float = 92.0 if _phase < 3 else 58.0
			if distp > wantp + 28.0:
				velocity = to.normalized() * speed
			elif distp < wantp - 28.0:
				velocity = -to.normalized() * speed * 0.6
			else:
				velocity = to.normalized() * speed * 0.3
		_: # probe
			velocity = to.normalized() * speed
	move_and_slide()


# ── Attack scheduler ────────────────────────────────────────────────────────

func _run_attacks(dt: float) -> void:
	_minion_cd = max(0.0, _minion_cd - dt)
	_slam_cd   = max(0.0, _slam_cd - dt)

	# Resolve a telegraphed attack when its wind-up elapses.
	if _windup > 0.0:
		_windup -= dt
		if _windup <= 0.0:
			_fire_pending()
		return

	_atk_cd -= dt
	if _atk_cd > 0.0:
		return
	_choose_attack()


## Picks the next attack for this boss/phase and starts its telegraph.
func _choose_attack() -> void:
	match boss_id:
		"golem":      _choose_golem()
		"eye":        _choose_eye()
		"flesh_wall": _choose_flesh()
		"echo_prime": _choose_echo()
		_:            _choose_probe()


func _begin_windup(which: String, dur: float, col: Color) -> void:
	_pending  = which
	_windup   = dur
	_windup_t = dur
	_telecol  = col


func _fire_pending() -> void:
	var which := _pending
	_pending  = ""
	if not is_instance_valid(_player) or _player.is_dead:
		return                        # don't fire a telegraphed attack at a corpse (or freed player)
	match which:
		"probe_dash":   _do_probe_dash()
		"probe_fan":    _do_probe_fan()
		"probe_spread": _do_probe_spread()
		"golem_slam":   _do_golem_slam()
		"golem_embers": _do_golem_embers()
		"eye_ring":     _do_eye_ring()
		"eye_dive":     _do_eye_dive()
		"flesh_spew":   _do_flesh_spew()
		"flesh_lasers": _do_flesh_lasers()
		"echo_ring":    _do_echo_ring()
		"echo_dash":    _do_eye_dive()
		"echo_spiral":  _do_echo_spiral()
	# Cadence between attacks shortens with phase.
	var base := 2.6 - 0.5 * float(_phase - 1)
	_atk_cd = randf_range(base, base + 1.4)


# ── Attack choice per boss ────────────────────────────────────────────────────

func _choose_probe() -> void:
	var r := randf()
	if _phase >= 2 and r < 0.34:
		_begin_windup("probe_spread", 0.7, Color(0.5, 0.9, 1.0))
	elif r < 0.6:
		_begin_windup("probe_dash", 0.55, Color(1.0, 0.5, 0.2))
	else:
		_begin_windup("probe_fan", 0.6, Color(0.4, 0.9, 1.0))


func _choose_golem() -> void:
	# Slam only when grounded & close; otherwise spit embers.
	if is_on_floor() and global_position.distance_to(_player.global_position) < 140.0 and _slam_cd <= 0.0:
		_begin_windup("golem_slam", 0.85, Color(1.0, 0.55, 0.15))
	else:
		_begin_windup("golem_embers", 0.6, Color(1.0, 0.45, 0.1))


func _choose_eye() -> void:
	var r := randf()
	if _phase >= 2 and r < 0.4:
		_begin_windup("eye_dive", 0.6, Color(1.0, 0.25, 0.35))
	else:
		_begin_windup("eye_ring", 0.65, Color(1.0, 0.3, 0.4))
	# Eye keeps summoning minions in phase 2+ (capped).
	if _phase >= 2 and _minion_cd <= 0.0:
		_minion_cd = 5.5
		_summon_minion("bat")


func _choose_flesh() -> void:
	var r := randf()
	if _phase >= 2 and r < 0.45:
		_begin_windup("flesh_lasers", 0.75, Color(1.0, 0.3, 0.35))
	else:
		_begin_windup("flesh_spew", 0.6, Color(0.9, 0.2, 0.3))
	# Spawns "imp" minions as it advances.
	if _minion_cd <= 0.0:
		_minion_cd = 6.0 - float(_phase)
		_summon_minion("fire_demon")


func _choose_echo() -> void:
	var r := randf()
	if _phase >= 2 and r < 0.34:
		_begin_windup("echo_spiral", 0.7, Color(0.6, 1.0, 1.0))
	elif r < 0.6:
		_begin_windup("echo_dash", 0.5, Color(0.7, 0.95, 1.0))
	else:
		_begin_windup("echo_ring", 0.6, Color(0.6, 0.95, 1.0))
	# Conjures crystal spiders to harry the player from phase 2.
	if _phase >= 2 and _minion_cd <= 0.0:
		_minion_cd = 5.0
		_summon_minion("crystal_spider")


# ── Attack implementations ─────────────────────────────────────────────────────

func _do_probe_dash() -> void:
	var dir: Vector2 = (_player.global_position - global_position).normalized()
	_dash_v = dir * (speed * 4.2)
	_dash_t = 0.32
	Events.camera_shake.emit(3.0)


func _do_probe_fan() -> void:
	var base: float = (_player.global_position - global_position).angle()
	var n := 3 if _phase < 3 else 5
	_shoot_fan(base, n, deg_to_rad(14.0), 240.0, damage, Color(0.5, 0.95, 1.0))


func _do_probe_spread() -> void:
	# 360° light burst — punishes hugging the drone.
	_shoot_ring(10, 200.0, int(damage * 0.7), Color(0.6, 0.95, 1.0))


func _do_golem_slam() -> void:
	# Big telegraphed AoE shockwave around the golem; only hurts if grounded near.
	Events.camera_shake.emit(9.0)
	_slam_cd = 3.0
	var p: Vector2 = _player.global_position
	if p.distance_to(global_position) < radius + 72.0 and p.y > global_position.y - 24.0:
		_player.take_damage(int(damage * 1.5))
		var kdir := signf(p.x - global_position.x)
		_player.apply_knockback(Vector2(kdir * 240.0, -260.0))
	# Outward ember ring rides the shockwave.
	_shoot_ring(8 if _phase < 3 else 12, 170.0, int(damage * 0.6), Color(1.0, 0.55, 0.15))


func _do_golem_embers() -> void:
	var base: float = (_player.global_position - global_position).angle()
	_shoot_fan(base, 3 if _phase < 2 else 4, deg_to_rad(10.0), 230.0, int(damage * 0.7), Color(1.0, 0.5, 0.12))


func _do_eye_ring() -> void:
	var count := 8 + 2 * _phase
	_shoot_ring(count, 190.0 + 20.0 * _phase, int(damage * 0.55), Color(1.0, 0.35, 0.45))


func _do_eye_dive() -> void:
	var dir: Vector2 = (_player.global_position - global_position).normalized()
	_dash_v = dir * (speed * 3.4)
	_dash_t = 0.4
	Events.camera_shake.emit(4.0)


func _do_flesh_spew() -> void:
	# Wide arc of bloody projectiles toward the player.
	var base: float = (_player.global_position - global_position).angle()
	var n := 5 + 2 * _phase
	_shoot_fan(base, n, deg_to_rad(12.0), 210.0, int(damage * 0.6), Color(0.95, 0.2, 0.3))


func _do_flesh_lasers() -> void:
	# Cross/ring of fast beams; dense in the final phase.
	_shoot_ring(12 + 4 * _phase, 280.0, int(damage * 0.55), Color(1.0, 0.4, 0.4))


func _do_echo_ring() -> void:
	# Dense crystalline ring, growing with phase.
	_shoot_ring(12 + 3 * _phase, 210.0, int(damage * 0.5), Color(0.6, 0.95, 1.0))


func _do_echo_spiral() -> void:
	# Two interleaved offset rings = a sweeping crystal spiral that punishes standing still.
	var n := 10 + 2 * _phase
	var off := randf() * TAU
	for i in range(n):
		var a := off + TAU * float(i) / float(n)
		_spawn_proj(Vector2(cos(a), sin(a)), 165.0, int(damage * 0.45), Color(0.7, 1.0, 1.0))
		_spawn_proj(Vector2(cos(a + 0.32), sin(a + 0.32)), 245.0, int(damage * 0.45), Color(0.5, 0.9, 1.0))
	Events.hit_fx.emit(global_position, Color(0.7, 1.0, 1.0))
	Events.camera_shake.emit(3.0)


# ── Projectile helpers ─────────────────────────────────────────────────────────

func _spawn_proj(dir: Vector2, spd: float, dmg: int, col: Color) -> void:
	var cm = _mgr.chunk_manager if _mgr else null
	var proj := Projectile.new()
	proj.setup(global_position, dir * spd, dmg, cm, col, true)
	get_parent().add_child(proj)


## Fan of `count` shots centred on `base` angle, spread `step` radians apart.
func _shoot_fan(base: float, count: int, step: float, spd: float, dmg: int, col: Color) -> void:
	var start := base - step * float(count - 1) * 0.5
	for i in range(count):
		var a := start + step * float(i)
		_spawn_proj(Vector2(cos(a), sin(a)), spd, dmg, col)
	Events.hit_fx.emit(global_position, col)


## Even ring of `count` shots in all directions.
func _shoot_ring(count: int, spd: float, dmg: int, col: Color) -> void:
	for i in range(count):
		var a := TAU * float(i) / float(count)
		_spawn_proj(Vector2(cos(a), sin(a)), spd, dmg, col)
	Events.hit_fx.emit(global_position, col)


func _summon_minion(kind: String) -> void:
	if _mgr == null:
		return
	if _mgr._enemy_count() >= EnemyManager.MAX_ENEMIES + 3:
		return
	_mgr._spawn(kind, floori(global_position.x / Blocks.BLOCK_SIZE),
		floori(global_position.y / Blocks.BLOCK_SIZE) - 2)


# ── Contact / damage ───────────────────────────────────────────────────────────

func _contact_damage() -> void:
	if _hit_cd > 0.0 or not is_instance_valid(_player) or _player.is_dead:
		return
	if global_position.distance_to(_player.global_position) < radius + 12.0:
		_player.take_damage(damage)
		_hit_cd = 0.8
		var kdir := signf(_player.global_position.x - global_position.x)
		_player.apply_knockback(Vector2(kdir * 220.0, -150.0))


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
	# The endgame flesh-wall flips the world into hardmode.
	if boss_id == "flesh_wall":
		Progression.enter_hardmode()
		Events.toast.emit("O mundo desperta... MODO DIFÍCIL ativado!", Color("#ff5577"))
		Events.camera_shake.emit(12.0)
	queue_free()


## If the boss leaves the tree WITHOUT dying (the EnemyManager despawns it once the
## player flees beyond DESPAWN_BLOCKS), tell the HUD to clear the boss bar — otherwise
## it stays stuck on screen, since only boss_defeated hides it.
func _exit_tree() -> void:
	if not _dead:
		Events.boss_despawned.emit()


# ── Drawing ───────────────────────────────────────────────────────────────────

func _draw() -> void:
	var look := Vector2.RIGHT
	if _player:
		look = (_player.global_position - global_position).normalized()
	match boss_id:
		"golem":      _draw_golem(look)
		"eye":        _draw_eye(look)
		"flesh_wall": _draw_flesh(look)
		"echo_prime": _draw_echo(look)
		_:            _draw_probe(look)
	# White hit-flash overlay
	if _flash > 0.0:
		draw_circle(Vector2.ZERO, radius * 1.05, Color(1, 1, 1, 0.65))
	_draw_telegraph()


## Draws the wind-up tell for the pending attack so the player can react.
func _draw_telegraph() -> void:
	if _windup <= 0.0 or _windup_t <= 0.0:
		return
	var prog := 1.0 - _windup / _windup_t            # 0→1 as it charges
	var pulse := 0.35 + 0.4 * sin(Time.get_ticks_msec() * 0.025)
	match _pending:
		"probe_dash", "eye_dive":
			# Charge arrow toward the player showing the incoming dash line.
			if _player:
				var dir: Vector2 = (_player.global_position - global_position).normalized()
				var tip: Vector2 = dir * (radius + 80.0 * prog)
				draw_line(Vector2.ZERO, tip, Color(_telecol.r, _telecol.g, _telecol.b, pulse), 3.0)
				draw_circle(tip, 4.0, _telecol)
		"golem_slam":
			# Expanding ground ring warns of the slam radius.
			draw_arc(Vector2.ZERO, (radius + 72.0) * prog, 0, TAU, 40,
				Color(_telecol.r, _telecol.g, _telecol.b, pulse), 3.0)
		_:
			# Generic "charging" halo for ring/fan attacks.
			draw_arc(Vector2.ZERO, radius * 1.3, 0, TAU * prog, 40,
				Color(_telecol.r, _telecol.g, _telecol.b, pulse), 3.0)


# ── Boss artwork ────────────────────────────────────────────────────────────

## Vigilante Enferrujado — a giant derelict cargo drone: rusty orange-brown
## metal, a glowing red scanner eye, heavy and industrial.
## Pixel-rasterized polygon fill. We DON'T call draw_colored_polygon: its
## triangulator spams "Invalid polygon data, triangulation failed" on the
## self-intersecting shapes animated boss parts make. Filling with draw_rect
## cells on Art's coarse PX grid can never trip triangulation and matches the
## chunky pixel-art look.
func _poly(pts: PackedVector2Array, col: Color) -> void:
	var n := pts.size()
	if n < 3:
		return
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


func _draw_probe(look: Vector2) -> void:
	var r := radius
	var hull := Color("#a85a32")       # rusty orange-brown metal
	var dark := Color("#5e3018")       # corroded shadow
	var rust := Color("#7a3d20")       # mid rust streaks
	var scan := Color(1.5, 0.45, 0.2)   # warm scanner glow — blooms a touch, never washes out the hull
	draw_circle(Vector2.ZERO, r * 1.6, Color(scan.r, scan.g, scan.b, 0.12))   # aura
	# bulky cargo hull
	Art.ellipse(self, Vector2(0, 2), r, r * 0.66, hull)
	Art.ellipse(self, Vector2(0, r * 0.32), r * 0.9, r * 0.34, dark)
	# rust streaks across the hull
	Art.ellipse(self, Vector2(-r * 0.35, r * 0.05), r * 0.18, r * 0.40, rust)
	Art.ellipse(self, Vector2(r * 0.42, -r * 0.05), r * 0.14, r * 0.34, rust)
	# armoured dome
	Art.ellipse(self, Vector2(0, -r * 0.30), r * 0.58, r * 0.48, hull.darkened(0.1))
	# heavy side cargo fins
	_poly(PackedVector2Array([
		Vector2(-r, 0), Vector2(-r * 1.45, -r * 0.30), Vector2(-r * 1.45, r * 0.22)]), dark)
	_poly(PackedVector2Array([
		Vector2(r, 0), Vector2(r * 1.45, -r * 0.30), Vector2(r * 1.45, r * 0.22)]), dark)
	# hull rivets / panel bolts
	for rv in [Vector2(-r * 0.5, -r * 0.1), Vector2(r * 0.5, -r * 0.1),
			Vector2(-r * 0.62, r * 0.32), Vector2(r * 0.62, r * 0.32)]:
		draw_circle(rv, 2.0, dark)
	# red scanner eye that tracks the player (glows)
	var lens := Vector2(0, -r * 0.26)
	Art.glow_eye(self, lens, r * 0.30, scan)
	draw_circle(lens + look * r * 0.12, r * 0.12, Color("#1a0805"))
	# antenna with a warning beacon
	draw_line(Vector2(0, -r * 0.74), Vector2(0, -r * 1.1), rust, 2.0)
	draw_circle(Vector2(0, -r * 1.1), 3.0, scan)


## Mãe-Placa — a geothermal-fusion AI fused with circuitry: dark green PCB body,
## glowing copper/teal circuit traces, and hot magma cracks that flare in fury.
func _draw_golem(look: Vector2) -> void:
	var r := radius
	var pcb := Color("#1d4d33")        # dark green PCB body
	var dark := Color("#0f3322")       # board shadow
	var trace := Color(0.35, 1.5, 1.25) # teal circuit traces: glow, but don't wash out the body
	var copper := Color("#d98a3a")     # copper pads / vias
	var magma := Color(1.5, 0.55, 0.15)# hot magma cracks (toned so the PCB chassis reads)
	# Magma runs hotter as it loses HP / nears a slam.
	if _phase >= 2:
		magma = Color(1.75, 0.45, 0.12)
	draw_circle(Vector2.ZERO, r * 1.5, Color(magma.r, magma.g, magma.b, 0.10))   # heat aura
	# torso (rounded PCB block)
	Art.round_rect(self, Rect2(-r * 0.85, -r * 0.8, r * 1.7, r * 1.7), r * 0.28, pcb)
	# shoulder heat-sink plates
	Art.round_rect(self, Rect2(-r * 1.05, -r * 0.7, r * 0.5, r * 0.7), 4.0, dark)
	Art.round_rect(self, Rect2(r * 0.55, -r * 0.7, r * 0.5, r * 0.7), 4.0, dark)
	# head module
	Art.round_rect(self, Rect2(-r * 0.42, -r * 1.15, r * 0.84, r * 0.55), 5.0, pcb.lightened(0.06))
	# circuit traces routed across the torso (teal) + copper vias
	draw_line(Vector2(-r * 0.7, -r * 0.45), Vector2(r * 0.7, -r * 0.45), trace, 1.5)
	draw_line(Vector2(-r * 0.55, -r * 0.45), Vector2(-r * 0.55, r * 0.4), trace, 1.5)
	draw_line(Vector2(r * 0.4, -r * 0.45), Vector2(r * 0.4, r * 0.55), trace, 1.5)
	draw_line(Vector2(-r * 0.55, r * 0.4), Vector2(r * 0.1, r * 0.4), trace, 1.5)
	for via in [Vector2(-r * 0.55, -r * 0.45), Vector2(r * 0.4, -r * 0.45),
			Vector2(-r * 0.55, r * 0.4), Vector2(r * 0.4, r * 0.55)]:
		draw_circle(via, 2.4, copper)
	# magma cracks venting through the board
	draw_line(Vector2(-r * 0.3, -r * 0.6), Vector2(-r * 0.1, r * 0.6), magma, 1.6)
	draw_line(Vector2(r * 0.15, -r * 0.5), Vector2(r * 0.25, r * 0.5), magma, 1.4)
	# glowing sensor eyes (track player slightly)
	var ex := look.x * r * 0.06
	Art.glow_eye(self, Vector2(-r * 0.18 + ex, -r * 0.88), r * 0.10, trace)
	Art.glow_eye(self, Vector2(r * 0.18 + ex, -r * 0.88), r * 0.10, trace)
	# molten fusion core (kept compact so it's a glowing heart, not a blob)
	Art.glow_eye(self, Vector2(0, r * 0.05), r * (0.17 + 0.04 * float(_phase - 1)), magma)


## Diretor Infectado — the corrupted Aethel Corp director, host of the Corruption:
## fleshy-metallic, dark red + chrome, biomechanical, with cyan Aetherium veins.
func _draw_eye(look: Vector2) -> void:
	var r := radius
	var chrome := Color("#c4ccd6")    # chrome plating
	var flesh := Color("#7a2630")     # dark red flesh
	var aether := Color(0.4, 1.6, 1.9)  # cyan Aetherium veins: glow without washing out the iris
	draw_circle(Vector2.ZERO, r * 1.7, Color(_color.r, _color.g, _color.b, 0.14))   # menace aura
	# chrome biomechanical socket ring
	draw_circle(Vector2.ZERO, r * 1.18, chrome.darkened(0.45))
	draw_circle(Vector2.ZERO, r * 1.12, chrome)
	# chrome armour plates flanking the socket
	_poly(PackedVector2Array([
		Vector2(-r * 1.05, -r * 0.5), Vector2(-r * 1.4, -r * 0.1),
		Vector2(-r * 1.05, r * 0.4)]), chrome.darkened(0.2))
	_poly(PackedVector2Array([
		Vector2(r * 1.05, -r * 0.5), Vector2(r * 1.4, -r * 0.1),
		Vector2(r * 1.05, r * 0.4)]), chrome.darkened(0.2))
	# fleshy host orb
	draw_circle(Vector2.ZERO, r, flesh)
	# cyan Aetherium veins threading the flesh
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for _i in range(7):
		var a := rng.randf() * TAU
		var p0 := Vector2(cos(a), sin(a)) * r * 0.5
		var p1 := Vector2(cos(a), sin(a)) * r * 0.98
		draw_line(p0, p1, Color(aether.r, aether.g, aether.b, 0.55), 1.5)
	# iris + pupil tracking the player
	var ipos := look * r * 0.34
	draw_circle(ipos, r * 0.48, _color.darkened(0.1))
	draw_circle(ipos, r * 0.30, Color("#180004"))
	draw_circle(ipos - look * r * 0.1 - Vector2(r * 0.08, r * 0.10), r * 0.10, Color(1, 1, 1, 0.85))
	# phase-2 biomechanical maw of chrome fangs under the eye
	if _phase2:
		var maw := Rect2(-r * 0.7, r * 0.7, r * 1.4, r * 0.5)
		draw_rect(maw, Color("#160305"))
		for ti in range(6):
			var tx := maw.position.x + maw.size.x * (float(ti) + 0.5) / 6.0
			_poly(PackedVector2Array([
				Vector2(tx - 3, maw.position.y), Vector2(tx + 3, maw.position.y),
				Vector2(tx, maw.position.y + 8)]), chrome)


## Devourer of Worlds — a monstrous mouth of flesh, the endgame wall boss.
func _draw_flesh(look: Vector2) -> void:
	var r := radius
	var flesh := Color("#b03040")
	var dark := Color("#6e1822")
	var lite := Color("#d8556a")
	var eye_col := Color(1.7, 0.4, 0.45)  # glowing eyes: bloom a little, don't wash the maw
	draw_circle(Vector2.ZERO, r * 1.8, Color(_color.r, _color.g, _color.b, 0.12))  # gore aura
	# Bulky body
	Art.ellipse(self, Vector2(0, 4), r, r * 0.92, flesh)
	Art.ellipse(self, Vector2(0, r * 0.45), r * 0.92, r * 0.42, dark)   # belly shade
	# Pulsing maw
	var open := 0.55 + 0.18 * sin(Time.get_ticks_msec() * 0.006)
	var maw := Rect2(-r * 0.78, -r * 0.1, r * 1.56, r * open)
	draw_rect(maw, Color("#1a0306"))
	# Teeth ring around the maw
	for ti in range(9):
		var tx := maw.position.x + maw.size.x * (float(ti) + 0.5) / 9.0
		_poly(PackedVector2Array([
			Vector2(tx - 3, maw.position.y), Vector2(tx + 3, maw.position.y),
			Vector2(tx, maw.position.y + 9)]), lite)
		_poly(PackedVector2Array([
			Vector2(tx - 3, maw.position.y + maw.size.y), Vector2(tx + 3, maw.position.y + maw.size.y),
			Vector2(tx, maw.position.y + maw.size.y - 9)]), lite)
	# Several glowing eyes (more open as phases progress)
	var eyes := 2 + _phase
	for ei in range(eyes):
		var a := PI + (float(ei) + 0.5) / float(eyes) * PI
		var ep := Vector2(cos(a), sin(a)) * r * 0.66 - Vector2(0, r * 0.35)
		Art.glow_eye(self, ep, r * 0.12, eye_col)


## Eco Primordial — the first sentient Aetherium: a faceted cyan crystal core with
## orbiting shards, corruption-violet veins, and a bright pulsing eye at its heart.
func _draw_echo(look: Vector2) -> void:
	var r := radius
	var cryst := Color("#5ad6e8")        # cyan crystal facet
	var deep := Color("#244f63")         # inner facet shadow
	var core := Color(0.5, 1.5, 1.8)     # core glow (blooms, but not a total white-out)
	var violet := Color(0.7, 0.5, 1.6)   # corruption veins
	draw_circle(Vector2.ZERO, r * 1.8, Color(core.r, core.g, core.b, 0.08))   # aura
	# Orbiting outer shards (rotate over time).
	var tt := Time.get_ticks_msec() * 0.0012
	for i in range(6):
		var sa := tt + TAU * float(i) / 6.0
		var sp := Vector2(cos(sa), sin(sa)) * r * 1.32
		_poly(PackedVector2Array([sp + Vector2(0, -7), sp + Vector2(5, 5), sp + Vector2(-5, 5)]), cryst)
	# Faceted hexagonal crystal body.
	var body := PackedVector2Array()
	for i in range(6):
		var a := PI / 6.0 + TAU * float(i) / 6.0
		body.append(Vector2(cos(a), sin(a)) * r)
	_poly(body, cryst)
	# Facet edges (spokes + outline) so it reads as CUT crystal, not a glowing ball.
	var edge := cryst.lightened(0.4)
	for i in range(6):
		draw_line(Vector2.ZERO, body[i], Color(edge.r, edge.g, edge.b, 0.7), 1.5)
		draw_line(body[i], body[(i + 1) % 6], edge, 1.5)
	# Inner darker facet core.
	var inner := PackedVector2Array()
	for i in range(6):
		var a := PI / 6.0 + TAU * float(i) / 6.0
		inner.append(Vector2(cos(a), sin(a)) * r * 0.58)
	_poly(inner, deep)
	# Corruption veins radiating from the heart.
	for i in range(5):
		var a := TAU * float(i) / 5.0
		draw_line(Vector2.ZERO, Vector2(cos(a), sin(a)) * r * 0.9, Color(violet.r, violet.g, violet.b, 0.5), 1.5)
	# Bright pulsing core eye that tracks the player.
	var pulse := 0.82 + 0.18 * sin(Time.get_ticks_msec() * 0.006)
	Art.glow_eye(self, look * r * 0.16, r * 0.26 * pulse, core)

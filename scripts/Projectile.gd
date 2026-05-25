## Projectile.gd
## A lightweight travelling shot. Player shots (hostile=false) damage enemies;
## enemy shots (hostile=true) damage the player. Stops on solid blocks or after
## its lifetime. Cheap collision via group distance checks (no physics body).

class_name Projectile
extends Node2D

var velocity : Vector2 = Vector2.ZERO
var damage   : int     = 10
var hostile  : bool    = false
var crit     : bool    = false
var _life    : float   = 2.2
var _cm                       # ChunkManager (for block collision)
var _color   : Color   = Color(1.0, 0.9, 0.4)


func setup(pos: Vector2, vel: Vector2, dmg: int, cm, color: Color, is_hostile: bool = false) -> void:
	global_position = pos
	velocity = vel
	damage   = dmg
	_cm      = cm
	_color   = color
	hostile  = is_hostile
	rotation = vel.angle()
	z_index  = 5


func _process(dt: float) -> void:
	global_position += velocity * dt
	_life -= dt
	if _life <= 0.0:
		queue_free()
		return

	if _cm != null:
		var b: int = _cm.get_block(
			floori(global_position.x / Blocks.BLOCK_SIZE),
			floori(global_position.y / Blocks.BLOCK_SIZE))
		if Blocks.is_solid(b):
			_impact()
			return

	if hostile:
		for p in get_tree().get_nodes_in_group("player"):
			if not is_instance_valid(p) or p.is_dead:
				continue
			# Test against the player's actual body box (origin is its TOP-LEFT corner,
			# W×H), not a small circle from that corner — a fixed 16px radius missed the
			# legs/feet, so shots could pass straight through the lower body.
			var lp: Vector2 = global_position - p.global_position
			if lp.x > -4.0 and lp.x < Player.W + 4.0 and lp.y > -4.0 and lp.y < Player.H + 4.0:
				p.take_damage(damage)
				_impact()
				return
	else:
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e):
				continue
			# Scale the hit threshold to the target so big enemies/bosses aren't
			# passed straight through by a fixed tiny radius.
			var rad := 14.0
			if e is Boss:
				rad = e.radius
			elif e is Enemy:
				rad = e.w * 0.5 + 6.0
			if e.global_position.distance_squared_to(global_position) < rad * rad:
				e.take_damage(damage, global_position, crit)
				_impact()
				return
	queue_redraw()


func _impact() -> void:
	Events.hit_fx.emit(global_position, _color)
	queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 3.5, _color)
	draw_circle(Vector2.ZERO, 1.6, Color(2.2, 2.2, 2.2))   # HDR core → subtle bloom

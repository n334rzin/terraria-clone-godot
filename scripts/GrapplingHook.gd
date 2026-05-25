## GrapplingHook.gd  — ADDED: gamefeel
## Terraria-style grappling hook. Added as a child Node2D of the Player so edits
## to Player.gd stay minimal (the player only instantiates this and exposes a
## couple of accessors).
##
## Flow:
##   • Press `grapple` (while a grappling_hook is in the inventory) → fire a hook
##     toward the mouse cursor.
##   • The hook flies until it hits a SOLID block (ChunkManager lookup, same as
##     scripts/Projectile.gd) or reaches max range, then ANCHORS.
##   • While anchored the player is reeled toward the anchor and can hang/swing;
##     re-pressing fires a fresh hook to a new point.
##   • Releasing the key (or shooting past / reaching the anchor) detaches.
##
## Drawn with simple draw_line / draw_circle for a snappy, readable look.

extends Node2D

# ── Tuning ──────────────────────────────────────────────────────────────────
const MAX_RANGE_TILES := 18.0
const FLY_SPEED       := 1500.0    # how fast the hook head travels out
const REEL_SPEED      := 560.0     # pull velocity toward the anchor
const STOP_DIST       := 14.0      # within this of the anchor → "arrived" (hang)
const SWING_ACCEL     := 900.0     # horizontal control while hanging
const HOOK_R          := 4.0

# ── State machine ───────────────────────────────────────────────────────────
enum { IDLE, FLYING, ANCHORED }
var _state: int = IDLE

var _origin   : Vector2 = Vector2.ZERO   # world pos the rope leaves the player
var _head     : Vector2 = Vector2.ZERO   # current hook-head world pos
var _dir      : Vector2 = Vector2.RIGHT  # travel direction while flying
var _max_len  : float   = 0.0            # cached pixel range

var _player                              # Player (parent)
var _cm                                  # ChunkManager


func _ready() -> void:
	z_index = 6
	_player = get_parent()
	_max_len = MAX_RANGE_TILES * Blocks.BLOCK_SIZE
	# top_level so our draw coordinates are in world space regardless of parent xform
	top_level = true
	set_physics_process(true)
	set_process_unhandled_input(true)


func _player_hand() -> Vector2:
	# Roughly the player's chest/hand; Player is W=12,H=24 with origin top-left.
	return _player.global_position + Vector2(6.0, 10.0)


func _has_hook() -> bool:
	if _player == null or _player.inventory == null:
		return false
	return _player.inventory.count_item("grappling_hook") > 0


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("grapple"):
		return
	if _player == null or _player.is_dead:
		return
	if not _has_hook():
		Events.toast.emit("Você não tem um Gancho de Escalada", Color("#ffaa44"))
		return
	_fire()


func _fire() -> void:
	if _cm == null:
		_cm = _player.get_chunk_manager()
	_origin = _player_hand()
	_head   = _origin
	var to_mouse: Vector2 = _player.get_global_mouse_position() - _origin
	if to_mouse.length() < 1.0:
		to_mouse = Vector2.RIGHT
	_dir   = to_mouse.normalized()
	_state = FLYING
	Events.player_dashed.emit(_origin)   # reuse the existing "whoosh" SFX cue
	queue_redraw()


func detach() -> void:
	_state = IDLE
	if _player != null:
		_player.grappling = false
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _player == null or _player.is_dead:
		if _state != IDLE:
			detach()
		return

	match _state:
		FLYING:
			_process_flying(delta)
		ANCHORED:
			_process_anchored(delta)

	# Only own the player's velocity while reeling/hanging.
	_player.grappling = (_state == ANCHORED)

	if _state != IDLE:
		queue_redraw()


func _process_flying(delta: float) -> void:
	# Releasing the key cancels an in-flight hook (snappy retract).
	if not Input.is_action_pressed("grapple"):
		detach()
		return

	# March the head forward in sub-tile steps and test each one. The head travels
	# ~25px/frame (FLY_SPEED/60) — larger than a 16px tile — so a single end-point
	# check could tunnel straight through a thin wall or skip a one-tile ledge and
	# miss the grapple. Sweeping the segment makes the hit reliable.
	var step_len := float(Blocks.BLOCK_SIZE) * 0.5
	var travel := FLY_SPEED * delta
	var stepped := 0.0
	while stepped < travel:
		var advance := minf(step_len, travel - stepped)
		_head += _dir * advance
		stepped += advance

		# Out of range → miss, retract.
		if _origin.distance_to(_head) >= _max_len:
			detach()
			return

		# Solid block hit → anchor (same lookup pattern as Projectile.gd).
		if _cm != null:
			var bx := floori(_head.x / Blocks.BLOCK_SIZE)
			var by := floori(_head.y / Blocks.BLOCK_SIZE)
			if Blocks.is_solid(_cm.get_block(bx, by)):
				# Snap the anchor to the block center for a clean attach point.
				_head = Vector2(bx * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5,
								by * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5)
				_state = ANCHORED
				Events.camera_shake.emit(1.5)
				return


func _process_anchored(delta: float) -> void:
	# Detach on key release.
	if not Input.is_action_pressed("grapple"):
		detach()
		return

	var hand := _player_hand()
	var to_anchor := _head - hand
	var dist := to_anchor.length()
	var dirn := to_anchor / dist if dist > 0.001 else Vector2.ZERO

	# Reel the player toward the anchor. While far, pull straight in; once close,
	# hold position and let the player swing left/right (Terraria-style hang).
	if dist > STOP_DIST:
		_player.velocity = dirn * REEL_SPEED
	else:
		# Hang: kill the inward pull, allow horizontal swing input.
		var swing := Input.get_axis("move_left", "move_right")
		_player.velocity.x = move_toward(_player.velocity.x, swing * REEL_SPEED * 0.6,
			SWING_ACCEL * delta)
		_player.velocity.y = move_toward(_player.velocity.y, 0.0, SWING_ACCEL * delta)

	# Jumping off the rope detaches AND leaps: while anchored the player's own jump
	# handler is skipped (the grappling branch returns early), so without applying the
	# impulse here you'd just let go and drop. Give the leap directly.
	if Input.is_action_just_pressed("jump"):
		detach()
		_player.velocity.y = _player.jump_impulse()   # same height as a normal jump (mount/accessory bonuses)
		_player._coyote_timer = 0.0                    # this WAS the jump — no free extra jump on landing


# ── Draw ─────────────────────────────────────────────────────────────────────

func _draw() -> void:
	if _state == IDLE:
		return
	# top_level → local space IS world space; draw rope from hand to head.
	var a := _player_hand()
	var b := _head
	# Rope (dark core + lighter highlight for a chain look)
	draw_line(a, b, Color(0.10, 0.09, 0.07), 3.0)
	draw_line(a, b, Color(0.62, 0.56, 0.40), 1.5)
	# Hook head
	var hook_col := Color("#d0d0dc") if _state == ANCHORED else Color("#bcbcc8")
	draw_circle(b, HOOK_R, hook_col)
	draw_circle(b, HOOK_R * 0.5, Color(1.4, 1.4, 1.5))   # bright core
	if _state == ANCHORED:
		draw_circle(b, HOOK_R + 2.0, Color(1.0, 0.95, 0.6, 0.35))   # anchor glow

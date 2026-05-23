## SAMEntity.gd
## Self-contained floating companion VISUAL — a small cyan drone/orb ("SAM").
## Follows the player smoothly (position lerp) with a sine-wave vertical bob,
## and draws itself procedurally. No dialogue or game logic lives here; a parent
## simply add_child()s this into the world.

extends Node2D

# ── Tuning ──────────────────────────────────────────────────────────────────
const BASE_COLOR: Color = Color("#7fe0ff")
const FOLLOW_SPEED: float = 6.0          # higher = snappier follow
const OFFSET: Vector2 = Vector2(-34.0, -28.0)  # rest spot beside/above player
const BOB_AMPLITUDE: float = 4.0
const BOB_SPEED: float = 2.4
const RADIUS: float = 7.0

var _time: float = 0.0
var _brighten: float = 0.0   # 0..1 transient glow boost (e.g. when a story beat fires)
var _contacted: bool = false # first contact (FALAR_NPC "sam") should only fire once
var _show_prompt: bool = false # draw the "[F] Falar" hint while near + not yet contacted
var _font: Font = null
var _initialized: bool = false # snap beside the player on first sight, then follow


func _ready() -> void:
	z_index = 50
	_font = load("res://assets/fonts/VT323-Regular.ttf") as Font
	# OPTIONAL: react to story beats if the StoryManager autoload is present.
	var sm: Node = _story_manager()
	if sm != null and sm.has_signal("story_beat"):
		sm.connect("story_beat", Callable(self, "_on_story_beat"))


func _process(delta: float) -> void:
	_time += delta
	_show_prompt = false

	# Decay the transient brighten pulse.
	if _brighten > 0.0:
		_brighten = maxf(0.0, _brighten - delta * 2.0)

	# Smoothly float beside the player if one exists.
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player != null:
		var bob: float = sin(_time * BOB_SPEED) * BOB_AMPLITUDE
		var target: Vector2 = player.global_position + OFFSET + Vector2(0.0, bob)
		if not _initialized:
			global_position = target   # appear right beside the player on first sight
			_initialized = true
		else:
			var t: float = clampf(FOLLOW_SPEED * delta, 0.0, 1.0)
			global_position = global_position.lerp(target, t)

		# First contact: press "interact" near S.A.M. to satisfy the intro quest.
		if not _contacted and Input.is_action_just_pressed("interact") and global_position.distance_to(player.global_position) < 64.0:
			_contacted = true
			var sm: Node = _story_manager()
			if sm != null and sm.has_method("notify_talked_to"):
				sm.call("notify_talked_to", "sam")
		_show_prompt = not _contacted and global_position.distance_to(player.global_position) < 96.0

	# Continuous redraw drives the pulse ring + lens shimmer.
	queue_redraw()


func _draw() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_time * 3.2)        # 0..1 breathing
	var glow_boost: float = _brighten

	# Soft outer pulse ring (expands/fades with the breath).
	var ring_r: float = RADIUS + 5.0 + pulse * 4.0
	var ring_a: float = 0.10 + 0.14 * pulse + 0.30 * glow_boost
	draw_circle(Vector2.ZERO, ring_r, Color(BASE_COLOR.r, BASE_COLOR.g, BASE_COLOR.b, ring_a))

	# Body — a rounded cyan drone core with a subtle dark rim.
	var body: Color = BASE_COLOR.lightened(glow_boost * 0.5)
	draw_circle(Vector2.ZERO, RADIUS, Color(body.r, body.g, body.b, 0.95))
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 28, Color(0.03, 0.10, 0.16, 0.85), 1.5, true)

	# Glowing lens/eye in the centre.
	var lens_glow: float = 0.55 + 0.45 * pulse + glow_boost * 0.4
	draw_circle(Vector2.ZERO, RADIUS * 0.45, Color(0.92, 1.0, 1.0, clampf(lens_glow, 0.0, 1.0)))
	draw_circle(Vector2.ZERO, RADIUS * 0.20, Color.WHITE)

	# Tiny highlight glint.
	draw_circle(Vector2(-RADIUS * 0.30, -RADIUS * 0.30), RADIUS * 0.12, Color(1, 1, 1, 0.8))

	# Contact hint: "[F] Falar" floating above the orb until first contact is made.
	if _show_prompt and _font != null:
		var label := "[F] Falar"
		var fs := 13
		var tw := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := Vector2(-tw * 0.5, -RADIUS - 9.0)
		draw_string(_font, p + Vector2(1, 1), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.75))
		draw_string(_font, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, BASE_COLOR)


# ── Internals ────────────────────────────────────────────────────────────────

func _on_story_beat(_beat_id: String) -> void:
	# Briefly brighten when a story beat fires.
	_brighten = 1.0


func _story_manager() -> Node:
	# Look up the autoload defensively so this scene works in isolation too.
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("StoryManager")

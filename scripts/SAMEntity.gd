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
		# Hide the hint once contact is made OR the story's auto-contact window
		# (~7s) has passed, so "[F] Falar" never lingers after quest #1 advanced.
		_show_prompt = not _contacted and _time < 12.0 and global_position.distance_to(player.global_position) < 96.0

	# Continuous redraw drives the pulse ring + lens shimmer.
	queue_redraw()


func _draw() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_time * 3.2)        # 0..1 breathing
	var glow_boost: float = _brighten

	var cy := BASE_COLOR

	# Soft outer aura so the companion still reads as a glowing tech presence.
	draw_circle(Vector2.ZERO, 12.0 + pulse * 3.0, Color(cy.r, cy.g, cy.b, 0.07 + 0.30 * glow_boost))

	# Hover thruster glow + jet beneath the chassis (sells the "it's flying" read).
	draw_circle(Vector2(0.0, 8.2), 3.6, Color(cy.r, cy.g, cy.b, 0.20 + 0.12 * pulse))
	draw_circle(Vector2(0.0, 8.6), 1.5, Color(0.9, 1.0, 1.0, 0.45))

	# Antenna with a blinking red beacon.
	draw_line(Vector2(0.0, -6.5), Vector2(0.0, -11.0), Color(0.55, 0.66, 0.78), 1.2)
	var blink := 0.35 + 0.65 * absf(sin(_time * 5.0))
	draw_circle(Vector2(0.0, -11.6), 1.5, Color(1.0, 0.45, 0.45, blink))

	# Metallic chassis: steel disc with a top rim-light and a shaded underside.
	draw_circle(Vector2.ZERO, RADIUS, Color(0.18, 0.23, 0.30))
	draw_arc(Vector2.ZERO, RADIUS - 0.6, PI * 1.12, TAU + PI * 0.08, 18, Color(0.50, 0.60, 0.70, 0.9), 1.7)
	draw_arc(Vector2.ZERO, RADIUS - 0.6, PI * 0.12, PI * 0.88, 14, Color(0.04, 0.07, 0.11, 0.85), 1.7)
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 30, Color(0.03, 0.08, 0.12, 0.9), 1.2, true)

	# Side intake vents.
	draw_circle(Vector2(-RADIUS * 0.80, 0.0), 1.3, Color(0.07, 0.10, 0.14))
	draw_circle(Vector2(RADIUS * 0.80, 0.0), 1.3, Color(0.07, 0.10, 0.14))

	# Glowing cyan scanner eye (the signature). Dark socket → cyan lens → HDR core
	# (>1 so the WorldEnvironment bloom makes it glow).
	var eye_glow := clampf(0.60 + 0.40 * pulse + glow_boost * 0.4, 0.0, 1.0)
	draw_circle(Vector2.ZERO, RADIUS * 0.62, Color(0.04, 0.10, 0.14, 0.92))
	draw_circle(Vector2.ZERO, RADIUS * 0.50, Color(cy.r, cy.g, cy.b, eye_glow))
	draw_circle(Vector2.ZERO, RADIUS * 0.24, Color(1.6, 1.9, 2.1))
	draw_circle(Vector2(-RADIUS * 0.18, -RADIUS * 0.18), RADIUS * 0.10, Color(1, 1, 1, 0.85))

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

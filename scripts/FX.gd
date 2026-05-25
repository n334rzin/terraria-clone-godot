## FX.gd
## Spawns short-lived GPU particle bursts: block-break debris and combat sparks.
## Listens on the Events bus so any system can trigger juice without coupling.

class_name FX
extends Node2D


func _ready() -> void:
	Events.block_broken.connect(_on_block_broken)
	Events.hit_fx.connect(_on_hit)
	Events.damage_number.connect(_on_damage_number)
	Events.floating_text.connect(_on_floating_text)
	Events.player_landed.connect(_on_landed)
	Events.player_dashed.connect(_on_dashed)
	Events.player_jumped.connect(_on_jumped)


## A little dust kick at the feet on jump — the player jumps constantly, so this is
## the most-felt missing bit of juice. Player is found via group (no Player.gd edit).
func _on_jumped() -> void:
	var p = get_tree().get_first_node_in_group("player")
	if p != null and is_instance_valid(p):
		_burst(p.global_position + Vector2(6.0, 23.0), Color(0.82, 0.78, 0.66, 0.7), 5, 46.0, true)


func _on_damage_number(world_pos: Vector2, amount: int, color: Color) -> void:
	var lbl := Label.new()
	lbl.text = str(amount)
	lbl.position = world_pos + Vector2(randf_range(-5.0, 5.0) - 6.0, -10.0)
	lbl.z_index = 100
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	add_child(lbl)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 22.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.65).set_ease(Tween.EASE_IN)
	get_tree().create_timer(0.72).timeout.connect(lbl.queue_free)


## A rising name label (the block/ore you just mined). Like _on_damage_number, but
## carries a string and floats a touch higher/longer so it's readable while digging.
func _on_floating_text(world_pos: Vector2, text: String, color: Color) -> void:
	if text == "":
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.position = world_pos + Vector2(randf_range(-6.0, 6.0) - 10.0, -14.0)
	lbl.z_index = 100
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	add_child(lbl)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 26.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.9).set_ease(Tween.EASE_IN)
	get_tree().create_timer(0.95).timeout.connect(lbl.queue_free)


func _on_landed(pos: Vector2) -> void:
	_burst(pos, Color(0.82, 0.76, 0.62, 0.8), 6, 55.0, true)


func _on_dashed(pos: Vector2) -> void:
	_burst(pos, Color(0.7, 0.85, 1.0, 0.7), 10, 90.0, false)


func _on_block_broken(world_pos: Vector2i, _id: int) -> void:
	# Use the block's own colour for debris
	var col := Blocks.get_color(_id)
	if col.a < 0.1:
		col = Color("#cccccc")
	var center := Vector2(
		world_pos.x * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5,
		world_pos.y * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5)
	# Per-material debris feel: chunkier blocks throw more/heavier debris; foliage drifts
	# down softly; sand/snow/ash puff into fine powder. Default = heavy mineral debris.
	var amount := clampi(8 + Blocks.get_hardness(_id), 8, 20)
	var speed := 90.0
	var grav_scale := 1.0
	match _id:
		Blocks.LEAVES, Blocks.CORRUPT_LEAVES, Blocks.SAPLING:
			amount = 10
			speed = 55.0
			grav_scale = 0.28                      # leafy flecks float down slowly
		Blocks.SAND, Blocks.SNOW, Blocks.ASH:
			amount = 16
			speed = 70.0
			grav_scale = 0.7                       # fine powdery puff
		Blocks.WATER, Blocks.LAVA:
			return                                 # liquids don't shatter into debris
	_burst(center, col, amount, speed, true, grav_scale)
	# A smaller, darker second burst gives the debris two-tone texture instead of a flat
	# single colour — cheap richness without new art.
	_burst(center, col.darkened(0.3), maxi(amount / 2, 3), speed * 0.8, true, grav_scale)
	# Emissive blocks (crystals, Aetherium/mithril/adamantite veins, hellstone, lava)
	# throw a bright HDR spark that blooms — breaking something glowing reads as a
	# satisfying little "pop" (reuses the proven impact-flash burst). Tint the spark
	# by the block's own colour (pushed into HDR) so a cyan crystal sparks cyan and a
	# hellstone vein sparks orange, instead of a generic white flash for everything.
	if Blocks.get_light_emission(_id) > 0:
		var spark := Color(maxf(col.r, 0.4), maxf(col.g, 0.4), maxf(col.b, 0.4)) * 2.2
		_burst(center, spark, 7, 120.0, false)


func _on_hit(world_pos: Vector2, color: Color) -> void:
	_burst(world_pos, color, 12, 165.0, false)                  # colored debris/sparks
	_burst(world_pos, Color(2.6, 2.6, 2.8), 6, 95.0, false)     # bright HDR impact flash (blooms)


func _burst(pos: Vector2, color: Color, amount: int, speed: float, gravity: bool, grav_scale: float = 1.0) -> void:
	var p := CPUParticles2D.new()
	p.global_position    = pos
	p.emitting           = true
	p.one_shot           = true
	p.explosiveness      = 1.0
	p.amount             = amount
	p.lifetime           = 0.5
	p.direction          = Vector2(0, -1)
	p.spread             = 180.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity            = Vector2(0, 320.0 * grav_scale) if gravity else Vector2.ZERO
	p.scale_amount_min   = 1.5
	p.scale_amount_max   = 2.5
	p.color              = color
	add_child(p)

	# Auto-free after the burst finishes
	var t := get_tree().create_timer(0.8)
	t.timeout.connect(p.queue_free)

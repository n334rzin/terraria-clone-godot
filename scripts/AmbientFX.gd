## AmbientFX.gd
## Atmospheric particles that follow the player: fireflies drifting on the
## surface at night, and glowing embers rising deep underground. Emission is
## toggled by time-of-day and depth.

class_name AmbientFX
extends Node2D

const DAY_DURATION := 180.0

var _player    : Player
var _generator : WorldGenerator
var _fireflies : CPUParticles2D
var _embers    : CPUParticles2D
var _motes      : CPUParticles2D   # drifting cave dust caught in the carry-light
var _pollen     : CPUParticles2D   # daytime surface pollen/spores drifting in the sun


func setup(player: Player, gen: WorldGenerator) -> void:
	_player    = player
	_generator = gen


func _ready() -> void:
	_fireflies = _make_emitter(Color(1.0, 1.0, 0.5, 0.9), 18, Vector2(0, -6), 3.2, 3.0)
	_embers    = _make_emitter(Color(1.0, 0.45, 0.15, 0.8), 14, Vector2(0, -32), 2.8, 2.2)
	# Cave dust: pale, near-weightless flecks that drift slowly downward so caves
	# feel like they have air in them. Soft alpha so they only show in lit areas.
	_motes     = _make_emitter(Color(0.78, 0.84, 0.95, 0.35), 22, Vector2(0, 5), 5.0, 1.4)
	_motes.initial_velocity_min = 1.0
	_motes.initial_velocity_max = 7.0
	_motes.emission_rect_extents = Vector2(300, 190)
	# Daytime pollen: warm, near-weightless flecks drifting up in the sunlight so the
	# surface feels alive and sun-dappled rather than sterile.
	_pollen = _make_emitter(Color(1.0, 0.96, 0.72, 0.5), 20, Vector2(0, -3), 5.5, 1.5)
	_pollen.initial_velocity_min = 2.0
	_pollen.initial_velocity_max = 10.0
	_pollen.emission_rect_extents = Vector2(360, 150)
	add_child(_fireflies)
	add_child(_embers)
	add_child(_motes)
	add_child(_pollen)


func _make_emitter(col: Color, amount: int, gravity: Vector2, lifetime: float, scale: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount       = amount
	p.lifetime     = lifetime
	p.emitting     = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(360, 220)
	p.gravity      = gravity
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 18.0
	p.direction    = Vector2(0, -1)
	p.spread       = 180.0
	p.scale_amount_min = scale
	p.scale_amount_max = scale * 1.6
	p.color        = col
	return p


func _process(_dt: float) -> void:
	if _player == null or _generator == null:
		return
	var t := fmod(Progression.play_time / DAY_DURATION, 1.0)
	var day_light := 0.5 - 0.5 * cos(t * TAU)
	var pbx := floori(_player.global_position.x / Blocks.BLOCK_SIZE)
	var pby := floori(_player.global_position.y / Blocks.BLOCK_SIZE)
	var below := pby - _generator.get_surface_row(pbx)

	# Embers belong to the deep underworld, not ordinary caves (where they just
	# read as white static against the dark).
	var underworld_row := int(WorldGenerator.WORLD_HEIGHT * 0.82)
	_fireflies.emitting = day_light < 0.35 and below < 6
	_pollen.emitting    = day_light >= 0.45 and below < 6
	_embers.emitting    = pby > underworld_row
	# Dust motes live in ordinary caves (below the surface but above the
	# underworld), where the carry-light catches them. Off on the surface and
	# in hell (embers own that space).
	_motes.emitting     = below > 8 and pby <= underworld_row

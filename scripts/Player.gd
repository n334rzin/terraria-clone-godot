## Player.gd
## CharacterBody2D — movement, jumping, tiered mining, block placement,
## inventory use and health. Draws itself procedurally (no sprite assets).
##
## Injected by World: chunk_manager, inventory, drop_manager.

class_name Player
extends CharacterBody2D

# ── Stats ─────────────────────────────────────────────────────────────────────
const MAX_HP        := 100
const WALK_SPEED    := 160.0
const JUMP_VELOCITY := -310.0
const GRAVITY       := 700.0
const MINE_REACH    := 5         # blocks
const PLACE_REACH   := 5
const BARE_HAND_SPEED := 0.4     # mine speed with no tool
const COYOTE_TIME   := 0.10
const HARD_LAND_VY  := 520.0      # downward speed above which a landing shakes the camera
# --- ADDED: fall damage --- landing faster than SAFE hurts; damage scales with the excess.
# A flat jump lands at ~|JUMP_VELOCITY| = 310 px/s; HARD_LAND_VY (camera shake) is 520. SAFE
# is set well above BOTH so normal jumps and modest drops never hurt — only real high falls do.
const FALL_SAFE_VY  := 580.0      # px/s; impact speed below this is harmless
const FALL_DMG_DIV  := 45.0       # px/s of excess speed per 1 HP of fall damage
const FALL_DMG_MAX  := 60         # cap so a long plunge can't one-shot full HP
# Movement feel: ground accel/decel give weight without feeling sluggish; a short
# jump buffer forgives early presses; step assist auto-climbs 1-block ledges.
const GROUND_ACCEL    := 1800.0   # px/s² toward target speed while steering
const GROUND_DECEL    := 2400.0   # px/s² toward 0 when no input (snappier stop)
const AIR_ACCEL       := 1100.0   # weaker mid-air steering
const JUMP_BUFFER_TIME := 0.12    # press jump up to this early before landing
const CLIMB_SPEED     := 90.0     # vertical climb speed on a ladder (px/s)

# Per-level growth — the concrete payoff for the XP grind.
const HP_PER_LEVEL  := 8         # +max HP each level

# Critical hits
const CRIT_CHANCE := 0.14
const CRIT_MULT   := 1.8

# Dash / dodge
const DASH_SPEED := 430.0
const DASH_TIME  := 0.16   # burst + i-frame window
const DASH_CD    := 0.85

# ── Runtime state ─────────────────────────────────────────────────────────────
var hp     : int = MAX_HP
var is_dead: bool = false
var player_level : int = 1       # mirrors QuestSystem level; drives stat bonuses

# --- ADDED: progression ---
# Permanent HP/mana upgrades (Life/Mana Crystals). base_max_hp is the permanent
# base raised by Life Crystals; effective_max_hp() layers level/armor on top.
const BASE_MAX_HP_CAP := 400    # hard cap for the permanent base (300 over MAX_HP)
const MAX_MANA_START  := 20
const MAX_MANA_CAP    := 200
const MANA_REGEN      := 5.0    # mana per second while moving
const MANA_REGEN_IDLE := 3.0    # extra multiplier (~3x) when standing still
var base_max_hp : int = MAX_HP  # raised +20 per Life Crystal, clamped to BASE_MAX_HP_CAP
var mana     : int = MAX_MANA_START
var max_mana : int = MAX_MANA_START
var _mana_accum : float = 0.0   # fractional mana regen accumulator
# Breath: drains while the head is underwater; at 0 the player drowns. Refills in air.
const MAX_OXYGEN     := 9.0     # seconds of air
const OXY_REFILL     := 3.0     # refills ~3x faster than it drains
const DROWN_INTERVAL := 1.0     # seconds between drowning ticks
# --- ADDED: survival --- standing/swimming in water slowly rehydrates you.
const DRINK_RATE     := 12.0    # thirst restored per second while submerged
var oxygen   : float = MAX_OXYGEN
var _drown_t : float = 0.0
# --- ADDED: Combat & Classes wave ---
var _cozy_timer : float = 0.0   # throttles campfire-proximity scans
var _regen_accum : float = 0.0  # fractional passive HP regen (accessories)
const CAMPFIRE_RADIUS := 8      # blocks; cozy-fire buff range (Terraria-ish)

var inventory     : Inventory
var equipment     : Equipment
var buffs         : Buffs
var _chunk_manager : ChunkManager
var _drop_manager           # DroppedItem.DropManager
var enemy_manager           # EnemyManager (for boss summoning)

const SUMMON := { "old_battery": "probe", "mech_heart": "golem", "deep_invoker": "eye", "flesh_idol": "flesh_wall", "echo_core": "echo_prime" }
var mount_move_mult : float = 1.0   # set by MountManager
var mount_defense   : float = 0.0
var mount_maxhp     : int = 0
var mount_jump_mult : float = 1.0

var _mine_timer  : float = 0.0
var _mine_target : Vector2i = Vector2i(-9999, -9999)
var _mine_emit   : float = -2.0   # last mining frac emitted (change guard)
var _emitted_target := Vector2i.ZERO
var _last_mine_drop : String = ""  # last mined drop id, so the floating name shows only on a CHANGE
var _coyote_timer: float = 0.0
var _jump_buffer : float = 0.0
var _was_on_floor: bool = true
# --- ADDED: step-assist hysteresis --- short lockout after a step so the auto-climb
# can't re-fire every frame against the same ledge (which made the body jitter/flicker).
var _step_cooldown: float = 0.0
var _facing      : int = 1
var _invuln      : float = 0.0
var _attack_cd   : float = 0.0
var _knockback_t : float = 0.0
var _dash_cd     : float = 0.0
var _anim_t      : float = 0.0
var _walk        : float = 0.0   # 0 = idle, 1 = walking (smoothed)
var _attack_t    : float = 0.0   # >0 while mining/attacking (drives attack anim)
# Free-running 0→1 swing progress that ADVANCES every frame while attacking and
# wraps, so a continuous action (holding to mine) keeps chopping instead of freezing
# on one frame. _attack_t is pinned at 0.3 each frame while mining, so it can't drive
# the animation by itself — this can.
var _swing_phase : float = 0.0
# Motion timing is separate from damage immunity and gameplay cooldowns.
const STRIDE_PX := 48.0
const DASH_BUFFER := 0.09
const ECHO_DURATION := 0.18
const SPLASH_DURATION := 0.36
var _stride := 0.0
var _climb_stride := 0.0
var _dash_t := 0.0
var _dash_buffer := 0.0
var _land_t := 0.0
var _brake_t := 0.0
var _step_lift := 0.0
var _short_hop := false
var _climbing := false
var _swimming := false
var _splash_t := 0.0
var _splash_origin := Vector2.ZERO
var _echoes: Array[Dictionary] = []
var _mount_art: Node2D
var _shadow: Sprite2D
var ambient_gain := Color.WHITE
var _step_t := 0.0
var _audio_sheltered : bool = false
const INVULN_TIME := 0.5
const ATTACK_REACH := 30.0
const SWING_DUR := 0.3   # seconds for one full wind-up→strike→chop cycle

# ── Visual constants ──────────────────────────────────────────────────────────
const W := 12
const H := 24
const HERO_RONIN := preload("res://scripts/HeroRonin.gd")
const SPRITE_H := float(HERO_RONIN.H)

var _sprite     : AnimatedSprite2D
var _use_sprite : bool = false
var _sprite_base_y : float = 0.0
var _held       : Sprite2D     # currently-held item, drawn in the hand
var _held_id    : String = ""  # cached id so we only swap the texture on change


func _ready() -> void:
	# The character is shaded by the ambient CanvasModulate, never by the additive
	# 2D lights — additive carry/torch light over the sprite was glaring/washing
	# the character out. light_mask 0 = unaffected by any Light2D.
	light_mask = 0
	# Draw the player IN FRONT of the world tiles (foreground TileMap is z 0), so you pass
	# in front of walk-through trees/leaves instead of being hidden behind their canopy.
	# Still below projectiles/falling blocks (z 5), indicators (z 20) and overlays.
	z_index = 3
	var shape := RectangleShape2D.new()
	shape.size = Vector2(W, H)
	var col := CollisionShape2D.new()
	col.shape    = shape
	col.position = Vector2(W * 0.5, H * 0.5)
	add_child(col)

	# Movement feel: snap to the floor while walking so the body hugs slopes/steps
	# and doesn't "float" off small downhill bumps. Constant-speed slide on slopes.
	floor_snap_length = 10.0
	floor_stop_on_slope = true
	floor_constant_speed = true

	add_to_group("player")
	_setup_sprite()
	Events.level_up.connect(_on_level_up)
	# --- ADDED: Combat & Classes wave --- refresh derived max HP/mana when gear changes
	# (e.g. equipping vitality_band raises max HP, mana_band raises max mana).
	Events.equipment_changed.connect(_on_equipment_changed)
	Events.player_hp_changed.emit(hp, effective_max_hp())
	Events.mana_changed.emit(mana, effective_max_mana())   # --- ADDED: progression ---

	# --- ADDED: gamefeel --- grappling hook controller (handles its own input)
	var grapple := preload("res://scripts/GrapplingHook.gd").new()
	add_child(grapple)


## Armour extends the selected outfit. An empty kit leaves all slots visible.
func _compose_body() -> Dictionary:
	var kit := equipment.armor_kit() if equipment else {}
	return HERO_RONIN.compose(Appearance.sel, kit, true)


func bind_mount_visual(art: Node2D) -> void:
	_mount_art = art


## Preserve a cool, readable silhouette even when CanvasModulate reaches
## midnight values. The light still falls off through the cave overlay.
func set_ambient_light(ambient: Color) -> void:
	ambient_gain = Color(
		clampf(0.76 / maxf(ambient.r, 0.01), 1.0, 2.1),
		clampf(0.81 / maxf(ambient.g, 0.01), 1.0, 2.1),
		clampf(0.90 / maxf(ambient.b, 0.01), 1.0, 1.9))


func _setup_sprite() -> void:
	var parts := _compose_body()
	if parts.is_empty():
		return   # fall back to procedural drawing
	# Soft ground shadow under the feet (added first, so it draws behind the body).
	var sh_grad := Gradient.new()
	sh_grad.set_color(0, Color(0, 0, 0, 0.5))
	sh_grad.set_color(1, Color(0, 0, 0, 0))
	var sh_tex := GradientTexture2D.new()
	sh_tex.gradient  = sh_grad
	sh_tex.fill      = GradientTexture2D.FILL_RADIAL
	sh_tex.fill_from = Vector2(0.5, 0.5)
	sh_tex.fill_to   = Vector2(1.0, 0.5)
	sh_tex.width  = 32
	sh_tex.height = 32
	_shadow = Sprite2D.new()
	_shadow.texture = sh_tex
	_shadow.position = Vector2(W * 0.5, H - 0.5)
	_shadow.scale = Vector2(0.62, 0.2)
	_shadow.light_mask = 0
	_shadow.z_index = -2
	add_child(_shadow)

	_sprite = AnimatedSprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # crisp pixel-art
	_sprite.light_mask = 0   # ambient-shaded only; no additive glare on the body
	_sprite_base_y = H - SPRITE_H * 0.5 + 2.0
	_sprite.position = Vector2(W * 0.5, _sprite_base_y)
	add_child(_sprite)
	_use_sprite = true
	_rebuild_frames(parts)
	_sprite.animation = &"idle"
	if not Appearance.changed.is_connected(_on_appearance_changed):
		Appearance.changed.connect(_on_appearance_changed)

	# Held-item sprite (uses the item's inventory icon). Its origin sits at the
	# grip (bottom-centre of the 32px icon) so it rotates around the hand.
	_held = Sprite2D.new()
	_held.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_held.light_mask = 0   # match the body: ambient-shaded, no additive glare
	_held.centered = false
	_held.offset   = Vector2(-16, -28)
	_held.scale    = Vector2(0.42, 0.42)
	_held.z_index  = 1
	add_child(_held)


func _rebuild_frames(parts: Dictionary) -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	# The controller samples clips from distance, vertical speed or action
	# phase. No independent AnimatedSprite clock to drift away from footsteps.
	for anim in HERO_RONIN.CLIPS:
		frames.add_animation(anim)
		frames.set_animation_speed(anim, 0.0)
		for pose in HERO_RONIN.CLIPS[anim]:
			frames.add_frame(anim, parts[pose])
	frames.add_animation(&"moving_attack")
	frames.set_animation_speed(&"moving_attack", 0.0)
	for texture in parts.moving_attack:
		frames.add_frame(&"moving_attack", texture)
	_sprite.sprite_frames = frames
	_sprite.animation = &"idle"


func _on_appearance_changed() -> void:
	_rebuild_appearance()


## Recomposes the body (base look + worn-armour plating) and swaps the frames in
## place, preserving the current animation. Shared by appearance and equipment
## changes so equipping/unequipping armour updates the sprite live.
func _rebuild_appearance() -> void:
	if not _use_sprite:
		return
	var parts := _compose_body()
	if parts.is_empty():
		return
	_rebuild_frames(parts)
	_update_sprite()


func set_chunk_manager(cm: ChunkManager) -> void: _chunk_manager = cm
func set_inventory(inv: Inventory) -> void:       inventory = inv
func set_drop_manager(dm) -> void:                _drop_manager = dm
func set_equipment(eq: Equipment) -> void:        equipment = eq
func set_buffs(b: Buffs) -> void:                 buffs = b
func set_enemy_manager(em) -> void:               enemy_manager = em

# --- ADDED: gamefeel --- public accessor so the grappling hook can raycast blocks
func get_chunk_manager() -> ChunkManager: return _chunk_manager


# ── Derived stats ─────────────────────────────────────────────────────────────

func effective_max_hp() -> int:
	var bonus := (player_level - 1) * HP_PER_LEVEL
	if equipment: bonus += equipment.max_hp_bonus()
	bonus += mount_maxhp
	# --- ADDED: progression --- base_max_hp carries permanent Life Crystal upgrades.
	var total := base_max_hp + bonus
	# --- ADDED: Combat & Classes wave --- lifeforce buff scales total max HP by %.
	if buffs:
		total = int(round(float(total) * (1.0 + buffs.maxhp_mult())))
	return total


# --- ADDED: progression --- mana accessors (mirror hp accessors).
func get_mana() -> int:     return mana
func get_max_mana() -> int: return effective_max_mana()


# --- ADDED: Combat & Classes wave ---
## Max mana including accessory mana_bonus (mana_band etc.). Crystals raise the
## permanent `max_mana`; accessories layer a bonus on top.
func effective_max_mana() -> int:
	var total := max_mana
	if equipment: total += equipment.mana_bonus()
	return total


## Applies a Life Crystal: permanent +20 base max HP up to BASE_MAX_HP_CAP.
## Returns false (don't consume) if already at the cap.
func apply_life_crystal() -> bool:
	if base_max_hp >= BASE_MAX_HP_CAP:
		Events.toast.emit("Vida máxima já está no limite!", Color("#cccccc"))
		return false
	base_max_hp = mini(BASE_MAX_HP_CAP, base_max_hp + 20)
	hp = effective_max_hp()
	Events.player_hp_changed.emit(hp, effective_max_hp())
	Events.toast.emit("❤ Vida máxima aumentada!", Color("#ff5577"))
	return true


## Applies a Mana Crystal: permanent +20 max mana up to MAX_MANA_CAP, refill.
## Returns false (don't consume) if already at the cap.
func apply_mana_crystal() -> bool:
	if max_mana >= MAX_MANA_CAP:
		Events.toast.emit("Mana máxima já está no limite!", Color("#cccccc"))
		return false
	max_mana = mini(MAX_MANA_CAP, max_mana + 20)
	mana = effective_max_mana()
	Events.mana_changed.emit(mana, effective_max_mana())
	Events.toast.emit("✦ Mana máxima aumentada!", Color("#55aaff"))
	return true


func get_defense() -> float:
	var d := float((player_level - 1) / 2)   # +1 defesa a cada 2 níveis
	if equipment: d += equipment.total_defense()
	if buffs:     d += buffs.defense_bonus()
	d += mount_defense
	return d


## +1 de dano por nível — somado ao dano da arma/ferramenta no ataque.
func _level_damage_bonus() -> int:
	return player_level - 1


## Fired by QuestSystem when XP crosses a threshold. The visible reward: more
## max HP / damage / defence, plus a full heal so leveling feels like a power-up.
func _on_level_up(new_level: int) -> void:
	player_level = new_level
	hp = effective_max_hp()
	Events.player_hp_changed.emit(hp, effective_max_hp())
	Events.camera_shake.emit(2.0)
	var def_note := "  +1 defesa" if (new_level - 1) % 2 == 0 else ""
	Events.toast.emit("⭐ Nível %d!  +%d HP máx · +1 dano%s" % [new_level, HP_PER_LEVEL, def_note],
		Color("#ffe566"))


## Silent level restore (used when loading a save) — no heal/toast/shake.
func set_level(lvl: int) -> void:
	player_level = maxi(1, lvl)
	hp = mini(hp, effective_max_hp())
	Events.player_hp_changed.emit(hp, effective_max_hp())


# --- ADDED: Combat & Classes wave ---
## Re-clamp and re-broadcast HP/mana when equipment changes the derived maxima,
## and rebuild the body so equipped armour shows on the sprite live.
func _on_equipment_changed() -> void:
	hp = mini(hp, effective_max_hp())
	mana = mini(mana, effective_max_mana())
	Events.player_hp_changed.emit(hp, effective_max_hp())
	Events.mana_changed.emit(mana, effective_max_mana())
	_rebuild_appearance()


func _move_mult() -> float:
	var m := 1.0
	if equipment: m *= (1.0 + equipment.move_bonus())
	if buffs:     m *= buffs.move_mult()
	m *= mount_move_mult
	return m


func _mine_mult() -> float:
	var m := 1.0
	if equipment: m *= (1.0 + equipment.mine_bonus())
	if buffs:     m *= buffs.mine_mult()
	return m


# ── Per-frame ─────────────────────────────────────────────────────────────────

## --- ADDED: gamefeel --- set by GrapplingHook while it controls velocity.
var grappling: bool = false

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_invoke_timers(delta)
	_regen_mana(delta)   # --- ADDED: progression ---
	_update_cozy_fire(delta)   # --- ADDED: Combat & Classes wave ---
	_passive_regen(delta)      # --- ADDED: Combat & Classes wave ---
	_update_oxygen(delta)
	_check_lava(delta)
	_check_suffocate(delta)
	_check_survival(delta)   # --- ADDED: survival --- starve/dehydrate DoT
	# While the grappling hook is reeling/hanging it owns velocity; skip the
	# normal gravity + ground movement so the rope can pull the player freely.
	if grappling:
		_jump_buffer = 0.0
		_dash_buffer = 0.0
		_coyote_timer = 0.0
		_climbing = false
		move_and_slide()
		_was_on_floor = is_on_floor()
		_handle_mining(delta)
		_update_depth()
		_anim_t += delta
		_attack_t = max(0.0, _attack_t - delta)
		_advance_swing(delta)
		_walk = move_toward(_walk, 0.0, delta * 8.0)
		_update_sprite()
		queue_redraw()
		return
	# Ladders: while the body overlaps a climbable block, gravity is suspended and the
	# up/down input drives a constant vertical climb (clinging in place with no input).
	# This is what lets the player climb back UP out of a mine. Horizontal input still
	# moves them, so they can step off the side; climbing off the top (no climbable cell
	# left) drops them back into normal gravity.
	_climbing = _on_ladder()
	var swimming_before := _swimming
	_swimming = _is_submerged()
	if _swimming != swimming_before:
		_splash_t = SPLASH_DURATION
		_splash_origin = global_position + Vector2(W * 0.5, H * 0.5)
	if _climbing:
		_jump_buffer = 0.0
		_handle_movement(delta)        # keep normal left/right (dismount sideways)
		if _climb_up_pressed():
			velocity.y = -CLIMB_SPEED
		elif _climb_down_pressed():
			velocity.y = CLIMB_SPEED
		else:
			velocity.y = 0.0           # cling in place
		_handle_dash()
	elif _swimming:
		# Swimming owns vertical speed. Gravity previously overwhelmed the
		# upward stroke, trapping the player on the bottom of a deep pool.
		_jump_buffer = 0.0
		_coyote_timer = 0.0
		_handle_movement(delta)
		_handle_dash()
		_apply_water(delta)
	else:
		if swimming_before and _swim_up_pressed() and velocity.y < 0.0:
			# Enough momentum to clear the lip of a single tile on exit.
			velocity.y = minf(velocity.y, -175.0)
		_apply_gravity(delta)
		_handle_movement(delta)
		_handle_jump(delta)
		_handle_dash()
		# Variable jump height: releasing jump early cuts the rise short (tap = small hop).
		if Input.is_action_just_released("jump") and velocity.y < 0.0:
			velocity.y *= 0.45
	var before := global_position
	var fall_vy := velocity.y          # downward speed before the floor zeroes it
	move_and_slide()
	_step_assist()                     # auto-climb 1-block ledges so terrain feels fluid

	if _climbing:
		_climb_stride = fposmod(_climb_stride - (global_position.y - before.y) / 32.0, 1.0)
	if is_on_floor():
		if not _was_on_floor and fall_vy > 55.0 and not _swimming and not _climbing:
			_land_t = clampf((fall_vy - 70.0) / 1800.0, 0.04, 0.17)
			Events.player_landed.emit(global_position + Vector2(W * 0.5, H))
			# A hard landing from a height punches the camera (game-feel).
			if fall_vy > HARD_LAND_VY:
				Events.camera_shake.emit(clampf((fall_vy - HARD_LAND_VY) / 700.0, 0.12, 0.5))
			# --- ADDED: fall damage --- a fall faster than SAFE deals HP scaling with the
			# excess speed (capped). Water cushions the landing (buoyancy already caps the
			# sink speed) and a ladder catch is safe, so neither hurts.
			if fall_vy > FALL_SAFE_VY and not _is_submerged() and not _on_ladder():
				var fall_dmg: int = mini(FALL_DMG_MAX, int((fall_vy - FALL_SAFE_VY) / FALL_DMG_DIV))
				if fall_dmg > 0:
					take_damage_raw(fall_dmg)
		_coyote_timer = COYOTE_TIME if not (_swimming or _climbing) else 0.0
	else:
		_coyote_timer = max(0.0, _coyote_timer - delta)
	_was_on_floor = is_on_floor()

	_handle_mining(delta)
	_update_depth()

	_anim_t += delta
	_attack_t = max(0.0, _attack_t - delta)
	_advance_swing(delta)
	var moving := absf(velocity.x) > 8.0 and is_on_floor() and _dash_t <= 0.0 and not _swimming
	var contact := false
	if moving:
		var old_phase := _stride
		_stride = fposmod(_stride + (global_position.x - before.x) * _facing / STRIDE_PX, 1.0)
		contact = (int(old_phase * 2) != int(_stride * 2)) or _walk <= 0.0
	else:
		_stride = 0.0
	_walk = move_toward(_walk, 1.0 if moving else 0.0, delta * 8.0)
	_tick_audio_env(delta, contact)
	_update_sprite()
	queue_redraw()


## Ground contacts follow the stride. A minimum interval keeps high-speed
## mounts and rapid turns from stacking footsteps on the audio bus.
func _tick_audio_env(delta: float, contact: bool) -> void:
	if _chunk_manager == null:
		return
	var pb := _player_block()
	_step_t = maxf(_step_t - delta, 0.0)
	if contact and _step_t == 0.0:
		_step_t = 0.11
		var bx := floori((global_position.x + W * 0.5) / Blocks.BLOCK_SIZE)
		var by := floori((global_position.y + H + 0.5) / Blocks.BLOCK_SIZE)
		Events.player_footstep.emit(_chunk_manager.get_block(bx, by))
	var shel := false
	for dy in range(2, 9):
		if Blocks.is_solid(_chunk_manager.get_block(pb.x, pb.y - dy)):
			shel = true
			break
	if shel != _audio_sheltered:
		_audio_sheltered = shel
		Events.player_sheltered_changed.emit(shel)


## Breath: while the head cell is water, oxygen drains; once empty the player takes
## periodic drowning damage. Out of water it refills quickly. Emits oxygen_changed so
## the HUD can show the air bar (only while it isn't full).
func _update_oxygen(delta: float) -> void:
	if _chunk_manager == null:
		return
	var hx := floori((global_position.x + W * 0.5) / Blocks.BLOCK_SIZE)
	var hy := floori(global_position.y / Blocks.BLOCK_SIZE)   # head cell (origin = top-left)
	if _chunk_manager.get_block(hx, hy) == Blocks.WATER:
		oxygen = maxf(0.0, oxygen - delta)
		# --- ADDED: survival --- being in the water rehydrates you (drink while submerged).
		Survival.drink(delta * DRINK_RATE)
		if oxygen <= 0.0:
			_drown_t -= delta
			if _drown_t <= 0.0:
				_drown_t = DROWN_INTERVAL
				take_damage_raw(maxi(1, int(round(float(effective_max_hp()) * 0.08))))
	else:
		_drown_t = 0.0
		oxygen = minf(MAX_OXYGEN, oxygen + delta * OXY_REFILL)
	Events.oxygen_changed.emit(oxygen, MAX_OXYGEN)


# --- ADDED: lava burns ────────────────────────────────────────────────────────
# Standing in lava sets the player on fire: a lingering burn DoT (the visible buff) plus
# a stronger periodic fire tick that ignores i-frames (like drowning), so lava is a real
# hazard you must scramble out of — it wasn't dealing any damage before.
var _lava_t : float = 0.0
const LAVA_TICK := 0.45

func _check_lava(delta: float) -> void:
	if _chunk_manager == null or is_dead:
		return
	var bs := Blocks.BLOCK_SIZE
	var cx := floori(global_position.x / bs)
	var top := floori(global_position.y / bs)
	var bot := floori((global_position.y + H - 1) / bs)
	var in_lava := false
	for by: int in range(top, bot + 1):
		if _chunk_manager.get_block(cx, by) == Blocks.LAVA:
			in_lava = true
			break
	if not in_lava:
		_lava_t = 0.0
		return
	if buffs != null:
		buffs.apply("burn")                    # lingering fire that follows you out
	_lava_t -= delta
	if _lava_t <= 0.0:
		_lava_t = LAVA_TICK
		take_damage_raw(maxi(6, int(round(float(effective_max_hp()) * 0.07))))


# --- ADDED: sand suffocation ──────────────────────────────────────────────────
# If a solid block fills the player's head cell (sand/ash settled onto them in a tight
# space they can't be pushed out of), they suffocate — periodic raw damage until freed.
var _suffocate_t : float = 0.0
const SUFFOCATE_TICK := 0.7

func _check_suffocate(delta: float) -> void:
	if _chunk_manager == null or is_dead:
		return
	var bs := Blocks.BLOCK_SIZE
	var hx := floori(global_position.x / bs)
	var hy := floori(global_position.y / bs)
	if Blocks.is_solid(_chunk_manager.get_block(hx, hy)):
		_suffocate_t -= delta
		if _suffocate_t <= 0.0:
			_suffocate_t = SUFFOCATE_TICK
			take_damage_raw(maxi(4, int(round(float(effective_max_hp()) * 0.05))))
	else:
		_suffocate_t = 0.0


# --- ADDED: survival ──────────────────────────────────────────────────────────
# An empty stomach or empty water meter slowly chips at your HP — gentle (≈1 HP
# every ~3s, never below 1 HP so it can't directly kill you), enough to make food
# and water matter without being punishing. Reuses the raw-damage plumbing.
var _starve_t : float = 0.0
const STARVE_TICK := 3.0

func _check_survival(delta: float) -> void:
	if is_dead:
		return
	if not (Survival.is_starving() or Survival.is_dehydrated()):
		_starve_t = 0.0
		return
	_starve_t -= delta
	if _starve_t <= 0.0:
		_starve_t = STARVE_TICK
		# Never instakill: only tick while we have HP to spare.
		if hp > 1:
			take_damage_raw(1)


# --- ADDED: gamefeel (water) ──────────────────────────────────────────────────
# Proper SWIMMING while the body cell is submerged. Gravity is suppressed (buoyant): instead
# of free-falling, vertical speed eases toward a gentle target — neutral when treading, up
# while holding jump/UP, down while holding DOWN. Horizontal speed is reduced and mildly
# damped so motion glides (fluid, not floaty-bouncy). A faint sideways CURRENT (direction
# drifting smoothly by world-x) keeps the water feeling alive.
const WATER_SINK_CAP := 70.0       # passive sink speed when treading water (no vertical input)
const WATER_DRAG     := 0.86       # horizontal damping per physics frame
const WATER_CURRENT  := 7.0        # sideways push per physics frame (terminal ~50 px/s)
const WATER_SWIM_UP  := 105.0      # upward swim speed while holding jump / UP
const WATER_SWIM_DOWN := 95.0      # downward swim speed while holding DOWN
const WATER_MOVE_MULT := 0.78      # horizontal speed scale while submerged (a bit sluggish)
const WATER_VACCEL   := 620.0      # px/s² easing rate toward the vertical swim target

## The torso drives buoyancy, the head independently determines breathing.
func _is_submerged() -> bool:
	if _chunk_manager == null:
		return false
	var center := global_position + Vector2(W, H) * 0.5
	return _chunk_manager.get_block(floori(center.x / Blocks.BLOCK_SIZE), floori(center.y / Blocks.BLOCK_SIZE)) == Blocks.WATER


func _apply_water(delta: float) -> void:
	var v_target := WATER_SINK_CAP
	if _swim_up_pressed():
		v_target = -WATER_SWIM_UP
	elif _climb_down_pressed():
		v_target = WATER_SWIM_DOWN
	velocity.y = move_toward(velocity.y, v_target, WATER_VACCEL * delta)
	# Horizontal: a touch slower than on land, with mild drag so it glides to a stop.
	var drag := pow(WATER_DRAG, delta * 60.0)
	velocity.x *= drag
	var speed := WALK_SPEED * WATER_MOVE_MULT * _move_mult()
	velocity.x = clampf(velocity.x, -speed, speed)
	# Smooth left/right current bands (~600 px wide) so it reads as flowing water — raw
	# sine eases the push through zero at band edges instead of snapping direction.
	velocity.x += sin(global_position.x * 0.01) * WATER_CURRENT * (1.0 - drag) / (1.0 - WATER_DRAG)


## Swim-up intent: hold jump / Up (mirrors the ladder climb-up binding).
func _swim_up_pressed() -> bool:
	return Input.is_action_pressed("jump") or Input.is_action_pressed("ui_up")


## Advances the free-running swing phase while an attack/mine is active so the chop
## keeps cycling (holding to mine = repeated chops) instead of freezing on one frame;
## resets to neutral when idle.
func _advance_swing(delta: float) -> void:
	if _attack_t > 0.0:
		_swing_phase = fmod(_swing_phase + delta / SWING_DUR, 1.0)
	else:
		_swing_phase = 0.0


func _update_sprite() -> void:
	if not _use_sprite:
		return
	var clip: StringName = &"idle"
	var frame := 0
	var ride_height := 0.0
	if is_instance_valid(_mount_art) and _mount_art.visible:
		ride_height = _mount_art.rider_height()

	if grappling:
		clip = &"hang"
	elif _dash_t > 0.0:
		clip = &"dash"
		frame = 1 if _dash_t < 0.05 else 0
	elif _knockback_t > 0.10:
		clip = &"hurt"
	elif _attack_t > 0.0:
		clip = &"attack"
		# Hold the anticipation and recovery longer than the actual strike.
		for cut in [0.20, 0.37, 0.51, 0.77]:
			if _swing_phase >= cut:
				frame += 1
		if is_on_floor() and absf(velocity.x) > 8.0 and ride_height <= 0.0:
			clip = &"moving_attack"
			frame = frame * HERO_RONIN.CLIPS.walk.size() + _stride_frame()
	elif _climbing:
		clip = &"climb"
		frame = int(_climb_stride * 4.0) % 4
	elif _swimming:
		clip = &"swim"
		frame = int(_anim_t * 7.0) % 4
	elif ride_height > 0.0:
		clip = &"ride"
	elif not is_on_floor():
		clip = &"jump"
		if velocity.y < -240.0:
			frame = 0
		elif velocity.y < -60.0:
			frame = 1
		elif velocity.y < 65.0:
			frame = 2
		else:
			frame = 3 if velocity.y < HARD_LAND_VY else 4
	elif _land_t > 0.0:
		clip = &"landing"
		frame = 0 if _land_t > 0.075 else 1
	elif _brake_t > 0.0:
		clip = &"brake"
	elif absf(velocity.x) > 8.0:
		clip = &"walk"
		frame = _stride_frame()
	elif fmod(_anim_t, 3.85) > 3.72:
		frame = 2
	elif sin(_anim_t * 3.0) > 0.35:
		frame = 1

	_sprite.animation = clip
	_sprite.frame = frame
	_sprite.flip_h = _facing < 0
	_sprite.position.y = _sprite_base_y + roundf(_step_lift - ride_height)
	# Keep the silhouette readable during invulnerability. Never blink the
	# whole character out of existence on a dash or while over a hazard.
	if is_dead:
		_sprite.modulate = Color("#9794a1")
	elif _dash_t > 0.0:
		_sprite.modulate = Color(1.05, 1.45, 1.55)
	elif _invuln > 0.0:
		_sprite.modulate = Color(1.65, 0.83, 0.81, 0.8) if sin(_invuln * 33.0) > 0.0 else Color.WHITE
	else:
		_sprite.modulate = Color.WHITE

	_sprite.modulate *= ambient_gain
	_project_shadow()
	_update_held()
	if _dash_t > 0.0:
		_record_echo()


func _stride_frame() -> int:
	var count := HERO_RONIN.CLIPS.walk.size()
	return int(_stride * count) % count


## Keep a contact shadow on the actual ground rather than on airborne boots.
func _project_shadow() -> void:
	_shadow.visible = false
	if _swimming or grappling:
		return
	var distance := 0.0
	if not is_on_floor():
		if _chunk_manager == null:
			return
		var source := global_position + Vector2(W * 0.5, H)
		var col := floori(source.x / Blocks.BLOCK_SIZE)
		var row := floori(source.y / Blocks.BLOCK_SIZE)
		var found := false
		for i in range(4):
			if Blocks.is_solid(_chunk_manager.get_block(col, row + i)):
				distance = maxf(0.0, (row + i) * Blocks.BLOCK_SIZE - source.y)
				found = true
				break
		if not found:
			return
	var proximity := clampf(1.0 - distance / float(Blocks.BLOCK_SIZE * 3), 0.0, 1.0)
	_shadow.visible = proximity > 0.0
	_shadow.position.y = H + distance - 0.5
	_shadow.modulate.a = proximity
	_shadow.scale.x = 0.32 + 0.36 * proximity + _land_t


## Use the same anchor as the pixel artist. Mirror around the grip, including
## the rotation. The icons each have a different handle centre and neutral tilt.
func _update_held() -> void:
	if _held == null:
		return
	var id := inventory.selected_item() if inventory else ""
	_held.visible = id != "" and not is_dead and _sprite.animation not in [&"dash", &"hang", &"swim", &"climb"]
	if not _held.visible:
		return
	if id != _held_id:
		_held_id = id
		_held.texture = Items.get_icon(id)

	var d := Items.get_item(id)
	var ranged: bool = d.get("ranged", false)
	var direction := aim_position() - _sprite.global_position
	if ranged and absf(direction.x) > 1.0 and not Events.is_modal_open():
		_facing = 1 if direction.x > 0.0 else -1
		_sprite.flip_h = _facing < 0
	var sign_x := float(_facing)
	var grip := HERO_RONIN.grip(_sprite.animation, _sprite.frame)
	_held.position = _sprite.position + grip * Vector2(sign_x, 1)
	_held.modulate = _sprite.modulate
	if ranged:
		_held.offset = Vector2(-9, -25)
		_held.scale = Vector2(0.53, 0.53)
		_held.rotation = direction.angle() + 0.90
		return

	var kind: String = d.get("tool_kind", "")
	var tool: bool = not kind.is_empty() or d.get("type", "") == Items.TYPE_WEAPON
	var angle := 0.80 if tool else 0.22
	var tilt := 0.0
	_held.offset = Vector2(-16, -27) if tool else Vector2(-13, -21)
	if kind == "pickaxe":
		_held.offset = Vector2(-13, -25)
		tilt = 0.39
	elif kind == "axe":
		_held.offset = Vector2(-15, -26)
		tilt = 0.18
	if tool and _sprite.animation in [&"attack", &"moving_attack"]:
		var p := _swing_phase
		angle = lerpf(-1.28, 1.94, smoothstep(0.17, 0.61, p))
		angle = lerpf(angle, 0.80, smoothstep(0.72, 1.0, p))
	elif tool and _sprite.animation == &"walk":
		# Keep the tool clear of the face as the character swings the arm.
		angle += 0.46 * cos(_stride * TAU)
	var size := 0.55 if tool else 0.38
	_held.scale = Vector2(size * sign_x, size)
	_held.rotation = (angle - tilt) * sign_x


# Dash echoes share the current sprite textures; no particle nodes, generated
# textures or timers are allocated per frame. Their positions are in world space.
func _record_echo() -> void:
	var pos := _sprite.global_position
	if not _echoes.is_empty() and pos.distance_squared_to(_echoes.back().pos) < 100.0:
		return
	_echoes.append({
		"pos": pos, "time": _anim_t, "facing": _facing,
		"tex": _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
	})


func _draw_motion() -> void:
	for echo in _echoes:
		var opacity: float = clampf(1.0 - (_anim_t - float(echo.time)) / ECHO_DURATION, 0.0, 1.0)
		var pos: Vector2 = echo.pos - global_position
		draw_set_transform(pos, 0.0, Vector2(float(echo.facing), 1.0))
		draw_texture(echo.tex, Vector2(-HERO_RONIN.W, -HERO_RONIN.H) * 0.5,
			Color(0.36, 1.65, 1.96, 0.38 * opacity))
		draw_rect(Rect2(-17, -2, 10.0 * opacity, 1), Color(0.51, 1.51, 1.6, 0.54 * opacity))
		draw_rect(Rect2(-9, 7, 5.0 * opacity, 1), Color(1.7, 1.2, 0.65, 0.48 * opacity))
	if not _echoes.is_empty():
		draw_set_transform(Vector2.ZERO)
	if _splash_t > 0.0:
		var t := 1.0 - _splash_t / SPLASH_DURATION
		var water := _splash_origin - global_position
		for side in [-1.0, 1.0]:
			for i in range(4):
				var displace := Vector2(side * (3.0 + (10.0 + 5.0*i)*t), (60.0*t - 29.0 - 9.0*i)*t)
				draw_rect(Rect2((water + displace).round(), Vector2(2, 2)), Color(0.65, 0.95, 1.0, 1.0-t))
			draw_rect(Rect2(water.x + side * (5 + 19*t) - 4, water.y, 8, 1), Color(0.52, 0.86, 1.0, 0.75 * (1.0-t)))


func _unhandled_input(event: InputEvent) -> void:
	if inventory == null:
		return
	# Hotbar number keys 1..9, 0
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).keycode
		if k >= KEY_1 and k <= KEY_9:
			inventory.set_selected(k - KEY_1)
		elif k == KEY_0:
			inventory.set_selected(9)
	# Mouse wheel scrolls hotbar
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			inventory.scroll_selected(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			inventory.scroll_selected(-1)

	if event.is_action_pressed("use_item"):
		_use_selected_consumable()
	if event.is_action_pressed("drop_item"):
		_drop_selected()
	# --- ADDED: survival furniture --- the "interact" key (F) operates a BED (set spawn /
	# sleep) or a RAIN COLLECTOR (refill the canteen) when one is within reach. Mirrors how
	# chests are interacted with (ChestUI also listens for "interact"); we only consume the
	# event when we actually act on a bed/collector, so a nearby chest still opens normally.
	if event.is_action_pressed("interact") and not Events.is_modal_open():
		if _try_interact_furniture():
			get_viewport().set_input_as_handled()


## Stations within reach (radius 4 blocks). Keys: workbench/furnace/anvil/alchemy.
func nearby_stations() -> Dictionary:
	var res := {}
	if _chunk_manager == null:
		return res
	var pb := _player_block()
	for dy in range(-4, 5):
		for dx in range(-4, 5):
			match _chunk_manager.get_block(pb.x + dx, pb.y + dy):
				Blocks.WORKBENCH:     res["workbench"] = true
				Blocks.FURNACE:       res["furnace"]   = true
				Blocks.ANVIL:         res["anvil"]     = true
				Blocks.ALCHEMY_TABLE: res["alchemy"]   = true
	# Standing near a station unlocks it forever — its recipes then craft from anywhere.
	for st in res:
		Progression.unlock_station(st)
	return res


## Drop one of the selected hotbar item into the world (tossed forward, with a longer
## grace before it can be re-collected so it doesn't snap straight back to you).
func _drop_selected() -> void:
	if inventory == null or _drop_manager == null:
		return
	if Events.is_modal_open():
		return
	var id := inventory.selected_item()
	if id == "":
		return
	inventory.consume_slot(inventory.selected)
	var pos := global_position + Vector2(W * 0.5 + _facing * 8.0, H * 0.35)
	_drop_manager.toss(id, 1, pos, float(_facing))
	Events.floating_text.emit(pos, Items.item_name(id), Items.rarity_color(id))


# --- ADDED: survival furniture ─────────────────────────────────────────────
const INTERACT_REACH := 4   # blocks; how close the player must be to use a bed / collector

## Looks for an interactable furniture tile (BED or RAIN_COLLECTOR) within reach and
## operates the NEAREST one. Returns true if it acted (so the caller can consume the
## input). Same closest-first scan style as nearby_stations()/ChestUI. Blocks.BED and
## Blocks.RAIN_COLLECTOR are sibling-provided block consts (already defined in Blocks).
func _try_interact_furniture() -> bool:
	if _chunk_manager == null:
		return false
	var pb := _player_block()
	var best := Vector2i(-99999, -99999)
	var best_block: int = -1
	var bestd: int = 9999
	for dy: int in range(-INTERACT_REACH, INTERACT_REACH + 1):
		for dx: int in range(-INTERACT_REACH, INTERACT_REACH + 1):
			var b: int = _chunk_manager.get_block(pb.x + dx, pb.y + dy)
			if b != Blocks.BED and b != Blocks.RAIN_COLLECTOR:
				continue
			var dist: int = absi(dx) + absi(dy)
			if dist < bestd:
				bestd = dist
				best = Vector2i(pb.x + dx, pb.y + dy)
				best_block = b
	if best_block == Blocks.BED:
		_use_bed(best)
		return true
	if best_block == Blocks.RAIN_COLLECTOR:
		_use_rain_collector()
		return true
	return false


## Operating a BED: make it the respawn point, and — at night — sleep through to dawn.
## The world spawn is owned by World (the Player's parent, `_spawn_pos`); we write it
## there so death/recall return to the bed. Centre on the tile exactly like World's own
## initial spawn (block.x*BS + BS*0.5, block.y*BS), so the player lands cleanly on it.
func _use_bed(cell: Vector2i) -> void:
	var bs := float(Blocks.BLOCK_SIZE)
	var spawn := Vector2(cell.x * bs + bs * 0.5, cell.y * bs)
	# World owns the shared spawn (_spawn_pos) and is the Player's parent. Cast to the
	# World class so the write is type-checked; `as` yields null if the parent isn't a
	# World (e.g. a test harness reparents the player), in which case we skip safely.
	var w := get_parent() as World
	if w != null:
		w._spawn_pos = spawn
	if _is_night():
		_sleep_until_dawn()
		Events.toast.emit("Você dormiu até o amanhecer · spawn definido", Color("#bcd6ff"))
	else:
		Events.toast.emit("Spawn definido", Color("#bcd6ff"))


## Operating a RAIN COLLECTOR: tops the canteen back up — but only if the player actually
## carries one (the canteen item). Survival.refill_canteen() shows its own "Cantil cheio".
func _use_rain_collector() -> void:
	if not _has_canteen():
		Events.toast.emit("Você precisa de um cantil", Color("#cccccc"))
		return
	if Survival.has_method("refill_canteen"):
		Survival.refill_canteen()


## True when the player is carrying the canteen item in their inventory.
func _has_canteen() -> bool:
	if inventory == null:
		return false
	for s in inventory.slots:
		var sid: String = s.get("id", "")
		if sid == "cantil" or (sid != "" and Items.get_item(sid).get("canteen", false)):
			return true
	return false


## True when it's night-time, using the SAME day-cycle math the Lighting node uses:
## t = play_time / DAY_DURATION wrapped to [0,1); day_light = 0..1 (0 midnight, 1 noon).
## day_light < 0.34 is "night" (the threshold Lighting itself treats as night, e.g. aurora).
func _is_night() -> bool:
	var t: float = fmod(Progression.play_time / Lighting.DAY_DURATION, 1.0)
	var day_light: float = 0.5 - 0.5 * cos(t * TAU)
	return day_light < 0.34


## Fast-forwards time to the next morning (dawn). Dawn is t = 0.25 in the cycle
## (day_light ≈ 0.5 and climbing — unambiguously daytime); advance play_time forward to
## the next occurrence so sleeping at night always lands on a fresh morning.
func _sleep_until_dawn() -> void:
	var cycle := Lighting.DAY_DURATION
	var t: float = fmod(Progression.play_time / cycle, 1.0)
	var dawn_t := 0.25
	var dt := dawn_t - t
	if dt <= 0.0:
		dt += 1.0
	Progression.play_time += dt * cycle


func _use_selected_consumable() -> void:
	if inventory == null:
		return
	if Events.is_modal_open():
		return   # don't quaff/summon from the hotbar while a panel is open
	var id := inventory.selected_item()
	var d := Items.get_item(id)
	# --- ADDED: survival --- the canteen (cantil) is a reusable drink: sip stored water to
	# quench thirst. Intercepted here BEFORE the consumable-type checks (it carries no
	# heal/buff field, so it would otherwise fall through and do nothing). NOT consumed.
	if d.get("canteen", false) or id == "cantil":
		if Survival.use_canteen():
			Events.toast.emit("Você bebe um gole de água", Color("#7fc8ff"))
		else:
			Events.toast.emit("Cantil vazio", Color("#cccccc"))
		return
	# Boss summon items
	if SUMMON.has(id) and enemy_manager:
		if get_tree().get_nodes_in_group("bosses").size() > 0:
			Events.toast.emit("Já há um chefe ativo!", Color("#ffaa44"))
			return
		var bid: String = SUMMON[id]
		# The endgame flesh-wall must be summoned deep in the underworld, and only
		# once — it flips the world into hardmode on death.
		if bid == "flesh_wall":
			if Progression.hardmode:
				Events.toast.emit("O mundo já despertou.", Color("#ffaa44"))
				return
			var underworld_row := int(WorldGenerator.WORLD_HEIGHT * 0.82)
			if floori(global_position.y / Blocks.BLOCK_SIZE) < underworld_row:
				Events.toast.emit("O ídolo só responde nas profundezas infernais...", Color("#ff7744"))
				return
		enemy_manager.spawn_boss(bid)
		inventory.consume_slot(inventory.selected)
		Events.toast.emit("Você invocou algo terrível...", Color("#ff6644"))
		return

	# --- ADDED: progression --- permanent upgrade crystals; only consume if applied.
	if id == "life_crystal":
		if apply_life_crystal():
			inventory.consume_slot(inventory.selected)
		return
	if id == "mana_crystal":
		if apply_mana_crystal():
			inventory.consume_slot(inventory.selected)
		return
	# Recall mirror — reusable warp home (World owns the spawn point). Not consumed.
	if id == "recall_mirror":
		Events.recall_requested.emit()
		return
	# Fishing rod — reusable; the Fishing node casts a line / reels in. Not consumed.
	if d.get("fishing", false):
		Events.fishing_cast.emit()
		return

	if d.get("type", "") != Items.TYPE_CONSUMABLE:
		return
	# --- ADDED: survival --- foods feed hunger/thirst (and still heal). They may be
	# eaten even at full HP as long as a survival meter has room, so you can top up
	# food/water without being hurt. Pure heal items (potions) keep the old rule.
	var is_food: bool = Survival.FOOD.has(id)
	if d.has("heal"):
		var hp_full: bool = hp >= effective_max_hp()
		if is_food:
			var meters_full: bool = Survival.hunger >= Survival.MAXV and Survival.thirst >= Survival.MAXV
			if hp_full and meters_full:
				Events.toast.emit("Você está saciado", Color("#cccccc"))
				return
			if not hp_full:
				heal(int(d["heal"]))
			Survival.eat(id)
			inventory.consume_slot(inventory.selected)
			Events.toast.emit(Items.item_name(id), Color("#ffb066"))
		else:
			if hp_full:
				Events.toast.emit("Vida já está cheia", Color("#cccccc"))
				return
			heal(int(d["heal"]))
			inventory.consume_slot(inventory.selected)
			Events.toast.emit("+%d HP" % int(d["heal"]), Color("#66ff88"))
	elif d.has("buff_id") and buffs:
		buffs.apply(d["buff_id"])
		inventory.consume_slot(inventory.selected)
		Events.toast.emit(Items.item_name(id) + " ativado", Color("#88ddff"))


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	else:
		velocity.y = 0.0


# --- ADDED: ladders ──────────────────────────────────────────────────────────
## True when any cell the body occupies holds a climbable block (LADDER). The body
## spans W×H from global_position (top-left origin); checking the centre column at
## the head, middle and feet rows is enough to register the ladder reliably.
func _on_ladder() -> bool:
	if _chunk_manager == null:
		return false
	var bs := Blocks.BLOCK_SIZE
	var col := floori((global_position.x + W * 0.5) / bs)
	var head_row := floori(global_position.y / bs)
	var mid_row  := floori((global_position.y + H * 0.5) / bs)
	var feet_row := floori((global_position.y + H - 1) / bs)
	for row: int in [head_row, mid_row, feet_row]:
		var b: int = _chunk_manager.get_block(col, row)
		if Blocks.is_climbable(b):
			return true
	return false


## Up/down intent for climbing. Up reuses the "jump" action (W / Up / Space), the
## same key that means "up" everywhere else. Down uses the built-in "ui_down"
## (Down arrow) plus the natural WASD down key, since there's no game "down" action.
func _climb_up_pressed() -> bool:
	return Input.is_action_pressed("jump")


func _climb_down_pressed() -> bool:
	return Input.is_action_pressed("ui_down") or Input.is_key_pressed(KEY_S)


# --- ADDED: progression ---
## Regenerates mana over time: ~5/sec moving, ~3x faster while standing still.
func _regen_mana(delta: float) -> void:
	var mmax := effective_max_mana()
	if mana >= mmax:
		mana = mini(mana, mmax)
		_mana_accum = 0.0
		return
	var rate := MANA_REGEN
	# --- ADDED: Combat & Classes wave --- accessory mana_regen_bonus (mana_band).
	if equipment:
		rate += equipment.mana_regen_bonus()
	var still := absf(velocity.x) < 8.0 and is_on_floor()
	if still:
		rate *= MANA_REGEN_IDLE
	_mana_accum += rate * delta
	if _mana_accum >= 1.0:
		var gained := int(_mana_accum)
		_mana_accum -= float(gained)
		mana = mini(mmax, mana + gained)
		Events.mana_changed.emit(mana, mmax)


# --- ADDED: Combat & Classes wave ───────────────────────────────────────────
## Scans for a placed CAMPFIRE within CAMPFIRE_RADIUS blocks (~every 0.4s) and
## refreshes the short "cozy_fire" regen buff while in range. The buff's own
## ~2s duration lets it fade naturally once the player walks away.
func _update_cozy_fire(delta: float) -> void:
	if _chunk_manager == null or buffs == null:
		return
	_cozy_timer -= delta
	if _cozy_timer > 0.0:
		return
	_cozy_timer = 0.4
	var pb := _player_block()
	var found := false
	for dy in range(-CAMPFIRE_RADIUS, CAMPFIRE_RADIUS + 1):
		for dx in range(-CAMPFIRE_RADIUS, CAMPFIRE_RADIUS + 1):
			if _chunk_manager.get_block(pb.x + dx, pb.y + dy) == Blocks.CAMPFIRE:
				found = true
				break
		if found:
			break
	if found:
		buffs.apply("cozy_fire")


## Passive HP regen from accessories (vitality_band's "regen" field). Heals
## fractionally so small per-frame amounts aren't lost to integer rounding.
func _passive_regen(delta: float) -> void:
	if is_dead or equipment == null:
		return
	# --- ADDED: survival --- passive healing requires being FED, not merely not-starving:
	# food (a stocked stomach), not the act of eating, is what lets you recover. Gates on
	# is_fed() (hunger high enough) in addition to the original empty-stomach check.
	if Survival.is_starving() or not Survival.is_fed():
		_regen_accum = 0.0
		return
	var rate := equipment.regen_bonus()
	if rate <= 0.0 or hp >= effective_max_hp():
		_regen_accum = 0.0
		return
	_regen_accum += rate * delta
	if _regen_accum >= 1.0:
		var gained := int(_regen_accum)
		_regen_accum -= float(gained)
		heal(gained)


func _invoke_timers(delta: float) -> void:
	_invuln      = max(0.0, _invuln - delta)
	_attack_cd   = max(0.0, _attack_cd - delta)
	_knockback_t = max(0.0, _knockback_t - delta)
	_dash_cd     = max(0.0, _dash_cd - delta)
	_step_cooldown = maxf(0.0, _step_cooldown - delta)
	_land_t = maxf(0.0, _land_t - delta)
	_brake_t = maxf(0.0, _brake_t - delta)
	_dash_t = maxf(0.0, _dash_t - delta)
	_dash_buffer = maxf(0.0, _dash_buffer - delta)
	_splash_t = maxf(0.0, _splash_t - delta)
	_step_lift = move_toward(_step_lift, 0.0, delta * 160.0)
	while not _echoes.is_empty() and _anim_t - float(_echoes.front().time) >= ECHO_DURATION:
		_echoes.pop_front()


func _handle_movement(delta: float) -> void:
	if _knockback_t > 0.0:
		return   # preserve knockback velocity
	var dir := Input.get_axis("move_left", "move_right")
	var target := dir * WALK_SPEED * _move_mult()
	# Ease toward the target so starts/stops have a little weight instead of snapping
	# the velocity instantly (which read as stiff/robotic). Air steering is weaker
	# so a committed jump keeps momentum; on the ground stops are crisp.
	var accel: float
	if not is_on_floor():
		accel = AIR_ACCEL
	elif dir * velocity.x < 0.0:
		accel = GROUND_DECEL * 1.3
		if absf(velocity.x) > WALK_SPEED * 0.75:
			_brake_t = 0.07
	elif dir != 0.0:
		accel = GROUND_ACCEL
	else:
		accel = GROUND_DECEL
	velocity.x = move_toward(velocity.x, target, accel * delta)
	if dir != 0.0:
		_facing = 1 if dir > 0.0 else -1


func apply_knockback(v: Vector2) -> void:
	velocity = v
	_dash_t = 0.0
	_dash_buffer = 0.0
	_knockback_t = 0.18
	# Drop any pending jump so a buffered/coyote jump doesn't fire mid-knockback
	# (a "phantom" hop after being shoved).
	_jump_buffer = 0.0
	_coyote_timer = 0.0


func _handle_jump(delta: float) -> void:
	# Jump buffer: remember a press for a short window so a jump fired just before
	# landing still triggers on touchdown (forgiving, less "ate my input").
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = JUMP_BUFFER_TIME
		_short_hop = false
	else:
		_jump_buffer = maxf(0.0, _jump_buffer - delta)
		# A tap released just before touching down must still be a short hop.
		if _jump_buffer > 0.0 and Input.is_action_just_released("jump"):
			_short_hop = true
	if _jump_buffer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_impulse()
		if _short_hop and not Input.is_action_just_released("jump"):
			velocity.y *= 0.45
		_land_t = 0.0
		_step_lift = 0.0
		_coyote_timer = 0.0
		_jump_buffer = 0.0
		Events.player_jumped.emit()


## Jump velocity with mount + accessory (cloud_anklet) bonuses applied. Shared by the
## normal jump AND the grappling-hook leap so both reach the same height (the grapple
## used a raw JUMP_VELOCITY, so equipped players leapt lower off the rope).
func jump_impulse() -> float:
	var m := mount_jump_mult
	if equipment:
		m *= (1.0 + equipment.jump_bonus())
	return JUMP_VELOCITY * m


func _handle_dash() -> void:
	if Events.is_modal_open():
		_dash_buffer = 0.0
		return
	if Input.is_action_just_pressed("dash"):
		_dash_buffer = DASH_BUFFER
	if _dash_buffer <= 0.0 or _dash_cd > 0.0:
		return
	_dash_buffer = 0.0
	_dash_t = DASH_TIME
	_land_t = 0.0
	_dash_cd = DASH_CD
	_invuln = maxf(_invuln, DASH_TIME)   # brief i-frames to dodge through attacks
	_knockback_t = DASH_TIME             # preserve the dash velocity this window
	velocity.x = _facing * DASH_SPEED
	if not is_on_floor():
		velocity.y = minf(velocity.y, -40.0)
	Events.player_dashed.emit(global_position + Vector2(W * 0.5, H * 0.5))


## Auto-climbs a single-block ledge so walking bumpy terrain feels fluid instead
## of snagging on every 1-tile step (CharacterBody2D has no built-in step-up).
## Runs right after move_and_slide. The old version blindly teleported the body up a
## full tile EVERY frame it touched a 1-block ledge — overshooting the step top, so the
## body popped above it, fell back onto the edge, and re-triggered: a per-frame up/down
## oscillation (the reported flicker). This version (1) only fires while actually pressing
## INTO the ledge, (2) snaps the feet to sit exactly on the step top (no overshoot), and
## (3) holds a short cooldown so it can't toggle again until the body has settled.
func _step_assist() -> void:
	if _chunk_manager == null or grappling or _knockback_t > 0.0:
		return
	if _step_cooldown > 0.0:
		return   # hysteresis: just stepped — let the body settle before another climb
	if not is_on_floor() or not is_on_wall():
		return
	# Only climb when steering INTO the ledge (input direction == the way we face) and the
	# wall is actually opposing that push — not when merely brushing a wall while idle.
	var dir := Input.get_axis("move_left", "move_right")
	if dir == 0.0:
		return
	var side := 1 if dir > 0.0 else -1
	if signi(int(round(get_wall_normal().x))) == side:
		return   # the wall is on the far side / not what we're pressing into
	var bs := float(Blocks.BLOCK_SIZE)
	# Column just past the body's leading edge; floor row directly beneath the feet.
	var ahead_col := floori((global_position.x + W * 0.5 + side * (W * 0.5 + 2.0)) / bs)
	# CharacterBody2D stops a small safe_margin above the collision face.
	# Sample just below the feet so a ledge is never mistaken for a wall.
	var floor_row := floori((global_position.y + H + 0.5) / bs)
	# Climbable step = solid one tile up, with two tiles of air above it for the body.
	if not Blocks.is_solid(_chunk_manager.get_block(ahead_col, floor_row - 1)):
		return
	if Blocks.is_solid(_chunk_manager.get_block(ahead_col, floor_row - 2)):
		return   # step is taller than one block — a real wall, don't climb
	if Blocks.is_solid(_chunk_manager.get_block(ahead_col, floor_row - 3)):
		return
	# Head room in our own column so we don't climb into a ceiling.
	var here_col := floori((global_position.x + W * 0.5) / bs)
	if Blocks.is_solid(_chunk_manager.get_block(here_col, floor_row - 3)):
		return
	# Lift the feet to sit EXACTLY on the step's top surface (top of row floor_row-1)
	# instead of a blind one-tile teleport. Clamped to (0, bs] so we never jump more than
	# a single block and never nudge downward — this kills the overshoot that flickered.
	var step_top := float(floor_row - 1) * bs
	var lift := clampf((global_position.y + H) - step_top, 0.0, bs)
	if lift <= 0.5:
		return   # already level with the step — nothing to climb (avoids a 0-lift toggle)
	# A body placed exactly at the upper corner can be classified as
	# grounded yet unable to move horizontally by the slide solver. Give
	# it one safe margin of clearance and put the toe on the checked tile.
	global_position.y = step_top - H - safe_margin
	global_position.x += float(side) * (safe_margin + 0.35)
	# Ease just the drawing up the step. Collision is resolved immediately.
	_step_lift = minf(lift * 0.48, 8.0)
	velocity.y = 0.0
	_step_cooldown = 0.075
	# The wall hit just zeroed horizontal speed; restore forward momentum so climbing
	# a staircase flows continuously instead of stuttering (re-accelerating) per step.
	velocity.x = float(side) * maxf(absf(velocity.x), WALK_SPEED * 0.6)


# ── Mining / placement ─────────────────────────────────────────────────────────

func _handle_mining(delta: float) -> void:
	if _chunk_manager == null:
		return

	# A non-pausing panel (inventory / chest / shop) is open → don't mine, place or
	# swing at the world behind it. The player polls Input directly, so the panel
	# consuming the click isn't enough to stop these; consult the modal-UI state.
	if Events.is_modal_open():
		_mine_target = Vector2i(-9999, -9999)
		_mine_timer  = 0.0
		_emit_mining(Vector2i.ZERO, -1.0)
		return

	# Holding a weapon? Left-click swings instead of mining.
	if Input.is_action_pressed("mine") and _is_weapon_selected():
		_try_attack()
		_mine_target = Vector2i(-9999, -9999)
		_emit_mining(Vector2i.ZERO, -1.0)
		if Input.is_action_just_pressed("place"):
			_do_place(_mouse_block())
		return

	if Input.is_action_pressed("mine"):
		var target := _mouse_block()
		if target != _mine_target:
			_mine_target = target
			_mine_timer  = 0.0
		var progressing := false
		if _in_reach(target, MINE_REACH):
			var bid := _chunk_manager.get_block(target.x, target.y)
			if Blocks.is_breakable(bid):
				var speed := _mining_speed_for(bid) * _mine_mult()
				if speed > 0.0:
					var aim_x := aim_position().x - global_position.x - W * 0.5
					if absf(aim_x) > 2.0:
						_facing = 1 if aim_x > 0.0 else -1
					_attack_t = SWING_DUR
					var time_per_block := float(Blocks.get_hardness(bid)) / (speed * 5.0)
					_mine_timer += delta
					_emit_mining(target, clampf(_mine_timer / time_per_block, 0.0, 1.0))
					progressing = true
					if _mine_timer >= time_per_block:
						_mine_timer = 0.0
						_do_mine(target, bid)
		if not progressing:
			_emit_mining(Vector2i.ZERO, -1.0)
	else:
		_mine_target = Vector2i(-9999, -9999)
		_mine_timer  = 0.0
		_emit_mining(Vector2i.ZERO, -1.0)

	if Input.is_action_just_pressed("place"):
		_do_place(_mouse_block())


func _emit_mining(target: Vector2i, frac: float) -> void:
	# Only emit on meaningful change to avoid spamming the bus every frame.
	if target == _emitted_target:
		if frac == _mine_emit:
			return
		if frac > 0.0 and frac < 1.0 and absf(frac - _mine_emit) < 0.02:
			return
	_emitted_target = target
	_mine_emit = frac
	Events.mining_progress.emit(target, frac)


## Effective mining speed of the tool the player is HOLDING, so the pickaxe and the
## axe actually feel distinct (dig with the pick, chop with the axe) instead of the
## game silently auto-picking your best owned tool. 0.0 = can't mine this block with
## what's in hand (wrong tier, or not holding a fit tool).
func _mining_speed_for(block_id: int) -> float:
	var required := Blocks.get_min_tier(block_id)
	var preferred := Blocks.get_tool(block_id)

	var held : Dictionary = Items.get_item(inventory.selected_item()) if inventory != null else {}
	var kind : String = held.get("tool_kind", "")
	if kind == "":
		# Not holding a tool: bare hands — only untiered blocks, and slowly.
		if required > 0:
			return 0.0
		return BARE_HAND_SPEED * (1.0 if preferred == "any" else 0.5)
	if int(held.get("pick_tier", 0)) < required:
		return 0.0                       # the held tool is too weak for this block
	var penalty := 1.0
	if preferred != "any" and kind != preferred:
		penalty = 0.4                    # wrong tool for the job: slow, but not punishing
	return float(held.get("mine_speed", 1.0)) * penalty


func _is_weapon_selected() -> bool:
	if inventory == null:
		return false
	return Items.get_item(inventory.selected_item()).get("type", "") == Items.TYPE_WEAPON


func _try_attack() -> void:
	if _attack_cd > 0.0:
		return
	var d := Items.get_item(inventory.selected_item())

	# --- ADDED: Combat & Classes wave --- ranged weapons need ammo; magic needs mana.
	# Validate resources BEFORE committing the attack/cooldown so a failed cast
	# doesn't eat the swing timer or play the animation.
	var is_magic: bool = d.get("magic", false)
	var ammo_id := ""
	if d.get("ranged", false) and not is_magic:
		ammo_id = _find_ammo(String(d.get("ammo_type", "")))
		if ammo_id == "":
			_no_resource_feedback("Sem munição!")
			_attack_cd = 0.25   # brief cooldown so we don't spam the toast every frame
			return
	if is_magic:
		var cost := int(d.get("mana_cost", 0))
		if mana < cost:
			_no_resource_feedback("Mana insuficiente!")
			_attack_cd = 0.25
			return

	_attack_cd = float(d.get("attack_speed", 0.4))
	_attack_t = SWING_DUR
	var aim_x := aim_position().x - global_position.x - W * 0.5
	if absf(aim_x) > 2.0:
		_facing = 1 if aim_x > 0.0 else -1
	Events.player_attack.emit()

	var base_dmg := int(d.get("damage", 10)) + _level_damage_bonus()
	# --- ADDED: Combat & Classes wave --- ammo bonus + class buff damage multipliers.
	var ammo_def := {}
	if ammo_id != "":
		ammo_def = Items.get_item(ammo_id)
		base_dmg += int(ammo_def.get("proj_bonus", 0))
	var dmg_mult := 1.0
	if buffs:
		if is_magic:
			dmg_mult *= buffs.magic_mult()
		elif d.get("ranged", false):
			dmg_mult *= buffs.ranged_mult()
	base_dmg = int(round(float(base_dmg) * dmg_mult))

	# Crit chance (base + accessory crit_bonus).
	var crit_chance := CRIT_CHANCE
	if equipment: crit_chance += equipment.crit_bonus()
	var crit := randf() < crit_chance
	var dmg := int(round(base_dmg * (CRIT_MULT if crit else 1.0)))

	if d.get("ranged", false):
		# Consume the resource now that the shot is firing.
		if is_magic:
			mana = maxi(0, mana - int(d.get("mana_cost", 0)))
			Events.mana_changed.emit(mana, effective_max_mana())
		elif ammo_id != "":
			inventory.remove_item(ammo_id, 1)
		_fire_projectile(d, dmg, crit, ammo_def)
		return

	var center := global_position + Vector2(W * 0.5 + _facing * 12.0, H * 0.4)
	var landed := false
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(center) <= ATTACK_REACH \
				and _has_clear_los(center, e.global_position):
			e.take_damage(dmg, global_position, crit)
			landed = true
	if landed:
		_hit_stop()
		if crit:   # --- ADDED: gamefeel ---
			Events.player_crit.emit(center)


## True if no solid block sits between `from` and `to` — so a melee swing can't connect
## with an enemy on the far side of a wall (samples the segment at half-tile steps).
func _has_clear_los(from: Vector2, to: Vector2) -> bool:
	if _chunk_manager == null:
		return true
	var bs := Blocks.BLOCK_SIZE
	var steps := maxi(1, int(ceil(from.distance_to(to) / (bs * 0.5))))
	for i in range(1, steps):
		var p := from.lerp(to, float(i) / float(steps))
		if Blocks.is_solid(_chunk_manager.get_block(floori(p.x / bs), floori(p.y / bs))):
			return false
	return true


func _fire_projectile(d: Dictionary, dmg: int, crit: bool, ammo_def: Dictionary = {}) -> void:
	var origin := global_position + Vector2(W * 0.5, H * 0.4)
	var dir := aim_position() - origin
	if dir.length() < 1.0:
		dir = Vector2(_facing, 0)
	dir = dir.normalized()
	_facing = signi(int(signf(dir.x))) if dir.x != 0.0 else _facing
	# --- ADDED: Combat & Classes wave --- ammo can boost speed and recolor the shot.
	var speed := float(d.get("proj_speed", 340.0)) + float(ammo_def.get("proj_speed", 0.0))
	var col: Color = d.get("proj_color", Color(1.0, 0.9, 0.4))
	if ammo_def.has("proj_color"):
		col = ammo_def["proj_color"]
	var proj := Projectile.new()
	proj.setup(origin, dir * speed, dmg, _chunk_manager, col, false)
	proj.crit = crit
	get_parent().add_child(proj)
	AudioManager.play_sfx("projectile")   # --- ADDED: UX polish wave (audio hook) ---
	if crit:   # --- ADDED: gamefeel ---
		Events.player_crit.emit(origin)


# --- ADDED: Combat & Classes wave ───────────────────────────────────────────
## Returns the inventory item id of the first matching ammo (by ammo_kind),
## or "" if none. Picks the worst-stacked match first isn't important here; we
## just grab any matching ammo so the player burns through what they have.
func _find_ammo(kind: String) -> String:
	if inventory == null or kind == "":
		return ""
	for s in inventory.slots:
		if s["id"] == "":
			continue
		var def := Items.get_item(s["id"])
		if def.get("type", "") == Items.TYPE_AMMO and String(def.get("ammo_kind", "")) == kind:
			return s["id"]
	return ""


## Lightweight feedback when a ranged/magic attack can't fire (no ammo / no mana).
## Reuses the toast bus + a UI sound; throttled by the brief cooldown in caller.
func _no_resource_feedback(msg: String) -> void:
	Events.toast.emit(msg, Color("#ffaa44"))


## Brief freeze-frame on landing a hit — cheap, high-impact combat juice.
## Uses an ignore_time_scale timer so the restore fires in real time.
func _hit_stop(_scale: float = 0.05, dur: float = 0.06) -> void:
	# Route through the single debounced owner (World._on_hit_stop, via Events.hit_stop)
	# instead of writing Engine.time_scale directly here. The enemy already emits a
	# crit/kill-aware hit_stop on taking the hit, so a second direct write here could
	# stomp that freeze's real-time restore — debouncing in one place fixes it.
	Events.hit_stop.emit(dur)


## Safety net: never leave global time scaled down if the player leaves the tree
## (scene change / death) mid-hit-stop.
func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _do_mine(target: Vector2i, block_id: int) -> void:
	_chunk_manager.set_block(target.x, target.y, Blocks.AIR)
	Progression.record_block_mined()
	var pos := Vector2(
		target.x * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5,
		target.y * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5)
	# --- ADDED: World & Exploration wave --- pots roll a loot table instead of dropping themselves
	if block_id == Blocks.POT:
		if _drop_manager != null:
			for entry in _roll_pot_loot(target.y):
				_drop_manager.spawn(entry[0], entry[1], pos)
		return
	# --- ADDED: Terraria-style trees --- chopping a trunk fells the whole tree above the
	# cut at once (the rest of the connected trunk+canopy collapses + drops its total wood),
	# instead of mining the tree tile-by-tile and leaving the canopy floating.
	if block_id == Blocks.TREE_TRUNK:
		_fell_tree(target, pos)
		return
	var drop := Blocks.get_drop(block_id)
	if drop != "" and _drop_manager != null:
		_drop_manager.spawn(drop, 1, pos)
		# Float the item's name — but only when it CHANGES, so digging a stone column
		# stays quiet and hitting an ore visibly announces the find ("always new").
		if drop != _last_mine_drop:
			_last_mine_drop = drop
			Events.floating_text.emit(pos, Items.item_name(drop), Items.rarity_color(drop))


# --- ADDED: Terraria-style trees ─────────────────────────────────────────────
## Fells the tree whose trunk was just cut at `origin` (already broken to AIR by the
## caller) and drops its total wood at once. Removes (1) the rest of THIS tree's trunk —
## the vertical run of TREE_TRUNK above the cut, unambiguously one tree — and (2) the
## canopy LEAVES connected to that trunk, bounded near it. The leaf flood never traverses
## a TREE_TRUNK, so in a dense forest where canopies touch it can't cascade into the
## neighbouring trees' trunks. Everything below the cut stays as a stump (Terraria-style).
const _FELL_REACH := 5   # canopy half-width to clear around the trunk column
func _fell_tree(origin: Vector2i, pos: Vector2) -> void:
	const NB := [
		Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1),
		Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]
	var trunk_count := 1   # the origin trunk tile the caller already broke
	# 1) Walk THIS tree's trunk straight up and remove it (these seed the canopy flood).
	var seeds: Array[Vector2i] = [origin]
	var ty := origin.y - 1
	while _chunk_manager.get_block(origin.x, ty) == Blocks.TREE_TRUNK:
		_chunk_manager.set_block_silent(origin.x, ty, Blocks.AIR)
		trunk_count += 1
		seeds.append(Vector2i(origin.x, ty))
		ty -= 1
	# 1b) If we cut at the base, sweep the flared ROOT stubs flanking it. A root is a lone
	#     trunk tile with no trunk above it; a neighbour's trunk HAS trunk above, so it stays.
	for rdx: int in [-1, 1]:
		var rp := Vector2i(origin.x + rdx, origin.y)
		if _chunk_manager.get_block(rp.x, rp.y) == Blocks.TREE_TRUNK \
				and _chunk_manager.get_block(rp.x, rp.y - 1) != Blocks.TREE_TRUNK:
			_chunk_manager.set_block_silent(rp.x, rp.y, Blocks.AIR)
			trunk_count += 1
	# 2) Flood the connected canopy LEAVES only (never step onto a neighbour's trunk).
	var seen := {}
	var stack: Array[Vector2i] = []
	for s: Vector2i in seeds:
		for d: Vector2i in NB:
			stack.append(s + d)
	var guard := 0
	while not stack.is_empty() and guard < 600:
		guard += 1
		var c: Vector2i = stack.pop_back()
		if seen.has(c) or c.y > origin.y or absi(c.x - origin.x) > _FELL_REACH:
			continue
		var b: int = _chunk_manager.get_block(c.x, c.y)
		if b != Blocks.LEAVES and b != Blocks.CORRUPT_LEAVES:
			continue                       # leaves only — leave neighbour trunks standing
		seen[c] = true
		_chunk_manager.set_block_silent(c.x, c.y, Blocks.AIR)
		for d: Vector2i in NB:
			if not seen.has(c + d):
				stack.append(c + d)
	if _drop_manager != null:
		_drop_manager.spawn("wood", trunk_count, pos)
		if randf() < 0.7:                  # a felled tree usually yields an acorn to replant
			_drop_manager.spawn("acorn", 1, pos)
	_last_mine_drop = "wood"
	Events.floating_text.emit(pos, Items.item_name("wood"), Items.rarity_color("wood"))


# --- ADDED: World & Exploration wave ────────────────────────────────────────
## Rolls a small Terraria-style pot loot table. Returns Array of [item_id, count].
## Deeper pots have a slightly better chance at the rarer rolls.
func _roll_pot_loot(by: int) -> Array:
	var depth := 0
	if _chunk_manager != null and _chunk_manager._generator != null:
		depth = by - _chunk_manager._generator.get_surface_row(
			int(global_position.x / Blocks.BLOCK_SIZE))
	var deep := clampf(float(depth) / 200.0, 0.0, 1.0)   # 0 near surface → 1 deep
	var out := []
	# Coins are the common base reward, scaling slightly with depth.
	out.append(["coin", randi_range(2, 8) + int(deep * 12.0)])
	var r := randf()
	if r < 0.34:
		out.append(["torch", randi_range(1, 4)])
	elif r < 0.58:
		out.append(["health_potion", 1])
	elif r < 0.74:
		out.append(["copper_ore", randi_range(2, 5)])
	elif r < 0.84 and deep > 0.25:
		out.append(["iron_ore", randi_range(2, 5)])
	elif r < 0.90 and deep > 0.4:
		out.append(["silver_ore", randi_range(2, 4)])
	elif r < 0.94:
		var potions := ["potion_speed", "potion_defense", "potion_mining", "potion_regen"]
		out.append([potions[randi() % potions.size()], 1])
	# Rare bonus roll, more likely the deeper you are.
	if randf() < 0.08 + deep * 0.12:
		out.append(["crystal_fragment", randi_range(1, 2)])
	return out


func _do_place(target: Vector2i) -> void:
	if _chunk_manager == null or inventory == null:
		return
	if not _in_reach(target, PLACE_REACH):
		return
	# Allow building on a cell that's empty OR holds replaceable décor (tall grass /
	# flowers): set_block overwrites it, so the foliage is simply replaced. This fixes
	# being unable to place blocks on grassy surface tiles.
	var here: int = _chunk_manager.get_block(target.x, target.y)
	if here != Blocks.AIR and not Blocks.is_replaceable(here):
		return

	var item_id := inventory.selected_item()
	if item_id == "" or not Items.is_block(item_id):
		return

	var bid := Items.block_id_of(item_id)
	if bid < 0:
		return
	# Don't place a SOLID block into any cell the player's body currently overlaps — it
	# would trap them inside the block or shove them sideways. (The old check only covered
	# the head cell, so placing at the FEET cell trapped you.) Non-solid décor (torch,
	# sapling, rail…) may overlap the player harmlessly; you can still pillar-jump by
	# placing under your feet WHILE airborne, since you no longer overlap that cell.
	if Blocks.is_solid(bid):
		var bs := Blocks.BLOCK_SIZE
		var px0 := floori(global_position.x / bs)
		var px1 := floori((global_position.x + W - 1) / bs)
		var py0 := floori(global_position.y / bs)
		var py1 := floori((global_position.y + H - 1) / bs)
		if target.x >= px0 and target.x <= px1 and target.y >= py0 and target.y <= py1:
			return
	# A sapling only takes root on a grass-type top (like planting an acorn in Terraria).
	if bid == Blocks.SAPLING:
		var below := _chunk_manager.get_block(target.x, target.y + 1)
		if below != Blocks.GRASS and below != Blocks.JUNGLE_GRASS \
				and below != Blocks.CORRUPT_GRASS and below != Blocks.SNOW:
			return
	_chunk_manager.set_block(target.x, target.y, bid)
	inventory.consume_slot(inventory.selected)


# ── Helpers ─────────────────────────────────────────────────────────────────

var replay_pointer := Vector2.INF

func aim_position() -> Vector2:
	if OS.has_feature("editor") and replay_pointer.is_finite():
		return get_canvas_transform().affine_inverse()*replay_pointer
	return get_global_mouse_position()


func _mouse_block() -> Vector2i:
	var p := aim_position()
	return Vector2i(floori(p.x / Blocks.BLOCK_SIZE), floori(p.y / Blocks.BLOCK_SIZE))


func _player_block() -> Vector2i:
	return Vector2i(floori(global_position.x / Blocks.BLOCK_SIZE),
					floori(global_position.y / Blocks.BLOCK_SIZE))


func _in_reach(target: Vector2i, reach: int) -> bool:
	var pb := _player_block()
	return absi(target.x - pb.x) + absi(target.y - pb.y) <= reach


func _update_depth() -> void:
	var block_row := int(global_position.y / Blocks.BLOCK_SIZE)
	Progression.update_depth(block_row)
	Events.player_depth_changed.emit(block_row)


# ── Health ────────────────────────────────────────────────────────────────────

func take_damage(amount: int) -> void:
	if is_dead or _invuln > 0.0:
		return
	_invuln = INVULN_TIME
	# --- ADDED: difficulty --- scale incoming damage by the difficulty setting (Tranquilo
	# 0.6× / Normal 1.0× / Difícil 1.6×). Applied ONCE here on the direct-hit path, before
	# defence — not in take_damage_raw, so hazard DoT isn't double-scaled.
	var incoming := amount
	if Settings.has_method("dmg_taken_mult"):
		incoming = int(round(float(amount) * Settings.dmg_taken_mult()))
	var final := maxi(1, incoming - int(get_defense() * 0.5))
	hp = max(0, hp - final)
	Events.camera_shake.emit(3.5)
	Events.damage_number.emit(global_position + Vector2(W * 0.5, -2.0), final, Color("#ff5a5a"))
	Events.player_hp_changed.emit(hp, effective_max_hp())
	if hp <= 0:
		_die()


## Damage that ignores defence and invulnerability (DoT like burn).
func take_damage_raw(amount: int) -> void:
	if is_dead or amount <= 0:
		return
	hp = max(0, hp - amount)
	# Show the tick so hazard DoT (lava/drown/suffocate) reads as damage instead of
	# HP silently melting. These tick on intervals (~0.45–1s), so it isn't spammy;
	# orange distinguishes it from the red of a direct hit.
	Events.damage_number.emit(global_position + Vector2(W * 0.5, -2.0), amount, Color("#ff9a3a"))
	Events.player_hp_changed.emit(hp, effective_max_hp())
	if hp <= 0:
		_die()


func heal(amount: int) -> void:
	hp = min(effective_max_hp(), hp + amount)
	Events.player_hp_changed.emit(hp, effective_max_hp())


## Grants an item, dropping any overflow at the player's feet so a full pack never
## silently eats a reward/gift/purchase. Use this for "free" grants (quest rewards,
## NPC gifts) instead of inventory.add_item, whose overflow would otherwise vanish.
func give_item(id: String, count: int) -> void:
	if inventory == null or id == "" or count <= 0:
		return
	var leftover := inventory.add_item(id, count)
	if leftover > 0 and _drop_manager != null:
		_drop_manager.spawn(id, leftover, global_position + Vector2(W * 0.5, H * 0.5))


func respawn(spawn_pos: Vector2) -> void:
	hp       = effective_max_hp()
	is_dead  = false
	velocity = Vector2.ZERO
	if buffs: buffs.clear_all()
	# Clear hazard/combat timers and refill breath so respawning at a SAFE spot
	# doesn't carry over drowning/burning damage, an empty air bar, or a buffered
	# jump/knockback from the moment of death.
	oxygen       = MAX_OXYGEN
	_drown_t     = 0.0
	_lava_t      = 0.0
	_suffocate_t = 0.0
	_invuln      = 0.0
	_knockback_t = 0.0
	_jump_buffer = 0.0
	_coyote_timer = 0.0
	_dash_t = 0.0
	_dash_cd = 0.0
	_dash_buffer = 0.0
	_step_cooldown = 0.0
	_step_lift = 0.0
	_land_t = 0.0
	_brake_t = 0.0
	_attack_t = 0.0
	_attack_cd = 0.0
	_swing_phase = 0.0
	_splash_t = 0.0
	_echoes.clear()
	_swimming = false
	_climbing = false
	_was_on_floor = true
	global_position = spawn_pos
	Events.player_hp_changed.emit(hp, effective_max_hp())
	Events.oxygen_changed.emit(oxygen, MAX_OXYGEN)


func _die() -> void:
	is_dead = true
	Progression.record_death()
	Events.player_died.emit()


# ── Procedural drawing ────────────────────────────────────────────────────────

func _draw() -> void:
	if _use_sprite:
		_draw_motion()
		_draw_hp_bar()
		return

	# Invulnerability blink
	if _invuln > 0.0 and int(_invuln * 15.0) % 2 == 0:
		return

	var skin   := Appearance.head()   if not is_dead else Color("#9a9a9a")
	var shirt  := Appearance.body()   if not is_dead else Color("#777777")
	var accent := Appearance.accent() if not is_dead else Color("#555555")
	var pants  := shirt.darkened(0.32)

	var cx := W * 0.5
	var f := float(_facing)
	# Walk / idle motion
	var phase := _anim_t * 11.0
	var swing := sin(phase) * _walk * 2.2
	var bob   := sin(_anim_t * 3.0) * (1.0 - _walk) * 0.5
	var oy := bob   # whole-body vertical bob

	# ── Legs (swing opposite each other) ─────────────────────────────────────
	Art.limb(self, Vector2(cx - 2.0, 17 + oy), Vector2(cx - 2.0 + swing, 24), 3.0, pants)
	Art.limb(self, Vector2(cx + 2.0, 17 + oy), Vector2(cx + 2.0 - swing, 24), 3.0, pants)
	Art.ellipse(self, Vector2(cx - 2.0 + swing, 24), 2.0, 1.2, Color(0.15, 0.15, 0.18))  # foot
	Art.ellipse(self, Vector2(cx + 2.0 - swing, 24), 2.0, 1.2, Color(0.15, 0.15, 0.18))

	# ── Back arm (behind torso) ──────────────────────────────────────────────
	Art.limb(self, Vector2(cx - 3.6, 11.5 + oy), Vector2(cx - 4.0, 16 - swing + oy), 2.2, skin)

	# ── Torso ────────────────────────────────────────────────────────────────
	Art.ellipse(self, Vector2(cx, 14 + oy), 4.4, 4.8, shirt)
	Art.ellipse(self, Vector2(cx, 11.5 + oy), 4.2, 2.2, shirt.lightened(0.15))   # chest sheen
	Art.ellipse(self, Vector2(cx, 16.5 + oy), 4.2, 1.4, accent)                  # belt

	# ── Head ─────────────────────────────────────────────────────────────────
	var hy := 6.0 + oy
	Art.ellipse(self, Vector2(cx, hy), 5.0, 4.8, skin)
	Art.ellipse(self, Vector2(cx, hy - 2.4), 5.0, 2.6, accent)                   # hair/cap
	Art.ellipse(self, Vector2(cx + f * 4.4, hy - 0.5), 1.2, 1.6, skin)           # ear
	# Big cute eyes
	var look := Vector2(f, 0.2)
	Art.eye(self, Vector2(cx + f * 1.2 - 1.4, hy + 0.3), 1.5, look)
	Art.eye(self, Vector2(cx + f * 1.2 + 1.6, hy + 0.3), 1.5, look)

	# ── Front arm + held tool ────────────────────────────────────────────────
	var hand := Vector2(cx + f * 3.8, 16 + swing + oy)
	Art.limb(self, Vector2(cx + f * 3.6, 11.5 + oy), hand, 2.2, skin)
	if not is_dead and inventory:
		_draw_held_tool(hand, f)

	_draw_hp_bar()


func _draw_hp_bar() -> void:
	var max_hp := effective_max_hp()
	if hp < max_hp:
		var ratio := float(hp) / float(max_hp)
		var y := _sprite.position.y - SPRITE_H * 0.5 - 5 if _use_sprite else -8.0
		draw_rect(Rect2(-3, y-1, W+6, 4), Color("#15182a"))
		draw_rect(Rect2(-2, y, W+4, 2), Color("#673142"))
		draw_rect(Rect2(-2, y, ceilf(float(W+4)*ratio), 2), Color("#76ecc2") if ratio > 0.25 else Color("#ff7859"))


func _draw_held_tool(hand: Vector2, f: float) -> void:
	var d := Items.get_item(inventory.selected_item())
	var kind: String = d.get("tool_kind", "")
	var is_weapon: bool = d.get("type", "") == Items.TYPE_WEAPON
	if kind == "" and not is_weapon:
		return
	var col: Color = d.get("color", Color("#cccccc"))
	var tip := hand + Vector2(f * 8.0, -7.0)
	Art.limb(self, hand, tip, 1.6, Color("#5a3a1a"))   # handle
	if is_weapon:
		var bt := hand + Vector2(f * 11.0, -12.0)
		Art.limb(self, hand + Vector2(f * 3.0, -3.0), bt, 2.0, col)  # blade
	elif kind == "axe":
		Art.ellipse(self, tip, 2.6, 3.0, col)            # axe head
	else:
		Art.ellipse(self, tip, 3.0, 1.6, col)            # pick head

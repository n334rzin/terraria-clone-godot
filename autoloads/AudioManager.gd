## AudioManager.gd — Autoload singleton
## Fully procedural audio (no external assets):
##   • a rich bank of short SFX synthesised at startup (material-varied where useful),
##   • four looping, seamless music themes — surface day, surface night, underground
##     cave and a tense boss theme — with smooth crossfading between states, and
##   • an adaptive music state-machine driven entirely by existing Events signals
##     plus the global Progression clock (day/night) and player depth (surface/cave).
##
## Bus routing (buses are created by Settings.gd, which loads first):
##   Master → Music   (all looping themes, with low-HP heartbeat ducking)
##   Master → SFX     (every one-shot effect, played from a round-robin pool)
## Volume is owned by Settings.gd (master/music/sfx); this script never overrides it.
extends Node

const SR  := 22050   # SFX sample rate
const MSR := 16000   # music sample rate (lower → cheaper to synthesise)

# Depth (absolute block row) at/below which we switch to the underground theme.
# Must sit BELOW the surface band (surface row ≈ 80 ± 20) or the surface itself would
# play cave music; ~110 means you descend ~10-30 blocks underground before it kicks in.
const CAVE_DEPTH_ROWS := 110
# Share the SINGLE day-length clock with the visuals (Lighting) so the day/night
# MUSIC matches what's on screen — a local value here drifted the soundtrack out of
# sync with the visible sky (night theme while it was visually daytime).
const DAY_DURATION := Lighting.DAY_DURATION
const NIGHT_THRESHOLD := 0.30

var _sfx_players : Array[AudioStreamPlayer] = []
var _next := 0

# Two music players for clean crossfades (one fades out while the other fades in).
var _music_a : AudioStreamPlayer
var _music_b : AudioStreamPlayer
var _music_active : AudioStreamPlayer        # currently audible player
var _music_idle   : AudioStreamPlayer        # the other one
const MUSIC_DB := -16.0                       # nominal music level when fully faded in
const FADE_TIME := 1.6                         # crossfade duration (seconds)
var _fade_t := -1.0                            # >=0 while a crossfade is running
var _fade_from_db := MUSIC_DB
var _fade_to_db := MUSIC_DB

var _sfx    : Dictionary = {}   # name → AudioStreamWAV (or Array[AudioStreamWAV] for variants)
var _tracks : Dictionary = {}   # name → AudioStreamWAV (looping)
var _cur_track : String = ""
var _last_hp   : int = -1

# Music state inputs (combined into one resolved track in _resolve_music()).
var _boss_active := false
var _in_combat := false
var _underground := false
var _in_game := false

# --- ADDED: atmosphere wave --- a cave echo (reverb whose wetness rises underground) and
# a surface wind layer (a synth wind loop that swells on the open surface, mute in caves).
var _reverb : AudioEffectReverb
var _cave_wet : float = 0.0
var _wind_player : AudioStreamPlayer
var _wind_vol : float = 0.0

# --- ADDED: Fila 3 extras --- a held-breath silence before boss music (tension), a rain
# bed that switches to a muffled on-roof patter when sheltered, and material footsteps.
var _silence_t : float = 0.0           # >0 = force music silence (set on boss spawn)
var _raining   : bool  = false
var _sheltered : bool  = false         # player under a roof (rain muffles)
var _rain_player : AudioStreamPlayer
var _rain_vol  : float = 0.0
var _rain_open : AudioStreamWAV        # crisp open-sky rain
var _rain_roof : AudioStreamWAV        # muffled rain-on-roof patter
var _rain_is_roof : bool = false       # which variant is currently loaded

# Low-HP warning heartbeat (a soft pulsing sting while critically wounded).
var _low_hp := false
var _low_hp_t := 0.0
const LOW_HP_FRAC := 0.30        # ≤30% max HP triggers the warning
const LOW_HP_PERIOD := 1.1       # seconds between heartbeats


func _ready() -> void:
	# Pool so overlapping SFX don't cut each other off.
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.volume_db = -7.0
		p.bus = "SFX"
		add_child(p)
		_sfx_players.append(p)

	_music_a = _make_music_player()
	_music_b = _make_music_player()
	_music_active = _music_a
	_music_idle = _music_b

	_build_sfx()
	_build_music()
	_connect_events()

	# --- ADDED: atmosphere --- cave echo: a reverb on the SFX bus whose wetness is driven
	# up while underground (mining/footstep/combat sounds gain a cavernous tail).
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0:
		_reverb = AudioEffectReverb.new()
		_reverb.room_size = 0.85
		_reverb.damping   = 0.55
		_reverb.spread    = 1.0
		_reverb.wet       = 0.0
		_reverb.dry       = 1.0
		AudioServer.add_bus_effect(sfx_idx, _reverb)

	# --- ADDED: atmosphere --- surface wind: a synth wind loop on the Music bus that
	# swells on the open surface and fades to silence underground.
	_wind_player = AudioStreamPlayer.new()
	_wind_player.stream = _build_wind()
	_wind_player.bus = "Music"
	_wind_player.volume_db = -80.0
	add_child(_wind_player)
	_wind_player.play()

	# --- ADDED: Fila 3 extras --- rain bed (open + muffled on-roof variants), driven by
	# the weather + shelter state in _update_atmosphere.
	_rain_open = _build_rain(false)
	_rain_roof = _build_rain(true)
	_rain_player = AudioStreamPlayer.new()
	_rain_player.bus = "Music"
	_rain_player.volume_db = -80.0
	add_child(_rain_player)

	set_process(true)


func _make_music_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = -80.0          # silent until faded in
	p.bus = "Music"
	add_child(p)
	return p


func _process(dt: float) -> void:
	_update_fade(dt)
	_update_music_state()
	_update_low_hp(dt)
	_update_atmosphere(dt)


## Eases the cave-reverb wetness (up underground) and the surface-wind volume (up on the
## open surface) toward their targets each frame.
func _update_atmosphere(dt: float) -> void:
	if _reverb:
		_cave_wet = move_toward(_cave_wet, 0.5 if (_in_game and _underground) else 0.0, dt * 0.6)
		_reverb.wet = _cave_wet
		_reverb.dry = 1.0 - _cave_wet * 0.4
	if _wind_player:
		_wind_vol = move_toward(_wind_vol, 1.0 if (_in_game and not _underground) else 0.0, dt * 0.5)
		_wind_player.volume_db = lerpf(-80.0, -25.0, _wind_vol)
	# Tension silence countdown (set on a boss spawn → music holds its breath, then swells).
	_silence_t = maxf(0.0, _silence_t - dt)
	# Rain bed: audible while raining on the surface; swaps to a muffled on-roof patter
	# when sheltered, fades out when it stops or you head underground.
	if _rain_player:
		var rain_on := _in_game and _raining and not _underground
		if rain_on and (not _rain_player.playing or _sheltered != _rain_is_roof):
			_rain_is_roof = _sheltered
			_rain_player.stream = _rain_roof if _sheltered else _rain_open
			_rain_player.play()
		_rain_vol = move_toward(_rain_vol, 1.0 if rain_on else 0.0, dt * 0.8)
		_rain_player.volume_db = lerpf(-80.0, (-27.0 if _rain_is_roof else -20.0), _rain_vol)
		if not rain_on and _rain_vol <= 0.01 and _rain_player.playing:
			_rain_player.stop()


# ── Event wiring ──────────────────────────────────────────────────────────────

func _connect_events() -> void:
	# World — vary the mining/break/place sound by the block material.
	Events.block_broken.connect(_on_block_broken)
	Events.block_placed.connect(_on_block_placed)
	Events.loot_chest.connect(func(_p): _play("chest"))

	# Combat / juice
	Events.hit_fx.connect(func(_p, _c): _play("hit"))
	Events.player_crit.connect(func(_p): _play("crit"))
	Events.player_attack.connect(func(): _play("swing"))
	Events.enemy_killed.connect(_on_enemy_killed)
	# Adaptive music: tense up while hostiles are near (EnemyManager reports it).
	Events.combat_state_changed.connect(func(active: bool): _in_combat = active)

	# Pickups & progression
	Events.item_pickup.connect(func(): _play("pickup"))
	Events.level_up.connect(func(_l): _play("level"))

	# Movement
	Events.player_jumped.connect(func(): _play("jump"))
	Events.player_landed.connect(func(_p): _play("land"))
	Events.player_dashed.connect(func(_p): _play("dash"))

	# Health
	Events.player_hp_changed.connect(_on_hp)
	Events.player_died.connect(func(): _play("death"); _low_hp = false; _stop_music())

	# Bosses — a deep roar + a held-breath SILENCE before the boss theme swells in (tension).
	Events.boss_spawned.connect(func(_n, _h):
		_play("boss"); _play("roar"); _boss_active = true; _silence_t = 2.2)
	Events.boss_defeated.connect(func(_b): _play("win"); _boss_active = false)
	# --- ADDED: Fila 3 extras --- material footsteps, rain weather + roof shelter.
	Events.player_footstep.connect(func(id: int): _play(_step_sound_for(id)))
	Events.weather_changed.connect(func(r: bool): _raining = r)
	Events.player_sheltered_changed.connect(func(s: bool): _sheltered = s)
	# Hardmode awakening — the big turn deserves the dramatic boss sting, not just the
	# generic toast ding it shared before.
	if Events.has_signal("hardmode_started"):
		Events.hardmode_started.connect(func(): _play("boss"))

	# UI feedback — toasts double as a generic "ding" cue.
	Events.toast.connect(func(_t, _c): _play("ui"))

	# Game flow
	Events.game_started.connect(func(_s):
		_last_hp = -1; _low_hp = false; _boss_active = false
		_in_combat = false; _underground = false; _in_game = true)
	Events.game_paused.connect(func(): _play("ui"))
	Events.game_resumed.connect(func(): _play("ui"))
	Events.game_won.connect(func(): _play("win"); _in_game = false; _stop_music())
	Events.game_over.connect(func(): _in_game = false; _stop_music())
	Events.quit_to_menu.connect(func(): _in_game = false; _boss_active = false; _stop_music())

	# Depth → surface vs underground music.
	Events.player_depth_changed.connect(func(row: int): _underground = row >= CAVE_DEPTH_ROWS)


func _on_block_broken(_pos: Vector2i, block_id: int) -> void:
	_play(_mine_sound_for(block_id))

func _on_block_placed(_pos: Vector2i, _block_id: int) -> void:
	_play("place")

func _on_enemy_killed(_kind: String) -> void:
	_play("enemy_die")


## Pick a soft material-flavoured FOOTSTEP tap from the block underfoot.
func _step_sound_for(block_id: int) -> String:
	match block_id:
		Blocks.WOOD, Blocks.TREE_TRUNK, Blocks.PLANK, Blocks.WORKBENCH, Blocks.CHEST, Blocks.DOOR_CLOSED:
			return "step_wood"
		Blocks.STONE, Blocks.DEEPSTONE, Blocks.OBSIDIAN, Blocks.COPPER_ORE, Blocks.IRON_ORE, \
		Blocks.GOLD_ORE, Blocks.SILVER_ORE, Blocks.COAL, Blocks.HELLSTONE, Blocks.METAL_HULL, Blocks.FURNACE:
			return "step_hard"
		_:
			# dirt/grass/sand/snow/ash + everything soft.
			return "step_soft"


## Pick a material-flavoured mining sound from the broken block's id.
func _mine_sound_for(block_id: int) -> String:
	match block_id:
		Blocks.WOOD, Blocks.TREE_TRUNK, Blocks.PLANK, Blocks.LEAVES, Blocks.WORKBENCH, Blocks.CHEST:
			return "mine_wood"
		Blocks.SAND, Blocks.ASH:
			return "mine_sand"
		Blocks.DIRT, Blocks.GRASS:
			return "mine_dirt"
		Blocks.COPPER_ORE, Blocks.IRON_ORE, Blocks.GOLD_ORE, Blocks.SILVER_ORE, \
		Blocks.COAL, Blocks.HELLSTONE, Blocks.FURNACE, Blocks.ANVIL:
			return "mine_metal"
		Blocks.LIFE_CRYSTAL:
			return "mine_crystal"
		_:
			# stone, deepstone, obsidian, bedrock, pots, misc.
			return "mine_stone"


func _on_hp(current: int, maximum: int) -> void:
	# Hurt sting only when HP actually dropped (not on heal / level-up).
	if _last_hp >= 0 and current < _last_hp and current > 0:
		_play("hurt")
	_last_hp = current
	# Arm/disarm the critical-health heartbeat.
	var crit := current > 0 and maximum > 0 and float(current) / float(maximum) <= LOW_HP_FRAC
	if crit and not _low_hp:
		_low_hp_t = 0.0      # beat immediately on entering the danger zone
	_low_hp = crit


func _update_low_hp(dt: float) -> void:
	if not _low_hp:
		return
	_low_hp_t -= dt
	if _low_hp_t <= 0.0:
		_low_hp_t = LOW_HP_PERIOD
		_play("lowhp")


# ── SFX playback ──────────────────────────────────────────────────────────────

## Plays a one-shot. If the entry is an Array, a random variant is chosen
## (used for mining so repeated digs don't sound mechanical).
func _play(name: String) -> void:
	if not _sfx.has(name):
		return
	var entry: Variant = _sfx[name]
	var stream: AudioStreamWAV
	if entry is Array:
		var arr: Array = entry
		stream = arr[randi() % arr.size()]
	else:
		stream = entry
	var p := _sfx_players[_next]
	_next = (_next + 1) % _sfx_players.size()
	# A touch of pitch variation keeps repeated effects lively.
	p.pitch_scale = randf_range(0.96, 1.04)
	p.stream = stream
	p.play()


## Public helper — lets gameplay code request a named SFX without knowing internals.
## (Suggested hook point: AudioManager.play_sfx("projectile") on weapon fire, etc.)
func play_sfx(name: String) -> void:
	_play(name)


# ── Music state machine ───────────────────────────────────────────────────────

func _is_night() -> bool:
	var t := fmod(Progression.play_time / DAY_DURATION, 1.0)
	return (0.5 - 0.5 * cos(t * TAU)) < NIGHT_THRESHOLD


## Resolve the four inputs (in-game, boss, depth, day/night) into one track name.
func _resolve_music() -> String:
	if not _in_game:
		return ""
	# Tension: a held-breath silence (set on a boss spawn) overrides everything, so the
	# music drops out for a beat before the boss theme swells back in.
	if _silence_t > 0.0:
		return ""
	if _boss_active:
		return "boss"
	if _in_combat:
		return "combat"
	if _underground:
		return "cave"
	return "night" if _is_night() else "day"


func _update_music_state() -> void:
	var want := _resolve_music()
	if want != _cur_track:
		_set_track(want)


## Public helper so gameplay/menu code can force a music state if ever needed.
## (Suggested hook point: AudioManager.play_music("day"|"night"|"cave"|"boss"|"").)
func play_music(state: String) -> void:
	_set_track(state)


func _set_track(name: String) -> void:
	if name == _cur_track:
		return
	_cur_track = name

	if name == "" or not _tracks.has(name):
		# Fade the current track out to silence.
		_fade_from_db = _music_active.volume_db
		_fade_to_db = -80.0
		_fade_t = 0.0
		return

	# Swap players: idle becomes the new active and fades up; old active fades out.
	var incoming := _music_idle
	incoming.stream = _tracks[name]
	incoming.volume_db = -80.0
	incoming.play()

	_music_idle = _music_active
	_music_active = incoming

	_fade_from_db = -80.0
	_fade_to_db = MUSIC_DB
	_fade_t = 0.0


func _stop_music() -> void:
	_cur_track = ""
	_fade_from_db = _music_active.volume_db
	_fade_to_db = -80.0
	_fade_t = 0.0


func _update_fade(dt: float) -> void:
	if _fade_t < 0.0:
		return
	_fade_t += dt
	var k := clampf(_fade_t / FADE_TIME, 0.0, 1.0)
	# Active player ramps toward its target; idle player ramps toward silence.
	_music_active.volume_db = lerpf(_fade_from_db, _fade_to_db, k)
	_music_idle.volume_db = lerpf(_music_idle.volume_db, -80.0, minf(1.0, dt * 4.0))
	if k >= 1.0:
		_fade_t = -1.0
		if _fade_to_db <= -79.0:
			_music_active.stop()
		if _music_idle.playing:
			_music_idle.stop()


# ── SFX synthesis ─────────────────────────────────────────────────────────────

func _build_sfx() -> void:
	# Material-varied mining (each is an array of subtle variants → less repetitive).
	_sfx["mine_dirt"]    = _variants(3, func(): return _tone(150, 150, 0.07, 0.50, 0.55, 20.0, "sine"))
	_sfx["mine_stone"]   = _variants(3, func(): return _tone(180, 120, 0.08, 0.55, 0.45, 18.0, "sine"))
	_sfx["mine_wood"]    = _variants(3, func(): return _tone(260, 180, 0.07, 0.45, 0.30, 22.0, "tri"))
	_sfx["mine_metal"]   = _variants(3, func(): return _metal_clink())
	_sfx["mine_sand"]    = _variants(3, func(): return _tone(120, 90, 0.09, 0.45, 0.80, 16.0, "sine"))
	_sfx["mine_crystal"] = _arp([880, 1320], 0.05, 0.42, "tri")
	# Back-compat alias for any code still calling the generic "mine".
	_sfx["mine"]   = _sfx["mine_stone"]

	_sfx["place"]  = _tone(220, 130, 0.09, 0.50, 0.25, 20.0, "sine")
	_sfx["hit"]    = _tone(320, 180, 0.10, 0.55, 0.6, 16.0, "sine")
	_sfx["crit"]   = _arp([1320, 1980], 0.05, 0.42, "tri")
	_sfx["pickup"] = _tone(740, 1180, 0.10, 0.40, 0.0, 12.0, "sine")
	# Coin: bright metallic two-note "ka-ching".
	_sfx["coin"]   = _arp([1568, 2093], 0.045, 0.40, "tri")
	_sfx["chest"]  = _arp([523, 784, 1047], 0.07, 0.42, "sine")
	_sfx["level"]  = _arp([523, 659, 784, 1047], 0.07, 0.45, "tri")
	# Soft, quiet sine blip — the old triangle up-sweep at 0.40 was a harsh "beep"
	# that grated on every jump.
	_sfx["jump"]   = _tone(330, 470, 0.08, 0.18, 0.0, 14.0, "sine")
	# Gentle low thud with a touch of rustle, quieter than before.
	_sfx["land"]   = _tone(140, 80, 0.10, 0.24, 0.3, 18.0, "sine")
	_sfx["swing"]  = _tone(900, 500, 0.08, 0.30, 0.85, 22.0, "sine")
	_sfx["dash"]   = _tone(620, 240, 0.16, 0.34, 0.5, 11.0, "sine")
	_sfx["hurt"]   = _tone(220, 120, 0.16, 0.55, 0.5, 12.0, "saw")
	_sfx["death"]  = _tone(300, 60, 0.55, 0.55, 0.3, 4.5, "saw")
	_sfx["enemy_die"] = _tone(260, 70, 0.28, 0.45, 0.45, 8.0, "saw")
	_sfx["boss"]   = _tone(90, 55, 0.70, 0.60, 0.4, 3.0, "saw")
	_sfx["win"]    = _arp([523, 659, 784, 1047, 1319], 0.12, 0.50, "tri")
	# UI click — short, dry, high.
	_sfx["ui"]     = _tone(1200, 1200, 0.04, 0.30, 0.0, 40.0, "tri")
	_sfx["craft"]  = _arp([659, 988, 1319], 0.06, 0.42, "tri")
	# Projectile fire — quick downward "pew".
	_sfx["projectile"] = _tone(1400, 500, 0.10, 0.32, 0.15, 14.0, "saw")
	# Low-HP heartbeat — a soft, low double-thud feel via a quick pitch dip.
	_sfx["lowhp"]  = _tone(140, 80, 0.22, 0.45, 0.2, 7.0, "sine")
	# --- ADDED: Fila 3 extras --- a deep, long monster ROAR (lower + longer than the boss
	# sting) layered on a boss spawn, and soft material FOOTSTEP taps (quiet, varied).
	_sfx["roar"]      = _tone(70, 38, 1.0, 0.70, 0.5, 2.2, "saw")
	_sfx["step_soft"] = _variants(3, func(): return _tone(95, 72, 0.05, 0.20, 0.7, 30.0, "sine"))
	_sfx["step_hard"] = _variants(3, func(): return _tone(150, 115, 0.045, 0.22, 0.35, 34.0, "sine"))
	_sfx["step_wood"] = _variants(3, func(): return _tone(210, 150, 0.05, 0.20, 0.3, 30.0, "tri"))


## Build an array of N independently-synthesised variants from a generator callable.
func _variants(count: int, gen: Callable) -> Array:
	var out: Array = []
	for i in range(count):
		out.append(gen.call())
	return out


## A metallic clink (two close partials + bright noisy attack) for ore/metal mining.
func _metal_clink() -> AudioStreamWAV:
	var dur := 0.10
	var n := int(SR * dur)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in range(n):
		var t := float(i) / SR
		var s := sin(TAU * 540.0 * t) * 0.6 + sin(TAU * 810.0 * t) * 0.4
		s += (randf() * 2.0 - 1.0) * 0.35 * exp(-t * 60.0)   # sharp noisy transient
		var env: float = exp(-t * 22.0)
		bytes.encode_s16(i * 2, int(clampf(s * env * 0.5, -1.0, 1.0) * 32767.0))
	return _wav(bytes, false, SR)


## A single note/sweep with exponential decay. wave: sine|tri|saw|square.
func _tone(f0: float, f1: float, dur: float, vol: float, noise: float, decay: float, wave: String) -> AudioStreamWAV:
	var n := int(SR * dur)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / SR
		var f : float = lerp(f0, f1, t / dur)
		phase += TAU * f / SR
		var s := _osc(phase, wave)
		if noise > 0.0:
			s = s * (1.0 - noise) + (randf() * 2.0 - 1.0) * noise
		var env : float = exp(-t * decay)
		bytes.encode_s16(i * 2, int(clampf(s * env * vol, -1.0, 1.0) * 32767.0))
	return _wav(bytes, false, SR)


## A looping wind bed: low-passed white noise modulated by slow gusts, with the tail
## crossfaded into the head so it loops seamlessly. Cheap (synthesised at the music rate).
func _build_wind() -> AudioStreamWAV:
	var dur := 6.0
	var n := int(MSR * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / MSR
		var white := randf() * 2.0 - 1.0
		lp = lp * 0.965 + white * 0.035                 # low-pass → airy rumble, not hiss
		var gust : float = 0.45 + 0.35 * sin(t * 0.7) + 0.20 * sin(t * 1.9 + 1.3)
		buf[i] = lp * clampf(gust, 0.1, 1.0) * 1.6
	var fade := int(MSR * 0.4)                           # crossfade the tail into the head
	for i in range(fade):
		var a := float(i) / float(fade)
		buf[i] = buf[i] * a + buf[n - fade + i] * (1.0 - a)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in range(n):
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	var w := _wav(bytes, true, MSR)
	w.loop_end = n - fade                                # loop over the crossfaded region
	return w


## A looping rain bed. `roof` = muffled on-roof patter (more low-pass, softer, sparser
## droplet ticks); otherwise crisp open-sky rain. Tail crossfaded for a seamless loop.
func _build_rain(roof: bool) -> AudioStreamWAV:
	var dur := 5.0
	var n := int(MSR * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var lp_amt : float = 0.55 if roof else 0.22         # roof → heavier low-pass (muffled)
	var amp : float = 0.5 if roof else 0.7
	for i in range(n):
		var white := randf() * 2.0 - 1.0
		lp = lp * lp_amt + white * (1.0 - lp_amt)
		var s : float = lp if roof else (white * 0.4 + lp * 0.6)   # open keeps some hiss
		if randf() < (0.004 if roof else 0.010):                   # brighter droplet ticks
			s += (randf() * 2.0 - 1.0) * (0.5 if roof else 0.9)
		buf[i] = clampf(s * amp, -1.0, 1.0)
	var fade := int(MSR * 0.4)
	for i in range(fade):
		var a := float(i) / float(fade)
		buf[i] = buf[i] * a + buf[n - fade + i] * (1.0 - a)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in range(n):
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	var rw := _wav(bytes, true, MSR)
	rw.loop_end = n - fade
	return rw


## A quick rising arpeggio (level-up / victory / coin stings).
func _arp(freqs: Array, note_dur: float, vol: float, wave: String) -> AudioStreamWAV:
	var per := int(SR * note_dur)
	var n := per * freqs.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in range(n):
		var ni := mini(i / per, freqs.size() - 1)
		var lt := float(i - ni * per) / SR
		var phase := TAU * float(freqs[ni]) * lt
		var env : float = exp(-lt * 9.0)
		bytes.encode_s16(i * 2, int(clampf(_osc(phase, wave) * env * vol, -1.0, 1.0) * 32767.0))
	return _wav(bytes, false, SR)


func _osc(phase: float, wave: String) -> float:
	match wave:
		"saw":
			return fmod(phase / TAU, 1.0) * 2.0 - 1.0
		"square":
			return 1.0 if sin(phase) >= 0.0 else -1.0
		"tri":
			return asin(sin(phase)) * (2.0 / PI)
		_:
			return sin(phase)


# ── Music synthesis ───────────────────────────────────────────────────────────

func _build_music() -> void:
	# Surface day: warm, bright major progression (I–V–vi–IV) with a gentle bell.
	_tracks["day"]   = _render_music([0, 7, 9, 5], 220.0, 3.6, false, 0.0, 1.0)
	# Surface night: same harmony, lower & softer, slower swell → calmer, mysterious.
	_tracks["night"] = _render_music([9, 5, 0, 7], 165.0, 4.4, false, 0.0, 0.7)
	# Underground cave: sparse minor pad, deeper, slow — lonely and tense.
	_tracks["cave"]  = _render_music([0, -2, 3, -2], 130.0, 4.0, true, 0.0, 0.55)
	# Boss: low minor pad with a driving bass pulse and a saw edge.
	_tracks["boss"]  = _render_music([0, 0, -2, 3], 110.0, 2.0, true, 0.6, 1.0)
	# Combat: a driving minor pulse — tenser than exploring, lighter than a boss.
	_tracks["combat"] = _render_music([0, -2, 3, 0], 150.0, 2.2, true, 0.35, 0.5)
	# Back-compat alias for any code still requesting the old "explore" track.
	_tracks["explore"] = _tracks["day"]


## Renders a seamless looping track. prog = chord-root semitone offsets.
## The pad swells to silence at every chord boundary, so the loop has no clicks.
## bright scales the bell arpeggio level (0 → no bells, for sparse cave/night feel).
func _render_music(prog: Array, base: float, spc: float, minor: bool, drive: float, bright: float) -> AudioStreamWAV:
	var third := 3.0 if minor else 4.0
	var nchords := prog.size()
	var per := int(MSR * spc)
	var total := per * nchords
	var buf := PackedFloat32Array()
	buf.resize(total)

	for ci in range(nchords):
		var r : float    = _semi(base, float(prog[ci]))
		var f_third : float = _semi(r, third)
		var f_fifth : float = _semi(r, 7.0)
		var seg_start := ci * per

		# Pad: triad partials swelling in and out over the chord.
		for i in range(per):
			var lt := float(i) / MSR
			var swell : float = sin(PI * lt / spc)
			var pad := (sin(TAU * r * lt) + sin(TAU * f_third * lt) + sin(TAU * f_fifth * lt)) * 0.12
			if drive > 0.0:
				pad += _osc(TAU * (r * 0.5) * lt, "saw") * 0.05 * drive
			buf[seg_start + i] += pad * swell

		# Bell arpeggio (one octave up) — scaled by `bright`.
		if bright > 0.0:
			var notes := [r, f_third, f_fifth, _semi(r, 12.0)]
			var steps := 8 if drive > 0.0 else 4
			var step_len := per / steps
			for st in range(steps):
				var nf : float = notes[st % notes.size()] * 2.0
				var st0 := seg_start + st * step_len
				for j in range(step_len):
					var lt2 := float(j) / MSR
					var env : float = exp(-lt2 * 7.0)
					buf[st0 + j] += sin(TAU * nf * lt2) * env * 0.10 * bright

		# Driving bass (boss / cave): thumps per chord.
		if drive > 0.0:
			var half := per / 2
			for bp in range(2):
				var b0 := seg_start + bp * half
				for j in range(half):
					var lt3 := float(j) / MSR
					var env2 : float = exp(-lt3 * 6.0)
					buf[b0 + j] += sin(TAU * (r * 0.5) * lt3) * env2 * 0.22 * drive

	var bytes := PackedByteArray()
	bytes.resize(total * 2)
	for i in range(total):
		bytes.encode_s16(i * 2, int(clampf(buf[i] * 0.6, -1.0, 1.0) * 32767.0))
	return _wav(bytes, true, MSR)


func _semi(base: float, semi: float) -> float:
	return base * pow(2.0, semi / 12.0)


func _wav(bytes: PackedByteArray, loop: bool, rate: int) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format   = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo   = false
	w.data     = bytes
	if loop:
		w.loop_mode  = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end   = int(bytes.size() / 2)
	return w

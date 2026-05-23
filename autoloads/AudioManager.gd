## AudioManager.gd — Autoload singleton
## Fully procedural audio (no assets):
##   • a bank of short SFX synthesised at startup, and
##   • looping adaptive background music — a warm "explore" theme that swaps to a
##     tense "boss" theme when a boss is active.
extends Node

const SR  := 22050   # SFX sample rate
const MSR := 16000   # music sample rate (lower → cheaper to synthesise)

var _sfx_players : Array[AudioStreamPlayer] = []
var _next := 0
var _music : AudioStreamPlayer

var _sfx    : Dictionary = {}   # name → AudioStreamWAV
var _tracks : Dictionary = {}   # name → AudioStreamWAV (looping)
var _cur_track : String = ""
var _last_hp   : int = -1


func _ready() -> void:
	# Pool so overlapping SFX don't cut each other off
	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.volume_db = -7.0
		p.bus = "SFX"
		add_child(p)
		_sfx_players.append(p)

	_music = AudioStreamPlayer.new()
	_music.volume_db = -15.0
	_music.bus = "Music"
	add_child(_music)

	_build_sfx()
	_build_music()
	_connect_events()


func _connect_events() -> void:
	Events.block_broken.connect(func(_p, _i): _play("mine"))
	Events.block_placed.connect(func(_p, _i): _play("place"))
	Events.hit_fx.connect(func(_p, _c): _play("hit"))
	Events.item_pickup.connect(func(): _play("pickup"))
	Events.player_crit.connect(func(_p): _play("crit"))   # --- ADDED: gamefeel ---
	Events.level_up.connect(func(_l): _play("level"))
	Events.player_jumped.connect(func(): _play("jump"))
	Events.player_landed.connect(func(_p): _play("land"))
	Events.player_attack.connect(func(): _play("swing"))
	Events.player_dashed.connect(func(_p): _play("dash"))
	Events.player_died.connect(func(): _play("death"); _set_track(""))
	Events.player_hp_changed.connect(_on_hp)
	Events.boss_spawned.connect(func(_n, _h): _play("boss"); _set_track("boss"))
	Events.boss_defeated.connect(func(_b): _set_track("explore"))
	Events.game_started.connect(func(_s): _last_hp = -1; _set_track("explore"))
	Events.game_won.connect(func(): _play("win"); _set_track(""))
	Events.game_over.connect(func(): _set_track(""))
	Events.quit_to_menu.connect(func(): _set_track(""))


func _on_hp(current: int, _maximum: int) -> void:
	# Play a hurt sting only when HP actually dropped (not on heal / level-up).
	if _last_hp >= 0 and current < _last_hp and current > 0:
		_play("hurt")
	_last_hp = current


# ── Playback ────────────────────────────────────────────────────────────────

func _play(name: String) -> void:
	if not _sfx.has(name):
		return
	var p := _sfx_players[_next]
	_next = (_next + 1) % _sfx_players.size()
	p.stream = _sfx[name]
	p.play()


func _set_track(name: String) -> void:
	if name == _cur_track:
		return
	_cur_track = name
	if name == "" or not _tracks.has(name):
		_music.stop()
		return
	_music.stream = _tracks[name]
	_music.play()


# ── SFX synthesis ─────────────────────────────────────────────────────────────

func _build_sfx() -> void:
	_sfx["mine"]   = _tone(150, 150, 0.08, 0.50, 0.5, 18.0, "sine")
	_sfx["hit"]    = _tone(320, 180, 0.10, 0.55, 0.6, 16.0, "sine")
	_sfx["pickup"] = _tone(740, 1180, 0.10, 0.40, 0.0, 12.0, "sine")
	# --- ADDED: gamefeel --- bright two-note "ping" so crits read instantly.
	_sfx["crit"]   = _arp([1320, 1980], 0.05, 0.42, "tri")
	_sfx["level"]  = _arp([523, 659, 784, 1047], 0.07, 0.45, "tri")
	_sfx["place"]  = _tone(220, 130, 0.09, 0.50, 0.25, 20.0, "sine")
	_sfx["jump"]   = _tone(300, 560, 0.12, 0.40, 0.0, 9.0, "tri")
	_sfx["land"]   = _tone(160, 70, 0.12, 0.50, 0.5, 16.0, "sine")
	_sfx["swing"]  = _tone(900, 500, 0.08, 0.30, 0.85, 22.0, "sine")
	_sfx["dash"]   = _tone(620, 240, 0.16, 0.34, 0.5, 11.0, "sine")
	_sfx["hurt"]   = _tone(220, 120, 0.16, 0.55, 0.5, 12.0, "saw")
	_sfx["death"]  = _tone(300, 60, 0.55, 0.55, 0.3, 4.5, "saw")
	_sfx["boss"]   = _tone(90, 55, 0.70, 0.60, 0.4, 3.0, "saw")
	_sfx["win"]    = _arp([523, 659, 784, 1047, 1319], 0.12, 0.50, "tri")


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


## A quick rising arpeggio (level-up / victory stings).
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
	# Explore: warm major pad + gentle bell arpeggio (A3 base, I–V–vi–IV).
	_tracks["explore"] = _render_music([0, 7, 9, 5], 220.0, 3.6, false, 0.0)
	# Boss: low minor pad with a driving bass pulse and a touch of saw edge.
	_tracks["boss"]    = _render_music([0, 0, -2, 3], 110.0, 2.0, true, 0.6)


## Renders a seamless looping track. prog = chord-root semitone offsets.
## The pad swells to silence at every chord boundary, so the loop has no clicks.
func _render_music(prog: Array, base: float, spc: float, minor: bool, drive: float) -> AudioStreamWAV:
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

		# Pad: triad partials swelling in and out over the chord
		for i in range(per):
			var lt := float(i) / MSR
			var swell : float = sin(PI * lt / spc)
			var pad := (sin(TAU * r * lt) + sin(TAU * f_third * lt) + sin(TAU * f_fifth * lt)) * 0.12
			if drive > 0.0:
				pad += _osc(TAU * (r * 0.5) * lt, "saw") * 0.05 * drive
			buf[seg_start + i] += pad * swell

		# Bell arpeggio (one octave up)
		var notes := [r, f_third, f_fifth, _semi(r, 12.0)]
		var steps := 8 if drive > 0.0 else 4
		var step_len := per / steps
		for st in range(steps):
			var nf : float = notes[st % notes.size()] * 2.0
			var st0 := seg_start + st * step_len
			for j in range(step_len):
				var lt2 := float(j) / MSR
				var env : float = exp(-lt2 * 7.0)
				buf[st0 + j] += sin(TAU * nf * lt2) * env * 0.10

		# Driving bass (boss only): two thumps per chord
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

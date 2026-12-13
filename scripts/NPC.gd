## NPC.gd  (+ NPCManager)
## Friendly villagers with simple per-role AI. Every villager:
##   • fights nearby monsters — fires a friendly projectile on a cooldown,
##   • helps the player in a role-specific way (buffs / supplies / healing),
##   • shares the game's lore through dialogue (press F to talk / trade).
## The NPCManager slowly builds a house near the village and narrates the
## villagers' own (deliberately slow) progress toward beating the game.

class_name NPC
extends CharacterBody2D

const GRAVITY := 700.0
const W := 14
const H := 28
const SPRITE_H := 38.0

# Each villager uses the SAME modular character kit as the player, but with a
# distinct outfit + hair so they read as individuals. 0-based into CharacterComposer.COUNTS.
const NPC_LOOKS := {
	"guide":       { "skin": 1, "hair": 2, "face": 0, "shirt": 4, "pants": 3,  "shoe": 1 },
	"engineer":    { "skin": 3, "hair": 5, "face": 1, "shirt": 1, "pants": 7,  "shoe": 2 },
	"merchant":    { "skin": 5, "hair": 0, "face": 2, "shirt": 6, "pants": 10, "shoe": 4 },
	# --- ADDED: NPCs, Housing & Economy wave --- new townsfolk
	"nurse":       { "skin": 2, "hair": 1, "face": 0, "shirt": 0, "pants": 2,  "shoe": 0 },
	"arms_dealer": { "skin": 4, "hair": 3, "face": 1, "shirt": 2, "pants": 5,  "shoe": 3 },
	"wizard":      { "skin": 0, "hair": 4, "face": 2, "shirt": 5, "pants": 8,  "shoe": 1 },
}

var npc_type : String = "guide"
var npc_name : String = "Guia"
var _color   : Color  = Color("#55cc88")
var dialogue : Array  = []
var shop     : Array  = []        # Array of { id, price }
# --- ADDED: NPCs, Housing & Economy wave ---
var is_nurse : bool   = false     # nurse offers a "heal for coins" action, not a shop
var buys_any : bool   = true      # shop NPCs also BUY items from the player (sell tab)

var _chunk_manager
var _mgr                          # NPCManager
var _player                       # Player (for role help + threat sensing)
var _wander_dir : float = 0.0
var _wander_t   : float = 0.0
var home_bx     : int   = -999999   # block-x of this villager's house; wanders near it
var _sprite     : AnimatedSprite2D
var _use_sprite : bool = false
var _bubble                       # SpeechBubble — comic balloon above the head
var _chatter_cd : float = 9.0     # throttles ambient idle lines (calm, not chatty)

# ── Combat / help tuning (per role, set in _configure) ─────────────────────────
var _atk_range    : float = 190.0
var _atk_damage   : int   = 9
var _atk_interval : float = 1.3
var _proj_color   : Color = Color(0.7, 1.0, 0.8)
var _atk_cd       : float = 0.0
var _help_interval: float = 14.0
var _help_cd      : float = 6.0

# ── Wander / leash tuning ──────────────────────────────────────────────────────
# Townsfolk used to JITTER and grind against hut walls because the old loop re-rolled
# a RAW direction every few seconds (so at the leash edge it could flip outward↔inward
# every frame) AND, past LEASH_SOFT, FORCE-walked straight home EVERY frame at a fixed
# velocity — if home sat across a wall or the NPC was already against a hut wall, that
# just shoved it INTO the wall forever (visible vibration / stuck). There was also no
# wall/ledge awareness, so they walked into walls and off cliffs.
#
# New model: pick a TARGET column within ±WANDER_RADIUS of home, amble toward it at a
# calm pace, then PAUSE a beat and pick a fresh target — no per-frame direction flips.
# A wall directly ahead or a 2+ tile drop ahead makes the NPC stop and re-target
# instead of grinding. The leash just BIASES the next target back toward home; the
# every-frame shove and the normal-case teleport are gone.
const WANDER_RADIUS : int   = 6      # blocks each side of home the NPC ambles within
const WALK_SPEED     : float = 32.0  # px/s — a calm stroll (was 35/40, felt frantic)
const ARRIVE_EPS     : float = 6.0   # px; "reached" the target column within this
const LEASH_SOFT     : float = 8.0   # blocks from home; beyond this, bias targets back
var _wander_tx       : float = INF   # current target column centre, in WORLD px (INF = none)
var _idle_t          : float = 0.0   # >0 while pausing at a reached target (no h-move)

# ── Anti-disappear (last-resort rescue only) ────────────────────────────────────
# The calm leash keeps a villager near home in normal play, so the rescue-teleport is
# now a TRUE last resort: only if it fell well below its home surface (into the void /
# a cave) or ended up absurdly far (knockback off the map, unloaded-terrain fall). The
# generous LEASH_HARD threshold means ordinary ambling/steps never trip it, so there's
# no snapping. home_bx is the anchor.
const LEASH_HARD  : float = 40.0    # blocks; only an ABSURD distance triggers a reposition
const LEASH_FALL  : int   = 14      # rows below home surface → rescue (fell off/into void)
var _rescue_cd    : float = 0.0     # throttles surface lookups for the rescue check
# The QA/screenshot harnesses (Main.gd `--` CLI modes) deliberately fling NPCs to a
# far x to isolate other systems (e.g. the door test parks them at -100000). Those
# runs pass user cmdline args; a normal game launch passes none. We skip ONLY the
# rescue-teleport in that case so the harness can still position NPCs by hand — real
# play (no args) keeps the full anti-disappear guarantee.
static var _qa_run : bool = OS.get_cmdline_user_args().size() > 0


func setup(type: String, cm, mgr = null) -> void:
	npc_type = type
	_chunk_manager = cm
	_mgr = mgr
	if mgr != null:
		_player = mgr.player
	_configure()


func _configure() -> void:
	match npc_type:
		"engineer":
			npc_name = "Engenheira"
			_color = Color("#cc8844")
			_atk_range = 240.0; _atk_damage = 14; _atk_interval = 0.9
			_proj_color = Color(1.0, 0.8, 0.3); _help_interval = 20.0
			dialogue = [
				"Antes da Corrupção, as máquinas da Aethel mantinham Core-9 estável.",
				"Quando a infecção se espalhou, elas enlouqueceram — viraram monstros.",
				"Forje uma fornalha pro ferro, depois uma bigorna pro ouro.",
				"Eu cubro você com tiros. Desça fundo e derrube os três chefes da descida.",
			]
			shop = [
				{ "id": "copper_pickaxe", "price": 40 },
				{ "id": "iron_pickaxe",   "price": 95 },
				{ "id": "bow",            "price": 60 },
				{ "id": "workbench",      "price": 18 },
				{ "id": "furnace",        "price": 45 },
				{ "id": "wire",           "price": 5 },
			]
		"merchant":
			npc_name = "Mercador"
			_color = Color("#9955dd")
			_atk_range = 200.0; _atk_damage = 10; _atk_interval = 1.4
			_proj_color = Color(0.8, 0.6, 1.0); _help_interval = 18.0
			dialogue = [
				"Dizem que o Elevador de Massa, lá no fundo, ainda pode te tirar deste planeta.",
				"Reputação alta = preços melhores, amigo.",
				"Compre poções antes de descer — lá embaixo é só escuridão.",
				"Eu divido meus suprimentos com você quando estamos perto.",
			]
			shop = [
				{ "id": "torch",         "price": 2 },
				{ "id": "health_potion", "price": 16 },
				{ "id": "herb_green",    "price": 3 },
				{ "id": "herb_red",      "price": 4 },
				{ "id": "herb_blue",     "price": 4 },
				{ "id": "wood",          "price": 1 },
			]
		# --- ADDED: NPCs, Housing & Economy wave ─────────────────────────────────
		"nurse":
			npc_name = "Enfermeira"
			_color = Color("#ee6688")
			is_nurse = true
			_atk_range = 150.0; _atk_damage = 6; _atk_interval = 1.6
			_proj_color = Color(1.0, 0.6, 0.7); _help_interval = 16.0
			dialogue = [
				"Você de novo? Tente não morrer tanto, por favor.",
				"Posso curar seus ferimentos — por uma pequena taxa, claro.",
				"Beba poções ANTES de cair pela metade. Prevenção, viajante.",
				"Encontrou um Cristal de Vida? Use-o, fortalece o coração.",
			]
			shop = [
				{ "id": "health_potion", "price": 14 },
				{ "id": "potion_regen",  "price": 22 },
				{ "id": "potion_lifeforce", "price": 40 },
			]
		"arms_dealer":
			npc_name = "Traficante de Armas"
			_color = Color("#88aa55")
			_atk_range = 280.0; _atk_damage = 16; _atk_interval = 0.7
			_proj_color = Color(1.0, 0.9, 0.5); _help_interval = 22.0
			dialogue = [
				"Chumbo resolve quase tudo lá embaixo. Confie em mim.",
				"Bala é barata; arrependimento é caro. Estoque sempre.",
				"Senti cheiro de pólvora em você — bom gosto.",
				"Mosquete pra distância, repetidor pra hardmode. Escolha bem.",
			]
			shop = [
				{ "id": "bullet",       "price": 1 },
				{ "id": "wooden_arrow", "price": 1 },
				{ "id": "iron_arrow",   "price": 3 },
				{ "id": "musket",       "price": 220 },
				{ "id": "iron_bow",     "price": 140 },
			]
		"wizard":
			npc_name = "Mago"
			_color = Color("#7755cc")
			_atk_range = 300.0; _atk_damage = 22; _atk_interval = 0.9
			_proj_color = Color(0.6, 0.4, 1.0); _help_interval = 24.0
			dialogue = [
				"O mundo rachou em hardmode... a magia ficou mais selvagem.",
				"Mana é vontade refinada. Beba uma poção de magia e sinta.",
				"Cajados de gelo retardam até os chefes. Útil, muito útil.",
				"O Núcleo sussurra. Eu ouço. Você deveria ouvir também.",
			]
			shop = [
				{ "id": "spark_wand",   "price": 120 },
				{ "id": "frost_staff",  "price": 320 },
				{ "id": "potion_magic", "price": 24 },
				{ "id": "mana_crystal", "price": 200 },
			]
		# --- ADDED: Outlying villages wave — a DIFFERENT society of townsfolk ────────
		# A rougher frontier folk that settle the camps away from the home spawn:
		# nomads, hermits, farmers, fishers and smiths. Distinct names, palettes
		# (see NPC_KITS) and their own PT-BR idle/greeting lines.
		"nomade":
			npc_name = "Nômade"
			_color = Color("#c9a24a")
			_atk_range = 210.0; _atk_damage = 11; _atk_interval = 1.1
			_proj_color = Color(0.95, 0.8, 0.4); _help_interval = 16.0
			dialogue = [
				"Andei por dunas e ruínas... este acampamento é só mais uma parada.",
				"O deserto guarda segredos que a Aethel preferia esquecer.",
				"Viajante reconhece viajante. Sente-se, divida a fogueira.",
				"Carrego mapas velhos. Talvez um deles aponte pro Núcleo.",
			]
			shop = [
				{ "id": "torch",         "price": 2 },
				{ "id": "berry",         "price": 2 },
				{ "id": "health_potion", "price": 15 },
				{ "id": "wood",          "price": 1 },
			]
		"eremita":
			npc_name = "Eremita"
			_color = Color("#6f7d6a")
			_atk_range = 230.0; _atk_damage = 13; _atk_interval = 1.0
			_proj_color = Color(0.7, 0.9, 0.7); _help_interval = 18.0
			dialogue = [
				"Vivo longe do barulho. Aqui, o Eco do Núcleo é mais claro.",
				"Silêncio também é uma arma, colono. Aprenda a ouvi-lo.",
				"Deixei a colônia antes da Corrupção. Sobrevivi por isso.",
				"Beba desta erva. Acalma a mente pra descida.",
			]
			shop = [
				{ "id": "herb_green",    "price": 3 },
				{ "id": "herb_blue",     "price": 4 },
				{ "id": "potion_regen",  "price": 20 },
				{ "id": "mushroom",      "price": 2 },
			]
		"fazendeiro":
			npc_name = "Fazendeiro"
			_color = Color("#8fae3c")
			_atk_range = 180.0; _atk_damage = 9; _atk_interval = 1.3
			_proj_color = Color(0.7, 0.9, 0.4); _help_interval = 14.0
			dialogue = [
				"Plantei o que dava nesta terra dura. Comida não falta por aqui.",
				"Solo bom é raro depois que a infecção passou. Cuide do seu.",
				"Sementes pra você, colono. Toda colheita começa pequena.",
				"À noite tranco o celeiro. Os infectados gostam do cheiro de grão.",
			]
			shop = [
				{ "id": "berry",         "price": 2 },
				{ "id": "mushroom",      "price": 2 },
				{ "id": "herb_green",    "price": 3 },
				{ "id": "wood",          "price": 1 },
			]
		"pescador":
			npc_name = "Pescador"
			_color = Color("#3c9aae")
			_atk_range = 200.0; _atk_damage = 10; _atk_interval = 1.2
			_proj_color = Color(0.4, 0.8, 0.9); _help_interval = 15.0
			dialogue = [
				"O rio aqui ainda dá peixe. Nem tudo a Corrupção envenenou.",
				"Paciência, colono. Quem tem pressa não fisga nada bom.",
				"Já puxei coisas estranhas dessas águas. Coisas que brilham.",
				"Leve uma vara. Lá embaixo há lagos onde algo morde.",
			]
			shop = [
				{ "id": "fishing_rod",   "price": 35 },
				{ "id": "peixe",         "price": 4 },
				{ "id": "peixe_dourado", "price": 30 },
				{ "id": "health_potion", "price": 15 },
			]
		"ferreiro":
			npc_name = "Ferreiro"
			_color = Color("#b5552c")
			_atk_range = 220.0; _atk_damage = 15; _atk_interval = 0.9
			_proj_color = Color(1.0, 0.6, 0.3); _help_interval = 18.0
			dialogue = [
				"Minha bigorna nunca esfria. Traga minério que eu dou forma.",
				"Aço bem temperado vale mais que ouro lá no fundo.",
				"Sinto o calor da forja nos ossos. É o que me mantém vivo.",
				"Reforço sua picareta, colono — vai precisar dela inteira.",
			]
			shop = [
				{ "id": "iron_pickaxe",  "price": 90 },
				{ "id": "anvil",         "price": 50 },
				{ "id": "iron_bar",      "price": 12 },
				{ "id": "furnace",       "price": 45 },
			]
		_:
			npc_type = "guide"
			npc_name = "Guia"
			_color = Color("#55cc88")
			_atk_range = 170.0; _atk_damage = 8; _atk_interval = 1.3
			_proj_color = Color(0.6, 1.0, 0.7); _help_interval = 12.0
			dialogue = [
				"Bem-vindo, catador. A Aethel Corp cavou fundo demais e despertou a Corrupção.",
				"Três chefes infectados guardam a descida até o Elevador de Massa.",
				"Use a picareta nos minérios e o machado nas árvores.",
				"À noite saem criaturas infectadas — acenda tochas e fique perto de nós.",
				"Eu te abençoo com vigor enquanto estiver por perto.",
			]
			shop = []


func _ready() -> void:
	add_to_group("npcs")
	# Render in front of world tiles (trees/blocks at z0), on the same entity layer
	# as enemies/animals (z2) and below the player (z3) — otherwise NPCs draw behind
	# tree trunks/canopies.
	z_index = 2
	var shape := RectangleShape2D.new()
	shape.size = Vector2(W, H)
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(0, 0)
	add_child(col)
	_setup_sprite()
	_bubble = SPEECH_BUBBLE.new()
	add_child(_bubble)


## Pops a comic speech balloon above the NPC's head (replaces the old top-screen
## toast lines — villagers now "talk" in-world like a comic).
func say(line: String) -> void:
	if _bubble:
		_bubble.show_text(line)


# Townsfolk share the protagonist's body (HeroSprite) for a cohesive cast, but
# wear a bare FACE + role-coloured suit/scarf so each reads as a distinct Core-9
# colonist instead of a clone of the hooded hero. Preloaded so it resolves in
# headless CLI runs (a new class_name isn't in the global class cache there).
const HERO_SPRITE := preload("res://scripts/HeroSprite.gd")
const SPEECH_BUBBLE := preload("res://scripts/SpeechBubble.gd")
const NPC_KITS := {
	"_default": { "suit": Color("#46584e"), "scarf": Color("#b5723a"), "accent": Color("#9fd0c0"), "face": true, "pack": false, "hair": Color("#2a1c12") },
	"guide":    { "suit": Color("#36506e"), "scarf": Color("#d8c24a"), "accent": Color("#7fe0ff"), "face": true, "pack": false, "hair": Color("#3a2616") },
	"merchant": { "suit": Color("#6a4a2a"), "scarf": Color("#cf9a3a"), "accent": Color("#ffd24a"), "face": true, "pack": true,  "hair": Color("#22160e") },
	"nurse":    { "suit": Color("#c6ced4"), "scarf": Color("#d24a4a"), "accent": Color("#ff6a8a"), "face": true, "pack": false, "hair": Color("#5a3a22") },
	# --- ADDED: Outlying villages wave — frontier folk read as a DIFFERENT society:
	# earthier, sun-bleached palettes (sand, moss, wheat, river-teal, forge-iron) set
	# them apart from the home village's brighter colonist suits. ──────────────────
	"nomade":     { "suit": Color("#a8853f"), "scarf": Color("#5a3c8e"), "accent": Color("#e8c25a"), "face": true, "pack": true,  "hair": Color("#1f1610") },
	"eremita":    { "suit": Color("#55604f"), "scarf": Color("#8a8a7a"), "accent": Color("#9fb88a"), "face": true, "pack": false, "hair": Color("#6a6258") },
	"fazendeiro": { "suit": Color("#7a8f36"), "scarf": Color("#c46a2c"), "accent": Color("#d7e06a"), "face": true, "pack": false, "hair": Color("#3a2a14") },
	"pescador":   { "suit": Color("#2f6e80"), "scarf": Color("#d6c24a"), "accent": Color("#6fd0e0"), "face": true, "pack": true,  "hair": Color("#22160e") },
	"ferreiro":   { "suit": Color("#4a4036"), "scarf": Color("#c2521f"), "accent": Color("#ff8a3a"), "face": true, "pack": false, "hair": Color("#2a1810") },
}


func _setup_sprite() -> void:
	var kit: Dictionary = NPC_KITS.get(npc_type, NPC_KITS["_default"])
	var parts := HERO_SPRITE.compose(kit)
	if parts.is_empty():
		return   # fall back to procedural _draw()

	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var defs := { "idle": ["idle"], "walk": ["walk1", "walk2"] }
	for anim in defs:
		frames.add_animation(anim)
		frames.set_animation_loop(anim, anim == "walk")
		frames.set_animation_speed(anim, 8.0)
		for pose in defs[anim]:
			frames.add_frame(anim, parts[pose])

	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames  = frames
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # crisp pixel-art
	var s := SPRITE_H / float(parts["h"])
	_sprite.scale = Vector2(s, s)
	_sprite.position = Vector2(0, H * 0.5 - SPRITE_H * 0.5 + 1.0)  # feet at box bottom
	_sprite.play("idle")
	add_child(_sprite)
	_use_sprite = true


func _physics_process(dt: float) -> void:
	if _player == null and _mgr != null:
		_player = _mgr.player

	velocity.y += GRAVITY * dt
	_atk_cd  = maxf(0.0, _atk_cd - dt)
	_help_cd = maxf(0.0, _help_cd - dt)

	var foe = _nearest_enemy(_atk_range)

	# ── Movement: face/hold near a foe, otherwise amble toward a wander target ───
	if foe != null:
		var dir := signf(foe.global_position.x - global_position.x)
		# Keep a little distance so the villager kites rather than body-blocks. Still
		# respect terrain so it never grinds a wall while side-stepping a foe.
		var gap : float = absf(foe.global_position.x - global_position.x)
		var fdir : float = (dir if gap > 90.0 else -dir)
		if not _path_clear(fdir):
			fdir = 0.0
		velocity.x = fdir * 30.0
		_wander_dir = dir            # keep facing the foe even when holding ground
		_wander_tx = INF             # drop any stale stroll target; re-pick after combat
		if _atk_cd <= 0.0:
			_atk_cd = _atk_interval
			_fire_at(foe)
	else:
		_wander(dt)

	move_and_slide()
	# Hit a wall mid-stroll (e.g. a freshly-placed block): drop the target and pause a
	# beat so we re-pick instead of leaning into it. Open doors aren't walls (handled in
	# _path_clear); this is the engine's own collision backstop.
	if is_on_wall() and absf(velocity.x) > 1.0:
		_wander_tx = INF
		if _idle_t <= 0.0:
			_idle_t = randf_range(0.3, 0.8)

	# ── Anti-disappear rescue (last resort only) ────────────────────────────────
	# The calm leash (in _wander) handles normal drift, so this is now ONLY for cases a
	# walk-back can't fix: fell into the void / a deep cave, or got flung an absurd
	# distance (knockback off the map, unloaded-terrain fall). The generous thresholds
	# mean ordinary ambling never trips it → no snapping. Throttled so the surface
	# lookup isn't run every physics frame.
	_rescue_cd -= dt
	if home_bx > -99999 and _rescue_cd <= 0.0 and not _qa_run:
		_rescue_cd = 0.4
		_enforce_leash()

	# ── Role-specific help to the player ────────────────────────────────────────
	if _help_cd <= 0.0 and _player != null and not _player.is_dead \
	   and _player.global_position.distance_to(global_position) < 220.0:
		_help_cd = _help_interval
		_do_help()

	# Ambient idle chatter: murmur a flavour/lore line as a comic bubble when the
	# player is nearby and nothing's attacking — gives the village a lived-in feel.
	_chatter_cd -= dt
	if _chatter_cd <= 0.0:
		_chatter_cd = randf_range(18.0, 34.0)
		if foe == null and _player != null and not _player.is_dead \
		   and _player.global_position.distance_to(global_position) < 150.0:
			say(random_line())

	if _use_sprite:
		var moving := absf(velocity.x) > 4.0
		var anim := "walk" if moving else "idle"
		if _sprite.animation != anim:
			_sprite.play(anim)
		# Facing: while moving, face travel; while standing idle near the player (and not
		# busy with a foe), gently turn to face them so a chatting villager looks at you.
		if moving:
			_sprite.flip_h = velocity.x < 0.0
		elif foe == null and _player != null and not _player.is_dead \
		   and _player.global_position.distance_to(global_position) < 110.0:
			_sprite.flip_h = _player.global_position.x < global_position.x


## Can the villager step one tile in direction `dir` without grinding a wall or
## strolling off a cliff? Samples the column just ahead: a solid block at body height
## blocks it; no ground within ~2 tiles below the foot ahead is a drop, also blocks.
func _path_clear(dir: float) -> bool:
	if dir == 0.0 or _chunk_manager == null:
		return true
	var bs : int = Blocks.BLOCK_SIZE
	var step : int = 1 if dir > 0.0 else -1
	var col : int = floori(global_position.x / float(bs))
	var row : int = floori(global_position.y / float(bs))
	var cx : int = col + step
	if Blocks.is_solid(_chunk_manager.get_block(cx, row)) \
	   or Blocks.is_solid(_chunk_manager.get_block(cx, row + 1)):
		return false
	if not (Blocks.is_solid(_chunk_manager.get_block(cx, row + 2)) \
	   or Blocks.is_solid(_chunk_manager.get_block(cx, row + 3))):
		return false   # a 2+ tile drop ahead → don't stroll off the edge
	return true


## Calm bounded ambling: walk toward a TARGET column within ±WANDER_RADIUS of home
## (biased back home past LEASH_SOFT), pause on arrival, and stop + re-pick at a wall
## or cliff — so a villager strolls its plot without per-frame flips or grinding walls.
func _wander(dt: float) -> void:
	if _idle_t > 0.0:
		_idle_t -= dt
		velocity.x = move_toward(velocity.x, 0.0, WALK_SPEED * 5.0 * dt)
		return
	var bs : float = float(Blocks.BLOCK_SIZE)
	if _wander_tx == INF:
		var from_home : float = (global_position.x / bs) - float(home_bx)
		var lo : int = -WANDER_RADIUS
		var hi : int = WANDER_RADIUS
		if from_home > LEASH_SOFT:
			hi = -1            # past the soft leash → aim the next target back toward home
		elif from_home < -LEASH_SOFT:
			lo = 1
		if randf() < 0.30:     # sometimes just stand a beat instead of moving
			_idle_t = randf_range(0.8, 2.4)
			velocity.x = 0.0
			return
		_wander_tx = (float(home_bx) + float(randi_range(lo, hi))) * bs + bs * 0.5
	var dir : float = signf(_wander_tx - global_position.x)
	if absf(_wander_tx - global_position.x) <= ARRIVE_EPS:
		_wander_tx = INF
		_idle_t = randf_range(0.8, 2.4)
		velocity.x = 0.0
		return
	if not _path_clear(dir):
		_wander_tx = INF       # wall/cliff ahead → drop target, pause, re-pick (turn around)
		_idle_t = randf_range(0.4, 1.0)
		velocity.x = 0.0
		return
	velocity.x = dir * WALK_SPEED
	_wander_dir = dir


## LAST-RESORT backstop (normal drift is handled by the calm leash in _wander): if the
## villager dropped well below its home surface (fell off a ledge or through unloaded
## terrain — the classic "they disappeared" case) or got flung an ABSURD distance away,
## set it back down ON its home column at the surface. Velocity is zeroed so it doesn't
## keep its fall speed, and the stroll target is dropped so it re-picks cleanly (no
## flicker loop). Uses the manager's generator for the surface row (no World.gd dep).
func _enforce_leash() -> void:
	var bs : float = float(Blocks.BLOCK_SIZE)
	var from_home : float = (global_position.x / bs) - float(home_bx)
	var gen = _mgr.generator if _mgr != null else null
	var fell : bool = false
	if gen != null:
		var surf : int = gen.get_surface_row(home_bx)
		var rows_below : float = (global_position.y / bs) - float(surf)
		fell = rows_below > float(LEASH_FALL)
	if absf(from_home) > LEASH_HARD or fell:
		var hx : float = home_bx * bs + bs * 0.5
		var hy : float = -1000.0   # fallback well above ground if no generator
		if gen != null:
			hy = (gen.get_surface_row(home_bx) - 2) * bs
		global_position = Vector2(hx, hy)
		velocity = Vector2.ZERO
		_wander_dir = 0.0
		_wander_tx = INF
		_idle_t = 0.0


# ── Combat ─────────────────────────────────────────────────────────────────────

func _nearest_enemy(within: float):
	# distance_squared avoids a sqrt per enemy — this runs for every villager each frame.
	var best = null
	var best_d2 := within * within
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var d2: float = e.global_position.distance_squared_to(global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = e
	return best


func _fire_at(target) -> void:
	var dir: Vector2 = (target.global_position - global_position).normalized()
	var proj := Projectile.new()
	proj.setup(global_position + Vector2(0, -4), dir * 270.0, _atk_damage, _chunk_manager, _proj_color, false)
	get_parent().add_child(proj)


# ── Role help ───────────────────────────────────────────────────────────────────

func _do_help() -> void:
	match npc_type:
		"guide":
			if _player.buffs:
				_player.buffs.apply("alchemy_regen")
				_player.buffs.apply("alchemy_swift")
				say("Vá com vigor!")
		"engineer":
			if _player.inventory:
				var gift: String = ["iron_ore", "wire", "coal_ore"][randi() % 3]
				_player.give_item(gift, 2)   # drops overflow if pack is full (no item loss)
				say("Peguei uns suprimentos pra você.")
		"merchant":
			_player.heal(18)
			say("Tome, reabasteça-se.")
		# --- ADDED: NPCs, Housing & Economy wave ---
		"nurse":
			_player.heal(28)
			say("Deixa eu cuidar disso.")
		"arms_dealer":
			if _player.inventory:
				var ammo: String = "bullet" if randf() < 0.5 else "wooden_arrow"
				_player.give_item(ammo, 5)   # drops overflow if pack is full (no item loss)
				say("Munição é por minha conta.")
		"wizard":
			if _player.buffs:
				_player.buffs.apply("magic_power")
				say("Que a mana flua em você.")
		# --- ADDED: Outlying villages wave — frontier folk help the player too ───────
		"nomade":
			if _player.inventory:
				_player.give_item("torch", 3)   # drops overflow if pack is full
				say("Tochas pra estrada. Não ande no escuro.")
		"eremita":
			if _player.buffs:
				_player.buffs.apply("alchemy_regen")
				say("Que o silêncio te cure.")
		"fazendeiro":
			_player.heal(16)
			say("Coma algo, colono. Estômago cheio, mãos firmes.")
		"pescador":
			if _player.inventory:
				_player.give_item("peixe", 1)
				say("Peguei um a mais. É seu.")
		"ferreiro":
			if _player.inventory:
				_player.give_item("iron_ore", 2)
				say("Sobrou minério da forja. Leve.")


func random_line() -> String:
	if dialogue.is_empty():
		return "..."
	return dialogue[randi() % dialogue.size()]


## The Guide gives a NEXT-STEP hint based on progress (hints come FROM talking to an
## NPC, not auto-popping toasts). Everyone else just chats their flavour lines.
func contextual_line() -> String:
	if npc_type != "guide":
		return random_line()
	if Progression.hardmode:
		return "O mundo despertou. Minérios novos pulsam lá no fundo — desça e pegue-os."
	match Progression.boss_count:
		0:
			if Progression.blocks_mined < 30:
				return "Comece minerando: pedra e minério, com a PICARETA na mão. Cave pra baixo."
			return "Fabrique equipamento melhor perto da bancada e da fornalha, então desça atrás do primeiro chefe."
		1:
			return "Um chefe caiu. Desça mais fundo — o próximo te espera nas profundezas."
		2:
			return "Falta o Diretor Infectado, lá no fundo. Derrote-o e alcance o Elevador de Massa."
		_:
			return "Você tem tudo que precisa, catador. O Elevador de Massa aguarda."


func _draw() -> void:
	if _use_sprite:
		return   # composed sprite handles the visuals
	draw_rect(Rect2(-W * 0.5, -H * 0.5, W, H * 0.6), _color)               # robe
	draw_rect(Rect2(-W * 0.35, -H * 0.5, W * 0.7, H * 0.3), Color("#e8c8a0")) # head
	draw_rect(Rect2(-W * 0.5, -H * 0.5 - 10, W, 6), _color.lightened(0.2))    # hat


# ══════════════════════════════════════════════════════════════════════════════
# NPCManager — spawns villagers, builds a house over time, narrates the saga
# ══════════════════════════════════════════════════════════════════════════════

class NPCManager extends Node2D:
	var chunk_manager
	var generator : WorldGenerator
	var player

	var _center_bx   : int = 0

	# --- ADDED: Doors wave ────────────────────────────────────────────────────────
	# Every door cell placed by a hut, with its current open state. The door manager
	# (run from _process via _door_tick) auto-opens a door when the player or any
	# NPC is within DOOR_OPEN_DIST tiles of it and re-closes it once nobody is near.
	# This needs NO Player.gd edit: the player is found through its "player" group.
	var _doors       : Dictionary = {}   # Vector2i cell -> bool (true = currently open)
	var _door_t      : float = 0.0
	const DOOR_TICK       := 0.12        # seconds between proximity scans
	const DOOR_OPEN_DIST  := 1.6         # tiles; open when an actor is this close
	const DOOR_CLOSE_DIST := 2.4         # tiles; hysteresis so it doesn't flicker

	# --- ADDED: NPCs, Housing & Economy wave ────────────────────────────────────
	# Furniture blocks that count toward a valid house (Terraria's "flat surface
	# item" requirement, mapped to the workstations/chest we actually have).
	const FURNITURE := [Blocks.WORKBENCH, Blocks.FURNACE, Blocks.ANVIL,
						 Blocks.ALCHEMY_TABLE, Blocks.CHEST]
	# Blocks that count as a "light source" inside a house.
	const LIGHTS    := [Blocks.TORCH_BLOCK, Blocks.CAMPFIRE, Blocks.FURNACE,
						 Blocks.ALCHEMY_TABLE]
	const HOUSE_MIN_INTERIOR := 12   # min open interior tiles for a valid room
	const HOUSE_SCAN_W := 10         # how wide a region we test per house slot
	const HOUSE_SCAN_H := 7

	# Each townsperson raises their OWN home when they move in, themed to their trade:
	# a wall + floor material and a furniture loadout. The leading TORCH_BLOCK is the
	# guaranteed light source and at least one block from FURNITURE guarantees
	# is_valid_house() passes; `line` is what they announce as they break ground.
	const HOUSE_THEMES := {
		"guide":       { "wall": Blocks.PLANK,      "floor": Blocks.WOOD,
						 "furniture": [Blocks.TORCH_BLOCK, Blocks.WORKBENCH, Blocks.CHEST],
						 "line": "Vou erguer minha cabana — todo lar começa por aqui." },
		"merchant":    { "wall": Blocks.WOOD,       "floor": Blocks.PLANK,
						 "furniture": [Blocks.TORCH_BLOCK, Blocks.CHEST, Blocks.WORKBENCH],
						 "line": "Uma boa loja precisa de prateleiras. Mãos à obra!" },
		"nurse":       { "wall": Blocks.PLANK,      "floor": Blocks.PLANK,
						 "furniture": [Blocks.TORCH_BLOCK, Blocks.ALCHEMY_TABLE, Blocks.CHEST],
						 "line": "Minha clínica: poções, ataduras e cama quentinha." },
		"arms_dealer": { "wall": Blocks.STONE,      "floor": Blocks.STONE,
						 "furniture": [Blocks.TORCH_BLOCK, Blocks.ANVIL, Blocks.FURNACE],
						 "line": "Pedra firme pro arsenal. Bora forjar!" },
		"engineer":    { "wall": Blocks.METAL_HULL, "floor": Blocks.METAL_HULL,
						 "furniture": [Blocks.TORCH_BLOCK, Blocks.FURNACE, Blocks.ANVIL],
						 "line": "Casco metálico, como na nave. Oficina montada!" },
		"wizard":      { "wall": Blocks.PLANK,      "floor": Blocks.PLANK,
						 "furniture": [Blocks.TORCH_BLOCK, Blocks.ALCHEMY_TABLE, Blocks.GLOW_CRYSTAL],
						 "line": "Cristais e arcanos... minha torre de estudos." },
		# --- ADDED: Outlying villages wave — homes for the frontier folk. Each still
		# carries the guaranteed leading TORCH_BLOCK (light) + a solid FURNITURE block
		# so is_valid_house() passes exactly like the home-village huts. ─────────────
		"nomade":      { "wall": Blocks.WOOD,       "floor": Blocks.WOOD,
						 "furniture": [Blocks.TORCH_BLOCK, Blocks.CHEST, Blocks.WORKBENCH],
						 "line": "Monto acampamento aqui. Toda parada vira lar por uma noite." },
		"eremita":     { "wall": Blocks.STONE,      "floor": Blocks.STONE,
						 "furniture": [Blocks.TORCH_BLOCK, Blocks.ALCHEMY_TABLE, Blocks.CHEST],
						 "line": "Uma toca de pedra, longe do ruído. É tudo que preciso." },
		"fazendeiro":  { "wall": Blocks.WOOD,       "floor": Blocks.PLANK,
						 "furniture": [Blocks.TORCH_BLOCK, Blocks.WORKBENCH, Blocks.CHEST],
						 "line": "Levanto o celeiro. Terra boa merece teto firme." },
		"pescador":    { "wall": Blocks.PLANK,      "floor": Blocks.WOOD,
						 "furniture": [Blocks.TORCH_BLOCK, Blocks.CHEST, Blocks.WORKBENCH],
						 "line": "Cabana à beira d'água. O peixe vem até a porta." },
		"ferreiro":    { "wall": Blocks.STONE,      "floor": Blocks.STONE,
						 "furniture": [Blocks.TORCH_BLOCK, Blocks.ANVIL, Blocks.FURNACE],
						 "line": "Forja e bigorna sob pedra. Aqui o metal canta." },
	}

	# Townsfolk that can move in once their condition is met — each then BUILDS their
	# own themed house on a free plot. `cond` is evaluated in _condition_met(); order
	# = arrival priority.
	const ARRIVALS := ["merchant", "nurse", "arms_dealer", "engineer", "wizard"]

	var _arrived : Dictionary = {}   # npc_type -> true once moved in
	var _house_slots : Array = []    # building plots (block-x) the townsfolk build on
	var _plot_of : Dictionary = {}   # npc_type -> the plot block-x they built on
	var _arrival_t : float = 2.5     # throttles arrival checks
	var _guide                       # the Guide NPC (raises its cabin after a beat)
	const GUIDE_BUILD_DELAY := 5.0   # seconds of bare ground before the Guide builds

	# --- ADDED: Outlying villages wave ──────────────────────────────────────────
	# Beyond the home village (the original spawn_village town, unchanged), four EXTRA
	# settlements of the frontier folk sit at fixed world offsets from HOME. A SIBLING
	# agent builds the HUTS at these SAME offsets in StructureGenerator; here we just
	# populate them with NPCs once the player wanders near, leash each villager to that
	# village's own centre, and persist them so they never vanish or double-spawn.
	const VILLAGE_OFFSETS : Array = [-1400, -700, 700, 1400]   # block-x, relative to HOME
	# Each outlying village's roster of NEW townsfolk types (from _configure / NPC_KITS).
	# A small, distinct mix per camp so they feel like separate communities.
	const VILLAGE_ROSTERS : Array = [
		["nomade", "eremita", "ferreiro"],          # HOME-1400: a wandering frontier camp
		["fazendeiro", "pescador", "nomade"],       # HOME-700:  a riverside farm hamlet
		["pescador", "fazendeiro", "eremita"],      # HOME+700:  a fishing/farming hamlet
		["ferreiro", "nomade", "eremita"],          # HOME+1400: a remote smithing outpost
	]
	const VILLAGE_HUT_SPACING : int = 14   # tiles between huts within an outlying village
	const VILLAGE_SPAWN_DIST  : int = 90   # tiles; populate a village when player is this close
	# Per outlying village: its centre block-x and whether it's been populated yet.
	var _villages : Array = []             # Array of { "center": int, "roster": Array, "spawned": bool }
	# Home-village plots that should always hold a live NPC once arrived (anti-disappear
	# re-spawn): npc_type -> { "type": String, "plot": int, "home": int }. Outlying
	# villagers are appended here too so the SAME watchdog re-spawns any that go missing.
	var _resident_of : Dictionary = {}     # unique key -> resident record
	var _pop_t : float = 1.0               # throttles the populate/watchdog tick

	# The villagers narrate their own slow attempt at sealing the Core. Pure
	# flavour — it never wins the game for the player, just adds living lore.
	const SAGA := [
		"Guia: a Aethel Corp cavou atrás do Aetherium e despertou a Corrupção Primal.",
		"A infecção tomou as máquinas e devorou os níveis inferiores.",
		"Os aldeões fortificaram o acampamento.",
		"Construa casas (paredes, luz e mobília) para atrair mais sobreviventes.",
		"Mercador: reunimos suprimentos. O Elevador de Massa é a única saída.",
		"Mas três travas seladas guardam a descida até ele.",
		"Os aldeões tentaram descer atrás das travas... poucos voltaram.",
		"Se você chegar ao Elevador antes de nós, catador — vá. Não olhe pra trás.",
	]
	var _saga_i : int = 0
	var _saga_t : float = 20.0

	func setup(cm, gen: WorldGenerator, plyr = null) -> void:
		chunk_manager = cm
		generator     = gen
		player        = plyr
		# --- ADDED: Repeatable Bounties wave ---
		# Tally monster kills for KILL bounties. Progression.record_bounty_kill only
		# counts the whitelisted common kinds, so animals (sheep/bird) and bosses are
		# ignored automatically. Guarded against a double-connect on re-setup.
		if not Events.enemy_killed.is_connected(Progression.record_bounty_kill):
			Events.enemy_killed.connect(Progression.record_bounty_kill)

	## Only the Guide is present at world start — and the world begins with NO houses at
	## all. The Guide greets the player on the open ground, then a few seconds later
	## breaks ground and raises its OWN cabin in view. Everyone else must EARN their way
	## in (see _check_arrivals) and each newcomer builds their own themed home on a free
	## plot, so the town literally grows out of empty ground as you play.
	func spawn_village(center_bx: int) -> void:
		_center_bx = center_bx
		# Building plots flank the spawn, alternating sides and stepping outward so the
		# houses never overlap (each hut is ≤ 9 tiles wide; plots sit ≥ 12 apart).
		# The RIGHT-side slots start at +19 (not +15) so the widest variant of the FIRST
		# right slot clears the Guide's own cabin at +7 — a +15 right slot's interior
		# (center+12 … +18) overlapped the Guide's lamppost/eave at +13, so the Merchant
		# moving in there used to clear the Guide's street lamp.
		_house_slots = [center_bx - 13, center_bx + 19, center_bx - 27,
						center_bx + 33, center_bx - 41]
		# The Guide greets the player from a few tiles to the SIDE (never on their head).
		var guide_plot : int = center_bx + 7
		_guide = _spawn_npc("guide", guide_plot)
		_arrived["guide"] = true
		_plot_of["guide"] = guide_plot
		# Track the Guide as a permanent resident so the anti-disappear watchdog can
		# re-raise it if it is ever lost (kept distinct from outlying-village residents).
		_register_resident("home:guide", "guide", guide_plot, guide_plot, _guide)
		_guide.say("Bem-vindo a Core-9, colono.")
		# The spawn starts as bare ground — the Guide raises its cabin a few seconds in,
		# so the very first thing the player sees is the town being BUILT, not a prefab.
		_delayed_guide_build(guide_plot)
		# A warm campfire marks the town square so the (still houseless) spawn reads as a
		# deliberate settlement site rather than barren ground.
		_add_town_center()
		# Lay out (but DON'T yet populate) the four outlying villages relative to HOME.
		_init_villages()

	## After a short beat (the player gets to see the empty ground + meet the Guide), the
	## Guide announces it and raises its own cabin in view.
	func _delayed_guide_build(plot: int) -> void:
		_after_build_delay(GUIDE_BUILD_DELAY,_raise_guide_home.bind(plot))

	# Construction belongs to this village. Pausing freezes the work and leaving
	# the world also frees pending timers, including their callbacks.
	func _after_build_delay(delay: float, action: Callable) -> void:
		var timer := Timer.new()
		timer.one_shot = true
		timer.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(timer)
		timer.timeout.connect(action)
		timer.timeout.connect(timer.queue_free)
		timer.start(delay)

	func _raise_guide_home(plot: int) -> void:
		if chunk_manager == null or not is_inside_tree():
			return
		if is_instance_valid(_guide):
			_guide.say(HOUSE_THEMES["guide"]["line"])
		_build_house_staged(plot, "guide")

	## A campfire at the spawn column marks the future town square before any houses
	## exist. Each house brings its OWN street lamppost as it is built (see
	## _build_house_staged), so lighting grows with the settlement.
	func _add_town_center() -> void:
		if chunk_manager == null:
			return
		var surf : int = generator.get_surface_row(_center_bx)
		chunk_manager.set_block(_center_bx, surf - 1, Blocks.CAMPFIRE)

	## A short walk-through post topped with a torch, set in the gap beside a hut so the
	## street is warmly lit and looks tended. Uses the NON-SOLID trunk block so it never
	## snags the player; the torch casts a real chunk-tied light (see ChunkManager).
	func _place_lamppost(lx: int) -> void:
		if chunk_manager == null:
			return
		var surf : int = generator.get_surface_row(lx)
		for dy in range(1, 4):
			chunk_manager.set_block(lx, surf - dy, Blocks.TREE_TRUNK)  # walk-through post
		chunk_manager.set_block(lx, surf - 4, Blocks.TORCH_BLOCK)      # lamp on top

	func _spawn_npc(type: String, bx: int) -> NPC:
		var surf := generator.get_surface_row(bx)
		var npc := NPC.new()
		npc.setup(type, chunk_manager, self)
		npc.home_bx = bx            # villager settles around this house
		npc.global_position = Vector2(
			bx * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5,
			(surf - 2) * Blocks.BLOCK_SIZE)
		add_child(npc)
		return npc

	# ── Outlying villages + anti-disappear watchdog ─────────────────────────────────
	## Lays out the four extra settlements at HOME ± {700, 1400} (block-x). They start
	## UNPOPULATED — _populate_tick fills each one once the player wanders within
	## VILLAGE_SPAWN_DIST tiles of its centre. A sibling agent raises the huts at these
	## same centres in StructureGenerator, so the NPCs move into pre-built houses.
	func _init_villages() -> void:
		_villages.clear()
		for i in range(VILLAGE_OFFSETS.size()):
			var roster : Array = []
			if i < VILLAGE_ROSTERS.size():
				roster = VILLAGE_ROSTERS[i]
			_villages.append({
				"center": _center_bx + int(VILLAGE_OFFSETS[i]),
				"roster": roster,
				"spawned": false,
			})

	## Records a villager the watchdog must keep alive: if its node is ever freed/lost,
	## _populate_tick re-spawns it at `plot` with leash anchor `home`. `key` is unique
	## (e.g. "home:guide", "v2:nomade:1") so home + outlying residents never collide.
	func _register_resident(key: String, type: String, plot: int, home: int, node: NPC = null) -> void:
		_resident_of[key] = { "type": type, "plot": plot, "home": home, "node": node }

	## Player column in blocks (0 if the player isn't available yet).
	func _player_bx() -> int:
		var p = player
		if p == null:
			p = get_tree().get_first_node_in_group("player")
		if p == null or not is_instance_valid(p):
			return 0x7fffffff   # "infinitely far" — no village spawns until we have a player
		return int(round(p.global_position.x / Blocks.BLOCK_SIZE))

	## Throttled from _process. Two jobs:
	##   (1) populate any outlying village the player has come near (once only), and
	##   (2) act as the anti-disappear WATCHDOG — re-spawn any tracked resident (home or
	##       outlying) whose node has gone missing, at its own plot near its own camp.
	## This is what guarantees village NPCs PERSIST: even if one is somehow freed or
	## lost, it returns to its house instead of vanishing for good.
	func _populate_tick(dt: float) -> void:
		if generator == null:
			return
		_pop_t -= dt
		if _pop_t > 0.0:
			return
		_pop_t = 1.0
		var pbx : int = _player_bx()
		# (1) Populate a nearby, not-yet-spawned outlying village.
		for vi in range(_villages.size()):
			var v : Dictionary = _villages[vi]
			if v["spawned"]:
				continue
			if absi(pbx - int(v["center"])) <= VILLAGE_SPAWN_DIST:
				_spawn_outlying_village(vi)
		# (2) Watchdog: re-spawn any resident whose node was lost. Home residents are
		# always restored; outlying residents only while their village is "spawned"
		# (so we never resurrect a village the player has never visited).
		for key in _resident_of:
			var rec : Dictionary = _resident_of[key]
			var node = rec.get("node", null)
			if node != null and is_instance_valid(node):
				continue
			# Lost (or never made). Skip outlying residents until their village is live.
			if key.begins_with("v") and not _village_is_spawned_for(key):
				continue
			var fresh := _spawn_npc(String(rec["type"]), int(rec["plot"]))
			fresh.home_bx = int(rec["home"])
			rec["node"] = fresh
			_resident_of[key] = rec

	## True if the outlying village owning resident `key` ("v<idx>:...") is populated.
	func _village_is_spawned_for(key: String) -> bool:
		var parts : PackedStringArray = key.split(":")
		if parts.size() < 1 or not parts[0].begins_with("v"):
			return false
		var idx : int = int(parts[0].substr(1))
		if idx < 0 or idx >= _villages.size():
			return false
		return bool(_villages[idx]["spawned"])

	## Populates ONE outlying village: spreads its roster across hut plots stepping out
	## from the village centre (matching the sibling-built huts' spacing), leashes each
	## NPC to its OWN hut column, and registers each as a watchdog resident so they
	## persist. Idempotent via the village's "spawned" flag (set here) so the proximity
	## check can't double-spawn it.
	func _spawn_outlying_village(vi: int) -> void:
		if vi < 0 or vi >= _villages.size():
			return
		var v : Dictionary = _villages[vi]
		if v["spawned"]:
			return
		v["spawned"] = true
		var center : int = int(v["center"])
		var roster : Array = v["roster"]
		# Plots alternate around the centre (centre, +S, -S, +2S, ...) so huts don't pile
		# on one column — the same outward-stepping pattern the home village uses.
		for i in range(roster.size()):
			var step : int = (i + 1) / 2
			var sign_i : int = 1 if (i % 2 == 1) else -1
			var plot : int = center + (0 if i == 0 else sign_i * step * VILLAGE_HUT_SPACING)
			var type : String = String(roster[i])
			var npc := _spawn_npc(type, plot)
			_register_resident("v%d:%s:%d" % [vi, type, i], type, plot, plot, npc)
		Events.toast.emit("Você encontrou um povoado de fronteira.", Color("#cad08a"))

	## Computes a proper little side-view cottage at block-x `cx`, THEMED to the NPC
	## `type` (HOUSE_THEMES drives the wall + floor material and the furniture loadout):
	## a solid themed floor, two solid themed side walls, a solid themed ceiling row, a
	## believable stepped/pitched ROOF on that ceiling, a real 2-tall DOORWAY on BOTH
	## walls (closed, solid DOOR cells — an entrance AND an exit), a warm WINDOW high on
	## each wall, and a FURNISHED interior (a torch for light + the theme's solid
	## furnishings standing ON the floor). Footprint + roof come from `_hut_variant`, so
	## huts read as individual buildings — yet every one still satisfies is_valid_house()
	## (enclosed, ≥ light + furniture, ≥ HOUSE_MIN_INTERIOR open tiles).
	##
	## The result is SPLIT into two build stages so a house can rise visibly: "shell"
	## (floor + walls + ceiling + doors) then "finish" (windows + roof + furniture). It
	## also returns the interior cells to clear to AIR first (so terrain/trees can't leave
	## gaps), the door cells (a CLOSED door counts as enclosure, so the room stays valid
	## even mid-swing), and the footprint half-width.
	## Returns { "shell"/"finish": Array of [Vector2i, id], "interior": Array[Vector2i],
	##           "doors": Array[Vector2i], "half_w": int }.
	func _hut_layout(cx: int, type: String = "guide") -> Dictionary:
		var s := generator.get_surface_row(cx)
		var v := _hut_variant(cx)
		var half_w : int = v["half_w"]          # interior half-width (2 or 3)
		var ih : int = v["height"]              # interior height in tiles (4 or 5)
		var theme : Dictionary = HOUSE_THEMES.get(type, HOUSE_THEMES["guide"])
		var wall_id : int  = theme["wall"]
		var floor_id : int = theme["floor"]

		var left : int = cx - half_w - 1        # left wall column
		var right : int = cx + half_w + 1       # right wall column
		var floor_y : int = s                   # solid floor row
		var ceil_y : int = s - ih - 1           # solid ceiling row (roof rests on it)

		# A real door on BOTH walls — an entrance AND an exit, as requested. Each is a
		# 2-tall closed doorway directly above the floor; a CLOSED door still seals the
		# room for is_valid_house(), so the house stays valid even mid-swing.
		var doors : Array = [
			Vector2i(left,  floor_y - 1), Vector2i(left,  floor_y - 2),
			Vector2i(right, floor_y - 1), Vector2i(right, floor_y - 2),
		]

		var shell : Array = []      # foundation + walls + ceiling + doors (Stage A)
		var finish : Array = []     # windows + roof + furniture (Stage B)
		var interior : Array = []

		# ── Solid shell: themed floor, themed ceiling, and the two themed side walls ─
		for x in range(left, right + 1):
			shell.append([Vector2i(x, floor_y), floor_id])   # solid floor
			shell.append([Vector2i(x, ceil_y),  wall_id])    # solid ceiling
		# Walls run from just under the ceiling down to just above the floor. The door
		# cells (both walls) get a (closed, solid) DOOR; the rest is the theme wall.
		for y in range(ceil_y + 1, floor_y):
			for wx in [left, right]:
				var cell := Vector2i(wx, y)
				if cell in doors:
					shell.append([cell, Blocks.DOOR_CLOSED])
				else:
					shell.append([cell, wall_id])

		# ── A warm lit WINDOW high on each side wall, ABOVE the two door cells. Solid,
		# so the room still seals; placed in the FINISH stage so it appears with the
		# trimmings rather than on the bare shell. Only if wall remains above the door.
		var win_row : int = floor_y - 3
		if win_row > ceil_y:
			for wx in [left, right]:
				if not (Vector2i(wx, win_row) in doors):
					finish.append([Vector2i(wx, win_row), Blocks.WINDOW])

		# ── Believable pitched roof, resting ON the ceiling row (decor only — it sits
		# OUTSIDE the flood-filled interior, so is_valid_house() is unaffected). Part of
		# the finish stage. ─────────────────────────────────────────────────────────
		_add_roof(finish, cx, left, right, ceil_y, v["roof"])

		# ── Interior furnishings on the floor row (floor_y - 1), from the NPC's THEME
		# loadout. The leading TORCH is the guaranteed light; at least one solid
		# FURNITURE block guarantees validation. Both doorway-side cells (left+1 and
		# right-1) are reserved so the path in AND out stays clear. ──────────────────
		var fy : int = floor_y - 1
		var inner : Array = []
		for x in range(left + 2, right - 1):      # skip the cell beside EACH door
			inner.append(x)
		var loadout : Array = theme["furniture"]
		for i in range(loadout.size()):
			if i >= inner.size():
				break
			finish.append([Vector2i(inner[i], fy), loadout[i]])

		# ── Interior = the open box between the walls, below the ceiling, down to and
		# INCLUDING the floor-furniture row. Cleared to AIR before blocks are placed.
		for y in range(ceil_y + 1, floor_y):
			for x in range(left + 1, right):
				interior.append(Vector2i(x, y))
		return { "shell": shell, "finish": finish, "interior": interior,
				 "doors": doors, "half_w": half_w }

	## Deterministic per-plot FOOTPRINT recipe so a hut always looks identical across
	## reloads yet differs from its neighbours: it picks the room's width, height and
	## roof flourish. (Wall/floor material, furniture and the two doorways come from the
	## NPC's HOUSE_THEME, not from here.) Hashed from `cx` (mixed with the world seed if
	## the generator exposes one) so the whole town isn't a row of clones.
	func _hut_variant(cx: int) -> Dictionary:
		var seed_mix : int = 0
		if generator != null and "_seed" in generator:
			seed_mix = int(generator._seed)
		var h : int = abs((cx * 2654435761) ^ (seed_mix * 40503))
		var roof : int = h % 3
		var half_w : int = 2 + ((h >> 3) % 2)        # 2 or 3 → 5- or 7-wide room
		var height : int = 4 + ((h >> 5) % 2)        # 4 or 5 tiles tall inside
		return { "half_w": half_w, "height": height, "roof": roof }

	## Lays a decorative PITCHED GABLE roof on top of the solid ceiling row at
	## `ceil_y`, spanning walls [left, right] centred on `cx`. A WOOD eave course
	## (overhanging both walls) carries a PLANK body that narrows to a WOOD ridge —
	## a real house silhouette instead of a flat-topped box. Every cell is purely
	## cosmetic and sits ABOVE the sealed interior, so it never affects validation.
	## The variant adds a rooftop flourish for skyline variety:
	##   0 — a brick-ish chimney rising from the gable end,
	##   1 — a clean ridge cap,
	##   2 — a glowing rooftop lantern at the peak.
	func _add_roof(blocks: Array, cx: int, left: int, right: int, ceil_y: int, roof: int) -> void:
		# Overhanging WOOD eave course (a brown fascia board under the red roof).
		for x in range(left - 1, right + 2):
			blocks.append([Vector2i(x, ceil_y - 1), Blocks.WOOD])
		# Pitched body in uniform terracotta ROOF shingle, narrowing one tile per side
		# each course toward the ridge — a clean red gable instead of banded planks.
		var ridge_y : int = ceil_y - 1
		for r in range(1, 4):
			var y : int = ceil_y - 1 - r
			var x0 : int = left + (r - 1)
			var x1 : int = right - (r - 1)
			if x0 > x1:
				break
			for x in range(x0, x1 + 1):
				blocks.append([Vector2i(x, y), Blocks.ROOF])
			ridge_y = y
		# Rooftop flourish.
		match roof:
			0:   # chimney rising from near the gable end
				var chx : int = left + 1
				blocks.append([Vector2i(chx, ceil_y - 3), Blocks.PLANK])
				blocks.append([Vector2i(chx, ceil_y - 4), Blocks.WOOD])
			2:   # glowing rooftop lantern at the ridge peak
				blocks.append([Vector2i(cx, ridge_y - 1), Blocks.TORCH_BLOCK])
			_:   # clean wood ridge cap
				blocks.append([Vector2i(cx, ridge_y - 1), Blocks.WOOD])

	## Raises a themed house at plot `cx` in TWO VISIBLE STAGES so the player watches it
	## go up: first the foundation + themed walls + doors (an enclosed shell), then a
	## beat later the windows, roof, themed furniture and a street lamppost. Each stage
	## force-clears + force-places its cells, so the finished room is always gap-free
	## and valid. Fire-and-forget (called WITHOUT await); it yields on its own timer
	## between the two stages.
	func _build_house_staged(cx: int, type: String) -> void:
		if chunk_manager == null:
			return
		var layout := _hut_layout(cx, type)
		# Stage A — clear the footprint, back it with wood, raise the shell + doors.
		for c in layout["interior"]:
			var ic: Vector2i = c
			chunk_manager.set_block(ic.x, ic.y, Blocks.AIR)
			# Warm wood backing behind the interior so the room reads as an enclosed
			# cabin, not a frame you see the sky through.
			chunk_manager.set_wall_at(ic.x, ic.y, ChunkManager.WALL_WOOD)
		for entry in layout["shell"]:
			var pos: Vector2i = entry[0]
			chunk_manager.set_block(pos.x, pos.y, entry[1])
		# Register this hut's door cells (placed CLOSED above) for the door manager.
		for d in layout["doors"]:
			_doors[d] = false
		_build_puff(cx)
		_after_build_delay(0.6,_finish_house.bind(cx,layout))

	func _finish_house(cx: int, layout: Dictionary) -> void:
		if chunk_manager == null or not is_inside_tree():
			return
		# Stage B — the trimmings: windows, roof, furniture, and a lamppost out front.
		for entry2 in layout["finish"]:
			var p2: Vector2i = entry2[0]
			chunk_manager.set_block(p2.x, p2.y, entry2[1])
		_place_lamppost(cx + int(layout["half_w"]) + 3)
		_build_puff(cx)

	## A small burst of dust over a plot to sell the "construction" moment, reusing the
	## existing hit_fx particle channel (no new assets) plus a tiny camera nudge.
	func _build_puff(cx: int) -> void:
		var s := generator.get_surface_row(cx)
		var wp := Vector2(cx * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5,
						  (s - 2) * Blocks.BLOCK_SIZE)
		Events.hit_fx.emit(wp, Color("#caa977"))
		Events.camera_shake.emit(0.5)

	## Builds a themed house at `cx` INSTANTLY (no staging) — used when restoring a
	## save, where the town should simply already exist. Idempotent: force-places over
	## whatever occupied each cell.
	func _build_house_now(type: String, cx: int) -> void:
		if chunk_manager == null:
			return
		var layout := _hut_layout(cx, type)
		for c in layout["interior"]:
			var ic: Vector2i = c
			chunk_manager.set_block(ic.x, ic.y, Blocks.AIR)
			chunk_manager.set_wall_at(ic.x, ic.y, ChunkManager.WALL_WOOD)
		for entry in layout["shell"]:
			var p1: Vector2i = entry[0]
			chunk_manager.set_block(p1.x, p1.y, entry[1])
		for entry2 in layout["finish"]:
			var p2: Vector2i = entry2[0]
			chunk_manager.set_block(p2.x, p2.y, entry2[1])
		for d in layout["doors"]:
			_doors[d] = false
		_place_lamppost(cx + int(layout["half_w"]) + 3)

	# ── Housing validation ───────────────────────────────────────────────────────
	## Terraria-style room check (pragmatic): from a candidate origin we flood-fill
	## the open interior and verify it is (a) reasonably sized, (b) fully enclosed
	## by solid blocks/walls (the flood never escapes the scan box), (c) has a light
	## source, and (d) has at least one furniture block touching the interior.
	## Returns true if `origin_bx` anchors a valid house.
	func is_valid_house(origin_bx: int) -> bool:
		if chunk_manager == null:
			return false
		var s := generator.get_surface_row(origin_bx)
		# Seed the flood-fill from just under the roof, inside the hut.
		var start_p := Vector2i(origin_bx, s - 2)
		if chunk_manager.get_block(start_p.x, start_p.y) != Blocks.AIR:
			# Try a small neighbourhood for an air pocket to start from.
			var found := false
			for dy in range(-3, 1):
				for dx in range(-2, 3):
					if chunk_manager.get_block(origin_bx + dx, s - 2 + dy) == Blocks.AIR:
						start_p = Vector2i(origin_bx + dx, s - 2 + dy)
						found = true
						break
				if found: break
			if not found:
				return false

		var min_x := origin_bx - HOUSE_SCAN_W
		var max_x := origin_bx + HOUSE_SCAN_W
		var min_y := s - HOUSE_SCAN_H - 2
		var max_y := s + 1
		var open : Dictionary = {}      # Vector2i -> true (interior air tiles)
		var stack : Array = [start_p]
		var leaked := false
		while not stack.is_empty():
			var p: Vector2i = stack.pop_back()
			if open.has(p):
				continue
			if p.x < min_x or p.x > max_x or p.y < min_y or p.y > max_y:
				leaked = true            # flood escaped the box → not enclosed
				break
			if _is_solid_house_block(chunk_manager.get_block(p.x, p.y)):
				continue                 # wall/floor — stop here
			open[p] = true
			stack.append(Vector2i(p.x + 1, p.y))
			stack.append(Vector2i(p.x - 1, p.y))
			stack.append(Vector2i(p.x, p.y + 1))
			stack.append(Vector2i(p.x, p.y - 1))
			if open.size() > 400:        # safety cap
				break

		if leaked or open.size() < HOUSE_MIN_INTERIOR:
			return false

		# Light source + furniture: scan the solid shell + interior for the markers.
		var has_light := false
		var has_furniture := false
		for p in open:
			for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var b: int = chunk_manager.get_block(p.x + d.x, p.y + d.y)
				if b in LIGHTS:
					has_light = true
				if b in FURNITURE:
					has_furniture = true
		return has_light and has_furniture

	func _is_solid_house_block(id: int) -> bool:
		# Walls/floor count as enclosure. Non-solid furnishings (torch/campfire) do
		# NOT seal a room, matching Terraria — but our furniture blocks are solid.
		# A DOOR counts as enclosure in BOTH states (Terraria treats doors as walls
		# for housing): this keeps is_valid_house() passing even during the brief
		# moment a door is auto-opened while an NPC/player passes through.
		if id == Blocks.DOOR_CLOSED or id == Blocks.DOOR_OPEN:
			return true
		return id != Blocks.AIR and id != Blocks.WATER and Blocks.is_solid(id)

	## Returns the block-x of an unoccupied, currently-valid house, or a sentinel
	## (INT32_MAX) if none is available right now.
	func _find_open_house() -> int:
		var used : Array = []
		for n in get_tree().get_nodes_in_group("npcs"):
			used.append(int(round(n.global_position.x / Blocks.BLOCK_SIZE)))
		for sx in _house_slots:
			var taken := false
			for ux in used:
				if absi(ux - sx) <= 4:
					taken = true
					break
			if not taken and is_valid_house(sx):
				return sx
		# Also let the PLAYER's own buildings count: probe a window around spawn.
		for off in range(-40, 41, 5):
			var cand := _center_bx + off
			var near := false
			for sx2 in _house_slots:
				if absi(sx2 - cand) <= 4:
					near = true
			if near:
				continue
			var occupied := false
			for ux2 in used:
				if absi(ux2 - cand) <= 4:
					occupied = true
			if not occupied and is_valid_house(cand):
				return cand
		return 0x7fffffff

	# ── Arrival conditions (mapped to existing systems) ──────────────────────────
	func _condition_met(type: String) -> bool:
		match type:
			"merchant":
				return player != null and player.inventory != null \
					and player.inventory.count_item("coin") >= 50
			"nurse":
				# After a HP milestone (a Life Crystal raised base HP above the 100
				# starting value) OR after the first boss.
				return Progression.boss_count >= 1 \
					or (player != null and player.base_max_hp > 100)
			"arms_dealer":
				return player != null and player.inventory != null \
					and (_owns_any(["bow", "iron_bow", "musket", "adamantite_repeater"]) \
						or player.inventory.count_item("bullet") >= 10 \
						or player.inventory.count_item("wooden_arrow") >= 20)
			"engineer":
				return Progression.blocks_mined >= 80 or Progression.boss_count >= 1
			"wizard":
				return Progression.hardmode or Progression.boss_count >= 2
		return false

	func _owns_any(ids: Array) -> bool:
		if player == null or player.inventory == null:
			return false
		for id in ids:
			if player.inventory.count_item(id) > 0:
				return true
		return false

	func _check_arrivals() -> void:
		for type in ARRIVALS:
			if _arrived.get(type, false):
				continue
			if not _condition_met(type):
				continue
			var plot := _free_plot()
			if plot == 0x7fffffff:
				return   # every plot is claimed (5 plots for 5 arrivals — shouldn't hit)
			# Claim the plot + mark arrived BEFORE the (async) build so the next check
			# can't hand the same plot to someone else mid-construction.
			_arrived[type] = true
			_plot_of[type] = plot
			var npc := _spawn_npc(type, plot)
			# Track as a home-village resident so the watchdog re-raises it if lost.
			_register_resident("home:" + type, type, plot, plot, npc)
			Events.npc_arrived.emit(type, npc.npc_name)
			Events.toast.emit(npc.npc_name + " chegou e começou a erguer sua casa!", Color("#88ffcc"))
			npc.say(HOUSE_THEMES.get(type, {}).get("line", "Vou construir minha casa aqui!"))
			_build_house_staged(plot, type)   # the newcomer builds their own themed home
			return   # one arrival per check keeps it from popping in bursts

	## First building plot not yet claimed by a townsperson, or INT32_MAX if none.
	func _free_plot() -> int:
		var taken : Array = _plot_of.values()
		for sx in _house_slots:
			if not (int(sx) in taken):
				return int(sx)
		return 0x7fffffff

	# ── Persistence ──────────────────────────────────────────────────────────────
	## Snapshot of which NPCs have arrived (positions are derived; types suffice).
	## Also carries the repeatable-bounty state: World.gd saves this block verbatim, and
	## it's the only save hook reachable without editing World.gd, so bounties ride along.
	func get_state() -> Dictionary:
		# Indices of outlying villages the player has already populated, so they are
		# restored on load (the home village + its arrivals ride in "arrived").
		var spawned_villages : Array = []
		for i in range(_villages.size()):
			if _villages[i]["spawned"]:
				spawned_villages.append(i)
		return { "arrived": _arrived.keys(), "center": _center_bx,
				 "bounties": Progression.bounties_state(),
				 "villages": spawned_villages }

	## Restores arrived NPCs from a save. Re-spawns any non-guide townsfolk that
	## had moved in (the guide is always (re)spawned by spawn_village first).
	func apply_state(data: Dictionary) -> void:
		# Restore repeatable-bounty state saved alongside the town (see get_state).
		var bsave = data.get("bounties", {})
		if bsave is Dictionary:
			Progression.apply_bounties_state(bsave)
		var arrived: Array = data.get("arrived", [])
		var next_i : int = 0
		for type in arrived:
			if type == "guide" or _arrived.get(type, false):
				continue
			# Re-assign the same plot order used live, and rebuild the themed house
			# INSTANTLY (the town should just already exist when a save loads).
			var plot : int = _center_bx + 60 + next_i * 12   # safe fallback, far from spawn
			if next_i < _house_slots.size():
				plot = int(_house_slots[next_i])
			next_i += 1
			_arrived[type] = true
			_plot_of[type] = plot
			_build_house_now(type, plot)
			var rnpc := _spawn_npc(type, plot)
			_register_resident("home:" + type, type, plot, plot, rnpc)

		# Restore any outlying villages the player had already discovered, so a loaded
		# save has the same populated frontier camps it had when saved. _init_villages()
		# already ran (spawn_village is called before apply_state).
		var saved_villages = data.get("villages", [])
		if saved_villages is Array:
			for vidx in saved_villages:
				_spawn_outlying_village(int(vidx))

	func _process(dt: float) -> void:
		_door_tick(dt)
		# Populate nearby outlying villages + keep every tracked resident alive.
		_populate_tick(dt)
		_arrival_t -= dt
		if _arrival_t <= 0.0:
			_arrival_t = 3.5
			_check_arrivals()
		_saga_t -= dt
		if _saga_t <= 0.0:
			_saga_t = 50.0
			Events.toast.emit(SAGA[_saga_i % SAGA.size()], Color("#bfae8a"))
			_saga_i += 1

	# ── Door auto-open manager ─────────────────────────────────────────────────────
	## Each scan: gather the actors that may open a door (the player — found via its
	## "player" group, so Player.gd is untouched — and every villager in group
	## "npcs"), then for each tracked door cell, open it (swap CLOSED→OPEN, which is
	## non-solid so they can pass) when an actor is within DOOR_OPEN_DIST tiles, and
	## close it (OPEN→CLOSED) once everyone is beyond DOOR_CLOSE_DIST (hysteresis
	## prevents flicker). If the player mined a door away we drop it from tracking.
	func _door_tick(dt: float) -> void:
		if chunk_manager == null or _doors.is_empty():
			return
		_door_t -= dt
		if _door_t > 0.0:
			return
		_door_t = DOOR_TICK

		var actors : Array = []
		var p = player
		if p == null:
			p = get_tree().get_first_node_in_group("player")
		if p != null and is_instance_valid(p):
			actors.append(p.global_position)
		for n in get_tree().get_nodes_in_group("npcs"):
			if is_instance_valid(n):
				actors.append(n.global_position)

		var bs := float(Blocks.BLOCK_SIZE)
		# Nearest actor distance (tiles) to each DOORWAY, keyed by column. A doorway is
		# opened/closed as a UNIT: the player's collision origin is its top-left corner,
		# so when it walks into a door from one side its lower cell can sit just past
		# DOOR_OPEN_DIST while the upper cell is well inside it. Judging both cells by the
		# column's CLOSEST cell stops a door from opening on one side only (the bug where
		# the foot-level cell stayed shut, blocking passage from in→out or out→in).
		var col_near : Dictionary = {}
		for cell in _doors:
			var dcc: Vector2i = cell
			var center := Vector2((dcc.x + 0.5) * bs, (dcc.y + 0.5) * bs)
			for ap in actors:
				var d: float = ap.distance_to(center) / bs   # distance in tiles
				if not col_near.has(dcc.x) or d < col_near[dcc.x]:
					col_near[dcc.x] = d
		var stale : Array = []
		for cell in _doors:
			var dc: Vector2i = cell
			var cur: int = chunk_manager.get_block(dc.x, dc.y)
			# A door the player removed/replaced is no longer ours to manage.
			if cur != Blocks.DOOR_CLOSED and cur != Blocks.DOOR_OPEN:
				stale.append(dc)
				continue
			var is_open: bool = _doors[dc]
			var nearest: float = col_near.get(dc.x, INF)
			if not is_open and nearest <= DOOR_OPEN_DIST:
				chunk_manager.set_block(dc.x, dc.y, Blocks.DOOR_OPEN)
				_doors[dc] = true
			elif is_open and nearest > DOOR_CLOSE_DIST:
				chunk_manager.set_block(dc.x, dc.y, Blocks.DOOR_CLOSED)
				_doors[dc] = false
		for dc2 in stale:
			_doors.erase(dc2)

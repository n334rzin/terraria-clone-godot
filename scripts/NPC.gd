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
var _chatter_cd : float = 4.0     # throttles ambient idle lines

# ── Combat / help tuning (per role, set in _configure) ─────────────────────────
var _atk_range    : float = 190.0
var _atk_damage   : int   = 9
var _atk_interval : float = 1.3
var _proj_color   : Color = Color(0.7, 1.0, 0.8)
var _atk_cd       : float = 0.0
var _help_interval: float = 14.0
var _help_cd      : float = 6.0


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
				"Antes do Cataclismo de Silício, máquinas mantinham o Núcleo estável.",
				"Quando o Núcleo rachou, elas enlouqueceram — viraram os guardiões.",
				"Forje uma fornalha pro ferro, depois uma bigorna pro ouro.",
				"Eu cubro você com tiros. Vá fundo e quebre os três guardiões.",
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
				"Dizem que o Núcleo purificado devolve a luz ao mundo.",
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
				"Cajados de gelo retardam até os guardiões. Útil, muito útil.",
				"O Núcleo sussurra. Eu ouço. Você deveria ouvir também.",
			]
			shop = [
				{ "id": "spark_wand",   "price": 120 },
				{ "id": "frost_staff",  "price": 320 },
				{ "id": "potion_magic", "price": 24 },
				{ "id": "mana_crystal", "price": 200 },
			]
		_:
			npc_type = "guide"
			npc_name = "Guia"
			_color = Color("#55cc88")
			_atk_range = 170.0; _atk_damage = 8; _atk_interval = 1.3
			_proj_color = Color(0.6, 1.0, 0.7); _help_interval = 12.0
			dialogue = [
				"Bem-vindo, viajante. Este mundo foi partido pelo Cataclismo de Silício.",
				"Três guardiões protegem os fragmentos do Núcleo lá no fundo.",
				"Use a picareta nos minérios e o machado nas árvores.",
				"À noite saem monstros — acenda tochas e fique perto de nós.",
				"Eu te abençôo com vigor enquanto estiver por perto.",
			]
			shop = []


func _ready() -> void:
	add_to_group("npcs")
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

	# ── Movement: face/hold near a foe, otherwise wander ────────────────────────
	if foe != null:
		var dir := signf(foe.global_position.x - global_position.x)
		# Keep a little distance so the villager kites rather than body-blocks.
		var gap : float = absf(foe.global_position.x - global_position.x)
		velocity.x = (dir if gap > 90.0 else -dir) * 30.0
		_wander_dir = dir
		if _atk_cd <= 0.0:
			_atk_cd = _atk_interval
			_fire_at(foe)
	else:
		_wander_t -= dt
		if _wander_t <= 0.0:
			_wander_t = randf_range(1.5, 4.0)
			# Stay near home: if we've strayed too far, head back; else amble freely —
			# so villagers settle around their houses instead of drifting off.
			var from_home := (global_position.x / Blocks.BLOCK_SIZE) - float(home_bx)
			if home_bx > -99999 and absf(from_home) > 6.0:
				_wander_dir = -signf(from_home)
			else:
				_wander_dir = [-1.0, 0.0, 1.0][randi() % 3]
		velocity.x = _wander_dir * 35.0

	move_and_slide()
	if is_on_wall():
		_wander_dir = 0.0

	# ── Role-specific help to the player ────────────────────────────────────────
	if _help_cd <= 0.0 and _player != null and not _player.is_dead \
	   and _player.global_position.distance_to(global_position) < 220.0:
		_help_cd = _help_interval
		_do_help()

	# Ambient idle chatter: murmur a flavour/lore line as a comic bubble when the
	# player is nearby and nothing's attacking — gives the village a lived-in feel.
	_chatter_cd -= dt
	if _chatter_cd <= 0.0:
		_chatter_cd = randf_range(11.0, 20.0)
		if foe == null and _player != null and not _player.is_dead \
		   and _player.global_position.distance_to(global_position) < 150.0:
			say(random_line())

	if _use_sprite:
		var moving := absf(velocity.x) > 4.0
		var anim := "walk" if moving else "idle"
		if _sprite.animation != anim:
			_sprite.play(anim)
		if absf(velocity.x) > 1.0:
			_sprite.flip_h = velocity.x < 0.0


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


func random_line() -> String:
	if dialogue.is_empty():
		return "..."
	return dialogue[randi() % dialogue.size()]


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

	var _build_queue : Array = []   # block-x of hut plots, built one whole hut per tick
	var _build_t     : float = 0.2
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

	# Townsfolk that can move in once their condition + a valid house are met.
	# `cond` is evaluated in _condition_met(); order = arrival priority.
	const ARRIVALS := ["merchant", "nurse", "arms_dealer", "engineer", "wizard"]

	var _arrived : Dictionary = {}   # npc_type -> true once moved in
	var _house_slots : Array = []    # candidate house origin block-x positions
	var _arrival_t : float = 4.0     # throttles arrival checks
	const INSTANT_HUTS := 3          # starter huts built at frame 0 (rest are queued)

	# The villagers narrate their own slow attempt at sealing the Core. Pure
	# flavour — it never wins the game for the player, just adds living lore.
	const SAGA := [
		"Guia: o Cataclismo de Silício partiu o Núcleo do mundo em três.",
		"Cada fragmento despertou um guardião — Sentinela, Golem e o Olho.",
		"Os aldeões fortificaram o acampamento.",
		"Construa casas (paredes, luz e mobília) para atrair mais gente.",
		"Mercador: reunimos poções. Vamos tentar selar o Núcleo também.",
		"Os aldeões desceram às cavernas atrás da Sentinela...",
		"Rumores: a Sentinela foi avistada nas profundezas.",
		"Se você não selar o Núcleo, nós tentaremos — mas somos lentos.",
	]
	var _saga_i : int = 0
	var _saga_t : float = 12.0

	func setup(cm, gen: WorldGenerator, plyr = null) -> void:
		chunk_manager = cm
		generator     = gen
		player        = plyr

	## The Guide is always present; everyone else must EARN their way in. We also
	## plan a couple of starter houses near spawn so housing exists for newcomers.
	func spawn_village(center_bx: int) -> void:
		_center_bx = center_bx
		# Offset the guide a few tiles so it greets the player from BESIDE them, not
		# spawned right on the player's head at the shared spawn column.
		_spawn_npc("guide", center_bx + 3)
		_arrived["guide"] = true
		# Candidate house plots flank the spawn; the villagers slowly build them so
		# arriving NPCs always have a valid room waiting (the player can build more).
		_house_slots = [center_bx - 8, center_bx + 8, center_bx - 18, center_bx + 18,
						center_bx - 28]
		# Build the first three huts INSTANTLY so several valid houses exist within
		# a frame of world start; the remaining plots are QUEUED as whole huts and
		# raised one-per-tick by the villagers (~0.35s apart) so they look like they
		# are being built yet each completed hut is immediately a fully-valid room,
		# and the whole town stands within ~1 second of play.
		for i in range(_house_slots.size()):
			var sx: int = _house_slots[i]
			if i < INSTANT_HUTS:
				_build_house_now(sx)
			else:
				_build_queue.append(sx)
		_add_village_decor()

	## Lampposts down the village street: a short post topped with a torch in the gap
	## beside each hut, so the settlement is warmly lit and looks tended at night. The
	## post uses the NON-SOLID trunk block so it's pure decoration — a solid post here
	## would snag the player walking the street. Each torch casts a real, chunk-tied
	## light (see ChunkManager block lights).
	func _add_village_decor() -> void:
		if chunk_manager == null:
			return
		for sx in _house_slots:
			var lx : int = int(sx) + 5            # in the gap just past the hut's wall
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

	## Computes the full block list for a proper little side-view cottage at block-x
	## `cx`: a SOLID plank floor, two solid plank walls, a fully-solid plank ceiling
	## row, a believable stepped/pitched plank-and-wood ROOF sitting on that ceiling,
	## a real 2-tall DOORWAY (closed, solid DOOR cells set into one wall, NOT bare
	## planks) and a FURNISHED interior — a torch for light plus a couple of solid
	## furnishings (workbench / chest / furnace / anvil / alchemy table / campfire)
	## standing ON the floor, never floating. Size, roof shape and which furniture
	## go in are all derived deterministically from `cx` (via `_hut_variant`) so the
	## huts read as individual, lived-in buildings instead of identical clones — yet
	## every variant is built to still satisfy is_valid_house() (enclosed, ≥ light +
	## furniture, ≥ HOUSE_MIN_INTERIOR open tiles).
	##
	## Also returns the interior cells that must be cleared to AIR first (so terrain
	## or trees can never leave gaps / block the room) and the door cells so the door
	## manager can track + toggle them. A CLOSED door counts as enclosure, so the
	## room stays valid even mid-swing while a door is briefly auto-opened.
	## Returns { "blocks": Array of [Vector2i, id], "interior": Array[Vector2i],
	##           "doors": Array[Vector2i] }.
	func _hut_layout(cx: int) -> Dictionary:
		var s := generator.get_surface_row(cx)
		var v := _hut_variant(cx)
		var half_w : int = v["half_w"]          # interior half-width (2 or 3)
		var ih : int = v["height"]              # interior height in tiles (4 or 5)
		var door_right : bool = v["door_right"] # which wall holds the doorway

		var left : int = cx - half_w - 1        # left wall column
		var right : int = cx + half_w + 1       # right wall column
		var floor_y : int = s                   # solid floor row
		var ceil_y : int = s - ih - 1           # solid ceiling row (roof rests on it)
		var door_x : int = right if door_right else left

		var blocks : Array = []
		var interior : Array = []
		# Doorway = the two wall cells directly above the floor on the chosen wall.
		var doors : Array = [Vector2i(door_x, floor_y - 1), Vector2i(door_x, floor_y - 2)]

		# ── Solid shell: floor, ceiling, and the two side walls ─────────────────────
		for x in range(left, right + 1):
			blocks.append([Vector2i(x, floor_y), Blocks.PLANK])   # solid floor
			blocks.append([Vector2i(x, ceil_y),  Blocks.PLANK])   # solid ceiling
		# Walls run from just under the ceiling down to just above the floor. The two
		# door cells on the chosen wall get a (closed, solid) DOOR; the rest is plank.
		for y in range(ceil_y + 1, floor_y):
			for wx in [left, right]:
				var cell := Vector2i(wx, y)
				if cell in doors:
					blocks.append([cell, Blocks.DOOR_CLOSED])
				else:
					blocks.append([cell, Blocks.PLANK])

		# ── A warm lit WINDOW set into each side wall (eye level, skipping the
		# doorway). Windows are solid so the room still seals for is_valid_house();
		# appended AFTER the planks so they overwrite that wall cell. The glow makes
		# the cottages read as cosy lived-in homes instead of dark plank crates. ─────
		for wx in [left, right]:
			var win_row : int = floor_y - 2
			if Vector2i(wx, win_row) in doors:
				win_row = floor_y - 3          # door occupies this cell → set window higher
			blocks.append([Vector2i(wx, win_row), Blocks.WINDOW])

		# ── Believable roof, resting ON the solid ceiling row (decor only — it sits
		# OUTSIDE the flood-filled interior, so is_valid_house() is unaffected). The
		# stepped/pitched shapes give silhouette variety between huts. ───────────────
		_add_roof(blocks, cx, left, right, ceil_y, v["roof"])

		# ── Interior furnishings, standing ON the floor row (floor_y - 1). Always a
		# torch (light); plus solid furniture from the variant's loadout so the room
		# is both lit AND furnished. Placed left→right starting at the inner wall. ───
		var fy : int = floor_y - 1
		var slots : Array = []
		for x in range(left + 1, right):          # every inner floor cell, L→R
			slots.append(x)
		var loadout : Array = v["furniture"]      # ids to drop onto the floor
		# Reserve the cell beside the doorway so the path in/out stays clear.
		var blocked_x : int = (right - 1) if door_right else (left + 1)
		var fi : int = 0
		for x in slots:
			if x == blocked_x:
				continue
			if fi >= loadout.size():
				break
			blocks.append([Vector2i(x, fy), loadout[fi]])
			fi += 1

		# ── Interior = the open box between the walls, below the ceiling, down to and
		# INCLUDING the floor-furniture row. Cleared to AIR before blocks are placed.
		for y in range(ceil_y + 1, floor_y):
			for x in range(left + 1, right):
				interior.append(Vector2i(x, y))
		return { "blocks": blocks, "interior": interior, "doors": doors }

	## Deterministic per-plot recipe so a hut always looks identical across reloads
	## yet differs from its neighbours. Picks footprint, roof shape, doorway side and
	## an interior furniture loadout — always including at least one solid furniture
	## block so is_valid_house() keeps passing, with a torch added separately as the
	## guaranteed light source. Hashed from `cx` (mixed with the world seed if the
	## generator exposes one) so the whole town isn't a row of clones.
	func _hut_variant(cx: int) -> Dictionary:
		var seed_mix : int = 0
		if generator != null and "_seed" in generator:
			seed_mix = int(generator._seed)
		var h : int = abs((cx * 2654435761) ^ (seed_mix * 40503))
		var roof : int = h % 3
		var half_w : int = 2 + ((h >> 3) % 2)        # 2 or 3 → 5- or 7-wide room
		var height : int = 4 + ((h >> 5) % 2)        # 4 or 5 tiles tall inside
		var door_right : bool = ((h >> 7) & 1) == 1
		# A few hand-tuned furniture loadouts; the leading block is always a chest or
		# crafting station (solid furniture), so validation is guaranteed. A torch is
		# placed by _hut_layout regardless — these are the EXTRA furnishings.
		var menus : Array = [
			[Blocks.TORCH_BLOCK, Blocks.WORKBENCH, Blocks.CHEST],
			[Blocks.TORCH_BLOCK, Blocks.FURNACE,   Blocks.CHEST],
			[Blocks.TORCH_BLOCK, Blocks.WORKBENCH, Blocks.ANVIL],
			[Blocks.TORCH_BLOCK, Blocks.CHEST,     Blocks.ALCHEMY_TABLE],
			[Blocks.TORCH_BLOCK, Blocks.CAMPFIRE,  Blocks.WORKBENCH],
		]
		var furniture : Array = menus[(h >> 9) % menus.size()]
		return {
			"half_w": half_w, "height": height, "door_right": door_right,
			"roof": roof, "furniture": furniture,
		}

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

	## Builds a hut INSTANTLY (used for the first starter huts at world start, and
	## for each queued plot when its build tick fires).
	## Clears the footprint to AIR, then force-places every shell/furniture block
	## regardless of what occupied the cell, so the room is always enclosed.
	func _build_house_now(cx: int) -> void:
		if chunk_manager == null:
			return
		var layout := _hut_layout(cx)
		for c in layout["interior"]:
			var ic: Vector2i = c
			chunk_manager.set_block(ic.x, ic.y, Blocks.AIR)
			# Warm wood backing behind the interior so the room reads as an enclosed
			# cabin, not a frame you see the sky through.
			chunk_manager.set_wall_at(ic.x, ic.y, ChunkManager.WALL_WOOD)
		for entry in layout["blocks"]:
			var pos: Vector2i = entry[0]
			chunk_manager.set_block(pos.x, pos.y, entry[1])
		# Register this hut's door cells (placed CLOSED above) for the door manager.
		for d in layout["doors"]:
			var dc: Vector2i = d
			_doors[dc] = false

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
			var slot := _find_open_house()
			if slot == 0x7fffffff:
				# Condition met but no valid house — nudge the player (once-ish).
				if randf() < 0.5:
					Events.toast.emit("Alguém quer se mudar — construa uma casa válida! (parede, luz, mobília)", Color("#ffcc66"))
				return
			var npc := _spawn_npc(type, slot)
			_arrived[type] = true
			Events.npc_arrived.emit(type, npc.npc_name)
			Events.toast.emit(npc.npc_name + " mudou-se para a vila!", Color("#88ffcc"))
			npc.say("Lar, doce lar!")   # a little in-world moment as they settle in
			return   # one arrival per check keeps it from popping in bursts

	# ── Persistence ──────────────────────────────────────────────────────────────
	## Snapshot of which NPCs have arrived (positions are derived; types suffice).
	func get_state() -> Dictionary:
		return { "arrived": _arrived.keys(), "center": _center_bx }

	## Restores arrived NPCs from a save. Re-spawns any non-guide townsfolk that
	## had moved in (the guide is always (re)spawned by spawn_village first).
	func apply_state(data: Dictionary) -> void:
		var arrived: Array = data.get("arrived", [])
		for type in arrived:
			if type == "guide" or _arrived.get(type, false):
				continue
			var slot := _find_open_house()
			if slot == 0x7fffffff:
				slot = _center_bx + (_arrived.size() * 6)   # fallback placement
			_spawn_npc(type, slot)
			_arrived[type] = true

	func _process(dt: float) -> void:
		_build_tick(dt)
		_door_tick(dt)
		_arrival_t -= dt
		if _arrival_t <= 0.0:
			_arrival_t = 3.5
			_check_arrivals()
		_saga_t -= dt
		if _saga_t <= 0.0:
			_saga_t = 32.0
			Events.toast.emit(SAGA[_saga_i % SAGA.size()], Color("#bfae8a"))
			_saga_i += 1

	## Raises queued house blocks quickly — the villagers are visibly "building"
	## rather than popping in instantly, yet each hut is placed ATOMICALLY (its
	## footprint cleared + every block force-placed) so a completed hut is always
	## a fully-valid, gap-free room. The whole village finishes within ~1 second.
	func _build_tick(dt: float) -> void:
		if _build_queue.is_empty() or chunk_manager == null:
			return
		_build_t -= dt
		if _build_t > 0.0:
			return
		_build_t = 0.35
		var cx: int = _build_queue.pop_front()
		_build_house_now(cx)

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

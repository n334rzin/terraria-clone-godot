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
	"guide":    { "skin": 1, "hair": 2, "face": 0, "shirt": 4, "pants": 3,  "shoe": 1 },
	"engineer": { "skin": 3, "hair": 5, "face": 1, "shirt": 1, "pants": 7,  "shoe": 2 },
	"merchant": { "skin": 5, "hair": 0, "face": 2, "shirt": 6, "pants": 10, "shoe": 4 },
}

var npc_type : String = "guide"
var npc_name : String = "Guia"
var _color   : Color  = Color("#55cc88")
var dialogue : Array  = []
var shop     : Array  = []        # Array of { id, price }

var _chunk_manager
var _mgr                          # NPCManager
var _player                       # Player (for role help + threat sensing)
var _wander_dir : float = 0.0
var _wander_t   : float = 0.0
var _sprite     : AnimatedSprite2D
var _use_sprite : bool = false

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


func _setup_sprite() -> void:
	var sel: Dictionary = NPC_LOOKS.get(npc_type, NPC_LOOKS["guide"])
	var parts := CharacterComposer.compose(sel)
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

	if _use_sprite:
		var moving := absf(velocity.x) > 4.0
		var anim := "walk" if moving else "idle"
		if _sprite.animation != anim:
			_sprite.play(anim)
		if absf(velocity.x) > 1.0:
			_sprite.flip_h = velocity.x < 0.0


# ── Combat ─────────────────────────────────────────────────────────────────────

func _nearest_enemy(within: float):
	var best = null
	var best_d := within
	for e in get_tree().get_nodes_in_group("enemies"):
		var d: float = e.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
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
				Events.toast.emit("Guia: vá com vigor!", Color("#88ffaa"))
		"engineer":
			if _player.inventory:
				var gift: String = ["iron_ore", "wire", "coal_ore"][randi() % 3]
				_player.inventory.add_item(gift, 2)
				Events.toast.emit("Engenheira: peguei uns suprimentos pra você.", Color("#ffcc66"))
		"merchant":
			_player.heal(18)
			Events.toast.emit("Mercador: tome, reabasteça-se.", Color("#cc99ff"))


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

	var _build_queue : Array = []   # [Vector2i, block_id] placed one at a time
	var _build_t     : float = 3.0

	# The villagers narrate their own slow attempt at sealing the Core. Pure
	# flavour — it never wins the game for the player, just adds living lore.
	const SAGA := [
		"Guia: o Cataclismo de Silício partiu o Núcleo do mundo em três.",
		"Engenheira: cada fragmento despertou um guardião — Sentinela, Golem e o Olho.",
		"Os aldeões fortificaram o acampamento.",
		"A Engenheira forjou ferramentas de ferro para a expedição.",
		"Mercador: reunimos poções. Vamos tentar selar o Núcleo também.",
		"Os aldeões desceram às cavernas atrás da Sentinela...",
		"Rumores: a Sentinela foi avistada nas profundezas.",
		"Mercador: se você não selar o Núcleo, nós tentaremos — mas somos lentos.",
	]
	var _saga_i : int = 0
	var _saga_t : float = 12.0

	func setup(cm, gen: WorldGenerator, plyr = null) -> void:
		chunk_manager = cm
		generator     = gen
		player        = plyr

	func spawn_village(center_bx: int) -> void:
		var types := ["guide", "engineer", "merchant"]
		for i in range(types.size()):
			var bx := center_bx + (i - 1) * 4
			var surf := generator.get_surface_row(bx)
			var npc := NPC.new()
			npc.setup(types[i], chunk_manager, self)
			npc.global_position = Vector2(
				bx * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5,
				(surf - 2) * Blocks.BLOCK_SIZE)
			add_child(npc)
		_plan_house(center_bx)

	## Builds a small side-view hut: two plank walls, a roof, a torch and a chest.
	## A door gap is left in the right wall so nobody gets sealed in.
	func _plan_house(cx: int) -> void:
		var s := generator.get_surface_row(cx)
		var left := cx - 3
		var right := cx + 3
		var top := s - 5
		for y in range(s - 1, top, -1):
			_build_queue.append([Vector2i(left, y), Blocks.PLANK])
			if y < s - 2:                       # leave a 2-tall doorway in the right wall
				_build_queue.append([Vector2i(right, y), Blocks.PLANK])
		for x in range(left, right + 1):
			_build_queue.append([Vector2i(x, top), Blocks.PLANK])
		_build_queue.append([Vector2i(cx - 1, s - 1), Blocks.TORCH_BLOCK])
		_build_queue.append([Vector2i(cx + 1, s - 1), Blocks.CHEST])

	func _process(dt: float) -> void:
		_build_tick(dt)
		_saga_t -= dt
		if _saga_t <= 0.0:
			_saga_t = 32.0
			Events.toast.emit(SAGA[_saga_i % SAGA.size()], Color("#bfae8a"))
			_saga_i += 1

	## Places one queued house block every couple seconds — the villagers are
	## visibly "building" rather than the hut popping in instantly.
	func _build_tick(dt: float) -> void:
		if _build_queue.is_empty() or chunk_manager == null:
			return
		_build_t -= dt
		if _build_t > 0.0:
			return
		_build_t = 1.2
		var entry: Array = _build_queue.pop_front()
		var pos: Vector2i = entry[0]
		if chunk_manager.get_block(pos.x, pos.y) == Blocks.AIR:
			chunk_manager.set_block(pos.x, pos.y, entry[1])

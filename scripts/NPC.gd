## NPC.gd  (+ NPCManager)
## Friendly villagers near spawn. They wander, and the player presses F nearby
## to talk / trade. Guide gives tips; Engineer & Merchant sell goods.

class_name NPC
extends CharacterBody2D

const GRAVITY := 700.0

var npc_type : String = "guide"
var npc_name : String = "Guia"
var _color   : Color  = Color("#55cc88")
var dialogue : Array  = []
var shop     : Array  = []        # Array of { id, price }

var _chunk_manager
var _wander_dir : float = 0.0
var _wander_t   : float = 0.0
var _sprite     : AnimatedSprite2D
var _use_sprite : bool = false
const W := 14
const H := 28
const SPRITE_H := 38.0

# Each villager uses the SAME modular character kit as the player, but with a
# distinct outfit + hair so they read as individuals. Indices are 0-based into
# CharacterComposer.COUNTS (skin 0-7, hair 0-7, face 0-3, shirt 0-7, pants 0-11, shoe 0-6).
const NPC_LOOKS := {
	"guide":    { "skin": 1, "hair": 2, "face": 0, "shirt": 4, "pants": 3,  "shoe": 1 },
	"engineer": { "skin": 3, "hair": 5, "face": 1, "shirt": 1, "pants": 7,  "shoe": 2 },
	"merchant": { "skin": 5, "hair": 0, "face": 2, "shirt": 6, "pants": 10, "shoe": 4 },
}


func setup(type: String, cm) -> void:
	npc_type = type
	_chunk_manager = cm
	_configure()


func _configure() -> void:
	match npc_type:
		"engineer":
			npc_name = "Engenheira"
			_color = Color("#cc8844")
			dialogue = [
				"Ferramentas melhores quebram pedras mais duras.",
				"Forje uma fornalha pra trabalhar o ferro.",
			]
			shop = [
				{ "id": "copper_pickaxe", "price": 40 },
				{ "id": "iron_pickaxe",   "price": 95 },
				{ "id": "workbench",      "price": 18 },
				{ "id": "furnace",        "price": 45 },
				{ "id": "wire",           "price": 5 },
			]
		"merchant":
			npc_name = "Mercador"
			_color = Color("#9955dd")
			dialogue = [
				"Compre poções antes de descer fundo!",
				"Reputação alta = preços melhores, amigo.",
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
			dialogue = [
				"Bem-vindo! Use a picareta nos minérios e o machado nas árvores.",
				"À noite aparecem inimigos. Acenda tochas!",
				"Pressione E para fabricar perto de uma bancada.",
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
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var s := SPRITE_H / float(parts["h"])
	_sprite.scale = Vector2(s, s)
	_sprite.position = Vector2(0, H * 0.5 - SPRITE_H * 0.5 + 1.0)  # feet at box bottom
	_sprite.play("idle")
	add_child(_sprite)
	_use_sprite = true


func _physics_process(dt: float) -> void:
	velocity.y += GRAVITY * dt
	_wander_t -= dt
	if _wander_t <= 0.0:
		_wander_t = randf_range(1.5, 4.0)
		_wander_dir = [-1.0, 0.0, 1.0][randi() % 3]
	velocity.x = _wander_dir * 35.0
	move_and_slide()
	if is_on_wall():
		_wander_dir = 0.0

	if _use_sprite:
		var moving := absf(velocity.x) > 4.0
		var anim := "walk" if moving else "idle"
		if _sprite.animation != anim:
			_sprite.play(anim)
		if _wander_dir != 0.0:
			_sprite.flip_h = _wander_dir < 0.0


func random_line() -> String:
	if dialogue.is_empty():
		return "..."
	return dialogue[randi() % dialogue.size()]


func _draw() -> void:
	if _use_sprite:
		return   # alien sprite handles the visuals
	draw_rect(Rect2(-W * 0.5, -H * 0.5, W, H * 0.6), _color)               # robe
	draw_rect(Rect2(-W * 0.35, -H * 0.5, W * 0.7, H * 0.3), Color("#e8c8a0")) # head
	draw_rect(Rect2(-W * 0.5, -H * 0.5 - 10, W, 6), _color.lightened(0.2))    # hat


# ══════════════════════════════════════════════════════════════════════════════
# NPCManager — spawns the village NPCs
# ══════════════════════════════════════════════════════════════════════════════

class NPCManager extends Node2D:
	var chunk_manager
	var generator : WorldGenerator

	func setup(cm, gen: WorldGenerator) -> void:
		chunk_manager = cm
		generator     = gen

	func spawn_village(center_bx: int) -> void:
		var types := ["guide", "engineer", "merchant"]
		for i in range(types.size()):
			var bx := center_bx + (i - 1) * 4
			var surf := generator.get_surface_row(bx)
			var npc := NPC.new()
			npc.setup(types[i], chunk_manager)
			npc.global_position = Vector2(
				bx * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5,
				(surf - 2) * Blocks.BLOCK_SIZE)
			add_child(npc)

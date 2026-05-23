## QuestSystem.gd
## Chained quests + player XP / leveling.
## Quests advance one after another; completing one grants items + XP and starts
## the next. XP comes from kills, mining ore, and quest rewards.

class_name QuestSystem
extends Node

const QUESTS := {
	"first_ore": {
		"title": "Primeiro Minério",
		"desc":  "Colete 5 minérios de cobre.",
		"objective": { "type": "collect", "item": "copper_ore", "amount": 5 },
		"reward": { "items": [["copper_pickaxe", 1]], "xp": 20 },
		"next": "build_base",
	},
	"build_base": {
		"title": "Mãos à Obra",
		"desc":  "Fabrique uma Bancada de Trabalho (10 tábuas).",
		"objective": { "type": "collect", "item": "workbench", "amount": 1 },
		"reward": { "items": [["torch", 10]], "xp": 25 },
		"next": "find_cave",
	},
	"find_cave": {
		"title": "Rumo às Profundezas",
		"desc":  "Desça até 20% da profundidade do mundo.",
		"objective": { "type": "depth", "frac": 0.20 },
		"reward": { "items": [["health_potion", 3]], "xp": 30 },
		"next": "gather_iron",
	},
	"gather_iron": {
		"title": "Forja de Ferro",
		"desc":  "Minere 10 minérios de ferro.",
		"objective": { "type": "collect", "item": "iron_ore", "amount": 10 },
		"reward": { "items": [["iron_sword", 1]], "xp": 50 },
		"next": "suit_up",
	},
	"suit_up": {
		"title": "Vista a Armadura",
		"desc":  "Fabrique um Peitoral de Ferro.",
		"objective": { "type": "collect", "item": "iron_chest", "amount": 1 },
		"reward": { "items": [["iron_helmet", 1]], "xp": 40 },
		"next": "craft_summon",
	},
	"craft_summon": {
		"title": "Sinal Antigo",
		"desc":  "Fabrique uma Bateria Velha para invocar a Sentinela.",
		"objective": { "type": "collect", "item": "old_battery", "amount": 1 },
		"reward": { "items": [["coin", 25]], "xp": 40 },
		"next": "first_boss",
	},
	"first_boss": {
		"title": "A Sentinela Desperta",
		"desc":  "Derrote a Sentinela Probe.",
		"objective": { "type": "boss", "boss": "probe" },
		"reward": { "items": [["coin", 50], ["advanced_iron", 5]], "xp": 80 },
		"next": "cull_the_swarm",
	},
	"cull_the_swarm": {
		"title": "Limpeza Noturna",
		"desc":  "Derrote 20 inimigos.",
		"objective": { "type": "kill", "amount": 20 },
		"reward": { "items": [["potion_regen", 2]], "xp": 60 },
		"next": "gather_gold",
	},
	"gather_gold": {
		"title": "Febre do Ouro",
		"desc":  "Minere 15 minérios de ouro.",
		"objective": { "type": "collect", "item": "gold_ore", "amount": 15 },
		"reward": { "items": [["gold_sword", 1]], "xp": 90 },
		"next": "deeper",
	},
	"deeper": {
		"title": "Mais Fundo",
		"desc":  "Desça até 50% da profundidade do mundo.",
		"objective": { "type": "depth", "frac": 0.50 },
		"reward": { "items": [["speed_boots", 1]], "xp": 70 },
		"next": "second_boss",
	},
	"second_boss": {
		"title": "Coração de Latão",
		"desc":  "Derrote o Golem de Latão.",
		"objective": { "type": "boss", "boss": "golem" },
		"reward": { "items": [["coin", 100], ["brass_fragment", 10]], "xp": 120 },
		"next": "into_inferno",
	},
	"into_inferno": {
		"title": "Rumo ao Inferno",
		"desc":  "Desça até 75% da profundidade do mundo.",
		"objective": { "type": "depth", "frac": 0.75 },
		"reward": { "items": [["health_potion", 5]], "xp": 100 },
		"next": "final_boss",
	},
	"final_boss": {
		"title": "O Olho do Invocador",
		"desc":  "Derrote o Olho do Invocador e tome o Artefato de Luz.",
		"objective": { "type": "boss", "boss": "eye" },
		"reward": { "items": [["plasma_sword", 1]], "xp": 250 },
		"next": "",
	},
}

const KILL_XP := { "slime": 3, "bat": 4, "zombie": 5, "crystal_spider": 8,
				   "cyber_infiltrator": 8, "caster": 9, "fire_demon": 14, "scrap_sentinel": 16 }

var _inventory : Inventory
var current_id : String = "first_ore"
var level : int = 1
var xp    : int = 0

var _max_depth_frac : float = 0.0
var _completing : bool = false
var _kills_total  : int = 0   # lifetime kills this run
var _kill_baseline: int = 0   # kills when the current "kill" quest began


func setup(inv: Inventory) -> void:
	_inventory = inv


func _ready() -> void:
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.boss_defeated.connect(_on_boss_defeated)
	Events.inventory_changed.connect(_check_collect)
	Events.player_depth_changed.connect(_on_depth)
	Events.block_broken.connect(_on_block_broken)
	# Defer so HUD has connected first
	call_deferred("_announce")


func _announce() -> void:
	_emit_quest()
	Events.xp_changed.emit(xp, _needed(level), level)


# ── XP ────────────────────────────────────────────────────────────────────────

func _needed(lvl: int) -> int:
	return 30 + (lvl - 1) * 25


func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	xp += amount
	while xp >= _needed(level):
		xp -= _needed(level)
		level += 1
		Events.level_up.emit(level)   # Player.gd handles the stat boost + toast
	Events.xp_changed.emit(xp, _needed(level), level)


# ── Event handlers ────────────────────────────────────────────────────────────

func _on_enemy_killed(kind: String) -> void:
	add_xp(int(KILL_XP.get(kind, 3)))
	_kills_total += 1
	_check_kill()


func _on_block_broken(_pos: Vector2i, _id: int) -> void:
	pass  # ore XP handled via mining drop; kept for future


func _on_depth(depth_blocks: int) -> void:
	var frac := float(depth_blocks) / float(WorldGenerator.WORLD_HEIGHT)
	if frac > _max_depth_frac:
		_max_depth_frac = frac
	_check_depth()


func _on_boss_defeated(boss_id: String) -> void:
	var q := _current()
	if q.is_empty():
		return
	var obj: Dictionary = q["objective"]
	if obj["type"] == "boss" and obj["boss"] == boss_id:
		_complete()


# ── Progress checks ───────────────────────────────────────────────────────────

func _current() -> Dictionary:
	return QUESTS.get(current_id, {})


func _progress() -> Vector2i:
	# Returns (current, target) for display; (0,0) if non-countable.
	var q := _current()
	if q.is_empty():
		return Vector2i.ZERO
	var obj: Dictionary = q["objective"]
	match obj["type"]:
		"collect":
			return Vector2i(mini(_inventory.count_item(obj["item"]), int(obj["amount"])), int(obj["amount"]))
		"depth":
			return Vector2i(int(_max_depth_frac * 100), int(float(obj["frac"]) * 100))
		"kill":
			return Vector2i(clampi(_kills_total - _kill_baseline, 0, int(obj["amount"])), int(obj["amount"]))
		_:
			return Vector2i.ZERO


func _check_collect() -> void:
	var q := _current()
	if q.is_empty():
		return
	if q["objective"]["type"] == "collect":
		if _inventory.count_item(q["objective"]["item"]) >= int(q["objective"]["amount"]):
			_complete()
		else:
			_emit_quest()


func _check_depth() -> void:
	var q := _current()
	if q.is_empty():
		return
	if q["objective"]["type"] == "depth":
		if _max_depth_frac >= float(q["objective"]["frac"]):
			_complete()
		else:
			_emit_quest()


func _check_kill() -> void:
	var q := _current()
	if q.is_empty():
		return
	if q["objective"]["type"] == "kill":
		if _kills_total - _kill_baseline >= int(q["objective"]["amount"]):
			_complete()
		else:
			_emit_quest()


func _complete() -> void:
	if _completing:
		return
	_completing = true
	var q := _current()
	if q.is_empty():
		_completing = false
		return

	# Advance BEFORE granting rewards — otherwise add_item's inventory_changed
	# re-enters _check_collect while this quest is still current.
	current_id = q.get("next", "")
	# Snapshot kill count so a "kill N" quest counts only from when it begins.
	if _current().get("objective", {}).get("type", "") == "kill":
		_kill_baseline = _kills_total
	var reward: Dictionary = q.get("reward", {})
	for entry in reward.get("items", []):
		_inventory.add_item(entry[0], entry[1])
	add_xp(int(reward.get("xp", 0)))
	Events.toast.emit("Missão completa: " + q["title"], Color("#88ff88"))
	_emit_quest()
	_completing = false

	# A freshly-started quest might already be satisfied
	if current_id != "":
		_check_collect()
		_check_depth()
		_check_kill()


func _emit_quest() -> void:
	var q := _current()
	if q.is_empty():
		Events.quest_updated.emit({ "id": "", "title": "Purifique o Mundo", "desc": "Leve o Artefato de Luz de volta à superfície!", "progress": 0, "target": 0, "done": true })
		return
	var p := _progress()
	Events.quest_updated.emit({
		"id": current_id, "title": q["title"], "desc": q["desc"],
		"progress": p.x, "target": p.y, "done": false,
	})

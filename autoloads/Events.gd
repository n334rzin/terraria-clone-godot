## Events.gd — Autoload singleton
## Central event bus. Systems emit signals here; others connect to them.
## This decouples e.g. World from HUD — World emits, HUD listens.
extends Node


func _ready() -> void:
	# Start every run with a clean modal-UI state so a panel left registered when
	# the previous World was torn down can't block input in the new game.
	game_started.connect(func(_seed: int): _modal_panels.clear())

# ── Player ────────────────────────────────────────────────────────────────────
signal player_hp_changed(current: int, maximum: int)
# --- ADDED: progression --- mana resource changes (current, max)
signal mana_changed(current: int, maximum: int)
signal oxygen_changed(current: float, maximum: float)   # breath underwater
# --- ADDED: survival --- hunger + thirst meters (current, max); driven by Survival.
signal hunger_changed(current: float, maximum: float)
signal thirst_changed(current: float, maximum: float)
signal player_died
signal player_depth_changed(depth_blocks: int)
signal player_jumped
signal player_landed(pos: Vector2)
signal player_attack
signal player_dashed(pos: Vector2)

# ── Progression ───────────────────────────────────────────────────────────────
signal equipment_changed
signal buffs_changed(active: Array)               # Array of { id, time_left, duration, color }
signal xp_changed(current: int, needed: int, level: int)
signal level_up(level: int)
signal quest_updated(quest: Dictionary)           # { id, title, desc, progress, target, done }
signal reputation_changed(value: int)
signal enemy_killed(kind: String)
# Emitted when hostiles enter/leave the player's vicinity, so the music can shift to
# a tense "combat" theme (adaptive audio). Driven by EnemyManager proximity.
signal combat_state_changed(active: bool)
signal boss_defeated(boss_id: String)
signal boss_spawned(boss_name: String, max_hp: int)
signal boss_health(current: int, maximum: int)
# Boss left WITHOUT being killed (e.g. the player fled and it despawned). Lets the
# HUD clear the boss bar without the kill side-effects of boss_defeated.
signal boss_despawned()
# --- ADDED: Bosses & Hardmode wave --- emitted once when the world enters hardmode
# (the endgame "Devorador de Mundos" / flesh-wall boss has been defeated).
signal hardmode_started

# ── World ─────────────────────────────────────────────────────────────────────
signal block_broken(world_pos: Vector2i, block_id: int)
signal block_placed(world_pos: Vector2i, block_id: int)
signal loot_chest(world_pos: Vector2i)             # worldgen placed a treasure chest
signal vault_guardian(world_pos: Vector2i)         # worldgen placed a boss-vault; EnemyManager spawns its guardian when the player approaches
signal mining_progress(block_pos: Vector2i, frac: float)   # frac<0 hides the bar
signal chunk_loaded(chunk_pos: Vector2i)
signal chunk_unloaded(chunk_pos: Vector2i)

# ── Inventory ─────────────────────────────────────────────────────────────────
signal inventory_changed
signal selected_slot_changed(slot_index: int)

# ── UI feedback ───────────────────────────────────────────────────────────────
signal toast(text: String, color: Color)

# --- ADDED: NPCs, Housing & Economy wave ─────────────────────────────────────
# Emitted when a townsfolk NPC moves into the village (condition + housing met).
signal npc_arrived(npc_type: String, npc_name: String)
# Emitted on any shop transaction so SFX/quests can react. delta_coins is the
# net coin change for the player (negative = bought, positive = sold/healed cost).
signal shop_transaction(npc_type: String, item_id: String, delta_coins: int)

# ── Juice (particles + audio) ─────────────────────────────────────────────────
signal hit_fx(world_pos: Vector2, color: Color)
signal damage_number(world_pos: Vector2, amount: int, color: Color)
# Free-floating text rising at a world position (e.g. the name of a block/ore you
# just mined). Distinct from damage_number so it can carry a string + its own style.
signal floating_text(world_pos: Vector2, text: String, color: Color)
signal item_pickup
signal camera_shake(strength: float)
# --- ADDED: gamefeel ---
signal player_crit(world_pos: Vector2)   # emitted when the player lands a critical hit
# Brief global time-freeze on a solid hit ("hitstop") so strikes feel weighty.
signal hit_stop(duration: float)
# --- ADDED: recall item --- the player used a recall mirror; World teleports them home.
signal recall_requested()
# --- ADDED: weather --- surface rain toggles on/off; FX layers react (particles + dim).
signal weather_changed(raining: bool)
# --- ADDED: weather --- a lightning strike during a storm; ScreenFX flashes the screen.
signal lightning()
# --- ADDED: Lua Corrompida --- a rare blood-moon night: red moon + heavier spawns.
signal corrupt_moon_changed(active: bool)
# --- ADDED: biome weather --- surface weather tied to the biome the player stands in:
# "" (clear) / "sandstorm" (desert) / "blizzard" (snow). FX layers (AmbientFX particles,
# ScreenFX wash, Sky overcast) react. Distinct from weather_changed so rain and a
# sandstorm/blizzard can be reasoned about independently.
signal biome_weather_changed(kind: String)
# --- ADDED: fishing --- the player USEd a fishing rod; the Fishing node casts or reels.
signal fishing_cast()
# --- ADDED: audio extras --- a footstep on the given block id (material-flavoured SFX);
# and whether the player is sheltered under a roof (switches rain to a muffled on-roof patter).
signal player_footstep(block_id: int)
signal player_sheltered_changed(sheltered: bool)

# ── Story choice ──────────────────────────────────────────────────────────────
# --- ADDED: endgame binary-choice flow ---
# Emitted to request the endgame choice screen. `data` is the choice payload:
# { "prompt":String, "options":[ {"id","label","desc"}, ... ] }
signal story_choice_requested(data: Dictionary)
# Emitted when the player commits to an ending option (the option's "id").
signal story_choice_made(choice_id: String)

# ── Game flow ─────────────────────────────────────────────────────────────────
signal player_respawned
signal game_started(seed: int)
signal game_paused
signal game_resumed
signal game_over
signal game_won
signal quit_to_menu


# ── Modal UI state ────────────────────────────────────────────────────────────
# Fullscreen panels that DON'T pause the tree (inventory, chest, NPC shop) register
# themselves here while open. The Player polls Input directly every physics frame,
# so a Control merely consuming the click does NOT stop mining/placing/attacking in
# the world behind the panel — those systems must consult is_modal_open() instead.
var _modal_panels: Dictionary = {}   # instance_id -> true, per currently-open panel


## Register/unregister a non-pausing modal panel as it opens/closes. Idempotent:
## double-open and double-close are both safe (so an auto-close + manual close,
## or a freed panel, can't desync the count).
func set_modal(panel: Object, open: bool) -> void:
	if panel == null:
		return
	if open:
		_modal_panels[panel.get_instance_id()] = true
	else:
		_modal_panels.erase(panel.get_instance_id())


## True while any non-pausing panel is open — gates world interaction (mine/place/
## attack/use) so clicking inside an open panel doesn't also act on the world.
func is_modal_open() -> bool:
	return not _modal_panels.is_empty()

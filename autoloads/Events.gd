## Events.gd — Autoload singleton
## Central event bus. Systems emit signals here; others connect to them.
## This decouples e.g. World from HUD — World emits, HUD listens.
extends Node

# ── Player ────────────────────────────────────────────────────────────────────
signal player_hp_changed(current: int, maximum: int)
# --- ADDED: progression --- mana resource changes (current, max)
signal mana_changed(current: int, maximum: int)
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
signal boss_defeated(boss_id: String)
signal boss_spawned(boss_name: String, max_hp: int)
signal boss_health(current: int, maximum: int)

# ── World ─────────────────────────────────────────────────────────────────────
signal block_broken(world_pos: Vector2i, block_id: int)
signal block_placed(world_pos: Vector2i, block_id: int)
signal loot_chest(world_pos: Vector2i)             # worldgen placed a treasure chest
signal mining_progress(block_pos: Vector2i, frac: float)   # frac<0 hides the bar
signal chunk_loaded(chunk_pos: Vector2i)
signal chunk_unloaded(chunk_pos: Vector2i)

# ── Inventory ─────────────────────────────────────────────────────────────────
signal inventory_changed
signal selected_slot_changed(slot_index: int)

# ── UI feedback ───────────────────────────────────────────────────────────────
signal toast(text: String, color: Color)

# ── Juice (particles + audio) ─────────────────────────────────────────────────
signal hit_fx(world_pos: Vector2, color: Color)
signal damage_number(world_pos: Vector2, amount: int, color: Color)
signal item_pickup
signal camera_shake(strength: float)
# --- ADDED: gamefeel ---
signal player_crit(world_pos: Vector2)   # emitted when the player lands a critical hit

# ── Game flow ─────────────────────────────────────────────────────────────────
signal game_started(seed: int)
signal game_paused
signal game_resumed
signal game_over
signal game_won
signal quit_to_menu

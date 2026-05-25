## World.gd
## Top-level gameplay scene node.
## Owns the ChunkManager, Player, Camera and background sky.
## Created programmatically by Main.gd after the menu closes.

class_name World
extends Node2D

const BLOCK_SIZE := Blocks.BLOCK_SIZE
# Gravity-block (falling sand) entity — preloaded for CLI safety.
const FallingBlockScript := preload("res://scripts/FallingBlock.gd")
# Passive surface fauna (sheep/birds) — preloaded so the headless CLI doesn't
# rely on the (unreliable) class_name cache for this new script.
const AnimalScript := preload("res://scripts/Animal.gd")

var _chunk_manager : ChunkManager
var _generator     : WorldGenerator
var _player        : Player
var _camera        : Camera2D
var _spawn_pos     : Vector2
var _inventory     : Inventory
var _equipment     : Equipment
var _buffs         : Buffs
var _drop_manager           # DroppedItem.DropManager
var _hud           : HUD
var _inv_ui        : InventoryUI
var _sky           : SkyView
var _lighting      : Lighting
var _darkness      : Node2D   # DarknessOverlay — per-tile underground darkness
var _enemies       : EnemyManager
var _animals                    # Animal.AnimalManager (passive surface fauna)
var _quests        : QuestSystem
var _npcs                       # NPC.NPCManager
var _npc_ui        : NPCUI
var _chests        : ChestStorage


func start(seed_val: int) -> void:
	_generator     = WorldGenerator.new(seed_val)
	_chunk_manager = ChunkManager.new(_generator)
	add_child(_chunk_manager)

	# Chest storage must exist before chunks generate (worldgen emits loot_chest).
	_chests = ChestStorage.new()
	Events.loot_chest.connect(_on_loot_chest)
	Events.recall_requested.connect(_on_recall_requested)

	# Find a safe spawn position and pre-generate surrounding chunks
	var spawn_block := _generator.find_spawn()
	_spawn_pos      = Vector2(
		spawn_block.x * BLOCK_SIZE + BLOCK_SIZE * 0.5,
		spawn_block.y * BLOCK_SIZE
	)

	# Pre-warm chunks around spawn (so player lands on solid ground)
	_chunk_manager.update_around(spawn_block)

	_inventory = Inventory.new()
	_equipment = Equipment.new(_inventory)
	_grant_starter_items()

	_spawn_player()
	_setup_drops()
	_setup_camera()
	_setup_sky()
	_setup_lighting()
	_setup_darkness()
	_setup_hud()
	_setup_inventory_ui()
	_setup_chests()
	_setup_enemies()
	_setup_animals()
	_setup_quests()
	_setup_npcs(spawn_block.x)
	_setup_pause_and_map()
	_setup_world_events()
	_setup_vignette()
	_setup_glow()
	_setup_screenfx()
	add_child(MiningIndicator.new())
	_setup_onboarding()
	Events.camera_shake.connect(_on_camera_shake)
	Events.hit_stop.connect(_on_hit_stop)

	Progression.start_run(seed_val)
	Events.game_started.emit(seed_val)


func get_player() -> Player:
	return _player


# ── Save / load ───────────────────────────────────────────────────────────────

func save_game() -> void:
	var inv := []
	for s in _inventory.slots:
		inv.append({ "id": s["id"], "count": s["count"] })
	var changes := []
	for pos in _chunk_manager.changes:
		changes.append([pos.x, pos.y, _chunk_manager.changes[pos]])

	var data := {
		"seed": Progression.world_seed,
		"player": { "x": _player.global_position.x, "y": _player.global_position.y, "hp": _player.hp,
			"base_max_hp": _player.base_max_hp, "max_mana": _player.max_mana, "mana": _player.mana },
		"selected": _inventory.selected,
		"inventory": inv,
		"equipment": _equipment.worn.duplicate(),
		"changes": changes,
		"progression": {
			"reputation": Progression.reputation, "boss_count": Progression.boss_count,
			"max_depth": Progression.max_depth, "blocks_mined": Progression.blocks_mined,
			"play_time": Progression.play_time, "hardmode": Progression.hardmode,
			"unlocked_stations": Progression.unlocked_stations.keys(),
		},
		"quests": { "current": _quests.current_id, "level": _quests.level, "xp": _quests.xp },
		# Core-9 narrative progress (act / quest index / flags) so the story round-trips.
		"story": StoryManager.get_state(),
		"chests": _chests.to_data(),
		# --- ADDED: NPCs, Housing & Economy wave --- which townsfolk have moved in.
		"npcs": _npcs.get_state(),
	}
	SaveSystem.save(data)
	Events.toast.emit("Jogo salvo!", Color("#88ff88"))


func apply_save(data: Dictionary) -> void:
	var inv: Array = data.get("inventory", [])
	for i in range(_inventory.slots.size()):
		var sid: String = String(inv[i].get("id", "")) if (i < inv.size() and inv[i] is Dictionary) else ""
		# Drop ids that no longer exist (the item set changes between builds) so an old
		# save doesn't restore dead magenta stacks.
		if sid != "" and Items.get_item(sid).is_empty():
			sid = ""
		_inventory.slots[i]["id"]    = sid
		_inventory.slots[i]["count"] = int(inv[i].get("count", 0)) if (sid != "" and i < inv.size()) else 0
	# `selected` is a HOTBAR slot, so clamp to the hotbar range — clamping to the full
	# slot count let it land in the backpack after loading (selected_item() would then
	# point at a non-hotbar slot the hotbar UI can never reach).
	_inventory.selected = clampi(int(data.get("selected", 0)), 0, Inventory.HOTBAR_SIZE - 1)

	var eq: Dictionary = data.get("equipment", {})
	for k in eq:
		_equipment.worn[k] = eq[k]

	var pr: Dictionary = data.get("progression", {})
	Progression.reputation   = int(pr.get("reputation", 50))
	Progression.boss_count   = int(pr.get("boss_count", 0))
	Progression.max_depth    = int(pr.get("max_depth", 0))
	Progression.blocks_mined = int(pr.get("blocks_mined", 0))
	Progression.play_time    = float(pr.get("play_time", 0.0))
	# Hardmode defaults false for pre-hardmode saves.
	Progression.hardmode     = bool(pr.get("hardmode", false))
	# Restore discovered crafting stations so craft-anywhere persists across save/load.
	Progression.unlocked_stations = {}
	for st in pr.get("unlocked_stations", []):
		Progression.unlock_station(String(st))

	var q: Dictionary = data.get("quests", {})
	_quests.current_id = q.get("current", "first_ore")
	_quests.level      = int(q.get("level", 1))
	_quests.xp         = int(q.get("xp", 0))

	_chests.from_data(data.get("chests", []))

	# --- ADDED: NPCs, Housing & Economy wave --- restore townsfolk that moved in.
	# Chunks are reloaded just below, but apply_state has a fallback placement so
	# NPCs are re-spawned regardless of whether their house is loaded yet.
	if _npcs != null:
		_npcs.apply_state(data.get("npcs", {}))

	var ch := {}
	for entry in data.get("changes", []):
		if entry is Array and entry.size() >= 3:
			ch[Vector2i(int(entry[0]), int(entry[1]))] = int(entry[2])
	_chunk_manager.reload_with_changes(ch)

	_player.set_level(_quests.level)   # restore level-based stat bonuses

	var p: Dictionary = data.get("player", {})
	_player.global_position = Vector2(float(p.get("x", _spawn_pos.x)), float(p.get("y", _spawn_pos.y)))
	# Restore permanent HP/mana upgrades (Life/Mana Crystals) BEFORE clamping, so the
	# saved HP/mana are bounded by the correct restored maxima (they used to be dropped,
	# losing crystal upgrades, and HP wasn't clamped to the current max).
	_player.base_max_hp = int(p.get("base_max_hp", _player.base_max_hp))
	_player.max_mana    = int(p.get("max_mana", _player.max_mana))
	_player.hp   = mini(int(p.get("hp", _player.effective_max_hp())), _player.effective_max_hp())
	_player.mana = mini(int(p.get("mana", _player.max_mana)), _player.effective_max_mana())

	var pb := Vector2i(floori(_player.global_position.x / BLOCK_SIZE),
					   floori(_player.global_position.y / BLOCK_SIZE))
	_chunk_manager.update_around(pb)

	Events.inventory_changed.emit()
	Events.equipment_changed.emit()
	Events.player_hp_changed.emit(_player.hp, _player.effective_max_hp())
	Events.xp_changed.emit(_quests.xp, _quests._needed(_quests.level), _quests.level)
	Events.reputation_changed.emit(Progression.reputation)
	_quests._announce()


# ── Setup helpers ─────────────────────────────────────────────────────────────

func _grant_starter_items() -> void:
	_inventory.add_item("pickaxe", 1)
	_inventory.add_item("axe", 1)
	_inventory.add_item("sword", 1)
	_inventory.add_item("torch", 10)
	_inventory.add_item("dirt", 20)


func _spawn_player() -> void:
	_player = Player.new()
	_player.set_chunk_manager(_chunk_manager)
	_player.set_inventory(_inventory)
	_player.set_equipment(_equipment)
	_player.global_position = _spawn_pos
	add_child(_player)

	_buffs = Buffs.new()
	_buffs.setup(_player)
	add_child(_buffs)
	_player.set_buffs(_buffs)

	Events.player_died.connect(_on_player_died)


func _setup_drops() -> void:
	_drop_manager = DroppedItem.DropManager.new()
	add_child(_drop_manager)
	_drop_manager.setup(_chunk_manager, _player, _inventory)
	_player.set_drop_manager(_drop_manager)


func _setup_hud() -> void:
	_hud = HUD.new()
	_hud.set_inventory(_inventory)
	add_child(_hud)


func _setup_inventory_ui() -> void:
	_inv_ui = InventoryUI.new()
	_inv_ui.setup(_inventory, _player, _drop_manager, _equipment)
	add_child(_inv_ui)


func _setup_chests() -> void:
	var ui := ChestUI.new()
	ui.setup(_player, _chunk_manager, _inventory, _chests)
	add_child(ui)
	Events.block_placed.connect(_on_block_placed_world)
	Events.block_broken.connect(_on_block_broken_world)


## Fills a worldgen treasure chest with depth-scaled loot (once per position).
## Recall mirror: warp the player back to the world spawn (the village surface).
## Reuses the same placement the initial spawn/respawn use; the per-frame
## update_around repaints the home chunks as soon as the player lands there.
func _on_recall_requested() -> void:
	if not is_instance_valid(_player) or _player.is_dead:
		return
	_player.global_position = _spawn_pos
	_player.velocity = Vector2.ZERO
	Events.camera_shake.emit(3.0)
	Events.toast.emit("O espelho o traz de volta à superfície.", Color("#9fe8ff"))


func _on_loot_chest(pos: Vector2i) -> void:
	if _chests.stores.has(pos):
		return   # already filled this session or restored from save
	_chests.ensure(pos)
	var depth := pos.y - _generator.get_surface_row(pos.x)
	var extras : Array
	if depth < 30:
		_chests.add(pos, "coin", randi_range(5, 15))
		extras = [["copper_ore", 4, 10], ["torch", 3, 8], ["health_potion", 1, 2], ["wood", 5, 12]]
	elif depth < 90:
		_chests.add(pos, "coin", randi_range(15, 30))
		extras = [["iron_ore", 4, 10], ["silver_ore", 3, 8], ["health_potion", 1, 3], ["crystal_fragment", 1, 2], ["copper_ore", 6, 12]]
	else:
		_chests.add(pos, "coin", randi_range(30, 60))
		extras = [["gold_ore", 4, 10], ["silver_ore", 4, 9], ["advanced_iron", 2, 5], ["health_potion", 2, 4], ["crystal_fragment", 2, 4]]
	for _i in range(randi_range(1, 3)):
		var e: Array = extras[randi() % extras.size()]
		_chests.add(pos, e[0], randi_range(int(e[1]), int(e[2])))
	# --- ADDED: World & Exploration wave ---
	# Rare "treasure" roll: deeper chests occasionally hold a piece of good gear,
	# an accessory, a permanent upgrade, or premium potions. Common case is filler.
	_maybe_add_chest_treasure(pos, depth)


## Rolls a single uncommon-to-rare bonus item scaled by depth. Kept sparse so
## crafting still matters; better tables only unlock as the player digs deeper.
func _maybe_add_chest_treasure(pos: Vector2i, depth: int) -> void:
	var pool : Array          # each entry: [item_id, count, weight]
	if depth < 30:
		pool = [["potion_speed", 1, 4], ["potion_mining", 1, 4], ["speed_boots", 1, 1]]
		if randf() > 0.45:
			return            # surface chests usually just have filler
	elif depth < 90:
		pool = [["silver_pickaxe", 1, 2], ["silver_sword", 1, 2], ["grappling_hook", 1, 2],
				["miner_charm", 1, 1], ["potion_defense", 2, 3], ["potion_regen", 2, 3]]
		if randf() > 0.5:
			return
	else:
		pool = [["silver_pickaxe", 1, 2], ["silver_sword", 1, 2], ["grappling_hook", 1, 2],
				["life_crystal", 1, 1], ["mana_crystal", 1, 1], ["speed_boots", 1, 2],
				["miner_charm", 1, 2], ["gold_ore", 8, 3], ["potion_regen", 3, 3]]
		# --- ADDED: Bosses & Hardmode wave --- the endgame summon idol can also be
		# found (rarely) in the deepest chests, not only crafted.
		if depth >= 150:
			pool.append(["flesh_idol", 1, 1])
		if randf() > 0.65:
			return
	# Weighted pick.
	var total := 0
	for e in pool:
		total += int(e[2])
	var roll := randi() % total
	for e in pool:
		roll -= int(e[2])
		if roll < 0:
			_chests.add(pos, e[0], int(e[1]))
			return


func _on_block_placed_world(pos: Vector2i, id: int) -> void:
	if id == Blocks.CHEST:
		_chests.ensure(pos)


func _on_block_broken_world(pos: Vector2i, old_id: int) -> void:
	if old_id == Blocks.CHEST and _drop_manager:
		for entry in _chests.discard(pos):
			_drop_manager.spawn(entry[0], entry[1],
				Vector2(pos.x * BLOCK_SIZE + BLOCK_SIZE * 0.5, pos.y * BLOCK_SIZE + BLOCK_SIZE * 0.5))
	_collapse_gravity_above(pos)


## True for blocks that tumble when unsupported (sand, ash).
func _is_gravity_block(id: int) -> bool:
	return id == Blocks.SAND or id == Blocks.ASH


## When the cell at `pos` empties, any stack of gravity blocks resting directly on
## it loses support: remove each (silently) and drop a FallingBlock that re-settles
## on the first solid below — so mining out from under a dune makes it cave in.
func _collapse_gravity_above(pos: Vector2i) -> void:
	if _chunk_manager == null:
		return
	var row := pos.y - 1
	while _is_gravity_block(_chunk_manager.get_block(pos.x, row)):
		var gid := _chunk_manager.get_block(pos.x, row)
		_chunk_manager.set_block_silent(pos.x, row, Blocks.AIR)
		var fb := FallingBlockScript.new()
		fb.setup(_chunk_manager, gid, Vector2(pos.x * BLOCK_SIZE + BLOCK_SIZE * 0.5, row * BLOCK_SIZE + BLOCK_SIZE * 0.5))
		add_child(fb)
		row -= 1


func _setup_enemies() -> void:
	_enemies = EnemyManager.new()
	_enemies.setup(_chunk_manager, _player, _generator, _drop_manager)
	add_child(_enemies)
	_player.set_enemy_manager(_enemies)


## Passive surface fauna (sheep/birds) the player can hunt for food/wool/feathers.
## Wired exactly like the enemy spawner: chunk manager + player + generator +
## drop manager, so the animals can sample the surface and spawn world drops on
## death. Uses the preloaded AnimalScript (CLI-safe) instead of a bare class_name.
func _setup_animals() -> void:
	_animals = AnimalScript.AnimalManager.new()
	_animals.setup(_chunk_manager, _player, _generator, _drop_manager)
	add_child(_animals)


func _setup_quests() -> void:
	_quests = QuestSystem.new()
	_quests.setup(_inventory)
	add_child(_quests)


func _setup_npcs(center_bx: int) -> void:
	_npcs = NPC.NPCManager.new()
	_npcs.setup(_chunk_manager, _generator, _player)
	add_child(_npcs)
	_npcs.spawn_village(center_bx)

	_npc_ui = NPCUI.new()
	_npc_ui.setup(_player, _inventory)
	add_child(_npc_ui)


func _setup_pause_and_map() -> void:
	var pause := PauseMenu.new()
	pause.setup(self)
	add_child(pause)

	var minimap := Minimap.new()
	minimap.setup(_player, _chunk_manager)
	add_child(minimap)


func _setup_world_events() -> void:
	var we := WorldEvents.new()
	we.setup(_chunk_manager, _player, _generator, _enemies, _drop_manager)
	add_child(we)

	var mounts := MountManager.new()
	mounts.setup(_player, _inventory)
	add_child(mounts)

	add_child(FX.new())

	var ambient := AmbientFX.new()
	ambient.setup(_player, _generator)
	_player.add_child(ambient)

	# --- ADDED: fishing --- USE a fishing rod near water to cast a line + reel in a catch.
	# load(...).new() (not Fishing.new()) so a brand-new class_name that isn't yet in the
	# headless CLI's global-class cache still instantiates under the capture harness.
	var fishing = load("res://scripts/Fishing.gd").new()
	fishing.setup(_player, _chunk_manager, _inventory, _drop_manager)
	add_child(fishing)


func _setup_glow() -> void:
	# Post-process bloom (Forward+/Mobile renderer). Bright additive lights and
	# emissive blocks bloom thanks to HDR-2D.
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS

	# Filmic tonemapping — works in 2D because the viewport is HDR (hdr_2d=true),
	# so bright additive lights roll off cinematically instead of clipping.
	env.tonemap_mode     = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white    = 1.2

	# Bloom — high HDR threshold so ONLY genuine bright sources (torches, lava,
	# boss FX) bloom. A low threshold made every lit sprite glow into a blob.
	env.glow_enabled         = true
	env.glow_intensity       = 0.45
	env.glow_strength        = 0.9
	env.glow_bloom           = 0.0
	env.glow_blend_mode      = Environment.GLOW_BLEND_MODE_SCREEN
	# Raised so torch-lit sprites (NPC faces by a wall/lamp torch) stop blooming into white
	# blobs; only genuinely HDR-bright sources bloom. Kept in sync with Lighting.gd's env.
	env.glow_hdr_threshold   = 1.5
	env.glow_hdr_scale       = 1.3
	env.set_glow_level(2, 0.7)
	env.set_glow_level(4, 0.4)
	env.set_glow_level(6, 0.2)

	# Color grading — gentle, just enough to add depth without oversaturating.
	env.adjustment_enabled    = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast   = 1.04
	env.adjustment_saturation = 1.06

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _setup_screenfx() -> void:
	var fx := ScreenFX.new()
	fx.setup(_player, _generator, _chunk_manager)
	add_child(fx)


## Brief "how to play" card shown at the top of the screen, auto-fading after a
## few seconds. Controls are also always available in the pause menu (Esc).
func _setup_onboarding() -> void:
	var a := OS.get_cmdline_user_args()
	if "shot" in a or "play" in a or "qa" in a or "gallery" in a or "find" in a or "map" in a or "town" in a or "combat" in a or "invui" in a or "caves" in a:
		return   # keep capture / demo / QA shots unobstructed
	# Show the "how to play" card ONLY on the player's first-ever run — afterward it
	# would just be a tip popping up every new game (the controls live in the pause
	# menu). This is the on-demand-not-auto-spam direction.
	if Settings.seen_intro:
		return
	Settings.set_seen_intro(true)
	var layer := CanvasLayer.new()
	layer.layer = 9
	add_child(layer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	center.offset_top = 64
	center.offset_bottom = 360
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.07, 0.12, 0.82)
	st.set_corner_radius_all(10)
	st.set_border_width_all(1)
	st.border_color = Color(0.4, 0.6, 1.0, 0.4)
	st.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", st)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var t := Label.new()
	t.text = "COMO JOGAR"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 18)
	t.add_theme_color_override("font_color", Color("#ffe566"))
	vb.add_child(t)

	var body := Label.new()
	body.text = "[A/D] ou [←/→] Mover     [Espaço] Pular     [Shift] Esquiva\n[Clique Esq.] Minerar / Atacar (armas à distância miram no mouse)     [Clique Dir.] Colocar\n[E] Inventário e Criação     [Q] Usar item     [F] Interagir (falar / baú / cama / coletor)\n[↑ / ↓] Subir escada e nadar (↑ sobe · ↓ desce)     [M] Mapa     [G] Montaria     [Esc] Pausar\n\nFOME & SEDE: coma para encher a fome; beba na água ou pelo cantil para a sede —\na vida só regenera com você alimentado. Quedas altas machucam; cuidado com jacarés na água.\nCAMA: define onde você renasce e dorme até o amanhecer. Coletor de chuva reabastece o cantil.\nAjuste a DIFICULDADE nas Opções. A montaria fica mais forte e bonita a cada nível.\n\nObjetivo: cave fundo rumo ao núcleo de Core-9, forje equipamento melhor,\nderrote os três chefes que guardam a descida e alcance o Elevador de Massa."
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", 13)
	body.add_theme_color_override("font_color", Color("#cfe0f0"))
	vb.add_child(body)

	await get_tree().create_timer(14.0).timeout
	if not is_instance_valid(center):
		return
	var tw := center.create_tween()
	tw.tween_property(center, "modulate:a", 0.0, 1.2)
	tw.tween_callback(layer.queue_free)


func _setup_vignette() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)

	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0))
	grad.set_color(1, Color(0, 0, 0, 0.32))
	grad.add_point(0.65, Color(0, 0, 0, 0))
	var gt := GradientTexture2D.new()
	gt.gradient  = grad
	gt.fill      = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to   = Vector2(1.0, 1.0)
	gt.width  = 256
	gt.height = 256

	var v := TextureRect.new()
	v.texture        = gt
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.stretch_mode   = TextureRect.STRETCH_SCALE
	v.mouse_filter   = Control.MOUSE_FILTER_IGNORE
	layer.add_child(v)


func _setup_camera() -> void:
	_camera = Camera2D.new()
	_camera.zoom           = Vector2(2.0, 2.0)   # pixel-art zoom-in
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed   = 8.0
	_player.add_child(_camera)
	_camera.make_current()

	# Camera limits (world bounds)
	_camera.limit_left   = 0
	_camera.limit_top    = 0
	_camera.limit_right  = WorldGenerator.WORLD_WIDTH  * BLOCK_SIZE
	_camera.limit_bottom = WorldGenerator.WORLD_HEIGHT * BLOCK_SIZE


func _setup_sky() -> void:
	_sky = SkyView.new()
	add_child(_sky)


func _setup_lighting() -> void:
	_lighting = Lighting.new()
	_lighting.setup(_player, _generator, _sky)
	add_child(_lighting)


func _setup_darkness() -> void:
	_darkness = preload("res://scripts/DarknessOverlay.gd").new()
	_darkness.setup(_player, _generator, _chunk_manager)
	add_child(_darkness)


# ── Per-frame ─────────────────────────────────────────────────────────────────

var _won := false
var _shake : float = 0.0

func _process(delta: float) -> void:
	if _player == null:
		return
	var player_block := Vector2i(
		floori(_player.global_position.x / BLOCK_SIZE),
		floori(_player.global_position.y / BLOCK_SIZE)
	)
	_chunk_manager.update_around(player_block)
	_chunk_manager.tick_physics(delta)
	_check_victory(player_block)
	_update_shake(delta)


func _on_camera_shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


# Brief "hitstop": dip the global time scale so a landed hit reads with weight,
# then restore on a REAL-time timer (ignore_time_scale) so it can't get stuck slow.
# Debounced so a flurry of same-frame hits doesn't stack into a long freeze.
var _hitstop := false

func _on_hit_stop(duration: float) -> void:
	if _hitstop:
		return
	_hitstop = true
	Engine.time_scale = 0.06
	var t := get_tree().create_timer(maxf(duration, 0.02), true, false, true)
	t.timeout.connect(func() -> void:
		Engine.time_scale = 1.0
		_hitstop = false)


func _update_shake(delta: float) -> void:
	if _camera == null:
		return
	if _shake > 0.05:
		_camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
		_shake = move_toward(_shake, 0.0, delta * 28.0)
	else:
		_camera.offset = Vector2.ZERO


func _check_victory(player_block: Vector2i) -> void:
	if _won:
		return
	# Win: all 3 bosses down + carry the Light Artifact back to the surface.
	if Progression.boss_count < 3:
		return
	if _inventory.count_item("light_artifact") <= 0:
		return
	if player_block.y <= _generator.get_surface_row(player_block.x) + 2:
		_won = true
		Settings.set_game_beaten(true)   # unlocks the seed picker for future runs
		Events.game_won.emit()


# ── Events ────────────────────────────────────────────────────────────────────

func _on_player_died() -> void:
	# Brief delay then emit game_over so Main.gd can handle it
	await get_tree().create_timer(1.5).timeout
	Events.game_over.emit()


func respawn_player() -> void:
	if _player != null:
		_player.respawn(_spawn_pos)

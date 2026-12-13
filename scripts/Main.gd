## Main.gd
## Root scene script — orchestrates the whole game lifecycle:
##   Menu → World → Game Over → Menu (loop)
##
## This script builds everything in code so we only need one .tscn file
## (scenes/Main.tscn) as the Godot entry point.

extends Node

var _world    : World
var _menu     : MainMenu
var _gameover : GameOverUI


func _ready() -> void:
	get_tree().auto_accept_quit = false
	# Dev capture harness — lets the assistant SEE the game without a human:
	#   godot --path . --resolution 1280x720 -- shot <menu|world> [frames] [seed]
	# Renders for real (run WITHOUT --headless), waits for actual drawn frames,
	# saves user://shots/<scene>.png, then quits.
	var args := OS.get_cmdline_user_args()
	# Developer diagnostics mutate the world and test saving. Never treat
	# arbitrary command line arguments as QA commands in a shipped build.
	if not OS.has_feature("editor"):
		_show_menu()
		return
	if args.size() > 0 and args[0] == "studio_check" and OS.has_feature("editor"):
		_studio_check()
		return
	if args.size() > 0 and args[0] == "shot":
		_run_capture(args)
		return
	if args.size() > 0 and args[0] == "play":
		_run_play(args)
		return
	if args.size() > 0 and args[0] == "walk":
		_run_walk(args)
		return
	if args.size() > 0 and args[0] == "doors":
		_run_doors(args)
		return
	if args.size() > 0 and args[0] == "bossflee":
		_run_bossflee(args)
		return
	if args.size() > 0 and args[0] == "bubble":
		_run_bubble(args)
		return
	if args.size() > 0 and args[0] == "story":
		_run_story(args)
		return
	if args.size() > 0 and args[0] == "story2":
		_run_story2(args)
		return
	if args.size() > 0 and args[0] == "saveload":
		_run_saveload(args)
		return
	if args.size() > 0 and args[0] == "qa":
		_run_qa(args)
		return
	if args.size() > 0 and args[0] == "gallery":
		_run_gallery(args)
		return
	if args.size() > 0 and args[0] == "icons":
		_run_icons(args)
		return
	if args.size() > 0 and args[0] == "custom":
		_run_custom(args)
		return
	if args.size() > 0 and args[0] == "heroes":
		_run_heroes(args)
		return
	if args.size() > 0 and args[0] == "heroes2":
		_run_heroes2(args)
		return
	if args.size() > 0 and args[0] == "ronin":
		_run_ronin(args)
		return
	if args.size() > 0 and args[0] == "wardrobe":
		_run_wardrobe(args)
		return
	if args.size() > 0 and args[0] == "blockart":
		_run_blockart(args)
		return
	if args.size() > 0 and args[0] == "town2":
		_run_town2(args)
		return
	if args.size() > 0 and args[0] == "onboard":
		_run_onboard(args)
		return
	if args.size() > 0 and args[0] == "pause":
		_run_pause(args)
		return
	if args.size() > 0 and args[0] == "swing":
		_run_swing(args)
		return
	if args.size() > 0 and args[0] == "recall":
		_run_recall(args)
		return
	if args.size() > 0 and args[0] == "rain":
		_run_rain(args)
		return
	if args.size() > 0 and args[0] == "map":
		_run_map(args)
		return
	if args.size() > 0 and args[0] == "find":
		_run_find(args)
		return
	if args.size() > 0 and args[0] == "caves":
		_run_caves(args)
		return
	if args.size() > 0 and args[0] == "village":
		_run_village(args)
		return
	if args.size() > 0 and args[0] == "combat":
		_run_combat(args)
		return
	if args.size() > 0 and args[0] == "town":
		_run_town(args)
		return
	if args.size() > 0 and args[0] == "invui":
		_run_invui(args)
		return
	if args.size() > 0 and args[0] == "uiblock":
		_run_uiblock(args)
		return
	if args.size() > 0 and args[0] == "minename":
		_run_minename(args)
		return
	if args.size() > 0 and args[0] == "ending":
		_run_ending(args)
		return
	if args.size() > 0 and args[0] == "structure":
		_run_structure(args)
		return
	if args.size() > 0 and args[0] == "camp":
		_run_camp(args)
		return
	if args.size() > 0 and args[0] == "biome":
		_run_biome(args)
		return
	if args.size() > 0 and args[0] == "biomescan":
		_run_biomescan(args)
		return
	if args.size() > 0 and args[0] == "fell":
		_run_fell(args)
		return
	if args.size() > 0 and args[0] == "grow":
		_run_grow(args)
		return
	if args.size() > 0 and args[0] == "farm":
		_run_farm(args)
		return
	if args.size() > 0 and args[0] == "swim":
		_run_swim(args)
		return
	if args.size() > 0 and args[0] == "spread":
		_run_spread(args)
		return
	if args.size() > 0 and args[0] == "wshow":
		_run_wshow(args)
		return
	if args.size() > 0 and args[0] == "bossshow":
		_run_bossshow(args)
		return
	if args.size() > 0 and args[0] == "corruptmoon":
		_run_corruptmoon(args)
		return
	if args.size() > 0 and args[0] == "mountshow":
		_run_mountshow(args)
		return
	if args.size() > 0 and args[0] == "biomewx":
		_run_biomewx(args)
		return
	if args.size() > 0 and args[0] == "fish":
		_run_fish(args)
		return
	if args.size() > 0 and args[0] == "stack":
		_run_stack(args)
		return
	if args.size() > 0 and args[0] == "bugcheck":
		_run_bugcheck(args)
		return
	if args.size() > 0 and args[0] == "meteor":
		_run_meteor(args)
		return
	if args.size() > 0 and args[0] == "feat1":
		_run_feat1(args)
		return
	if args.size() > 0 and args[0] == "daycheck":
		_run_daycheck(args)
		return
	if args.size() > 0 and args[0] == "armor":
		_run_armor(args)
		return
	if args.size() > 0 and args[0] == "animals":
		_run_animals(args)
		return
	if args.size() > 0 and args[0] == "treez":
		_run_treez(args)
		return
	if args.size() > 0 and args[0] == "lab":
		_run_lab(args)
		return
	if args.size() > 0 and args[0] == "geode":
		_run_geode(args)
		return
	if args.size() > 0 and args[0] == "garden":
		_run_garden(args)
		return
	if args.size() > 0 and args[0] == "flesh":
		_run_flesh(args)
		return
	if args.size() > 0 and args[0] == "fossil":
		_run_fossil(args)
		return
	if args.size() > 0 and args[0] == "mine":
		_run_mine(args)
		return
	if args.size() > 0 and args[0] == "digtest":
		_run_digtest(args)
		return
	if args.size() > 0 and args[0] == "intro":
		_run_intro(args)
		return
	if args.size() > 0 and args[0] == "fps":
		_run_fps(args)
		return
	if args.size() > 0 and args[0] == "perfwalk":
		_run_perfwalk(args)
		return
	if args.size() > 0 and args[0] == "dark":
		_run_dark(args)
		return
	if args.size() > 0 and args[0] == "ores":
		_run_ores(args)
		return
	if args.size() > 0 and args[0] == "water":
		_run_water(args)
		return
	if args.size() > 0 and args[0] == "shop":
		_run_shop(args)
		return
	if args.size() > 0 and args[0] == "hitstun":
		_run_hitstun(args)
		return
	if args.size() > 0 and args[0] == "oxygen":
		_run_oxygen(args)
		return
	if args.size() > 0 and args[0] == "vault":
		_run_vault(args)
		return
	if args.size() > 0 and args[0] == "ship":
		_run_ship(args)
		return
	if args.size() > 0 and args[0] == "pod":
		_run_pod(args)
		return
	if args.size() > 0 and args[0] == "temple":
		_run_temple(args)
		return
	if args.size() > 0 and args[0] == "city":
		_run_city(args)
		return
	if args.size() > 0 and args[0] == "sand":
		_run_sand(args)
		return
	if args.size() > 0 and args[0] == "music":
		_run_music(args)
		return
	_show_menu()


## Forces the endgame ending screen so it can be reviewed visually.
## Run WITHOUT --headless:  -- ending [fuga|sacrificio] [seed]
func _run_ending(args: Array) -> void:
	var which  : String = String(args[1]) if args.size() > 1 else "sacrificio"
	var seed_v : int    = int(args[2]) if args.size() > 2 else 7
	_on_start_requested(seed_v)
	await _settle(20)
	# StoryManager is active after start; this fires ending_reached -> EndingUI shows.
	StoryManager.choose_ending(which)
	await get_tree().create_timer(4.0).timeout   # let the staged reveal play (title + lines)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/ending.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("ENDING %s -> %s" % [which, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Opens the inventory + crafting UI with a sample loadout and a tooltip showing,
## so the UX/crafting/tooltip polish can be reviewed visually.
## Run WITHOUT --headless:  -- invui [seed]
func _run_invui(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	await _settle(20)
	var inv = _world._inventory
	# A varied loadout so tooltips/rarity colours and craft have/need read clearly.
	for entry in [["dirt", 99], ["grass", 99], ["stone", 99], ["sand", 99], ["wood", 99],
			["plank", 99], ["leaves", 99], ["obsidian", 99], ["ash", 99], ["hellstone", 99],
			["chest", 5], ["torch", 30], ["campfire", 5], ["workbench", 1], ["furnace", 1],
			["coal_ore", 30], ["copper_ore", 24], ["iron_ore", 12], ["gold_ore", 14],
			["iron_bar", 18], ["gold_bar", 9], ["health_potion", 8], ["coin", 240],
			["iron_sword", 1], ["gold_pickaxe", 1], ["energy_staff", 1]]:
		inv.add_item(entry[0], entry[1])
	# Equip a full set + accessories so the equipment-totals line shows real numbers.
	for gear in ["gold_helmet", "gold_chest", "gold_legs", "speed_boots", "lucky_charm"]:
		inv.add_item(gear, 1)
		_world._equipment.equip(gear)
	inv.add_item("potion_speed", 5)
	# Aetherium accessory + its craft mats, so the new "Núcleo de Aetherium" shows in
	# the pack and reads as craftable in the anvil group.
	inv.add_item("aetherium_core", 1)
	inv.add_item("aetherium_raw", 14)
	inv.add_item("crystal_fragment", 6)
	# Fossil-dig-site loot, so the bone icon + the Totem Primal craft read in the review.
	inv.add_item("bone_fragment", 20)
	inv.add_item("primal_totem", 1)
	inv.add_item("bone_blade", 1)
	inv.add_item("recall_mirror", 1)
	for bp in ["bone_helmet", "bone_chest", "bone_legs"]:
		inv.add_item(bp, 1)
	# Fishing- + farming-wave items, so the rod/fish/boot/seed/tuber icons read in the review.
	for fid in ["fishing_rod", "peixe", "peixe_assado", "peixe_dourado", "bota_velha", "semente", "tuberculo", "honey", "ensopado", "geleia"]:
		inv.add_item(fid, 1)
	var ui = _world._inv_ui
	ui._toggle()                       # open the panel
	await _settle(6)
	ui._show_tooltip("primal_totem", Vector2(940, 560))   # force the accessory tooltip (defense/HP/regen + lore)
	await _settle(6)
	# Clear the act-intro banner + welcome speech bubble so they don't cover the grid.
	var stk: Array = [get_tree().root]
	while not stk.is_empty():
		var nd: Node = stk.pop_back()
		var scr = nd.get_script()
		if scr != null:
			var sp := String(scr.resource_path)
			if sp.ends_with("StoryBeatUI.gd") or sp.ends_with("SpeechBubble.gd"):
				nd.queue_free()
				continue
		for ch in nd.get_children():
			stk.append(ch)
	await _settle(4)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/invui.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("CAPTURE invui -> %s abs=%s" % [path, ProjectSettings.globalize_path(path)])
	# Verify the move/swap logic the UI's left-click drives (move to hotbar etc.).
	inv.slots[0] = { "id": "", "count": 0 }
	inv.slots[12] = { "id": "iron_bar", "count": 3 }
	inv.move_slot(12, 0)   # backpack -> hotbar slot 0
	print("MOVE test: slot0=%s x%d, slot12_empty=%s (want iron_bar x3, true)" % [
		str(inv.get_slot(0)["id"]), int(inv.get_slot(0)["count"]), str(inv.get_slot(12)["id"] == "")])
	# Drop test: simulate clicking the backdrop while holding slot 0 → it leaves inventory.
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ui._move_src = 0
	ui._on_backdrop_input(ev)
	print("DROP test: slot0_empty=%s (want true)" % str(inv.get_slot(0)["id"] == ""))
	get_tree().quit()


## UI input-gate check: confirms that while a non-pausing panel (the inventory) is
## OPEN, holding the mine button does NOT dig the world behind it — but with the
## panel CLOSED the same press mines normally. This is the "inventory not working"
## regression: the player polls Input directly, so an open panel must gate world
## actions via Events.is_modal_open().  Run WITHOUT --headless:  -- uiblock [seed]
func _aim_for_test(point: Vector2) -> void:
	# Replays supply viewport coordinates independent of desktop focus or window
	# placement. Player still performs the complete camera and tile conversion.
	_world.get_player().replay_pointer = point


func _run_uiblock(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	await _settle(20)
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var inv_ui = _world._inv_ui
	var bs := Blocks.BLOCK_SIZE
	# Pin the player on the surface (zero velocity, no camera smoothing) so it can't
	# drift/fall during the test — a moving player shifts the camera, which would
	# pull the cursor off the target block and make mining miss.
	var px := int(player.global_position.x / bs)
	var surf := _world._generator.get_surface_row(px)
	player.global_position = Vector2(px * bs + bs * 0.5, (surf - 1) * bs)
	player.velocity = Vector2.ZERO
	if _world._camera:
		_world._camera.position_smoothing_enabled = false
		_world._camera.offset = Vector2.ZERO
	_select(player.inventory, "pickaxe")   # hold a tool, not a weapon (so we test mining)
	await _settle(8)
	# Aim the cursor exactly at a cell 2 tiles to the player's right (in reach).
	var target := Vector2i(px + 2, surf - 1)
	var tw := Vector2(target.x * bs + bs * 0.5, target.y * bs + bs * 0.5)
	var screen: Vector2 = player.get_canvas_transform() * tw
	_aim_for_test(screen)
	await _settle(4)
	var mapped := player._mouse_block()
	print("AIM screen=", screen," aim=",player.aim_position()," target=",target, " mapped=",mapped, " world=", player.aim_position())
	var in_reach := player._in_reach(target, Player.MINE_REACH)

	# CASE A — panel CLOSED: a held mine press SHOULD break the block (DIRT ~0.6s).
	cm.set_block(target.x, target.y, Blocks.DIRT)
	await _settle(3)
	Input.action_press("mine")
	await get_tree().create_timer(2.0).timeout
	Input.action_release("mine")
	var broke_closed := cm.get_block(target.x, target.y) == Blocks.AIR

	# CASE B — panel OPEN: the same press must NOT touch the world.
	cm.set_block(target.x, target.y, Blocks.DIRT)
	await _settle(3)
	inv_ui._toggle()
	var modal_open := Events.is_modal_open()
	Input.action_press("mine")
	await get_tree().create_timer(2.0).timeout
	Input.action_release("mine")
	var broke_open := cm.get_block(target.x, target.y) == Blocks.AIR
	inv_ui._toggle()
	var modal_closed := Events.is_modal_open()

	print("UIBLOCK | mapped_ok=%s in_reach=%s modal_open=%s modal_after_close=%s" % [
		str(mapped == target), str(in_reach), str(modal_open), str(modal_closed)])
	print("UIBLOCK | broke_closed=%s (want true)  broke_open=%s (want false)" % [
		str(broke_closed), str(broke_open)])
	var passed := mapped == target and in_reach and broke_closed and not broke_open and modal_open and not modal_closed
	print("UIBLOCK | RESULT=%s" % ("PASS" if passed else "FAIL"))
	await _shutdown(0 if passed else 1)


## Mined-name check: pins the player, places a COPPER_ORE under the cursor, mines it,
## and captures the rising item-name label (should pop in its rarity colour).
## Run WITHOUT --headless:  -- minename [seed]
func _run_minename(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	await _settle(20)
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	var surf := _world._generator.get_surface_row(px)
	player.global_position = Vector2(px * bs + bs * 0.5, (surf - 1) * bs)
	player.velocity = Vector2.ZERO
	if _world._camera:
		_world._camera.position_smoothing_enabled = false
		_world._camera.zoom = Vector2(2.6, 2.6)
	_select(player.inventory, "pickaxe")
	await _settle(8)
	var target := Vector2i(px + 2, surf - 1)
	var tw := Vector2(target.x * bs + bs * 0.5, target.y * bs + bs * 0.5)
	var screen: Vector2 = player.get_canvas_transform() * tw
	_aim_for_test(screen)
	cm.set_block(target.x, target.y, Blocks.COPPER_ORE)   # a rarer drop → name pops in colour
	await _settle(4)
	Input.action_press("mine")
	var t := 0.0
	while cm.get_block(target.x, target.y) != Blocks.AIR and t < 5.0:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	Input.action_release("mine")
	await _settle(5)   # let the name label rise into view
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/minename.png")
	print("MINENAME broke=%s last_drop=%s abs=%s" % [
		str(cm.get_block(target.x, target.y) == Blocks.AIR), str(player._last_mine_drop),
		ProjectSettings.globalize_path(dir + "/minename.png")])
	get_tree().quit()


## DIAGNOSTIC: grants every NPC-arrival condition + valid huts, then prints why
## townsfolk do/don't move in (condition per type, valid-house per slot,
## find_open_house result, final arrivals). Run WITHOUT --headless: -- village [seed]
func _run_village(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	Progression.boss_count = 2
	Progression.blocks_mined = 100
	var player = _world.get_player()
	if _world._inventory:
		_world._inventory.add_item("coin", 100)
		_world._inventory.add_item("bow", 1)
	# Real-time wait: the villagers raise queued huts one per 0.35s, and the harness
	# runs uncapped (~300fps), so a frame-count settle finishes BEFORE the last queued
	# hut is built and would report it as a false "invalid". A wall-clock wait lets the
	# whole build queue drain first.
	await _settle(8)
	await get_tree().create_timer(1.5).timeout   # let the queued huts finish building
	var npcs = _world._npcs
	print("VILLAGE | mgr.player=%s coins=%d boss=%d mined=%d" % [
		str(npcs.player != null), player.inventory.count_item("coin"),
		Progression.boss_count, Progression.blocks_mined])
	print("VILLAGE | slots=%s center=%d" % [str(npcs._house_slots), npcs._center_bx])
	var cm0 = _world._chunk_manager
	var gen0 = _world._generator
	for sx in npcs._house_slots:
		var ok : bool = npcs.is_valid_house(int(sx))
		print("VILLAGE |   slot %d valid_house=%s" % [int(sx), str(ok)])
		if not ok:
			# Dump the block grid so we can SEE why the room fails (missing wall, gap,
			# unbuilt = chunk not loaded, etc.). '.'=air D=door W=window #=plank w=wood
			# ^=roof T=torch +=other-solid ,=other-nonsolid
			var s0 : int = int(gen0.get_surface_row(int(sx)))
			for ry in range(s0 - 7, s0 + 2):
				var line := ""
				for rx in range(int(sx) - 7, int(sx) + 8):
					var b : int = cm0.get_block(rx, ry)
					match b:
						Blocks.AIR: line += "."
						Blocks.DOOR_CLOSED, Blocks.DOOR_OPEN: line += "D"
						Blocks.WINDOW: line += "W"
						Blocks.PLANK: line += "#"
						Blocks.WOOD: line += "w"
						Blocks.ROOF: line += "^"
						Blocks.TORCH_BLOCK: line += "T"
						_: line += ("+" if Blocks.is_solid(b) else ",")
				print("VILLAGE |     %d %s" % [ry, line])
	for t in npcs.ARRIVALS:
		print("VILLAGE |   arrival '%s' cond=%s" % [str(t), str(npcs._condition_met(str(t)))])
	print("VILLAGE | find_open_house=%d" % npcs._find_open_house())
	# Wait by REAL time (not frames): the harness runs uncapped (~300fps), so a
	# frame count would accumulate far too little game-time for arrival_t (4s) to
	# elapse. A real-time timer gives several arrival checks regardless of fps.
	await get_tree().create_timer(18.0).timeout
	print("VILLAGE | AFTER WAIT npcs=%d arrived=%s" % [
		get_tree().get_nodes_in_group("npcs").size(), str(npcs._arrived.keys())])
	# Each townsperson now BUILDS their own themed house on arrival — verify every
	# claimed plot ended up a valid (enclosed + lit + furnished) room.
	for ptype in npcs._plot_of.keys():
		var pplot : int = int(npcs._plot_of[ptype])
		print("VILLAGE |   '%s' plot=%d valid_house=%s" % [
			str(ptype), pplot, str(npcs.is_valid_house(pplot))])
	get_tree().quit()


## Wide surface shot of the spawn area so the assistant can see the NPC village,
## starter huts and townsfolk at once. Run WITHOUT --headless: -- town [seed] [zoom]
## Capture the pause menu + the on-demand "Como Jogar" card. Run WITHOUT --headless:
## -- pause
func _run_pause(args: Array) -> void:
	_on_start_requested(7)
	await _settle(12)
	var found := get_tree().root.find_children("*", "PauseMenu", true, false)
	if found.is_empty():
		print("PAUSE: no PauseMenu found")
		get_tree().quit()
		return
	var pm = found[0]
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	pm._toggle()                                   # open the pause overlay
	for i in range(8):
		await get_tree().process_frame
	_screen_image().save_png(dir + "/pause.png")
	pm._on_howto()                                 # open the COMO JOGAR card
	for i in range(8):
		await get_tree().process_frame
	_screen_image().save_png(dir + "/howto.png")
	print("PAUSE done abs=%s" % ProjectSettings.globalize_path(dir + "/pause.png"))
	get_tree().quit()


## Capture the "COMO JOGAR" onboarding card (forces it to show — it's normally
## first-run only and suppressed in capture modes). Run WITHOUT --headless: -- onboard
func _run_onboard(args: Array) -> void:
	Settings.seen_intro = false   # force the first-run tutorial card to appear
	_on_start_requested(7)
	await _settle(12)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/onboard.png")
	print("ONBOARD done abs=%s" % ProjectSettings.globalize_path(dir + "/onboard.png"))
	get_tree().quit()


## Capture an EXTRA village (HOME + offset). Teleports the player there so chunks
## generate + the NPCManager populates it, then screenshots + tallies. -- town2 [seed] [offset]
func _run_town2(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	var off    : int = int(args[2]) if args.size() > 2 else 700
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var bs := Blocks.BLOCK_SIZE
	var p = _world.get_player()
	var sx := int(_world._spawn_pos.x / bs)
	var tx := sx + off
	var sy : int = _world._generator.get_surface_row(tx)
	p.global_position = Vector2(float(tx) * bs, float(sy - 3) * bs)
	await get_tree().create_timer(7.0).timeout   # let chunks gen + the village populate
	if _world._camera:
		_world._camera.zoom = Vector2(0.55, 0.55)
		_world._camera.position_smoothing_enabled = false
		_world._camera.global_position = Vector2(float(tx) * bs, float(sy - 6) * bs)
	await _settle(20)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/town2.png"
	get_viewport().get_texture().get_image().save_png(path)
	var cm = _world._chunk_manager
	var near_npcs := 0
	for n in get_tree().get_nodes_in_group("npcs"):
		if is_instance_valid(n) and absf(n.global_position.x / bs - float(tx)) < 40.0:
			near_npcs += 1
	var huts := { "plank": 0, "chest": 0, "torch": 0, "wood": 0, "door": 0 }
	for by in range(sy - 24, sy + 10):
		for dx in range(-40, 41):
			match cm.get_block(tx + dx, by):
				Blocks.PLANK:       huts["plank"] += 1
				Blocks.CHEST:       huts["chest"] += 1
				Blocks.TORCH_BLOCK: huts["torch"] += 1
				Blocks.WOOD:        huts["wood"] += 1
				Blocks.DOOR_OPEN:   huts["door"] += 1
	print("TOWN2 seed=%d offset=%d tx=%d near_npcs=%d hutblocks=%s abs=%s" % [seed_v, off, tx, near_npcs, str(huts), ProjectSettings.globalize_path(path)])
	get_tree().quit()


func _run_town(args: Array) -> void:
	var seed_v : int   = int(args[1]) if args.size() > 1 else 7
	var zoom   : float = float(args[2]) if args.size() > 2 else 0.55
	_on_start_requested(seed_v)
	if args.size() > 3:
		Settings.set_graphics_quality(str(args[3]))
	# Optional arg 4 = time-of-day (so torch glare can be reviewed at dusk/night).
	Progression.play_time = float(args[4]) if args.size() > 4 else 210.0
	# Unlock the townsfolk arrival conditions + wait by REAL time so the village
	# populates for the shot. (Arrivals fire ~1 per 3.5s of GAME time; the harness
	# runs uncapped, so a frame-count wait would accumulate far too little.)
	Progression.boss_count = 2
	Progression.blocks_mined = 100
	if _world._inventory:
		_world._inventory.add_item("coin", 100)
		_world._inventory.add_item("bow", 1)
	await get_tree().create_timer(20.0).timeout
	if _world._camera:
		_world._camera.zoom = Vector2(zoom, zoom)
		_world._camera.position_smoothing_enabled = false
	await _settle(20)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/town.png"
	get_viewport().get_texture().get_image().save_png(path)
	# Tally townsfolk + house-ish blocks near spawn for a self-reporting signal.
	var npc_count := get_tree().get_nodes_in_group("npcs").size()
	var cm = _world._chunk_manager
	var bs := Blocks.BLOCK_SIZE
	var sx := int(_world._spawn_pos.x / bs)
	var sy := int(_world._spawn_pos.y / bs)
	var huts := { "plank": 0, "workbench": 0, "chest": 0, "torch": 0, "wood": 0 }
	for by in range(sy - 30, sy + 12):
		for dx in range(-90, 91):
			match cm.get_block(sx + dx, by):
				Blocks.PLANK:       huts["plank"] += 1
				Blocks.WORKBENCH:   huts["workbench"] += 1
				Blocks.CHEST:       huts["chest"] += 1
				Blocks.TORCH_BLOCK: huts["torch"] += 1
				Blocks.WOOD:        huts["wood"] += 1
	print("TOWN seed=%d npcs=%d hutblocks=%s abs=%s" % [seed_v, npc_count, str(huts), ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Behavioural test for the Combat & Classes wave: grants weapons/ammo, fires
## them, and asserts ammo/mana are consumed, projectiles spawn, and the campfire
## cozy-fire buff applies. Prints COMBAT_TEST lines. Headless is fine.
func _run_combat(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var inv = player.inventory
	await _settle(20)
	var report: Array = []

	# 1) RANGED with ammo — expect 1 arrow consumed + 1 projectile fired.
	inv.add_item("bow", 1)
	inv.add_item("wooden_arrow", 10)
	_select(inv, "bow")
	var arrows0: int = inv.count_item("wooden_arrow")
	var proj0 := _count_projectiles()
	player._attack_cd = 0.0
	player._try_attack()
	await _settle(4)
	report.append("RANGED+ammo: arrows %d->%d (want -1), projectiles %d->%d (want +1)"
		% [arrows0, inv.count_item("wooden_arrow"), proj0, _count_projectiles()])

	# 2) RANGED without ammo — expect NO new projectile.
	inv.remove_item("wooden_arrow", inv.count_item("wooden_arrow"))
	player._attack_cd = 0.0
	var proj1 := _count_projectiles()
	player._try_attack()
	await _settle(4)
	report.append("RANGED no-ammo: arrows=%d, projectiles %d->%d (want +0)"
		% [inv.count_item("wooden_arrow"), proj1, _count_projectiles()])

	# 3) MAGIC with mana — expect mana drained by the staff's cost (6).
	inv.add_item("energy_staff", 1)
	_select(inv, "energy_staff")
	player.mana = player.effective_max_mana()
	player._attack_cd = 0.0
	var mana0: int = player.mana
	var proj2 := _count_projectiles()
	player._try_attack()
	await _settle(4)
	report.append("MAGIC+mana: mana %d->%d (want -6), projectiles %d->%d (want +1)"
		% [mana0, player.mana, proj2, _count_projectiles()])

	# 4) MAGIC without enough mana — expect NO new projectile.
	player.mana = 1
	player._attack_cd = 0.0
	var proj3 := _count_projectiles()
	player._try_attack()
	await _settle(4)
	report.append("MAGIC low-mana: mana=1, projectiles %d->%d (want +0)"
		% [proj3, _count_projectiles()])

	# 5) CAMPFIRE — place one under the player and expect the cozy_fire buff.
	var bs := Blocks.BLOCK_SIZE
	var bx := int(player.global_position.x / bs)
	var by := int(player.global_position.y / bs)
	_world._chunk_manager.set_block(bx, by + 2, Blocks.CAMPFIRE)
	await _settle(60)   # cozy scan runs every ~0.4s
	report.append("CAMPFIRE: cozy_fire active=%s (want true)" % str(player.buffs.has("cozy_fire")))

	for line in report:
		print("COMBAT_TEST | " + line)
	get_tree().quit()


## Sets the selected hotbar index to the slot holding `id` (direct, bypassing the
## hotbar clamp so the test works wherever add_item placed the item).
func _select(inv, id: String) -> void:
	for i in range(inv.slots.size()):
		if inv.slots[i]["id"] == id:
			inv.selected = i
			return


func _count_projectiles() -> int:
	var n := 0
	if _world == null:
		return 0
	for c in _world.get_children():
		if c is Projectile:
			n += 1
	return n


## Locates a generated feature (water / lava / pot / silver) in the REAL rendered
## world, teleports the player next to it and captures it lit by the carry-light,
## so the assistant can see how the new tiles actually render. Run WITHOUT
## --headless:  godot --path . -- find <water|lava|pot|silver> [seed]
func _run_find(args: Array) -> void:
	var what   : String = args[1] if args.size() > 1 else "water"
	var seed_v : int    = int(args[2]) if args.size() > 2 else 7
	var target := Blocks.WATER
	match what:
		"lava":   target = Blocks.LAVA
		"pot":    target = Blocks.POT
		"silver": target = Blocks.SILVER_ORE
		_:        target = Blocks.WATER
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	var surf := gen.get_surface_row(px)
	# March the player downward in steps so chunks generate, scanning each band.
	var found := Vector2i(-1, -1)
	var depth := 14
	while depth < 220 and found.x < 0:
		player.global_position = Vector2(px * bs + 8, (surf + depth) * bs)
		player.velocity = Vector2.ZERO
		await _settle(20)
		for by in range(surf + depth - 20, surf + depth + 60):
			for dx in range(-48, 49):
				if cm.get_block(px + dx, by) == target:
					found = Vector2i(px + dx, by)
					break
			if found.x >= 0:
				break
		depth += 60
	if found.x < 0:
		print("FIND %s: none near column %d (seed %d)" % [what, px, seed_v])
		get_tree().quit()
		return
	# Carve a viewing chamber around the feature. Only SOLID stone is removed, so
	# non-solid features (water/lava/pots) survive untouched; we also explicitly
	# preserve the found tile itself (matters for solid features like silver ore).
	for dy in range(-6, 3):
		for dx in range(-7, 8):
			if dx == 0 and dy == 0:
				continue
			if cm.get_block(found.x + dx, found.y + dy) == target:
				continue
			if Blocks.is_solid(cm.get_block(found.x + dx, found.y + dy)):
				cm.set_block(found.x + dx, found.y + dy, Blocks.AIR)
	player.global_position = Vector2((found.x - 5) * bs + 8, (found.y - 4) * bs)
	player.velocity = Vector2.ZERO
	if _world._camera:
		_world._camera.zoom = Vector2(2.6, 2.6)
	await _settle(20)
	# Force full brightness for the capture: caves are intentionally dark in play,
	# but for inspecting tile art we want the feature clearly lit. Pass the `dark`
	# token to KEEP real lighting (e.g. to see lava cast its own warm glow).
	if not ("dark" in args) and _world._lighting:
		_world._lighting.set_process(false)
		for c in _world._lighting.get_children():
			if c is CanvasModulate:
				c.color = Color(1, 1, 1)
	await _settle(20)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/find_" + what + ".png"
	get_viewport().get_texture().get_image().save_png(path)
	print("FIND %s -> block (%d,%d) abs=%s" % [what, found.x, found.y, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Cave showcase — digs a clean room + side tunnel underground and captures it
## under REAL cave lighting (carry-light reveal), so the background walls and the
## sculpted edge overlay can be judged in context. Run WITHOUT --headless:
##   -- caves [seed] [depth]
func _run_caves(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 777
	var ddepth : int = int(args[2]) if args.size() > 2 else 42
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	var by := gen.get_surface_row(px) + ddepth
	player.global_position = Vector2(px * bs + 8, by * bs)
	player.velocity = Vector2.ZERO
	await _settle(26)   # generate surrounding chunks

	# Carve a room (floor left intact at +6) so we see ceiling/wall edges + backdrop.
	# Silent carve → no debris particle storm swamping the shot.
	for dy in range(-5, 6):
		for dx in range(-11, 12):
			if Blocks.is_solid(cm.get_block(px + dx, by + dy)):
				cm.set_block_silent(px + dx, by + dy, Blocks.AIR)
	# A side tunnel to the right, so a corridor of walls recedes into the dark.
	for dx in range(12, 32):
		for dy in range(-1, 3):
			if Blocks.is_solid(cm.get_block(px + dx, by + dy)):
				cm.set_block_silent(px + dx, by + dy, Blocks.AIR)

	# Seed a few glowing crystals on the room floor so the art + light are visible.
	for cdx in [-8, -3, 4, 9, 18, 24]:
		cm.set_block_silent(px + cdx, by + 5, Blocks.GLOW_CRYSTAL)

	player.global_position = Vector2(px * bs + 8, (by + 4) * bs)   # stand on the floor
	player.velocity = Vector2.ZERO
	if _world._camera:
		_world._camera.zoom = Vector2(2.2, 2.2)
		_world._camera.position_smoothing_enabled = false
	await _settle(50)   # let lighting settle

	# Optional: force full brightness so the wall texture + edge overlay can be
	# judged in detail (caves are intentionally dark in real play). -- caves S D bright
	if "bright" in args:
		if _world._lighting:
			_world._lighting.set_process(false)
			for c in _world._lighting.get_children():
				if c is CanvasModulate:
					c.color = Color(1, 1, 1)
		await _settle(10)

	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/caves.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("CAVES seed=%d depth=%d -> %s" % [seed_v, ddepth, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Structure showcase — locates the nearest generated abandoned-house ruin to spawn,
## teleports there in daylight and captures it, so the worldgen structures can be
## reviewed visually. Run WITHOUT --headless:  -- structure [seed]
func _run_structure(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var bs := Blocks.BLOCK_SIZE
	var spawn_bx := int(player.global_position.x / bs)
	var center: Vector2i = cm._structures.nearest_house_center(spawn_bx)
	if center.x < 0:
		print("STRUCTURE: no house found near spawn (seed %d)" % seed_v)
		get_tree().quit()
		return
	# Stand just inside the ruin so the chunks around it generate + paint.
	player.global_position = Vector2(center.x * bs + 8, (center.y - 3) * bs)
	player.velocity = Vector2.ZERO
	await _settle(34)
	if _world._camera:
		_world._camera.zoom = Vector2(1.5, 1.5)
		_world._camera.position_smoothing_enabled = false
	# Clean architectural shot: hide the HUD + the S.A.M. companion/prompt clutter.
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	await _settle(26)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/structure.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("STRUCTURE seed=%d -> house (%d,%d) abs=%s" % [seed_v, center.x, center.y, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Surface-biome showcase — finds the nearest column of the given biome (snow/desert/
## forest/plains), teleports there in daylight, captures it.  -- biome <name> [seed]
func _run_biome(args: Array) -> void:
	var which := String(args[1]) if args.size() > 1 else "snow"
	var seed_v : int = int(args[2]) if args.size() > 2 else 7
	_on_start_requested(seed_v)
	# Optional arg 3 = time-of-day (e.g. ~30 = night, to review the aurora on snow nights).
	Progression.play_time = float(args[3]) if args.size() > 3 else 210.0
	var player = _world.get_player()
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var target := WorldGenerator.BIOME_SNOW
	match which:
		"desert":  target = WorldGenerator.BIOME_DESERT
		"forest":  target = WorldGenerator.BIOME_FOREST
		"plains":  target = WorldGenerator.BIOME_PLAINS
		"jungle":  target = WorldGenerator.BIOME_JUNGLE
		"corrupt": target = WorldGenerator.BIOME_CORRUPT
		"alien":   target = WorldGenerator.BIOME_ALIEN
		_:         target = WorldGenerator.BIOME_SNOW
	var spawn_bx := int(player.global_position.x / bs)
	var found := -1
	for r: int in range(0, 9000):
		for bx: int in [spawn_bx + r, spawn_bx - r]:
			if bx > 20 and bx < WorldGenerator.WORLD_WIDTH - 20 and int(gen.biome_at(bx)) == target:
				found = bx
				break
		if found >= 0:
			break
	if found < 0:
		print("BIOME: no '%s' biome found (seed %d)" % [which, seed_v])
		get_tree().quit()
		return
	# Centre on the MIDDLE of the contiguous run of this biome — narrow scars (corruption)
	# would otherwise be missed if we just offset a fixed amount past the first match.
	var run_lo := found
	var run_hi := found
	while run_lo > 21 and int(gen.biome_at(run_lo - 1)) == target:
		run_lo -= 1
	while run_hi < WorldGenerator.WORLD_WIDTH - 21 and int(gen.biome_at(run_hi + 1)) == target:
		run_hi += 1
	var col := (run_lo + run_hi) / 2
	var sy: int = gen.get_surface_row(col)
	player.global_position = Vector2(col * bs + 8, (sy - 4) * bs)
	player.velocity = Vector2.ZERO
	await _settle(36)
	if _world._camera:
		_world._camera.zoom = Vector2(1.4, 1.4)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	await get_tree().create_timer(2.2).timeout   # real time so eased FX (aurora) reach full
	await _settle(20)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/biome_%s.png" % which
	get_viewport().get_texture().get_image().save_png(path)
	print("BIOME seed=%d which=%s at bx=%d -> %s" % [seed_v, which, found, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Headless biome-distribution diagnostic: tallies biome_at across the whole world and
## prints the practical min/max of the corruption-overlay noise sample so thresholds can
## be tuned without guessing.  -- biomescan [seed]
func _run_biomescan(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	var gen := WorldGenerator.new(seed_v)
	var counts := {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	var cmin := 1.0
	var cmax := -1.0
	for bx: int in range(0, WorldGenerator.WORLD_WIDTH, 4):
		var b: int = gen.biome_at(bx)
		counts[b] = int(counts[b]) + 1
		var c: float = gen._biome_noise.get_noise_1d(float(bx) + 9000.0)
		cmin = minf(cmin, c)
		cmax = maxf(cmax, c)
	print("BIOMESCAN seed=%d corrupt_noise_range=[%.3f, %.3f] counts(plains/desert/forest/snow/jungle/corrupt)=%s"
		% [seed_v, cmin, cmax, str([counts[0], counts[1], counts[2], counts[3], counts[4], counts[5]])])
	get_tree().quit()


## Tree-felling behavioural test: finds a tree near spawn, counts its trunk+canopy
## tiles, chops the BASE trunk (via the real mining path), then asserts the whole tree
## above the cut is gone. Saves before/after shots. Run WITHOUT --headless: -- fell [seed]
func _run_fell(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	await _settle(20)
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var spawn_bx := int(player.global_position.x / bs)
	# Find a column with a trunk just above its surface.
	var tree_col := -1
	var base_row := -1
	for r: int in range(0, 200):
		for col: int in [spawn_bx + r, spawn_bx - r]:
			var surf: int = gen.get_surface_row(col)
			if cm.get_block(col, surf - 1) == Blocks.TREE_TRUNK:
				tree_col = col
				# Walk DOWN to the lowest trunk tile (the base).
				var ry := surf - 1
				while cm.get_block(col, ry + 1) == Blocks.TREE_TRUNK:
					ry += 1
				base_row = ry
				break
		if tree_col >= 0:
			break
	if tree_col < 0:
		print("FELL: no tree found near spawn (seed %d)" % seed_v)
		get_tree().quit()
		return
	# Measure THIS tree by its trunk COLUMN (unambiguous — one tree) + the canopy leaves
	# near it. A connected-component count would bleed across the dense forest where
	# canopies touch, so we anchor on the trunk column and a tight canopy band.
	var count_trunk := func() -> int:
		var n := 0
		for by: int in range(base_row - 30, base_row + 1):
			if cm.get_block(tree_col, by) == Blocks.TREE_TRUNK:
				n += 1
		return n
	var count_canopy := func() -> int:
		var n := 0
		for by: int in range(base_row - 30, base_row + 1):
			for bx: int in range(tree_col - 5, tree_col + 6):
				var b: int = cm.get_block(bx, by)
				if b == Blocks.LEAVES or b == Blocks.CORRUPT_LEAVES:
					n += 1
		return n
	var trunk_before: int = count_trunk.call()
	var canopy_before: int = count_canopy.call()
	# Frame the tree, hide HUD/SAM, shoot "before".
	player.global_position = Vector2(tree_col * bs + bs * 0.5, (base_row - 2) * bs)
	player.velocity = Vector2.ZERO
	if _world._camera:
		_world._camera.zoom = Vector2(2.2, 2.2)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	await _settle(16)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/fell_before.png")
	# Chop the base trunk through the REAL mining path (set_block AIR + _fell_tree).
	player._do_mine(Vector2i(tree_col, base_row), Blocks.TREE_TRUNK)
	await _settle(16)
	var trunk_after: int = count_trunk.call()
	var canopy_after: int = count_canopy.call()
	get_viewport().get_texture().get_image().save_png(dir + "/fell_after.png")
	var ok := trunk_after == 0 and canopy_after < canopy_before
	print("FELL seed=%d base=(%d,%d) trunk=%d->%d canopy=%d->%d RESULT=%s abs=%s" % [
		seed_v, tree_col, base_row, trunk_before, trunk_after, canopy_before, canopy_after,
		"PASS" if ok else "FAIL", ProjectSettings.globalize_path(dir + "/fell_after.png")])
	get_tree().quit()


## Z-ORDER test: finds a tree near spawn, freezes a zombie + a sheep against the trunk and
## a bird up in the canopy, then screenshots. They MUST render in FRONT of the trunk/leaves
## (z2 > world foreground z0). Prints each entity's z_index. Run WITHOUT --headless: -- treez [seed]
func _run_treez(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	await _settle(20)
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var spawn_bx := int(player.global_position.x / bs)
	# Find a column with a TALL trunk (>=5 tiles) so the entities clearly overlap real
	# trunk, not just floating canopy. Surface scan as in -- fell, plus a height gate.
	var tree_col := -1
	var base_row := -1
	var top_row  := -1
	for r: int in range(0, 240):
		for col: int in [spawn_bx + r, spawn_bx - r]:
			var surf: int = gen.get_surface_row(col)
			if cm.get_block(col, surf - 1) != Blocks.TREE_TRUNK:
				continue
			var lo := surf - 1
			while cm.get_block(col, lo + 1) == Blocks.TREE_TRUNK:
				lo += 1
			var hi := lo
			while cm.get_block(col, hi - 1) == Blocks.TREE_TRUNK:
				hi -= 1
			if lo - hi + 1 >= 5:
				tree_col = col
				base_row = lo
				top_row  = hi
				break
		if tree_col >= 0:
			break
	if tree_col < 0:
		print("TREEZ: no tall tree found near spawn (seed %d)" % seed_v)
		get_tree().quit()
		return
	var am = _world._animals
	# Spawn against the trunk: zombie mid-trunk, sheep at the foot, bird in the canopy.
	_world._enemies._spawn("zombie", tree_col, base_row - 4)
	if am != null:
		am._spawn("sheep", tree_col, base_row - 1)
		am._spawn("bird",  tree_col, top_row - 1)
	# Also place an NPC against the trunk — NPCs had the same z-order bug. Loaded by
	# path (CLI-safe); physics off immediately so it can't wander before the shot.
	var npc = (load("res://scripts/NPC.gd") as GDScript).new()
	npc.setup("merchant", _world._chunk_manager, null)
	_world.add_child(npc)
	npc.set_physics_process(false)
	await _settle(6)
	# Freeze every spawned entity ONTO the trunk column so collision can't nudge it off
	# the tree before the shot — we only care about draw order, not physics here.
	var froze := []
	var zlist := []
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not ("kind" in e):
			continue   # bosses share the "enemies" group but have no `kind`
		var n := e as Node2D
		var row := base_row - 3
		if e.is_in_group("animals"):
			row = base_row - 1 if e.kind == "sheep" else top_row - 1
		n.global_position = Vector2(tree_col * bs + bs * 0.5, row * bs + bs * 0.5)
		if n.has_method("set_physics_process"):
			n.set_physics_process(false)
		if "velocity" in n:
			n.velocity = Vector2.ZERO
		froze.append(n)
		zlist.append("%s z=%d" % [str(e.kind), n.z_index])
	if is_instance_valid(npc):
		npc.global_position = Vector2(tree_col * bs + bs * 0.5, (base_row - 2) * bs + bs * 0.5)
		if "velocity" in npc:
			npc.velocity = Vector2.ZERO
		froze.append(npc)
		zlist.append("npc z=%d" % npc.z_index)
	# Frame: park the player a couple columns to the side so it doesn't occlude the trio,
	# and let the camera follow it (setting camera.position directly gets overwritten by
	# the follow each frame, which is why an explicit camera pos won't stick here).
	player.global_position = Vector2((tree_col + 2) * bs + bs * 0.5, (base_row - 2) * bs)
	player.velocity = Vector2.ZERO
	if _world._camera:
		_world._camera.zoom = Vector2(3.2, 3.2)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	# Hide any speech balloons (SAM intro / NPC chatter) so they don't cover the tree.
	var stk: Array = [get_tree().root]
	while not stk.is_empty():
		var nd: Node = stk.pop_back()
		var scr = nd.get_script()
		if scr != null and String(scr.resource_path).ends_with("SpeechBubble.gd") and nd is CanvasItem:
			(nd as CanvasItem).visible = false
		for ch in nd.get_children():
			stk.append(ch)
	await _settle(16)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/treez.png")
	# Second frame a beat later so the foliage-sway shader can be diffed against the first.
	await get_tree().create_timer(0.7).timeout
	get_viewport().get_texture().get_image().save_png(dir + "/treez2.png")
	print("TREEZ seed=%d tree=(%d,%d..%d) entities=%d [%s] player_z=%d frames=2 abs=%s" % [
		seed_v, tree_col, top_row, base_row, froze.size(), ", ".join(zlist),
		player.z_index, ProjectSettings.globalize_path(dir + "/treez.png")])
	get_tree().quit()


## Sapling-growth behavioural test: plants a sapling on grass near spawn, asserts it took
## root, then force-grows it and asserts a full tree (trunk + canopy) replaced it. Saves
## before/after shots. Run WITHOUT --headless: -- grow [seed]
func _run_grow(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	await _settle(20)
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var spawn_bx := int(player.global_position.x / bs)
	# Find a grass-type column with clear air above (no existing tree) to plant on.
	var col := -1
	var surf := -1
	for r: int in range(2, 200):
		for c: int in [spawn_bx + r, spawn_bx - r]:
			var s: int = gen.get_surface_row(c)
			var ground: int = cm.get_block(c, s)
			var is_soil: bool = ground == Blocks.GRASS or ground == Blocks.JUNGLE_GRASS \
				or ground == Blocks.CORRUPT_GRASS or ground == Blocks.SNOW
			if is_soil and cm.get_block(c, s - 1) == Blocks.AIR and cm.get_block(c, s - 5) == Blocks.AIR:
				col = c
				surf = s
				break
		if col >= 0:
			break
	if col < 0:
		print("GROW: no clear grass column found (seed %d)" % seed_v)
		get_tree().quit()
		return
	var spot := Vector2i(col, surf - 1)
	# Plant a sapling (the same block an acorn places).
	cm.set_block(spot.x, spot.y, Blocks.SAPLING)
	var planted := cm.get_block(spot.x, spot.y) == Blocks.SAPLING
	# Frame it, hide HUD/SAM, shoot "before".
	player.global_position = Vector2(col * bs + bs * 0.5, (surf - 3) * bs)
	player.velocity = Vector2.ZERO
	if _world._camera:
		_world._camera.zoom = Vector2(2.4, 2.4)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	await _settle(16)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/grow_before.png")
	# Force the growth (the live tick uses the same call on a timer).
	cm.grow_tree_at(spot)
	await _settle(16)
	var trunk := 0
	var leaves := 0
	for by: int in range(surf - 12, surf):
		if cm.get_block(col, by) == Blocks.TREE_TRUNK:
			trunk += 1
		for bx: int in range(col - 4, col + 5):
			var b: int = cm.get_block(bx, by)
			if b == Blocks.LEAVES or b == Blocks.CORRUPT_LEAVES:
				leaves += 1
	get_viewport().get_texture().get_image().save_png(dir + "/grow_after.png")
	var ok := planted and trunk >= 3 and leaves > 0 and cm.get_block(spot.x, spot.y) == Blocks.TREE_TRUNK
	print("GROW seed=%d spot=(%d,%d) planted=%s trunk=%d leaves=%d RESULT=%s abs=%s" % [
		seed_v, col, surf - 1, str(planted), trunk, leaves, "PASS" if ok else "FAIL",
		ProjectSettings.globalize_path(dir + "/grow_after.png")])
	get_tree().quit()


## Farming behavioural + visual test: plants a crop seedling on soil, runs the real crop
## tick until it ripens, and asserts the harvest yields tuberculo. Captures seedling +
## ripe stages. Run WITHOUT --headless: -- farm [seed]
func _run_farm(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 90.0
	await _settle(20)
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var spawn_bx := int(player.global_position.x / bs)
	var col := -1
	var surf := -1
	for r: int in range(2, 200):
		for c: int in [spawn_bx + r, spawn_bx - r]:
			var s: int = gen.get_surface_row(c)
			var ground: int = cm.get_block(c, s)
			var is_soil: bool = ground == Blocks.GRASS or ground == Blocks.JUNGLE_GRASS or ground == Blocks.DIRT
			if is_soil and cm.get_block(c, s - 1) == Blocks.AIR:
				col = c
				surf = s
				break
		if col >= 0:
			break
	if col < 0:
		print("FARM: no clear soil column found (seed %d)" % seed_v)
		get_tree().quit()
		return
	var spot := Vector2i(col, surf - 1)
	# Plant the seedling (the block a "semente" places).
	cm.set_block(spot.x, spot.y, Blocks.CROP_SEEDLING)
	var planted := cm.get_block(spot.x, spot.y) == Blocks.CROP_SEEDLING
	var can_grow := cm._crop_can_grow(spot)   # proves the soil + headroom gate
	player.global_position = Vector2(col * bs + bs * 0.5, (surf - 3) * bs)
	player.velocity = Vector2.ZERO
	if _world._camera:
		_world._camera.zoom = Vector2(2.6, 2.6)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	await _settle(16)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/farm_seedling.png")
	# Run the REAL crop tick until it ripens (each call advances past CROP_TICK = one roll).
	var grew := false
	for _i in range(80):
		cm._tick_crops(10.0)
		if cm.get_block(spot.x, spot.y) == Blocks.CROP_RIPE:
			grew = true
			break
	await _settle(16)
	get_viewport().get_texture().get_image().save_png(dir + "/farm_ripe.png")
	var harvest_ok := Blocks.get_drop(Blocks.CROP_RIPE) == "tuberculo"
	var ok := planted and can_grow and grew and harvest_ok
	print("FARM seed=%d spot=(%d,%d) planted=%s can_grow=%s ripened=%s harvest=%s RESULT=%s abs=%s" % [
		seed_v, col, surf - 1, str(planted), str(can_grow), str(grew), str(harvest_ok),
		"PASS" if ok else "FAIL", ProjectSettings.globalize_path(dir + "/farm_ripe.png")])
	get_tree().quit()


## Swim/buoyancy game-feel behavioural test: finds a deep water pool, drops the player in
## (submerged) + an item at the bottom, waits real time, and asserts the buoyancy/current
## (player drifts sideways + sinks slowly, doesn't free-fall) and that the item floats UP
## toward the surface. Full-bright capture. Run WITHOUT --headless: -- swim [seed]
func _run_swim(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	var surf := gen.get_surface_row(px)
	# March downward (generating chunks) to find a column with >=4 stacked water cells.
	var pool := Vector2i(-1, -1)   # the TOP water cell of the pool
	var depth := 14
	while depth < 240 and pool.x < 0:
		player.global_position = Vector2(px * bs + 8, (surf + depth) * bs)
		player.velocity = Vector2.ZERO
		await _settle(18)
		for by in range(surf + depth - 20, surf + depth + 70):
			for dx in range(-48, 49):
				var c := px + dx
				if cm.get_block(c, by) == Blocks.WATER and cm.get_block(c, by - 1) != Blocks.WATER \
						and cm.get_block(c, by + 3) == Blocks.WATER:
					pool = Vector2i(c, by)
					break
			if pool.x >= 0:
				break
		depth += 60
	if pool.x < 0:
		print("WATER: no deep pool near column %d (seed %d)" % [px, seed_v])
		get_tree().quit()
		return
	# Submerge the player one cell below the pool surface.
	player.global_position = Vector2(pool.x * bs + 8, (pool.y + 1) * bs + 4)
	player.velocity = Vector2.ZERO
	await _settle(10)
	var p0: Vector2 = player.global_position
	# Phase 1 — player buoyancy/current: wait in REAL time (the uncapped harness would
	# under-integrate a frame-count wait). No item yet, so the pickup magnet can't skew it.
	await get_tree().create_timer(1.2).timeout
	var p1: Vector2 = player.global_position
	var drift := absf(p1.x - p0.x)
	var sink := p1.y - p0.y
	# Phase 2 — item buoyancy: park the player far above so its pickup magnet can't grab
	# the item, then drop one at the pool bottom and watch it float up to the surface.
	player.global_position = Vector2(pool.x * bs + 8, (pool.y - 34) * bs)
	player.velocity = Vector2.ZERO
	await _settle(6)
	var drop_mgr = player._drop_manager
	var item_y0 := 0.0
	var item = null
	if drop_mgr != null:
		var bottom_y := pool.y
		while cm.get_block(pool.x, bottom_y + 1) == Blocks.WATER:
			bottom_y += 1
		drop_mgr.spawn("wood", 1, Vector2(pool.x * bs + 8, bottom_y * bs + 6))
		if drop_mgr.get_child_count() > 0:
			item = drop_mgr.get_child(drop_mgr.get_child_count() - 1)
			item_y0 = item.global_position.y
	await get_tree().create_timer(1.5).timeout
	var item_rise := 0.0
	if item != null and is_instance_valid(item):
		item_rise = item_y0 - item.global_position.y   # +ve = rose toward the surface
	# Bring the player back beside the pool so the capture frames it (instant shot → the
	# magnet won't have time to pull the floating item).
	player.global_position = Vector2(pool.x * bs + 8, (pool.y - 2) * bs)
	player.velocity = Vector2.ZERO
	# Full-bright capture so the pool + floating item are visible.
	if _world._lighting:
		_world._lighting.set_process(false)
		for ch in _world._lighting.get_children():
			if ch is CanvasModulate:
				ch.color = Color(1, 1, 1)
	if _world._camera:
		_world._camera.zoom = Vector2(2.6, 2.6)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	await _settle(16)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/water.png")
	# Gate on the two reliable signals (item floats up + player doesn't free-fall); drift
	# depends on the pool's width/wall so it's reported, not asserted.
	var ok := sink < 220.0 and item_rise > 6.0
	print("WATER seed=%d pool=(%d,%d) drift=%.1f sink=%.1f item_rise=%.1f RESULT=%s abs=%s" % [
		seed_v, pool.x, pool.y, drift, sink, item_rise, "PASS" if ok else "FAIL",
		ProjectSettings.globalize_path(dir + "/water.png")])
	get_tree().quit()


## Water horizontal-spread behavioural test: carves a flat-floored basin underground,
## drops a tall water column at the LEFT end, lets the liquid sim run in real time, then
## asserts the water spread sideways across the basin (not just a static column). Full-
## bright capture. Run WITHOUT --headless: -- spread [seed]
func _run_spread(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	await _settle(20)
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	var floor_y: int = gen.get_surface_row(px) + 28   # underground, away from the surface
	# Carve a sealed basin: solid floor + side walls, hollow interior.
	for x: int in range(-14, 15):
		cm.set_block_silent(px + x, floor_y + 1, Blocks.STONE)
		for y: int in range(floor_y - 6, floor_y + 1):
			cm.set_block_silent(px + x, y, Blocks.AIR)
	for y: int in range(floor_y - 6, floor_y + 2):
		cm.set_block_silent(px - 15, y, Blocks.STONE)
		cm.set_block_silent(px + 15, y, Blocks.STONE)
	# Pour a 2-wide, 6-tall water column at the LEFT end and wake those cells.
	var src_x := px - 12
	for x: int in [src_x, src_x + 1]:
		for y: int in range(floor_y - 5, floor_y + 1):
			cm.set_block_silent(x, y, Blocks.WATER)
			cm.queue_liquid(x, y)
	# Frame the basin + full-bright + hide HUD, shoot "before".
	player.global_position = Vector2(px * bs + 8, (floor_y - 3) * bs)
	player.velocity = Vector2.ZERO
	if _world._darkness:
		_world._darkness.visible = false          # lift the underground darkness overlay
	if _world._lighting:
		_world._lighting.set_process(false)
		for ch in _world._lighting.get_children():
			if ch is CanvasModulate:
				ch.color = Color(1, 1, 1)
	if _world._camera:
		_world._camera.zoom = Vector2(2.0, 2.0)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	await _settle(12)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/spread_before.png")
	# Let the liquid sim run in REAL time so it can fan out across the floor.
	await get_tree().create_timer(3.0).timeout
	# Measure the horizontal span of water along the basin.
	var min_x := 999
	var max_x := -999
	var cells := 0
	for x: int in range(-14, 15):
		for y: int in range(floor_y - 6, floor_y + 1):
			if cm.get_block(px + x, y) == Blocks.WATER:
				cells += 1
				min_x = mini(min_x, x)
				max_x = maxi(max_x, x)
	# Lift the camera so the basin sits in the LOWER frame, clear of the centred act-intro
	# overlay that the HUD hide doesn't remove.
	player.global_position = Vector2(px * bs + 8, (floor_y - 13) * bs)
	player.velocity = Vector2.ZERO
	await _settle(10)
	get_viewport().get_texture().get_image().save_png(dir + "/spread_after.png")
	var span := (max_x - min_x) if max_x > -999 else 0
	# A 2-wide column fanned out across the floor → wide span AND thin (≈1-2 deep), proving
	# it spread + levelled rather than staying a tall pile.
	var thin: bool = cells <= 2 * (span + 1)
	var ok := span >= 8 and thin
	print("SPREAD seed=%d src_x=%d water_cells=%d span=%d thin=%s RESULT=%s abs=%s" % [
		seed_v, src_x, cells, span, str(thin), "PASS" if ok else "FAIL",
		ProjectSettings.globalize_path(dir + "/spread_after.png")])
	get_tree().quit()


## Enemy-stacking behavioural test: spawns 6 zombies at ONE spot by the player, lets them
## run, then asserts they FANNED OUT horizontally (not piled into a vertical tower at one
## column). Daylight capture. Run WITHOUT --headless: -- stack [seed]
## Water showcase: builds a daylight arena with a top reservoir draining through a
## 1-wide spout into a lower pool, so you see BOTH a falling stream and a flat pool
## surface. Player hidden, HUD/story cards hidden, zoomed in. Run WITHOUT --headless:
## -- wshow [seed]
func _run_wshow(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	await _settle(20)
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	var surf : int = gen.get_surface_row(px)
	var left := px - 6
	var right := px + 6
	var topy := surf - 15
	var floory := surf + 1
	# Hollow the arena and wall it with stone so the pool is contained.
	for y: int in range(topy - 1, floory + 1):
		for x: int in range(left - 1, right + 2):
			cm.set_block_silent(x, y, Blocks.AIR)
	for x: int in range(left - 1, right + 2):
		cm.set_block_silent(x, floory, Blocks.STONE)
	for y: int in range(topy - 1, floory + 1):
		cm.set_block_silent(left - 1, y, Blocks.STONE)
		cm.set_block_silent(right + 1, y, Blocks.STONE)
	# Reservoir shelf with a single 1-wide hole at the centre = the spout.
	var shelfy := topy + 4
	for x: int in range(left, right + 1):
		if x != px:
			cm.set_block_silent(x, shelfy, Blocks.STONE)
	# Fill the reservoir above the shelf, and pre-fill a settled pool at the bottom.
	for y: int in range(topy, shelfy):
		for x: int in range(left, right + 1):
			cm.set_block_silent(x, y, Blocks.WATER)
			cm.queue_liquid(x, y)
	for y: int in range(floory - 3, floory):
		for x: int in range(left, right + 1):
			cm.set_block_silent(x, y, Blocks.WATER)
			cm.queue_liquid(x, y)
	await get_tree().create_timer(2.0).timeout
	# Keep the spout fed so a stream is mid-air for the shot.
	for _r: int in range(3):
		for x: int in range(left, right + 1):
			for y: int in range(topy, topy + 2):
				if cm.get_block(x, y) == Blocks.AIR:
					cm.set_block_silent(x, y, Blocks.WATER)
					cm.queue_liquid(x, y)
		await get_tree().create_timer(0.4).timeout
	# Frame: hide the player, centre the camera on the arena via the follow target.
	player.global_position = Vector2(px * bs + bs * 0.5, (topy + floory) * 0.5 * bs)
	player.velocity = Vector2.ZERO
	player.visible = false
	if _world._camera:
		_world._camera.zoom = Vector2(2.0, 2.0)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	var stk: Array = [get_tree().root]
	while not stk.is_empty():
		var nd: Node = stk.pop_back()
		var scr = nd.get_script()
		if scr != null:
			var p := String(scr.resource_path)
			if p.ends_with("StoryBeatUI.gd") or p.ends_with("SpeechBubble.gd"):
				nd.queue_free()       # banner may be a CanvasLayer (no `visible`) → free it
				continue
		for ch in nd.get_children():
			stk.append(ch)
	await _settle(10)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/wshow.png")
	# Second frame a beat later so the animated wave/caustic can be diffed against the first.
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png(dir + "/wshow2.png")
	print("WSHOW seed=%d arena=(%d..%d, %d..%d) frames=2 abs=%s" % [
		seed_v, left, right, topy, floory, ProjectSettings.globalize_path(dir + "/wshow.png")])
	get_tree().quit()


func _run_stack(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	await _settle(20)
	var player = _world.get_player()
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	var surf: int = gen.get_surface_row(px)
	player.global_position = Vector2(px * bs + 8, (surf - 1) * bs)
	player.velocity = Vector2.ZERO
	player.hp = 99999          # survive the swarm so death doesn't change their behaviour
	# Spawn 6 zombies all at the SAME column, a few tiles to the right of the player.
	var spawn_bx := px + 4
	for _i in range(6):
		_world._enemies._spawn("zombie", spawn_bx, surf - 2)
	await _settle(8)
	if _world._camera:
		_world._camera.zoom = Vector2(1.7, 1.7)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	# Let them settle/separate in REAL time.
	await get_tree().create_timer(2.5).timeout
	# Measure spread + per-column crowding.
	var per_col := {}
	var min_bx := 99999
	var max_bx := -99999
	var count := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var ebx := int((e as Node2D).global_position.x / bs)
		per_col[ebx] = int(per_col.get(ebx, 0)) + 1
		min_bx = mini(min_bx, ebx)
		max_bx = maxi(max_bx, ebx)
		count += 1
	var max_per_col := 0
	for k in per_col:
		max_per_col = maxi(max_per_col, int(per_col[k]))
	var span := (max_bx - min_bx) if count > 0 else 0
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/stack.png")
	var ok := count >= 4 and span >= 3 and max_per_col <= 3
	print("STACK seed=%d enemies=%d span=%d max_per_col=%d RESULT=%s abs=%s" % [
		seed_v, count, span, max_per_col, "PASS" if ok else "FAIL",
		ProjectSettings.globalize_path(dir + "/stack.png")])
	get_tree().quit()


## Consolidated behavioural test for this batch's bug fixes: lava damage, item-burns-in-
## lava, solid placement rejected inside the body, no melee through walls, enemies drop
## down a ledge. Prints one PASS/FAIL line each. Run WITHOUT --headless: -- bugcheck [seed]
func _run_bugcheck(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	await _settle(20)
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	var surf: int = gen.get_surface_row(px)

	# 1) LAVA DAMAGES THE PLAYER -------------------------------------------------
	var lx := px + 30
	var ly := surf
	cm.set_block_silent(lx, ly + 1, Blocks.STONE)     # floor
	cm.set_block_silent(lx, ly, Blocks.LAVA)          # lava pool cell
	cm.set_block_silent(lx, ly - 1, Blocks.AIR)
	player.global_position = Vector2(lx * bs + 6, (ly - 1) * bs + 2)
	player.velocity = Vector2.ZERO
	player.hp = 100
	var hp0: int = player.hp
	await get_tree().create_timer(1.3).timeout
	print("BUGCHECK | LAVA_DMG hp %d->%d  %s" % [hp0, player.hp, "PASS" if player.hp < hp0 else "FAIL"])

	# 2) ITEM BURNS IN LAVA ------------------------------------------------------
	var burned := "FAIL"
	if player._drop_manager != null:
		var dm = player._drop_manager
		dm.spawn("wood", 1, Vector2(lx * bs + 6, (ly) * bs + 6))
		var it = dm.get_child(dm.get_child_count() - 1) if dm.get_child_count() > 0 else null
		await get_tree().create_timer(0.6).timeout
		burned = "PASS" if (it == null or not is_instance_valid(it)) else "FAIL"
	print("BUGCHECK | ITEM_LAVA_BURN  %s" % burned)
	cm.set_block_silent(lx, ly, Blocks.AIR)

	# 3) SOLID PLACEMENT REJECTED INSIDE THE BODY --------------------------------
	var fx := px - 30
	for yy: int in range(surf - 3, surf):
		cm.set_block_silent(fx, yy, Blocks.AIR)
	cm.set_block_silent(fx, surf, Blocks.STONE)
	player.global_position = Vector2(fx * bs + 6, (surf - 2) * bs)   # standing on the floor
	player.velocity = Vector2.ZERO
	player.hp = 100
	await _settle(6)
	player.inventory.add_item("stone", 5)
	var feet_cell := Vector2i(fx, surf - 1)                          # a cell the body overlaps
	_select(player.inventory, "stone")
	player._do_place(feet_cell)
	var placed_blocked: bool = cm.get_block(feet_cell.x, feet_cell.y) == Blocks.AIR
	print("BUGCHECK | PLACE_IN_BODY_BLOCKED  %s" % ["PASS" if placed_blocked else "FAIL"])

	# 4) NO MELEE THROUGH WALLS --------------------------------------------------
	var wx := px + 60
	for yy: int in range(surf - 3, surf):
		cm.set_block_silent(wx, yy, Blocks.AIR)
		cm.set_block_silent(wx + 2, yy, Blocks.STONE)               # a wall 2 cells right
		cm.set_block_silent(wx + 3, yy, Blocks.AIR)
	cm.set_block_silent(wx, surf, Blocks.STONE)
	cm.set_block_silent(wx + 3, surf, Blocks.STONE)
	player.global_position = Vector2(wx * bs + 6, (surf - 2) * bs)
	player.velocity = Vector2.ZERO
	player._facing = 1
	_world._enemies._spawn("zombie", wx + 3, surf - 1)              # behind the wall
	await _settle(8)
	var foe = null
	for e in get_tree().get_nodes_in_group("enemies"):
		foe = e
	var ehp0: int = foe.hp if foe else -1
	player._attack_cd = 0.0
	_select(player.inventory, "pickaxe")
	player._try_attack()
	await _settle(4)
	var ehp1: int = foe.hp if (foe and is_instance_valid(foe)) else -1
	print("BUGCHECK | NO_HIT_THRU_WALL ehp %d->%d  %s" % [ehp0, ehp1, "PASS" if ehp1 == ehp0 else "FAIL"])

	# 5) ENEMIES DROP DOWN A LEDGE ----------------------------------------------
	var dxc := px - 60
	for yy: int in range(surf - 8, surf + 6):                        # clear a tall shaft
		for xx: int in range(dxc - 3, dxc + 4):
			cm.set_block_silent(xx, yy, Blocks.AIR)
	for xx: int in range(dxc - 3, dxc + 4):
		cm.set_block_silent(xx, surf + 6, Blocks.STONE)              # floor at the bottom
	cm.set_block_silent(dxc + 3, surf - 1, Blocks.STONE)            # a ledge up-right
	player.global_position = Vector2(dxc * bs + 6, (surf + 5) * bs)  # player at the bottom
	player.velocity = Vector2.ZERO
	player.hp = 100
	_world._enemies._spawn("zombie", dxc + 3, surf - 2)            # zombie up on the ledge
	var drop_foe = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if int((e as Node2D).global_position.y / bs) < surf:
			drop_foe = e
	var fy0: float = (drop_foe as Node2D).global_position.y if drop_foe else 0.0
	await get_tree().create_timer(2.0).timeout
	var fy1: float = (drop_foe as Node2D).global_position.y if (drop_foe and is_instance_valid(drop_foe)) else fy0
	print("BUGCHECK | ENEMY_DROPS_DOWN dy=%.0f  %s" % [fy1 - fy0, "PASS" if (fy1 - fy0) > 24.0 else "FAIL"])
	get_tree().quit()


## Meteor behavioural test: (a) a plank platform across the strike zone survives repeated
## strikes (meteor respects built blocks); (b) strikes on a SNOW column leave OBSIDIAN, not
## hellstone. Prints PASS/FAIL lines. Run WITHOUT --headless: -- meteor [seed]
func _run_meteor(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	await _settle(20)
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var we = null
	for c in _world.get_children():
		if c is WorldEvents:
			we = c
	if we == null:
		print("METEOR: no WorldEvents node")
		get_tree().quit()
		return
	var px := int(player.global_position.x / bs)

	# (a) HOUSE RESPECT: lay a plank roof across the whole ±9 strike band, force many
	# strikes, assert every plank survived.
	for dx: int in range(-12, 13):
		var sy: int = gen.get_surface_row(px + dx)
		cm.set_block(px + dx, sy, Blocks.PLANK)
	var count_planks := func() -> int:
		var n := 0
		for dx: int in range(-12, 13):
			var sy: int = gen.get_surface_row(px + dx)
			for yy: int in range(sy - 3, sy + 3):
				if cm.get_block(px + dx, yy) == Blocks.PLANK:
					n += 1
		return n
	var planks0: int = count_planks.call()
	player.global_position = Vector2(px * bs + 6, (gen.get_surface_row(px) - 8) * bs)
	for _i in range(16):
		we._strike_meteor()
	await _settle(6)
	var planks1: int = count_planks.call()
	print("METEOR | HOUSE_RESPECT planks %d->%d  %s" % [planks0, planks1, "PASS" if planks1 >= planks0 else "FAIL"])

	# (b) SNOW -> OBSIDIAN: find a snow column with snow for ±10 around it, strike there,
	# assert obsidian appears and no hellstone is left in the snow.
	var snow_bx := -1
	for r: int in range(0, 9000):
		for c: int in [px + r, px - r]:
			if c > 30 and c < WorldGenerator.WORLD_WIDTH - 30 and int(gen.biome_at(c)) == WorldGenerator.BIOME_SNOW \
					and int(gen.biome_at(c - 10)) == WorldGenerator.BIOME_SNOW \
					and int(gen.biome_at(c + 10)) == WorldGenerator.BIOME_SNOW:
				snow_bx = c
				break
		if snow_bx >= 0:
			break
	if snow_bx < 0:
		print("METEOR | SNOW_OBSIDIAN  SKIP (no wide snow band on seed %d)" % seed_v)
		get_tree().quit()
		return
	player.global_position = Vector2(snow_bx * bs + 6, (gen.get_surface_row(snow_bx) - 8) * bs)
	await _settle(8)
	for _i in range(20):
		we._strike_meteor()
	await _settle(6)
	var obsidian := 0
	var hellstone := 0
	for dx: int in range(-12, 13):
		var c := snow_bx + dx
		if int(gen.biome_at(c)) != WorldGenerator.BIOME_SNOW:
			continue
		var sy: int = gen.get_surface_row(c)
		for yy: int in range(sy - 3, sy + 4):
			var b: int = cm.get_block(c, yy)
			if b == Blocks.OBSIDIAN: obsidian += 1
			elif b == Blocks.HELLSTONE: hellstone += 1
	print("METEOR | SNOW_OBSIDIAN obsidian=%d hellstone=%d  %s" % [
		obsidian, hellstone, "PASS" if (obsidian > 0 and hellstone == 0) else "FAIL"])
	get_tree().quit()


## Behavioural test for the first feature batch: drop item, sand suffocation, craft-anywhere
## station unlock. Prints PASS/FAIL lines. Run WITHOUT --headless: -- feat1 [seed]
func _run_feat1(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	await _settle(20)
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	var surf: int = gen.get_surface_row(px)
	player.global_position = Vector2(px * bs + 6, (surf - 2) * bs)
	player.velocity = Vector2.ZERO
	await _settle(6)

	# DROP ITEM ------------------------------------------------------------------
	player.inventory.add_item("stone", 5)
	_select(player.inventory, "stone")
	var c0: int = player.inventory.count_item("stone")
	var dm = player._drop_manager
	var dn0: int = dm.get_child_count()
	player._drop_selected()
	await _settle(4)
	var c1: int = player.inventory.count_item("stone")
	var dn1: int = dm.get_child_count()
	print("FEAT1 | DROP_ITEM stone %d->%d drops %d->%d  %s" % [
		c0, c1, dn0, dn1, "PASS" if (c1 == c0 - 1 and dn1 > dn0) else "FAIL"])

	# SAND SUFFOCATION -----------------------------------------------------------
	var sx := px + 20
	var sy := surf - 2
	cm.set_block_silent(sx, sy + 1, Blocks.STONE)
	player.global_position = Vector2(sx * bs + 6, sy * bs)
	player.velocity = Vector2.ZERO
	player.hp = 100
	await _settle(4)
	var hp0: int = player.hp
	var hcx := floori(player.global_position.x / bs)
	var hcy := floori(player.global_position.y / bs)
	cm.set_block_silent(hcx, hcy, Blocks.SAND)         # bury the head cell
	await get_tree().create_timer(1.6).timeout
	print("FEAT1 | SUFFOCATE hp %d->%d  %s" % [hp0, player.hp, "PASS" if player.hp < hp0 else "FAIL"])
	cm.set_block_silent(hcx, hcy, Blocks.AIR)
	player.hp = 100

	# CRAFT-ANYWHERE STATION UNLOCK ----------------------------------------------
	Progression.unlocked_stations = {}
	cm.set_block_silent(px + 1, surf - 1, Blocks.FURNACE)
	player.global_position = Vector2(px * bs + 6, (surf - 2) * bs)
	player.nearby_stations()                            # standing near → should unlock
	var was_unlocked: bool = Progression.station_unlocked("furnace")
	player.global_position = Vector2((px + 200) * bs, (surf - 2) * bs)   # walk far away
	var still_unlocked: bool = Progression.station_unlocked("furnace")
	print("FEAT1 | CRAFT_UNLOCK near=%s far=%s  %s" % [
		str(was_unlocked), str(still_unlocked), "PASS" if (was_unlocked and still_unlocked) else "FAIL"])
	get_tree().quit()


## Daytime-threats test: spawns a zombie + armored_zombie + spider at the surface, runs
## the dawn cleanup, asserts the helmeted/spider survive while the plain zombie burns.
## Daylight capture of the survivors. Run WITHOUT --headless: -- daycheck [seed]
func _run_daycheck(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0          # daytime
	await _settle(20)
	var player = _world.get_player()
	var gen = _world._generator
	var em = _world._enemies
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not e.is_in_group("bosses"):
			e.queue_free()
	await _settle(3)
	em._spawn("zombie",         px + 5, gen.get_surface_row(px + 5) - 1)
	em._spawn("armored_zombie", px + 8, gen.get_surface_row(px + 8) - 1)
	em._spawn("crystal_spider", px + 11, gen.get_surface_row(px + 11) - 1)
	await _settle(6)
	var before := get_tree().get_nodes_in_group("enemies").size()
	# Frame the survivors before cleanup for the capture.
	player.global_position = Vector2((px + 8) * bs, (gen.get_surface_row(px + 8) - 3) * bs)
	if _world._camera:
		_world._camera.zoom = Vector2(2.0, 2.0)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	await _settle(10)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/daycheck.png")
	em._dawn_cleanup()
	await _settle(3)
	var zombie_alive := false
	var armored_alive := false
	var spider_alive := false
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		match e.kind:
			"zombie": zombie_alive = true
			"armored_zombie": armored_alive = true
			"crystal_spider": spider_alive = true
	var ok := (not zombie_alive) and armored_alive and spider_alive
	print("DAYCHECK before=%d zombie_burned=%s armored_survived=%s spider_survived=%s  %s" % [
		before, str(not zombie_alive), str(armored_alive), str(spider_alive),
		"PASS" if ok else "FAIL"])
	get_tree().quit()


## Armor-on-sprite test: capture the player bare, equip the bone set, capture again, and
## assert the armor_kit now reports worn plating. Run WITHOUT --headless: -- armor [seed]
func _run_armor(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	await _settle(20)
	var player = _world.get_player()
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	player.global_position = Vector2(px * bs + 6, (gen.get_surface_row(px) - 3) * bs)
	player.velocity = Vector2.ZERO
	if _world._camera:
		_world._camera.zoom = Vector2(4.5, 4.5)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	await _settle(14)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/armor_off.png")
	var kit0: Dictionary = player.equipment.armor_kit() if player.equipment else {}
	for piece: String in ["bone_helmet", "bone_chest", "bone_legs"]:
		player.inventory.add_item(piece, 1)
		player.equipment.equip(piece)
	await _settle(14)
	get_viewport().get_texture().get_image().save_png(dir + "/armor_on.png")
	var kit1: Dictionary = player.equipment.armor_kit()
	var ok := kit1.size() > kit0.size() and (kit1.has("helmet") or kit1.has("chest_armor") or kit1.has("legs_armor"))
	print("ARMOR seed=%d kit_before=%d kit_after=%d keys=%s  %s" % [
		seed_v, kit0.size(), kit1.size(), str(kit1.keys()), "PASS" if ok else "FAIL"])
	get_tree().quit()


## Passive-animals test: force-spawns a sheep + bird, captures them, kills them, asserts
## loot (wool/feather/meat) drops. Run WITHOUT --headless: -- animals [seed]
func _run_animals(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	await _settle(20)
	var player = _world.get_player()
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	var am = _world._animals
	if am == null:
		print("ANIMALS: no animal manager wired")
		get_tree().quit()
		return
	# Clear any wild spawns, then place one sheep + one bird.
	for a in get_tree().get_nodes_in_group("animals"):
		if is_instance_valid(a):
			a.queue_free()
	await _settle(3)
	am._spawn("sheep", px + 4, gen.get_surface_row(px + 4) - 1)
	am._spawn("critter", px + 7, gen.get_surface_row(px + 7) - 1)
	am._spawn("bird", px + 10, gen.get_surface_row(px + 10) - 3)
	am._spawn("butterfly", px + 12, gen.get_surface_row(px + 12) - 4)
	await _settle(6)
	var n_animals := get_tree().get_nodes_in_group("animals").size()
	# Frame them for the capture.
	player.global_position = Vector2((px + 8) * bs, (gen.get_surface_row(px + 8) - 3) * bs)
	if _world._camera:
		_world._camera.zoom = Vector2(1.9, 1.9)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	var stk: Array = [get_tree().root]
	while not stk.is_empty():
		var nd: Node = stk.pop_back()
		var scr = nd.get_script()
		if scr != null:
			var p := String(scr.resource_path)
			if p.ends_with("StoryBeatUI.gd") or p.ends_with("SpeechBubble.gd"):
				nd.queue_free()
				continue
		for ch in nd.get_children():
			stk.append(ch)
	await _settle(10)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/animals.png")
	# Kill them and check loot dropped.
	var dm = player._drop_manager
	var drops0: int = dm.get_child_count()
	for a in get_tree().get_nodes_in_group("animals"):
		if is_instance_valid(a):
			a.take_damage(9999, player.global_position, false)
	await _settle(6)
	var drops1: int = dm.get_child_count()
	var have_items: bool = not Items.get_item("wool").is_empty() and not Items.get_item("feather").is_empty()
	var ok := n_animals >= 2 and drops1 > drops0 and have_items
	print("ANIMALS seed=%d spawned=%d drops %d->%d items(wool+feather)=%s  %s" % [
		seed_v, n_animals, drops0, drops1, str(have_items), "PASS" if ok else "FAIL"])
	get_tree().quit()


## Abandoned-camp showcase — nearest surface scavenger camp to spawn, in daylight.
## Run WITHOUT --headless:  -- camp [seed]
func _run_camp(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var bs := Blocks.BLOCK_SIZE
	var spawn_bx := int(player.global_position.x / bs)
	var center: Vector2i = cm._structures.nearest_camp_center(spawn_bx)
	if center.x < 0:
		print("CAMP: no camp found near spawn (seed %d)" % seed_v)
		get_tree().quit()
		return
	player.global_position = Vector2(center.x * bs + 8, (center.y - 3) * bs)
	player.velocity = Vector2.ZERO
	await _settle(34)
	if _world._camera:
		_world._camera.zoom = Vector2(1.8, 1.8)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	await _settle(26)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/camp.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("CAMP seed=%d -> camp (%d,%d) abs=%s" % [seed_v, center.x, center.y, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Wrecked-ship showcase — locates the nearest crashed hull to spawn and captures
## it in daylight. Run WITHOUT --headless:  -- ship [seed]
func _run_ship(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var bs := Blocks.BLOCK_SIZE
	var spawn_bx := int(player.global_position.x / bs)
	var center: Vector2i = cm._structures.nearest_ship_center(spawn_bx)
	if center.x < 0:
		print("SHIP: no wreck found near spawn (seed %d)" % seed_v)
		get_tree().quit()
		return
	player.global_position = Vector2(center.x * bs + 8, (center.y - 8) * bs)
	player.velocity = Vector2.ZERO
	await _settle(34)
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	if _world._camera:
		_world._camera.zoom = Vector2(1.1, 1.1)
		_world._camera.position_smoothing_enabled = false
	await _settle(24)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/ship.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("SHIP seed=%d -> wreck (%d,%d) abs=%s" % [seed_v, center.x, center.y, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Crashed-pod showcase — locates the nearest escape pod and captures it (small, so
## zoomed in more than the ship). Run WITHOUT --headless:  -- pod [seed]
func _run_pod(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var bs := Blocks.BLOCK_SIZE
	var spawn_bx := int(player.global_position.x / bs)
	var center: Vector2i = cm._structures.nearest_pod_center(spawn_bx)
	if center.x < 0:
		print("POD: no pod found near spawn (seed %d)" % seed_v)
		get_tree().quit()
		return
	player.global_position = Vector2((center.x - 5) * bs, (center.y - 6) * bs)   # stand beside it
	player.velocity = Vector2.ZERO
	await _settle(34)
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	# Clear the act-intro banner + welcome bubble so they don't cover the pod.
	var stk: Array = [get_tree().root]
	while not stk.is_empty():
		var nd: Node = stk.pop_back()
		var scr = nd.get_script()
		if scr != null:
			var sp := String(scr.resource_path)
			if sp.ends_with("StoryBeatUI.gd") or sp.ends_with("SpeechBubble.gd"):
				nd.queue_free()
				continue
		for ch in nd.get_children():
			stk.append(ch)
	if _world._camera:
		_world._camera.zoom = Vector2(2.0, 2.0)
		_world._camera.position_smoothing_enabled = false
	await _settle(24)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/pod.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("POD seed=%d -> pod (%d,%d) abs=%s" % [seed_v, center.x, center.y, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Ancient-temple showcase — locates the nearest shrine and captures it. Cyan
## braziers light it under real cave lighting; add `bright` to force full brightness.
## Run WITHOUT --headless:  -- temple [seed] [bright]
func _run_temple(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var bs := Blocks.BLOCK_SIZE
	var spawn_bx := int(player.global_position.x / bs)
	var center: Vector2i = cm._structures.nearest_temple_center(spawn_bx)
	if center.x < 0:
		print("TEMPLE: no temple found near spawn (seed %d)" % seed_v)
		get_tree().quit()
		return
	player.global_position = Vector2(center.x * bs + 8, center.y * bs)
	player.velocity = Vector2.ZERO
	await _settle(36)
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	if _world._camera:
		_world._camera.zoom = Vector2(1.2, 1.2)
		_world._camera.position_smoothing_enabled = false
	await _settle(24)
	if "bright" in args:
		if _world._lighting:
			_world._lighting.set_process(false)
			for c in _world._lighting.get_children():
				if c is CanvasModulate:
					c.color = Color(1, 1, 1)
		await _settle(12)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/temple.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("TEMPLE seed=%d -> temple (%d,%d) abs=%s" % [seed_v, center.x, center.y, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Underground-city showcase — locates the nearest abandoned colony district and
## captures it. Add `bright` to force full brightness. Run WITHOUT --headless:
##   -- city [seed] [bright]
func _run_city(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var bs := Blocks.BLOCK_SIZE
	var spawn_bx := int(player.global_position.x / bs)
	var center: Vector2i = cm._structures.nearest_city_center(spawn_bx)
	if center.x < 0:
		print("CITY: no district found near spawn (seed %d)" % seed_v)
		get_tree().quit()
		return
	player.global_position = Vector2(center.x * bs + 8, center.y * bs)
	player.velocity = Vector2.ZERO
	await _settle(38)
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	var _beat_ui = StoryManager.get_node_or_null("StoryBeatUI")   # hide the opening act card
	if _beat_ui:
		_beat_ui.visible = false
	if _world._camera:
		_world._camera.zoom = Vector2(1.0, 1.0)
		_world._camera.position_smoothing_enabled = false
	await _settle(24)
	if "bright" in args:
		if _world._lighting:
			_world._lighting.set_process(false)
			for c in _world._lighting.get_children():
				if c is CanvasModulate:
					c.color = Color(1, 1, 1)
		await _settle(12)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/city.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("CITY seed=%d -> district (%d,%d) abs=%s" % [seed_v, center.x, center.y, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Falling-sand test — builds a sand column on a support over a shaft, mines the
## support, and captures the collapse frame-by-frame (and prints how much sand
## settled at the bottom). Run WITHOUT --headless:  -- sand [seed]
func _run_sand(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs) + 12
	var top := gen.get_surface_row(px) + 8
	await _settle(20)
	# A vertical shaft with a stone floor + a 4-tall sand column on a stone ledge.
	for dy in range(-4, 14):
		for dx in range(-3, 4):
			cm.set_block_silent(px + dx, top + dy, Blocks.AIR)
	for dx in range(-3, 4):
		cm.set_block_silent(px + dx, top + 14, Blocks.STONE)
	for k in range(0, 4):
		cm.set_block_silent(px, top - 1 - k, Blocks.SAND)
	cm.set_block_silent(px, top, Blocks.STONE)            # the support ledge
	cm.set_block_silent(px - 6, top + 11, Blocks.STONE)   # a ledge for the camera/player
	player.global_position = Vector2((px - 6) * bs + 8, (top + 10) * bs)
	player.velocity = Vector2.ZERO
	if _world._camera:
		_world._camera.zoom = Vector2(1.5, 1.5)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	if _world._lighting:
		_world._lighting.set_process(false)
		for c in _world._lighting.get_children():
			if c is CanvasModulate:
				c.color = Color(1, 1, 1)
	await _settle(16)
	cm.set_block(px, top, Blocks.AIR)                     # mine the support → collapse
	var dir := "user://shots/sand"
	DirAccess.make_dir_recursive_absolute(dir)
	var saved := 0
	for _i in range(0, 12):
		await get_tree().create_timer(0.12).timeout   # REAL time: the harness runs uncapped, so
		await _settle(1)                               # _settle(frames) gave the sand too little
		get_viewport().get_texture().get_image().save_png("%s/%02d.png" % [dir, saved])
		saved += 1
	await get_tree().create_timer(1.5).timeout   # let the last (highest) grain finish falling
	var settled := 0
	for dy in range(0, 14):
		if cm.get_block(px, top + 13 - dy) == Blocks.SAND:
			settled += 1
	print("SAND seed=%d -> settled_sand=%d (want 4) frames=%d abs=%s" % [seed_v, settled, saved, ProjectSettings.globalize_path(dir)])
	get_tree().quit()


## Adaptive-music diagnostic (BEHAVIOURAL, not audible): confirms the soundtrack
## switches to the combat theme when a hostile is near and relaxes when it's gone.
## Prints MUSIC lines. Run WITHOUT --headless (it awaits real time):  -- music [seed]
func _run_music(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	await _settle(20)
	print("MUSIC | at spawn: in_combat=%s track=%s (want day/night)" % [str(AudioManager._in_combat), AudioManager._cur_track])
	# Spawn a hostile near the player → expect the combat theme within ~1s.
	var px := int(player.global_position.x / bs)
	_world._enemies._spawn("zombie", px + 6, gen.get_surface_row(px + 6) - 2)
	await get_tree().create_timer(1.0).timeout
	print("MUSIC | enemy near: in_combat=%s track=%s (want combat)" % [str(AudioManager._in_combat), AudioManager._cur_track])
	# Clear the hostiles → expect it to relax back.
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	await get_tree().create_timer(1.2).timeout
	print("MUSIC | enemies gone: in_combat=%s track=%s (want day/night)" % [str(AudioManager._in_combat), AudioManager._cur_track])
	await _shutdown()


## Underground Aethel-lab showcase — locates the nearest generated lab to spawn,
## teleports into it and captures it. Cyan glow-crystals light it under real cave
## lighting; add the literal `bright` token to force full brightness for art
## inspection. Run WITHOUT --headless:  -- lab [seed] [bright]
func _run_lab(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var bs := Blocks.BLOCK_SIZE
	var spawn_bx := int(player.global_position.x / bs)
	var center: Vector2i = cm._structures.nearest_lab_center(spawn_bx)
	if center.x < 0:
		print("LAB: no lab found near spawn (seed %d)" % seed_v)
		get_tree().quit()
		return
	player.global_position = Vector2(center.x * bs + 8, center.y * bs)
	player.velocity = Vector2.ZERO
	await _settle(36)
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	if _world._camera:
		_world._camera.zoom = Vector2(1.3, 1.3)
		_world._camera.position_smoothing_enabled = false
	await _settle(24)
	if "bright" in args:
		if _world._lighting:
			_world._lighting.set_process(false)
			for c in _world._lighting.get_children():
				if c is CanvasModulate:
					c.color = Color(1, 1, 1)
		await _settle(12)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/lab.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("LAB seed=%d -> lab (%d,%d) abs=%s" % [seed_v, center.x, center.y, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Crystal-geode showcase — nearest mid-depth geode to spawn; cyan glow-crystals light
## it. Add `bright` to force full brightness. Run WITHOUT --headless: -- geode [seed] [bright]
func _run_geode(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var bs := Blocks.BLOCK_SIZE
	var spawn_bx := int(player.global_position.x / bs)
	var center: Vector2i = cm._structures.nearest_geode_center(spawn_bx)
	if center.x < 0:
		print("GEODE: no geode found near spawn (seed %d)" % seed_v)
		get_tree().quit()
		return
	player.global_position = Vector2(center.x * bs + 8, center.y * bs)
	player.velocity = Vector2.ZERO
	await _settle(36)
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	if _world._camera:
		_world._camera.zoom = Vector2(2.4, 2.4)
		_world._camera.position_smoothing_enabled = false
	await _settle(24)
	if "bright" in args:
		if _world._lighting:
			_world._lighting.set_process(false)
			for c in _world._lighting.get_children():
				if c is CanvasModulate:
					c.color = Color(1, 1, 1)
		await _settle(12)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/geode.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("GEODE seed=%d -> geode (%d,%d) abs=%s" % [seed_v, center.x, center.y, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Silicon-garden showcase — nearest Act-II bioluminescent garden cavern to spawn.
## Add `bright` to force full brightness. Run WITHOUT --headless: -- garden [seed] [bright]
func _run_garden(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var bs := Blocks.BLOCK_SIZE
	var spawn_bx := int(player.global_position.x / bs)
	var center: Vector2i = cm._structures.nearest_garden_center(spawn_bx)
	if center.x < 0:
		print("GARDEN: no garden found near spawn (seed %d)" % seed_v)
		get_tree().quit()
		return
	player.global_position = Vector2(center.x * bs + 8, center.y * bs)
	player.velocity = Vector2.ZERO
	await _settle(36)
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	var _beat_ui = StoryManager.get_node_or_null("StoryBeatUI")   # hide the opening act card
	if _beat_ui:
		_beat_ui.visible = false
	if _world._camera:
		_world._camera.zoom = Vector2(1.7, 1.7)
		_world._camera.position_smoothing_enabled = false
	await _settle(24)
	if "bright" in args:
		if _world._lighting:
			_world._lighting.set_process(false)
			for c in _world._lighting.get_children():
				if c is CanvasModulate:
					c.color = Color(1, 1, 1)
		await _settle(12)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/garden.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("GARDEN seed=%d -> garden (%d,%d) abs=%s" % [seed_v, center.x, center.y, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Flesh-chamber showcase — nearest Act-III abyss flesh chamber to spawn.
## Add `bright` to force full brightness. Run WITHOUT --headless: -- flesh [seed] [bright]
func _run_flesh(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var bs := Blocks.BLOCK_SIZE
	var spawn_bx := int(player.global_position.x / bs)
	var center: Vector2i = cm._structures.nearest_flesh_center(spawn_bx)
	if center.x < 0:
		print("FLESH: no flesh chamber found near spawn (seed %d)" % seed_v)
		get_tree().quit()
		return
	player.global_position = Vector2(center.x * bs + 8, center.y * bs)
	player.velocity = Vector2.ZERO
	await _settle(36)
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	var _beat_ui = StoryManager.get_node_or_null("StoryBeatUI")
	if _beat_ui:
		_beat_ui.visible = false
	if _world._camera:
		_world._camera.zoom = Vector2(1.7, 1.7)
		_world._camera.position_smoothing_enabled = false
	await _settle(24)
	if "bright" in args:
		if _world._lighting:
			_world._lighting.set_process(false)
			for c in _world._lighting.get_children():
				if c is CanvasModulate:
					c.color = Color(1, 1, 1)
		await _settle(12)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/flesh.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("FLESH seed=%d -> flesh (%d,%d) abs=%s" % [seed_v, center.x, center.y, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Fossil dig-site showcase — nearest mid-depth petrified-skeleton pocket to spawn.
## Lamp crystals + the survey terminal light it; add `bright` to force full
## brightness. Run WITHOUT --headless: -- fossil [seed] [bright]
func _run_fossil(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var bs := Blocks.BLOCK_SIZE
	var spawn_bx := int(player.global_position.x / bs)
	var center: Vector2i = cm._structures.nearest_fossil_center(spawn_bx)
	if center.x < 0:
		print("FOSSIL: no fossil dig-site found near spawn (seed %d)" % seed_v)
		get_tree().quit()
		return
	player.global_position = Vector2(center.x * bs + 8, center.y * bs)
	player.velocity = Vector2.ZERO
	await _settle(36)
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	var _beat_ui = StoryManager.get_node_or_null("StoryBeatUI")
	if _beat_ui:
		_beat_ui.visible = false
	if _world._camera:
		_world._camera.zoom = Vector2(2.0, 2.0)
		_world._camera.position_smoothing_enabled = false
	await _settle(24)
	if "bright" in args:
		if _world._lighting:
			_world._lighting.set_process(false)
			for c in _world._lighting.get_children():
				if c is CanvasModulate:
					c.color = Color(1, 1, 1)
		await _settle(12)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/fossil.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("FOSSIL seed=%d -> fossil (%d,%d) abs=%s" % [seed_v, center.x, center.y, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Broken-mine showcase — locates the nearest collapsed mining drift to spawn and
## captures it. Exposed Aetherium veins glow cyan under real cave lighting; add the
## literal `bright` token to force full brightness. Run WITHOUT --headless:
##   -- mine [seed] [bright]
func _run_mine(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var bs := Blocks.BLOCK_SIZE
	var spawn_bx := int(player.global_position.x / bs)
	var center: Vector2i = cm._structures.nearest_mine_center(spawn_bx)
	if center.x < 0:
		print("MINE: no mine found near spawn (seed %d)" % seed_v)
		get_tree().quit()
		return
	player.global_position = Vector2(center.x * bs + 8, center.y * bs)
	player.velocity = Vector2.ZERO
	await _settle(36)
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	if _world._camera:
		_world._camera.zoom = Vector2(1.15, 1.15)
		_world._camera.position_smoothing_enabled = false
	await _settle(24)
	if "bright" in args:
		if _world._lighting:
			_world._lighting.set_process(false)
			for c in _world._lighting.get_children():
				if c is CanvasModulate:
					c.color = Color(1, 1, 1)
		await _settle(12)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/mine.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("MINE seed=%d -> mine (%d,%d) abs=%s" % [seed_v, center.x, center.y, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Drowning check: seals a water column, drops the player in, and confirms oxygen
## drains to 0 and then HP starts falling (drowning damage).  godot --path . -- oxygen
func _run_oxygen(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	await _settle(12)
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var bx : int = int(player.global_position.x / Blocks.BLOCK_SIZE)
	var surf : int = int(_world._generator.get_surface_row(bx))
	# Sealed water column: stone floor + side walls so the water can't fall/spill.
	cm.set_block(bx, surf, Blocks.STONE)
	for dy in range(1, 6):
		cm.set_block(bx - 1, surf - dy, Blocks.STONE)
		cm.set_block(bx + 1, surf - dy, Blocks.STONE)
		cm.set_block(bx, surf - dy, Blocks.WATER)
	player.global_position = Vector2(bx * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5, (surf - 1) * Blocks.BLOCK_SIZE)
	player.velocity = Vector2.ZERO
	await _settle(4)
	var oxy0 : float = player.oxygen
	var hp0 : int = player.hp
	await get_tree().create_timer(2.0).timeout
	var oxy_mid : float = player.oxygen
	await get_tree().create_timer(Player.MAX_OXYGEN + 2.0).timeout
	print("OXYGEN: oxy %.1f -> %.1f (2s) -> %.1f, hp %d -> %d (want drains then hp drops)" % [
		oxy0, oxy_mid, player.oxygen, hp0, player.hp])
	get_tree().quit()


## Combat-feel check: spawns an enemy beside the player, hits it, and confirms the
## knockback CARRIES (the enemy is flung away and staggered) instead of being erased
## by the chase-AI on the next frame.  godot --path . -- hitstun [seed]
func _run_hitstun(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	await _settle(12)
	var player = _world.get_player()
	var em = _world._enemies
	var bx : int = int(player.global_position.x / Blocks.BLOCK_SIZE) + 4
	var surf : int = int(_world._generator.get_surface_row(bx))
	em._spawn("slime", bx, surf - 1)
	await _settle(8)
	var e = get_tree().get_first_node_in_group("enemies")
	if e == null:
		print("HITSTUN: no enemy spawned")
		get_tree().quit()
		return
	var x0 : float = e.global_position.x
	e.take_damage(20, player.global_position)
	var vx_after : float = e.velocity.x
	var stun_after : float = e._hitstun
	await get_tree().create_timer(0.06).timeout   # mid-hitstun: AI must NOT have steered yet
	var vx_mid : float = e.velocity.x if is_instance_valid(e) else 0.0
	var stun_mid : float = e._hitstun if is_instance_valid(e) else 0.0
	print("HITSTUN: vx_mid=%.0f stun_mid=%.2f (gate works if stun_mid>0 AND vx_mid>0)" % [vx_mid, stun_mid])
	await get_tree().create_timer(0.06).timeout   # t≈0.12s: still INSIDE the ~0.17s hitstun
	var dx : float = e.global_position.x - x0 if is_instance_valid(e) else 0.0
	# Enemy spawned to the RIGHT of the player, hit from the player → flung further right
	# (dx > 0). Measure INSIDE the stun window: once the stun ends the slime resumes
	# chasing LEFT toward the player, which nets dx negative — correct AI, not a bug. The
	# old 0.3s wait measured after the stun, so it mislabeled working knockback as a fail.
	print("HITSTUN: vx_after=%.0f hitstun=%.2f moved_dx=%.1f (want vx>0, hitstun>0, dx>0)" % [
		vx_after, stun_after, dx])
	get_tree().quit()


## Opens the NPC shop/talk panel (on the merchant if present, else the Guide) and
## captures it, so its visual quality can be judged.  godot --path . -- shop [seed]
func _run_shop(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	# Give the merchant its arrival condition so it moves in with a real shop.
	if _world._inventory:
		_world._inventory.add_item("coin", 100)
	await get_tree().create_timer(8.0).timeout
	await _settle(8)
	var target = null
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.npc_type == "merchant":
			target = n
			break
	if target == null:
		target = _world._npcs._guide
	if target != null and is_instance_valid(target):
		_world.get_player().global_position = target.global_position + Vector2(-20.0, 0.0)
		_world.get_player().velocity = Vector2.ZERO
		await _settle(4)
		_world._npc_ui._open_nearest()
		await _settle(8)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/shop_dialogue.png")   # anchored dialogue card
	if _world._npc_ui._current_npc != null:
		_world._npc_ui._on_negociar()   # reveal the buy/sell shop under the dialogue
		await _settle(8)
	get_viewport().get_texture().get_image().save_png(dir + "/shop.png")
	print("SHOP done target=%s abs=%s" % [
		str(target.npc_type if target else "<none>"), ProjectSettings.globalize_path(dir + "/shop.png")])
	get_tree().quit()


## Liquid-physics check: carves a shaft, drops water in at the top (it should fall to
## the floor), then puts lava next to water (it should harden to obsidian). -- water
func _run_water(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	await _settle(10)
	var cm = _world._chunk_manager
	var gen = _world._generator
	var cx : int = WorldGenerator.WORLD_WIDTH / 2
	var top : int = int(gen.get_surface_row(cx)) + 5
	for dy in range(0, 10):
		cm.set_block(cx, top + dy, Blocks.AIR)   # carve a vertical shaft
	cm.set_block(cx, top + 10, Blocks.STONE)      # solid floor at the bottom
	cm.set_block(cx, top, Blocks.WATER)           # water at the TOP of the shaft
	await get_tree().create_timer(2.0).timeout    # let it fall (tick runs in _process)
	var landed := -1
	for dy in range(9, -1, -1):
		if cm.get_block(cx, top + dy) == Blocks.WATER:
			landed = dy
			break
	print("WATER fell to offset=%d of 9 (9 = resting on the floor)" % landed)
	# Obsidian reaction: lava cell next to a water cell.
	var ox : int = cx + 24
	var oy : int = int(gen.get_surface_row(ox)) + 6
	cm.set_block(ox, oy, Blocks.LAVA)
	cm.set_block(ox + 1, oy, Blocks.WATER)
	await get_tree().create_timer(1.0).timeout
	print("OBSIDIAN: lava cell is now %d (OBSIDIAN=%d, match=%s)" % [
		cm.get_block(ox, oy), Blocks.OBSIDIAN, str(cm.get_block(ox, oy) == Blocks.OBSIDIAN)])
	get_tree().quit()


## Ore-distribution audit: samples a vertical cross-section straight from the
## generator (no world/render needed) and prints, per depth band, how much of the
## solid stone is ore — so the underground richness can be measured + tuned.
func _run_ores(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	var gen := WorldGenerator.new(seed_v)
	var cx : int = WorldGenerator.WORLD_WIDTH / 2
	var width := 200
	var names := {
		Blocks.COAL: "coal", Blocks.COPPER_ORE: "cu", Blocks.IRON_ORE: "fe",
		Blocks.SILVER_ORE: "ag", Blocks.GOLD_ORE: "au", Blocks.AETHERIUM_ORE: "aeth",
		Blocks.PURE_AETHERIUM_ORE: "paeth", Blocks.MITHRIL_ORE: "mith", Blocks.ADAMANTITE_ORE: "adam",
	}
	# Absolute rows; the surface sits around row ~80, so these are all underground.
	var bands := [[90, 130, "shallow"], [130, 180, "mid"], [180, 260, "deep"],
				  [260, 340, "predeep"], [340, 460, "abismo"]]
	for band in bands:
		var counts := {}
		var solid := 0
		var ore_total := 0
		for bx in range(cx - width / 2, cx + width / 2):
			for by in range(int(band[0]), int(band[1])):
				var b : int = gen._get_block(bx, by)
				if b == Blocks.AIR or b == Blocks.WATER:
					continue
				solid += 1
				if names.has(b):
					counts[names[b]] = int(counts.get(names[b], 0)) + 1
					ore_total += 1
		var pct : float = 100.0 * float(ore_total) / float(maxi(1, solid))
		print("ORES %-8s solid=%d ore=%d (%.1f%%) %s" % [str(band[2]), solid, ore_total, pct, str(counts)])
	get_tree().quit()


## Underground-darkness check: carves a deep tunnel, drops the player in, and captures
## the scene BEFORE (only the carry-glow pocket is visible, the rest black) and AFTER
## placing a torch (which reveals its surroundings).  godot --path . -- dark [seed]
func _run_dark(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0   # noon — so any darkness on screen is UNDERGROUND, not night
	var bs := Blocks.BLOCK_SIZE
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var cx := int(player.global_position.x / bs)
	var surf := int(gen.get_surface_row(cx))
	var ty := surf + 26             # deep enough to sit in full darkness
	for dx in range(-16, 17):
		for dy in range(-2, 3):
			cm.set_block(cx + dx, ty + dy, Blocks.AIR)   # carve an air pocket
		cm.set_block(cx + dx, ty - 3, Blocks.STONE)       # solid ceiling overhead
	player.global_position = Vector2(cx * bs + bs * 0.5, ty * bs)
	player.velocity = Vector2.ZERO
	if _world._camera:
		_world._camera.zoom = Vector2(2.2, 2.2)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	await _settle(20)
	await get_tree().create_timer(0.4).timeout
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/dark.png")
	cm.set_block(cx + 8, ty, Blocks.TORCH_BLOCK)          # a torch a few tiles away
	if _world._darkness:
		_world._darkness._dirty = true
	await get_tree().create_timer(0.4).timeout
	await _settle(6)
	get_viewport().get_texture().get_image().save_png(dir + "/dark_torch.png")
	print("DARK done surf=%d ty=%d abs=%s" % [surf, ty, ProjectSettings.globalize_path(dir + "/dark.png")])
	get_tree().quit()


## FPS benchmark for the graphics-quality tiers. Disables vsync/cap to expose the
## RAW render cost, drops the player into the lit village at deep night (glow +
## block-lights + particles all active), and prints the average FPS for the chosen
## tier so the perf gains are measurable.  godot --path . -- fps [low|medium|high|extreme]
func _run_fps(args: Array) -> void:
	var quality : String = str(args[1]) if args.size() > 1 else Settings.graphics_quality
	Settings.set_graphics_quality(quality)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_on_start_requested(7)
	Progression.play_time = Lighting.DAY_DURATION   # midnight — max lights + particles
	await _settle(20)
	await get_tree().create_timer(6.0).timeout       # let the village + its lamps build
	var samples : PackedFloat32Array = PackedFloat32Array()
	for i in range(90):
		await get_tree().process_frame
		samples.append(float(Engine.get_frames_per_second()))
	var sum := 0.0
	var mn := 99999.0
	var warm := 30
	for i in range(warm, samples.size()):
		sum += samples[i]
		mn = minf(mn, samples[i])
	var avg : float = sum / float(maxi(1, samples.size() - warm))
	var p := Settings.quality_params()
	print("FPS quality=%s avg=%.0f min=%.0f (glow=%s particles=%.1f heavy_shaders=%s)" % [
		Settings.graphics_quality, avg, mn,
		str(p.get("glow")), float(p.get("particles")), str(p.get("heavy_shaders"))])
	get_tree().quit()


## Perf-regression check for "FPS drops as I walk forward". Hops the player far across
## the world (chunks load + evict), then measures steady-state FPS + the live _loaded
## chunk count. The eviction bug leaves _loaded unbounded (every visited chunk stays,
## re-unpainted each frame) and FPS collapses; the fix keeps _loaded bounded to the
## render window and FPS stable.  Run WITHOUT --headless:  -- perfwalk [seed] [steps]
func _run_perfwalk(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	var steps  : int = int(args[2]) if args.size() > 2 else 240
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	await _settle(30)
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var loaded0: int = cm._loaded.size()
	var fps0: float = await _sample_fps(60)
	# Simulate a long forward trek: hop ~half a chunk right each step, letting
	# World._process → update_around run every frame (load near, evict far).
	var px := int(player.global_position.x / bs)
	for _i in range(steps):
		px += 16
		if px > WorldGenerator.WORLD_WIDTH - 40:
			break
		var surf: int = gen.get_surface_row(px)
		player.global_position = Vector2(px * bs + 8, (surf - 3) * bs)
		player.velocity = Vector2.ZERO
		await get_tree().process_frame
	var loaded1: int = cm._loaded.size()
	var fps1: float = await _sample_fps(60)
	print("PERFWALK | steps=%d loaded %d->%d  fps %.0f->%.0f" % [steps, loaded0, loaded1, fps0, fps1])
	get_tree().quit()


## Averages the real render FPS over `frames` processed frames.
func _sample_fps(frames: int) -> float:
	var sum := 0.0
	for _i in range(frames):
		await get_tree().process_frame
		sum += float(Engine.get_frames_per_second())
	return sum / float(maxi(1, frames))


## Intro-flow check: confirms a fresh run starts with NO S.A.M. (drone or companion),
## and that the opening quest "talk to the Guide" actually completes when the player
## opens the Guide's dialogue — i.e. the tutorial can't soft-lock.  -- intro [seed]
func _run_intro(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	await _settle(10)
	var idx0 : int = StoryManager._quest_index
	var sam_e : bool = StoryManager._sam_entity != null
	var sam_c : bool = StoryManager._sam != null
	print("INTRO start: active=%s quest_index=%d sam_entity=%s sam_companion=%s" % [
		str(StoryManager.active), idx0, str(sam_e), str(sam_c)])
	# Walk up to the Guide and open its dialogue (same path as pressing "interact").
	var guide = _world._npcs._guide
	if guide != null and is_instance_valid(guide):
		_world.get_player().global_position = guide.global_position + Vector2(-16.0, 0.0)
		await _settle(4)
		_world._npc_ui._open_nearest()
		await _settle(6)
	print("INTRO after talk: quest_index %d -> %d (advanced=%s)" % [
		idx0, StoryManager._quest_index, str(StoryManager._quest_index > idx0)])
	get_tree().quit()


## Mining-differentiation check: prints the effective mining speed of each STARTER
## tool on stone / wood / ore, so we can confirm the HELD tool now actually matters
## (pickaxe digs stone+ore, axe chops wood, the wrong tool is slow, a non-tool is
## bare-handed). Headless is fine.  godot --path . -- digtest [seed]
func _run_digtest(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	var player = _world.get_player()
	var inv = player.inventory
	await _settle(8)
	var probes := { "stone": Blocks.STONE, "wood": Blocks.WOOD,
					"copper_ore": Blocks.COPPER_ORE, "dirt": Blocks.DIRT }
	# "dirt" stands in for "holding a non-tool" (a placeable block) → bare hands.
	for held in ["pickaxe", "axe", "sword", "dirt"]:
		_select(inv, held)
		var line := "DIGTEST held=%-8s" % held
		for pname in probes:
			line += " %s=%.2f" % [pname, player._mining_speed_for(probes[pname])]
		print(line)
	get_tree().quit()


## Boss-vault showcase — locates the nearest deep vault, teleports the player in,
## waits REAL time so EnemyManager's proximity check wakes the guardian constructs
## (game-time, not frames — same gotcha as the village arrivals), then captures it
## and reports how many guardians woke. Run WITHOUT --headless:  -- vault [seed] [bright]
func _run_vault(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var bs := Blocks.BLOCK_SIZE
	var spawn_bx := int(player.global_position.x / bs)
	var center: Vector2i = cm._structures.nearest_vault_center(spawn_bx)
	if center.x < 0:
		print("VAULT: no vault found near spawn (seed %d)" % seed_v)
		get_tree().quit()
		return
	player.global_position = Vector2(center.x * bs + 8, center.y * bs)
	player.velocity = Vector2.ZERO
	player.hp = 100000                                   # survive the guardians for the shot
	await _settle(40)                                    # generate chunks (emits vault_guardian)
	await get_tree().create_timer(1.4).timeout           # let the proximity check wake them
	var woke := get_tree().get_nodes_in_group("enemies").size()
	for e in get_tree().get_nodes_in_group("enemies"):   # freeze for a clean portrait
		e.set_physics_process(false)
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	if _world._camera:
		_world._camera.zoom = Vector2(1.3, 1.3)
		_world._camera.position_smoothing_enabled = false
	await _settle(22)
	if "bright" in args:
		if _world._lighting:
			_world._lighting.set_process(false)
			for c in _world._lighting.get_children():
				if c is CanvasModulate:
					c.color = Color(1, 1, 1)
		await _settle(12)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/vault.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("VAULT seed=%d -> vault (%d,%d) guardians_awake=%d abs=%s" % [seed_v, center.x, center.y, woke, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## Generation map — renders a vertical slice of the world (surface → bottom) with
## one coloured pixel per block, so the assistant can SEE ores, liquids, caves and
## pots across the whole depth at once.  Run headless is fine: -- map [seed] [width]
func _run_map(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 12345
	var width  : int = int(args[2]) if args.size() > 2 else 256
	var gen := WorldGenerator.new(seed_v)
	var h := WorldGenerator.WORLD_HEIGHT
	var cs := WorldGenerator.CHUNK_SIZE
	var cx := WorldGenerator.WORLD_WIDTH / 2
	var x0 := cx - width / 2
	# Build the same chunk pipeline ChunkManager applies, into a local dict.
	var chunks := {}
	var cy_max := int(ceil(float(h) / cs))
	var cx_lo := int(floor(float(x0) / cs))
	var cx_hi := int(floor(float(x0 + width - 1) / cs))
	for cy in range(cy_max):
		for cxk in range(cx_lo, cx_hi + 1):
			var cp := Vector2i(cxk, cy)
			var d := gen.generate_chunk(cp)
			gen.place_trees(cp, d)
			gen.place_liquids(cp, d)
			gen.place_pots(cp, d)
			chunks[cp] = d
	var img := Image.create(width, h, false, Image.FORMAT_RGBA8)
	for by in range(h):
		for ix in range(width):
			var bx := x0 + ix
			var cp := Vector2i(floori(float(bx) / cs), floori(float(by) / cs))
			var lx := bx - cp.x * cs
			var ly := by - cp.y * cs
			var id: int = chunks[cp][ly * cs + lx] if chunks.has(cp) else Blocks.AIR
			var col: Color = Blocks.DATA[id]["color"] if Blocks.DATA.has(id) else Color.MAGENTA
			if id == Blocks.AIR:
				col = Color(0.05, 0.06, 0.12)   # dark backdrop for empty/cave space
			else:
				col.a = 1.0
			img.set_pixel(ix, by, col)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/map.png"
	var err := img.save_png(path)
	# Tally interesting blocks so the run is self-reporting even before I view it.
	var counts := { "silver": 0, "water": 0, "lava": 0, "obsidian": 0, "pot": 0, "gold": 0, "iron": 0, "chest": 0 }
	for cp in chunks:
		for v in chunks[cp]:
			match v:
				Blocks.SILVER_ORE: counts["silver"] += 1
				Blocks.WATER:      counts["water"]  += 1
				Blocks.LAVA:       counts["lava"]   += 1
				Blocks.OBSIDIAN:   counts["obsidian"] += 1
				Blocks.POT:        counts["pot"]    += 1
				Blocks.GOLD_ORE:   counts["gold"]   += 1
				Blocks.IRON_ORE:   counts["iron"]   += 1
				Blocks.CHEST:      counts["chest"]  += 1
	print("MAP %s (err=%d) abs=%s" % [Vector2i(width, h), err, ProjectSettings.globalize_path(path)])
	print("MAP_COUNTS %s" % counts)
	get_tree().quit()


## Entity gallery — spawns one of every enemy on a flat lit platform so the
## assistant can review all creature art at once. Run WITHOUT --headless: -- gallery
func _run_gallery(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 777
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var em = _world._enemies
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	await _settle(30)
	# Spawn one of each on the natural surface, spread out around the player.
	# (No carving — mass set_block floods block-break debris particles.)
	var kinds := ["slime", "zombie", "bat", "crystal_spider", "cyber_infiltrator",
		"fire_demon", "scrap_sentinel", "caster", "charger"]
	# Carve a flat stage (set_block_silent → no debris storm) so the whole cast lines
	# up at ONE height for a clean side-by-side portrait, instead of scattering across
	# the natural stepped terrain.
	var fy := gen.get_surface_row(px)
	for col: int in range(px - 18, px + 18):
		for ry: int in range(fy - 10, fy):
			cm.set_block_silent(col, ry, Blocks.AIR)
		for ry: int in range(fy, fy + 4):
			cm.set_block_silent(col, ry, Blocks.DIRT)
	for i in range(kinds.size()):
		var bx := px - 14 + i * 4
		em._spawn(kinds[i], bx, fy - 2)
	# Passive fauna on a second row above the foes (frozen immediately so they float in
	# place instead of dropping onto the enemy row).
	var fauna := ["sheep", "bird", "critter", "butterfly", "frog", "bee"]
	for i in range(fauna.size()):
		var abx := px - 10 + i * 5
		var a = (load("res://scripts/Animal.gd") as GDScript).new()
		a.setup(null, fauna[i], Vector2(float(abx) * bs + bs * 0.5, float(fy - 7) * bs))
		_world.add_child(a)
		a.set_physics_process(false)
	# Freeze creatures in place for a clean portrait (no charging the player).
	await _settle(10)
	for e in get_tree().get_nodes_in_group("enemies"):
		e.set_physics_process(false)
	if _world._camera:
		_world._camera.zoom = Vector2(1.7, 1.7)   # wider — fits the full grown cast + fauna row
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	if StoryManager._sam_entity:
		StoryManager._sam_entity.visible = false
	# Clear the act-intro banner + welcome bubble so they don't cover the cast.
	var stk: Array = [get_tree().root]
	while not stk.is_empty():
		var nd: Node = stk.pop_back()
		var scr = nd.get_script()
		if scr != null:
			var sp := String(scr.resource_path)
			if sp.ends_with("StoryBeatUI.gd") or sp.ends_with("SpeechBubble.gd"):
				nd.queue_free()
				continue
		for ch in nd.get_children():
			stk.append(ch)
	await _settle(30)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/gallery.png")
	print("GALLERY done abs=%s" % ProjectSettings.globalize_path(dir + "/gallery.png"))
	get_tree().quit()


## Item-icon contact sheet — renders a grid of item icons (scaled up, NEAREST) with
## labels so the assistant can review icon art without scrubbing inventory. Pass ids
## after the mode, else a default set of the materials that recently got unique icons
## plus a few gems for comparison. Run WITHOUT --headless: -- icons [id ...]
func _run_icons(args: Array) -> void:
	var ids: Array = []
	for i in range(1, args.size()):
		ids.append(String(args[i]))
	if ids.is_empty():
		ids = ["mushroom", "fallen_star", "herb_green", "herb_blue", "herb_red",
			"wire", "demon_soul", "world_essence", "lore_tablet", "light_artifact",
			"advanced_iron", "brass_fragment", "crystal_fragment", "aetherium_raw",
			"aetherium_pure"]
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.14, 0.17)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	grid.position = Vector2(40, 36)
	layer.add_child(grid)
	for id in ids:
		var cell := VBoxContainer.new()
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		var tr := TextureRect.new()
		tr.texture = Items.get_icon(id)
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.custom_minimum_size = Vector2(96, 96)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cell.add_child(tr)
		var lbl := Label.new()
		lbl.text = String(id)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 13)
		cell.add_child(lbl)
		grid.add_child(cell)
	await _settle(8)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/icons.png")
	print("ICONS done abs=%s" % ProjectSettings.globalize_path(dir + "/icons.png"))
	get_tree().quit()


## Attack-swing review — freezes the player holding a weapon and screenshots the
## chop at several points along the swing (prog 0 → 1) so the body+weapon sync can
## be judged. Run WITHOUT --headless: -- swing
func _run_swing(args: Array) -> void:
	_on_start_requested(7)
	Progression.play_time = 200.0
	await _settle(20)
	var p = _world.get_player()
	var inv = _world._inventory
	inv.add_item("bone_blade", 1)
	inv.set_selected(0)
	p._facing = 1
	if _world._camera:
		_world._camera.zoom = Vector2(4.0, 4.0)
		_world._camera.position_smoothing_enabled = false
		_world._camera.global_position = p.global_position + Vector2(8, -6)
	if _world._hud:
		_world._hud.visible = false
	# Clear the act-intro banner / welcome bubble so they don't cover the player.
	var stk: Array = [get_tree().root]
	while not stk.is_empty():
		var nd: Node = stk.pop_back()
		var scr = nd.get_script()
		if scr != null:
			var sp := String(scr.resource_path)
			if sp.ends_with("StoryBeatUI.gd") or sp.ends_with("SpeechBubble.gd"):
				nd.queue_free()
				continue
		for ch in nd.get_children():
			stk.append(ch)
	p.set_physics_process(false)
	await _settle(4)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var progs := [0.0, 0.35, 0.7, 1.0]
	for i in range(progs.size()):
		p._attack_t = 0.3                 # keep the swing "active" (gates the weapon)
		p._swing_phase = float(progs[i])  # the anim now reads this free-running phase
		p._update_sprite()
		await get_tree().process_frame
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(dir + "/swing_%d.png" % i)
	print("SWING done abs=%s" % ProjectSettings.globalize_path(dir + "/swing_0.png"))
	get_tree().quit()


## Block-art gallery — renders the tile image of specific blocks scaled up so the
## assistant can review placed-block pixel art (torch / campfire / ladder …).
## Run WITHOUT --headless: -- blockart
func _run_blockart(args: Array) -> void:
	_on_start_requested(7)
	await _settle(10)
	var cm = _world._chunk_manager
	var entries := [
		["Pote", Blocks.POT], ["Tocha", Blocks.TORCH_BLOCK], ["Fogueira", Blocks.CAMPFIRE],
		["Cacto", Blocks.CACTUS], ["Cama", Blocks.BED], ["Coletor", Blocks.RAIN_COLLECTOR],
		["Alien grama", Blocks.ALIEN_GRASS], ["Alien cristal", Blocks.ALIEN_CRYSTAL],
	]
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.14, 0.16, 0.20)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 28)
	grid.position = Vector2(60, 120)
	layer.add_child(grid)
	for e in entries:
		var cell := VBoxContainer.new()
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		var img: Image = cm._make_block_image(int(e[1]))
		var tr := TextureRect.new()
		tr.texture = ImageTexture.create_from_image(img)
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.custom_minimum_size = Vector2(160, 160)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cell.add_child(tr)
		var lbl := Label.new()
		lbl.text = String(e[0])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 18)
		cell.add_child(lbl)
		grid.add_child(cell)
	await _settle(8)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/blockart.png")
	print("BLOCKART done abs=%s" % ProjectSettings.globalize_path(dir + "/blockart.png"))
	get_tree().quit()


## Wardrobe gallery — renders every HeroRonin part style (tops / hair / pants /
## shoes) so the new customization options can be reviewed. Run WITHOUT --headless:
## -- wardrobe
func _run_wardrobe(args: Array) -> void:
	var HR = load("res://scripts/HeroRonin.gd")
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.13, 0.16)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 2)
	grid.position = Vector2(30, 14)
	layer.add_child(grid)
	var base: Dictionary = HR.DEFAULT_SEL.duplicate()
	var cells: Array = []
	for i in range(6): cells.append(["Roupa %d" % (i + 1), "roupa", i])
	for i in range(6): cells.append(["Cabelo %d" % (i + 1), "cabelo", i])
	for i in range(4): cells.append(["Calca %d" % (i + 1), "calca", i])
	for i in range(2): cells.append(["", "", -1])           # pad row
	for i in range(4): cells.append(["Sapato %d" % (i + 1), "sapato", i])
	for entry in cells:
		var cell := VBoxContainer.new()
		cell.alignment = BoxContainer.ALIGNMENT_END
		var tr := TextureRect.new()
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.custom_minimum_size = Vector2(104, 124)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if entry[2] >= 0:
			var sel: Dictionary = base.duplicate()
			sel[entry[1]] = entry[2]
			# pants/shoes are hidden by the bolero tail — show them under a jacket
			if entry[1] == "calca" or entry[1] == "sapato":
				sel["roupa"] = 1
			tr.texture = HR.texture(sel)
		cell.add_child(tr)
		var lbl := Label.new()
		lbl.text = String(entry[0])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 13)
		cell.add_child(lbl)
		grid.add_child(cell)
	await _settle(10)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/wardrobe.png")
	print("WARDROBE done abs=%s" % ProjectSettings.globalize_path(dir + "/wardrobe.png"))
	get_tree().quit()


## Ronin-protagonist gallery — renders the KOF-inspired hero (HeroRonin) in a few
## palettes beside one NPC for scale. Run WITHOUT --headless: -- ronin
func _run_ronin(args: Array) -> void:
	var HR = load("res://scripts/HeroRonin.gd")
	var HS = load("res://scripts/HeroSprite.gd")
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.13, 0.16)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var title := Label.new()
	title.text = "HEROI estilo KOF (mesmo tamanho do NPC)"
	title.position = Vector2(40, 22)
	title.add_theme_font_size_override("font_size", 24)
	layer.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 30)
	grid.position = Vector2(50, 80)
	layer.add_child(grid)
	var add_card := func(tex: Texture2D, label_text: String) -> void:
		var cell := VBoxContainer.new()
		cell.alignment = BoxContainer.ALIGNMENT_END
		var tr := TextureRect.new()
		tr.texture = tex
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.custom_minimum_size = Vector2(168, 238)   # 24x34 * 7
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cell.add_child(tr)
		var lbl := Label.new()
		lbl.text = label_text
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 16)
		cell.add_child(lbl)
		grid.add_child(cell)
	for p in HR.presets():
		add_card.call(HR.texture(p["sel"]), String(p.get("label", p.get("id", ""))))
	var npc_kit := { "face": true, "pack": false, "suit": Color(0.5, 0.32, 0.22), "scarf": Color(0.3, 0.5, 0.6) }
	var npc_parts: Dictionary = HS.compose(npc_kit)
	add_card.call(npc_parts["idle"], "NPC (escala)")
	await _settle(10)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/ronin.png")
	print("RONIN done abs=%s" % ProjectSettings.globalize_path(dir + "/ronin.png"))
	get_tree().quit()


## HD-protagonist gallery — renders the refined higher-fidelity hero (HeroHD) in a
## few flavours, with one NPC (HeroSprite) beside them so the distinct "finish" is
## obvious. Run WITHOUT --headless: -- heroes2
func _run_heroes2(args: Array) -> void:
	var HHD = load("res://scripts/HeroHD.gd")
	var HS = load("res://scripts/HeroSprite.gd")
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.13, 0.17)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var title := Label.new()
	title.text = "HEROI (estilo proprio) vs NPC"
	title.position = Vector2(40, 22)
	title.add_theme_font_size_override("font_size", 24)
	layer.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 26)
	grid.position = Vector2(40, 70)
	layer.add_child(grid)
	# helper to add a labelled card
	var add_card := func(tex: Texture2D, label_text: String, tall: int) -> void:
		var cell := VBoxContainer.new()
		cell.alignment = BoxContainer.ALIGNMENT_END
		var tr := TextureRect.new()
		tr.texture = tex
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.custom_minimum_size = Vector2(192, tall)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cell.add_child(tr)
		var lbl := Label.new()
		lbl.text = label_text
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 16)
		cell.add_child(lbl)
		grid.add_child(cell)
	var i := 1
	for kit in HHD.kits():
		add_card.call(HHD.texture(kit), "%d. %s" % [i, String(kit.get("label", kit.get("id", "")))], 300)
		i += 1
	# An NPC for contrast (bare-faced townsfolk look).
	var npc_kit := { "face": true, "pack": false, "suit": Color(0.5, 0.32, 0.22), "scarf": Color(0.3, 0.5, 0.6) }
	var npc_parts: Dictionary = HS.compose(npc_kit)
	add_card.call(npc_parts["idle"], "NPC (comparacao)", 300)
	await _settle(10)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/heroes2.png")
	print("HEROES2 done abs=%s" % ProjectSettings.globalize_path(dir + "/heroes2.png"))
	get_tree().quit()


## Hero-design picker gallery — renders the hand-authored character options (idle,
## scaled up NEAREST) on labelled cards so the player can choose a base look.
## Run WITHOUT --headless: -- heroes
func _run_heroes(args: Array) -> void:
	var HP = load("res://scripts/HeroPicks.gd")
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.10, 0.12, 0.16)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var title := Label.new()
	title.text = "ESCOLHA SEU HEROI"
	title.position = Vector2(40, 24)
	title.add_theme_font_size_override("font_size", 26)
	layer.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 22)
	grid.position = Vector2(40, 74)
	layer.add_child(grid)
	var labels: Dictionary = HP.labels()
	var i := 1
	for nm in HP.names():
		var cell := VBoxContainer.new()
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		var frame := PanelContainer.new()
		var ps := StyleBoxFlat.new()
		ps.bg_color = Color(0.05, 0.07, 0.10, 0.9)
		ps.set_corner_radius_all(6)
		ps.set_border_width_all(1)
		ps.border_color = Color(0.3, 0.6, 0.8, 0.5)
		ps.content_margin_left = 8
		ps.content_margin_right = 8
		ps.content_margin_top = 8
		ps.content_margin_bottom = 8
		frame.add_theme_stylebox_override("panel", ps)
		var tr := TextureRect.new()
		tr.texture = HP.texture(nm)
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.custom_minimum_size = Vector2(150, 212)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.add_child(tr)
		cell.add_child(frame)
		var lbl := Label.new()
		lbl.text = "%d. %s" % [i, String(labels.get(nm, nm))]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 16)
		cell.add_child(lbl)
		grid.add_child(cell)
		i += 1
	await _settle(10)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/heroes.png")
	print("HEROES done abs=%s" % ProjectSettings.globalize_path(dir + "/heroes.png"))
	get_tree().quit()


## Main-menu character customizer — boots the menu and opens the PERSONALIZAR panel
## so the human-character creator + live preview can be reviewed. Optionally pass a
## slot+dir to cycle a part (e.g. -- custom hair 2). Run WITHOUT --headless.
func _run_custom(args: Array) -> void:
	_show_menu()
	await _settle(8)
	if args.size() > 2:
		var slot := String(args[1])
		var times := int(args[2])
		for _i in range(times):
			Appearance.cycle(slot, 1)
	if _menu != null and _menu.has_method("_open_customizer_for_capture"):
		_menu._open_customizer_for_capture()
	elif _menu != null and _menu.get("_custom_root") != null:
		_menu._custom_root.visible = true
	await _settle(10)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/custom.png")
	print("CUSTOM done abs=%s" % ProjectSettings.globalize_path(dir + "/custom.png"))
	get_tree().quit()


## Recall-mirror behavioural test: warps the player far from spawn, fires
## Events.recall_requested, and asserts they return to the spawn point.
## Run WITHOUT --headless:  -- recall [seed]
func _run_recall(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	await _settle(12)
	var player = _world.get_player()
	var bs := Blocks.BLOCK_SIZE
	var spawn: Vector2 = _world._spawn_pos
	player.global_position = spawn + Vector2(120.0 * bs, 80.0 * bs)
	player.velocity = Vector2.ZERO
	await _settle(8)
	var away: float = player.global_position.distance_to(spawn)
	Events.recall_requested.emit()
	await _settle(8)
	var back: float = player.global_position.distance_to(spawn)
	var ok: bool = away > 100.0 and back < 32.0   # within ~2 blocks (player settles onto the ground)
	print("RECALL | away_dist=%.0f back_dist=%.1f RESULT=%s" % [away, back, "PASS" if ok else "FAIL"])
	get_tree().quit()


## Weather test — forces rain on and captures a rainy daytime surface shot, so the
## particles + overcast dim + reduced god-rays can be reviewed.  -- rain [seed]
func _run_rain(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0   # noon, so the overcast dim reads against a bright day
	await _settle(20)
	Events.weather_changed.emit(true)
	await get_tree().create_timer(2.5).timeout   # let the dim ease in + rain fill the view
	await _settle(8)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/rain.png"
	get_viewport().get_texture().get_image().save_png(path)
	# Also capture a lightning-strike flash frame for review.
	Events.lightning.emit()
	await _settle(2)
	get_viewport().get_texture().get_image().save_png(dir + "/rain_flash.png")
	print("RAIN seed=%d -> %s" % [seed_v, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## QA tour — teleports through every major state (surface day/night, cave,
## underworld, each boss) and saves a screenshot of each, so the assistant can
## survey the whole game for bugs/ugliness. Run WITHOUT --headless: -- qa [seed]
func _run_qa(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 777
	_on_start_requested(seed_v)
	var player = _world.get_player()
	var cm = _world._chunk_manager
	var gen = _world._generator
	var vp := get_viewport()
	var dir := "user://shots/qa"
	DirAccess.make_dir_recursive_absolute(dir)
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	player.hp = 100000   # survive contact damage during the tour

	Progression.play_time = 210.0
	await _settle(70); _qa_save(vp, dir, "01_surface_day")

	Progression.play_time = 0.0
	await _settle(50); _qa_save(vp, dir, "02_surface_night")

	Progression.play_time = 210.0
	await _tp_carve(player, cm, gen.get_surface_row(px) + 70, px)
	await _settle(55); player.hp = 100000; _qa_save(vp, dir, "03_cave")

	await _tp_carve(player, cm, int(WorldGenerator.WORLD_HEIGHT * 0.84), px)
	await _settle(55); player.hp = 100000; _qa_save(vp, dir, "04_underworld")

	player.global_position = Vector2(px * bs + 8, (gen.get_surface_row(px) - 3) * bs)
	await _settle(50)
	for bid in ["probe", "golem", "eye", "flesh_wall", "echo_prime"]:
		for b in get_tree().get_nodes_in_group("bosses"):
			b.queue_free()
		await _settle(6)
		player.hp = 100000
		_world._enemies.spawn_boss(bid)
		await _settle(50)
		_qa_save(vp, dir, "05_boss_" + bid)

	print("QA done abs=%s" % ProjectSettings.globalize_path(dir))
	get_tree().quit()


func _settle(frames: int) -> void:
	for _i in range(frames):
		await RenderingServer.frame_post_draw


func _qa_save(vp: Viewport, dir: String, name: String) -> void:
	_screen_image().save_png("%s/%s.png" % [dir, name])


## Teleports the player to (px, by), then carves a small air pocket so the
## camera frames the surroundings instead of solid rock.
func _tp_carve(player, cm, by: int, px: int) -> void:
	var bs := Blocks.BLOCK_SIZE
	player.global_position = Vector2(px * bs + 8, by * bs)
	await _settle(22)   # let chunks generate around the new spot
	# Carve a tight pocket (just room to stand) so the surrounding stone walls
	# stay close and are lit by the carry-light — representative of real caving.
	for dy in range(-2, 2):
		for dx in range(-1, 2):
			cm.set_block(px + dx, by + dy, Blocks.AIR)
	player.global_position = Vector2(px * bs + 8, by * bs)
	player.velocity = Vector2.ZERO


## Auto-plays a short scripted demo (walk / jump / mine / sword swing) while
## saving a numbered frame sequence, so the assistant can "watch" the game in
## motion. Run WITHOUT --headless:  godot --path . -- play [seconds] [seed]
func _run_play(args: Array) -> void:
	var dur    : float = float(args[1]) if args.size() > 1 else 5.0
	var seed_v : int   = int(args[2]) if args.size() > 2 else 777
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var inv = player.inventory
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	player.hp = 100000   # survive the whole demo so the "video" doesn't end early
	if _world._camera:
		_world._camera.zoom = Vector2(2.6, 2.6)   # close enough to read art, wide enough to see combat
	var vp := get_viewport()
	var dir := "user://shots/play"
	DirAccess.make_dir_recursive_absolute(dir)
	# Aim the cursor just below-right of screen centre so mining / swings hit nearby.
	_aim_for_test(vp.get_visible_rect().size * 0.5 + Vector2(24, 30))
	await _settle(8)
	# Spawn a few enemies so the run actually exercises (and shows) combat.
	var px := int(player.global_position.x / bs)
	for spec in [["slime", px + 7], ["zombie", px - 8], ["bat", px + 11]]:
		var ebx := int(spec[1])
		_world._enemies._spawn(String(spec[0]), ebx, gen.get_surface_row(ebx) - 3)

	var start := Time.get_ticks_msec()
	var fi := 0
	var saved := 0
	while true:
		await RenderingServer.frame_post_draw
		var e := float(Time.get_ticks_msec() - start) / 1000.0
		if e >= dur:
			break
		_drive_demo(inv, e)
		fi += 1
		if fi % 12 == 0:
			vp.get_texture().get_image().save_png("%s/%02d.png" % [dir, saved])
			saved += 1
	for a in ["move_right", "move_left", "mine", "jump"]:
		if Input.is_action_pressed(a):
			Input.action_release(a)
	print("PLAY done frames=%d saved=%d abs=%s" % [fi, saved, ProjectSettings.globalize_path(dir)])
	get_tree().quit()


## Pure traversal test: walks the player across natural surface terrain WITHOUT
## mining, so it actually exercises step-assist over 1-block ledges. Saves a frame
## sequence AND detects "snags" — stretches where the player is grounded, pressing
## into the walk, yet barely advances — so fluidity is measured, not just eyeballed.
##   godot --path . -- walk [seconds] [seed]
func _run_walk(args: Array) -> void:
	var dur    : float = float(args[1]) if args.size() > 1 else 12.0
	var seed_v : int   = int(args[2]) if args.size() > 2 else 777
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var bs := Blocks.BLOCK_SIZE
	player.hp = 100000
	if _world._camera:
		_world._camera.zoom = Vector2(2.2, 2.2)
	var vp := get_viewport()
	var dir := "user://shots/walk"
	DirAccess.make_dir_recursive_absolute(dir)
	await _settle(8)
	# The player spawns IN the village; its solid house walls aren't terrain and would
	# pin the test against a building. Teleport WELL past the huts (village spans
	# center±28) onto open ground, then let chunks stream + the body settle, so the
	# walk genuinely exercises natural hills and 1-block ledges.
	var gen := _world._generator
	var center_bx := int(player.global_position.x / bs)
	var dest_bx := center_bx + 64
	player.global_position = Vector2(dest_bx * bs + bs * 0.5, (gen.get_surface_row(dest_bx) - 4) * bs)
	player.velocity = Vector2.ZERO
	await _settle(40)   # stream the chunks at the new spot + drop to the ground
	# Deterministic step-assist proof: pass the literal `stairs` token to flatten a
	# corridor and lay a 1-block ascending staircase. If step-assist works the player
	# climbs all 10 steps with ZERO snags; if it's broken it snags on the first step.
	if "stairs" in args:
		var cm = _world._chunk_manager
		var base_row: int = gen.get_surface_row(dest_bx)
		for c in range(dest_bx - 2, dest_bx + 32):
			for r in range(base_row - 14, base_row):
				cm.set_block(c, r, Blocks.AIR)
			cm.set_block(c, base_row, Blocks.STONE)
		for i in range(10):
			var sc := dest_bx + 5 + i
			for r in range(base_row - 1, base_row - 2 - i, -1):
				cm.set_block(sc, r, Blocks.STONE)
		player.global_position = Vector2(dest_bx * bs + bs * 0.5, (base_row - 3) * bs)
		player.velocity = Vector2.ZERO
		await _settle(12)
	var start_x: float = player.global_position.x
	_press("move_right")
	var start := Time.get_ticks_msec()
	var fi := 0
	var saved := 0
	var snags := 0
	var window_x: float = player.global_position.x   # x at the start of the current sample window
	var window_t := 0.0
	var jump_t := 0.0                           # auto-hop occasionally to clear 2+ walls
	while true:
		await RenderingServer.frame_post_draw
		var e := float(Time.get_ticks_msec() - start) / 1000.0
		if e >= dur:
			break
		# Snag detection: every ~0.6s, if grounded but advanced < ~18px, count a snag
		# and give a forgiving hop (a real player would jump a tall wall).
		window_t += get_process_delta_time()
		if window_t >= 0.6:
			var moved : float = player.global_position.x - window_x
			if player.is_on_floor() and moved < 18.0:
				snags += 1
				print("WALK snag #%d at block x=%d (moved %.1fpx in %.2fs)" % [
					snags, int(player.global_position.x / bs), moved, window_t])
				_press("jump")
				jump_t = 0.12
			window_x = player.global_position.x
			window_t = 0.0
		if jump_t > 0.0:
			jump_t -= get_process_delta_time()
			if jump_t <= 0.0:
				_release("jump")
		fi += 1
		if fi % 10 == 0:
			vp.get_texture().get_image().save_png("%s/%02d.png" % [dir, saved])
			saved += 1
	_release("move_right")
	_release("jump")
	var dist_blocks := int((player.global_position.x - start_x) / bs)
	print("WALK done frames=%d saved=%d dist=%d blocks snags=%d abs=%s" % [
		fi, saved, dist_blocks, snags, ProjectSettings.globalize_path(dir)])
	get_tree().quit()


## Door QA: for every hut doorway, parks the villagers far away (so only the player
## drives the door), then walks the player INTO the closed door from each side and
## checks whether it actually passed through. Reproduces the reported "opens from one
## side only" bug per door + direction. Run WITHOUT --headless:  -- doors [seed]
func _run_doors(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var npcs = _world._npcs
	var cm = _world._chunk_manager
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	player.hp = 100000
	if _world._camera:
		_world._camera.zoom = Vector2(2.6, 2.6)
	var dir := "user://shots/doors"
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().create_timer(8.0).timeout   # NPCs arrive at ~4s, then huts build from a
												 # ~0.35s/hut queue — 2s was too early (doors=0)
	await _settle(8)
	# Park villagers far away so ONLY the player's proximity drives the doors — an NPC
	# loitering by a door would hold it open and mask the bug.
	for n in get_tree().get_nodes_in_group("npcs"):
		if is_instance_valid(n):
			n.global_position = Vector2(-100000.0, 0.0)
	# Group door cells into doorways by column.
	var cols : Dictionary = {}
	for cell in npcs._doors:
		var c: Vector2i = cell
		if not cols.has(c.x):
			cols[c.x] = []
		cols[c.x].append(c.y)
	var tested := 0
	var fails := 0
	var saved := 0
	for col in cols:
		var rows: Array = cols[col]
		rows.sort()
		var floor_y : int = int(rows[rows.size() - 1]) + 1
		for d in [1, -1]:    # 1 = approach from the LEFT, -1 = from the RIGHT
			tested += 1
			for ry in rows:                                  # reset doorway shut
				cm.set_block(col, int(ry), Blocks.DOOR_CLOSED)
				npcs._doors[Vector2i(col, int(ry))] = false
			# Stand the player flush against the door from this side (as close as the
			# 12-wide collision box gets when you walk into it), feet on the ACTUAL ground
			# at that side (so it doesn't fall when the outside terrain is a step lower) —
			# no input, so it stays put and the door manager judges that exact position.
			var adj_col : int = (col - 1) if d == 1 else (col + 1)
			var stand_row : int = gen.get_surface_row(adj_col)
			var px : float = (col * bs - 12.0) if d == 1 else float((col + 1) * bs)
			player.global_position = Vector2(px, stand_row * bs - 24.0)
			player.velocity = Vector2.ZERO
			_release("move_left"); _release("move_right")
			await get_tree().create_timer(0.5).timeout      # several door ticks
			var opened := true
			var shut := ""
			for ry in rows:
				if cm.get_block(col, int(ry)) != Blocks.DOOR_OPEN:
					opened = false
					shut += str(int(ry)) + " "
			if not opened:
				fails += 1
			print("DOORS col=%d side=%s opened=%s stillShut=[%s]" % [
				col, ("LEFT" if d == 1 else "RIGHT"), str(opened), shut.strip_edges()])
			get_viewport().get_texture().get_image().save_png("%s/door_%d_%s.png" % [
				dir, col, ("L" if d == 1 else "R")])
			saved += 1
	print("DOORS done tested=%d fails=%d saved=%d abs=%s" % [
		tested, fails, saved, ProjectSettings.globalize_path(dir)])
	get_tree().quit()


## Boss showcase: spawns a boss by id, frames it zoomed, lets it act, screenshots,
## then kills it to confirm its drop table fires. Run WITHOUT --headless:
##   godot --path . -- bossshow [id] [seed]   (id default echo_prime)
func _run_bossshow(args: Array) -> void:
	var bid : String = String(args[1]) if args.size() > 1 else "echo_prime"
	var seed_v : int = int(args[2]) if args.size() > 2 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	await _settle(20)
	var player = _world.get_player()
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	player.hp = 100000
	player.global_position = Vector2(px * bs + 8, (gen.get_surface_row(px) - 3) * bs)
	player.velocity = Vector2.ZERO
	await _settle(10)
	_world._enemies.spawn_boss(bid)
	await _settle(70)              # let it move + telegraph/fire an attack
	if _world._camera:
		_world._camera.zoom = Vector2(2.2, 2.2)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	var stk: Array = [get_tree().root]
	while not stk.is_empty():
		var nd: Node = stk.pop_back()
		var scr = nd.get_script()
		if scr != null:
			var p := String(scr.resource_path)
			if p.ends_with("StoryBeatUI.gd") or p.ends_with("SpeechBubble.gd"):
				nd.queue_free()
				continue
		for ch in nd.get_children():
			stk.append(ch)
	await _settle(8)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/bossshow.png")
	# Kill the boss → confirm its drop table fires.
	var dm = player._drop_manager
	var d0: int = dm.get_child_count() if dm else 0
	for b in get_tree().get_nodes_in_group("bosses"):
		if is_instance_valid(b):
			b.take_damage(9999999)
	await _settle(10)
	var d1: int = dm.get_child_count() if dm else 0
	print("BOSSSHOW id=%s drops=%d->%d abs=%s" % [
		bid, d0, d1, ProjectSettings.globalize_path(dir + "/bossshow.png")])
	get_tree().quit()


## Biome-weather showcase: forces a sandstorm/blizzard on the surface + captures it.
## Run WITHOUT --headless:  -- biomewx [sandstorm|blizzard]
func _run_biomewx(args: Array) -> void:
	var kind : String = String(args[1]) if args.size() > 1 else "sandstorm"
	_on_start_requested(7)
	Progression.play_time = 210.0
	await _settle(20)
	var player = _world.get_player()
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	# Park on the surface in the matching biome (desert for sand, snow for blizzard) so the
	# shot reads thematically — the FX only need "on surface", but the biome looks right.
	var want := WorldGenerator.BIOME_DESERT if kind == "sandstorm" else WorldGenerator.BIOME_SNOW
	var bx := px
	# Scan outward across (up to) the whole world so the showcase always lands ON the
	# matching biome — desert can sit far from spawn, and a ±600 search parked it in a
	# forest (FX still fired, but the shot read wrong).
	for r: int in range(0, WorldGenerator.WORLD_WIDTH / 2):
		var hit := false
		for col: int in [px + r, px - r]:
			if col > 4 and col < WorldGenerator.WORLD_WIDTH - 4 and gen.biome_at(col) == want:
				bx = col
				hit = true
				break
		if hit:
			break
	player.global_position = Vector2(bx * bs, (gen.get_surface_row(bx) - 3) * bs)
	player.velocity = Vector2.ZERO
	await _settle(12)
	Events.biome_weather_changed.emit(kind)   # set the FX flags (AmbientFX/ScreenFX/Sky cache it)
	# Wait REAL time, not frames: the ScreenFX wash eases in by dt and particles populate
	# over their lifetime, but the harness window renders very fast (tiny dt/frame), so a
	# frame-count settle barely advances game time. 4s of wall-clock reaches steady state.
	await get_tree().create_timer(4.0).timeout
	if _world._camera:
		_world._camera.zoom = Vector2(1.5, 1.5)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	var stk: Array = [get_tree().root]
	while not stk.is_empty():
		var nd: Node = stk.pop_back()
		var scr = nd.get_script()
		if scr != null:
			var p := String(scr.resource_path)
			if p.ends_with("StoryBeatUI.gd") or p.ends_with("SpeechBubble.gd"):
				nd.queue_free()
				continue
		for ch in nd.get_children():
			stk.append(ch)
	await _settle(8)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/biomewx_" + kind + ".png")
	print("BIOMEWX kind=%s at_bx=%d abs=%s" % [kind, bx, ProjectSettings.globalize_path(dir + "/biomewx_" + kind + ".png")])
	get_tree().quit()


## Fishing behavioural + visual test: carves a guaranteed pool beside the player, hands
## them a rod, casts, and asserts a catch lands in the pack. Captures the bobber mid-cast
## (fish_cast.png) and the result (fish.png). Run WITHOUT --headless: -- fish [seed]
func _run_fish(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 90.0   # bright daylight on the water
	await _settle(12)
	var cm = _world._chunk_manager
	var gen = _world._generator
	var inv = _world._inventory
	var bs := Blocks.BLOCK_SIZE
	var cx : int = int(_world.get_player().global_position.x / bs) + 6
	var surf : int = int(gen.get_surface_row(cx))
	# Carve a small open-topped basin and fill it with water; the surrounding natural
	# terrain holds it. set_block_silent so the dig spawns no debris/drops in the pool.
	for dx in range(-3, 4):
		for dy in range(0, 4):
			cm.set_block_silent(cx + dx, surf + dy, Blocks.AIR)
	for dx in range(-3, 4):
		for dy in range(1, 4):
			cm.set_block_silent(cx + dx, surf + dy, Blocks.WATER)
	await get_tree().create_timer(2.0).timeout   # let the liquid settle
	# Park the player on the dry left lip, next to the water, and give them a rod.
	var py : int = int(gen.get_surface_row(cx - 5))
	_world.get_player().global_position = Vector2(float(cx - 5) * bs, float(py - 2) * bs)
	_world.get_player().velocity = Vector2.ZERO
	inv.add_item("fishing_rod", 1)
	await _settle(20)
	var catch_ids := ["peixe", "peixe_dourado", "bota_velha", "coin"]
	var before : int = 0
	for cid: String in catch_ids:
		before += int(inv.count_item(cid))
	Events.fishing_cast.emit()                    # cast the line
	await get_tree().create_timer(0.9).timeout    # bobber drops + ripples
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	if _world._camera:
		_world._camera.zoom = Vector2(2.0, 2.0)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	# Clear the act-intro banner + welcome speech bubble so they don't cover the pool.
	var stk: Array = [get_tree().root]
	while not stk.is_empty():
		var nd: Node = stk.pop_back()
		var scr = nd.get_script()
		if scr != null:
			var sp := String(scr.resource_path)
			if sp.ends_with("StoryBeatUI.gd") or sp.ends_with("SpeechBubble.gd"):
				nd.queue_free()
				continue
		for ch in nd.get_children():
			stk.append(ch)
	await _settle(4)
	get_viewport().get_texture().get_image().save_png(dir + "/fish_cast.png")
	await get_tree().create_timer(8.0).timeout    # wait out the bite (2.5–6s) + auto-reel
	var after : int = 0
	for cid2: String in catch_ids:
		after += int(inv.count_item(cid2))
	await _settle(4)
	get_viewport().get_texture().get_image().save_png(dir + "/fish.png")
	print("FISH caught_delta=%d RESULT=%s abs=%s" % [
		after - before, ("PASS" if after > before else "FAIL"),
		ProjectSettings.globalize_path(dir + "/fish.png")])
	get_tree().quit()


## Mount showcase: parks the player on the surface and screenshots each mount visual
## (cart/slime/bat/golem) at max level. Run WITHOUT --headless: -- mountshow [seed]
func _run_mountshow(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	await _settle(20)
	var player = _world.get_player()
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	player.global_position = Vector2(px * bs + 8, (gen.get_surface_row(px) - 1) * bs)
	player.velocity = Vector2.ZERO
	var msrc := load("res://scripts/MountSprite.gd") as GDScript
	var spr = msrc.new()
	spr.setup(player, "back")
	player.add_child(spr)
	var spr_front = msrc.new()           # near wall layer (in front of the rider)
	spr_front.setup(player, "front")
	player.add_child(spr_front)
	if _world._camera:
		_world._camera.zoom = Vector2(4.0, 4.0)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	var stk: Array = [get_tree().root]
	while not stk.is_empty():
		var nd: Node = stk.pop_back()
		var scr = nd.get_script()
		if scr != null:
			var p := String(scr.resource_path)
			if p.ends_with("StoryBeatUI.gd") or p.ends_with("SpeechBubble.gd"):
				nd.queue_free()
				continue
		for ch in nd.get_children():
			stk.append(ch)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	for t: String in ["log_cart", "slime", "bat", "golem"]:
		for tier: int in [0, 1, 2, 3]:
			spr.set_mount(t, 2, tier)
			spr_front.set_mount(t, 2, tier)
			await _settle(16)
			get_viewport().get_texture().get_image().save_png(dir + "/mount_%s_t%d.png" % [t, tier])
	print("MOUNTSHOW saved cart/slime/bat/golem x tiers 0/1/2 abs=%s" % ProjectSettings.globalize_path(dir))
	get_tree().quit()


## Lua Corrompida showcase: forces the event at midnight on the surface, captures the
## blood-red moon, and confirms the flag reached the spawner. -- corruptmoon [seed]
func _run_corruptmoon(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	var player = _world.get_player()
	var gen = _world._generator
	var bs := Blocks.BLOCK_SIZE
	var px := int(player.global_position.x / bs)
	Progression.boss_count = maxi(Progression.boss_count, 1)
	Progression.play_time = 0.0           # midnight → night sky, moon high
	player.global_position = Vector2(px * bs + 8, (gen.get_surface_row(px) - 4) * bs)
	player.velocity = Vector2.ZERO
	await _settle(24)                       # let the lighting ease into night
	Events.corrupt_moon_changed.emit(true)
	await _settle(16)
	if _world._camera:
		_world._camera.zoom = Vector2(1.3, 1.3)
		_world._camera.position_smoothing_enabled = false
	if _world._hud:
		_world._hud.visible = false
	var stk: Array = [get_tree().root]
	while not stk.is_empty():
		var nd: Node = stk.pop_back()
		var scr = nd.get_script()
		if scr != null:
			var p := String(scr.resource_path)
			if p.ends_with("StoryBeatUI.gd") or p.ends_with("SpeechBubble.gd"):
				nd.queue_free()
				continue
		for ch in nd.get_children():
			stk.append(ch)
	await _settle(10)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/corruptmoon.png")
	var em_flag: bool = _world._enemies._corrupt_moon
	# Verify the corrupt-moon bonus drop: spawn + kill 8 enemies, count crystal shards.
	var dm = player._drop_manager
	for i in range(8):
		var sbx := px + (i - 4)
		_world._enemies._spawn("zombie", sbx, gen.get_surface_row(sbx) - 1)
	await _settle(8)
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and ("kind" in e) and not e.is_in_group("animals"):
			e.take_damage(99999)
	await _settle(12)
	var shards := 0
	if dm:
		for c in dm.get_children():
			if ("item_id" in c) and c.item_id == "crystal_fragment":
				shards += 1
	print("CORRUPTMOON em_corrupt=%s bonus_shards=%d abs=%s" % [
		str(em_flag), shards, ProjectSettings.globalize_path(dir + "/corruptmoon.png")])
	get_tree().quit()


## Boss-flee QA: summons a boss, then teleports the player far so the EnemyManager
## despawns it WITHOUT a kill. Asserts the boss_despawned signal fires and the boss
## is removed — so the HUD boss bar clears (it used to stay stuck on screen).
##   godot --path . -- bossflee [seed]
func _run_bossflee(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	Progression.play_time = 210.0
	var player = _world.get_player()
	var em = _world._enemies
	var bs := Blocks.BLOCK_SIZE
	player.hp = 100000
	await _settle(8)
	var despawned := [false]
	var defeated := [false]
	Events.boss_despawned.connect(func(): despawned[0] = true)
	Events.boss_defeated.connect(func(_id): defeated[0] = true)
	em.spawn_boss("golem")
	await _settle(8)
	var before : int = get_tree().get_nodes_in_group("bosses").size()
	# Flee well past DESPAWN_BLOCKS (46) so the manager drops the boss next tick.
	player.global_position += Vector2(70.0 * bs, 0.0)
	await _settle(30)
	var after : int = get_tree().get_nodes_in_group("bosses").size()
	print("BOSSFLEE bosses=%d->%d despawned_signal=%s false_kill=%s" % [
		before, after, str(despawned[0]), str(defeated[0])])
	get_tree().quit()


## Deterministic speech-bubble check: stands the player beside a villager and forces
## it to speak, so the comic balloon can be verified/tuned.  godot --path . -- bubble
func _run_bubble(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	var player = _world.get_player()
	var bs := Blocks.BLOCK_SIZE
	if _world._camera:
		_world._camera.zoom = Vector2(2.6, 2.6)
		_world._camera.position_smoothing_enabled = false
	# WORST CASE for bloom, tested under the REAL render: deep NIGHT (dark ambient +
	# the carry-light and the house's torches/windows all blazing additively) with the
	# NPC standing INSIDE its lit house. This is exactly the condition that blew the
	# old balloon out into a white blob; lighting + glow stay fully ON (never disable
	# them — that is what hid the bug before).
	if _world._lighting:
		Progression.play_time = Lighting.DAY_DURATION   # t=0 → midnight (darkest)
	await get_tree().create_timer(8.0).timeout    # let the guide raise + light its house
	await _settle(8)
	var _beat_ui = StoryManager.get_node_or_null("StoryBeatUI")   # hide the act card so only the bubble shows
	if _beat_ui:
		_beat_ui.visible = false
	var npc = get_tree().get_first_node_in_group("npcs")
	if npc != null:
		# Plant the NPC INSIDE its own (lit) house and the player right beside it, so the
		# balloon pops in the brightest interior light the game can throw at it.
		var hbx : int = int(npc.home_bx)
		var surf : int = _world._generator.get_surface_row(hbx)
		npc.global_position = Vector2(hbx * bs + bs * 0.5, (surf - 2) * bs)
		player.global_position = npc.global_position + Vector2(-1.5 * bs, 0.0)
		player.velocity = Vector2.ZERO
		await _settle(4)
		npc.say("Bem-vindo a Core-9, colono. O Núcleo ainda pulsa lá embaixo.")
	await _settle(10)
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/bubble.png")
	print("BUBBLE done npc=%s abs=%s" % [str(npc != null), ProjectSettings.globalize_path(dir + "/bubble.png")])
	get_tree().quit()


## Story-card check: forces an act transition + a key beat so the cinematic
## StoryBeatUI cards can be verified.  godot --path . -- story [seed] [act]
func _run_story(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	var act    : int = int(args[2]) if args.size() > 2 else 2
	_on_start_requested(seed_v)
	Progression.play_time = 54.0
	if _world._camera:
		_world._camera.zoom = Vector2(1.6, 1.6)
	await get_tree().create_timer(0.5).timeout
	StoryManager.emit_signal("act_changed", act)   # fire a big ACT card
	await get_tree().create_timer(1.6).timeout     # card faded in + holding
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/story_act.png")
	StoryManager.emit_signal("story_beat", "escolha_final")   # fire a key-beat card
	await get_tree().create_timer(1.6).timeout
	get_viewport().get_texture().get_image().save_png(dir + "/story_beat.png")
	Events.block_broken.emit(Vector2i.ZERO, Blocks.DATA_TERMINAL)   # fire a lore-log card
	await get_tree().create_timer(1.6).timeout
	get_viewport().get_texture().get_image().save_png(dir + "/story_lore.png")
	Events.hardmode_started.emit()                                 # fire the hardmode card
	await get_tree().create_timer(1.6).timeout
	get_viewport().get_texture().get_image().save_png(dir + "/story_hard.png")
	print("STORY done act=%d abs=%s" % [act, ProjectSettings.globalize_path(dir)])
	get_tree().quit()


## Story-lifecycle check (logic-level, no rendering needed): proves the 2nd-run
## soft-lock fix (reset → begin_story restarts the spine) AND the save round-trip
## (get_state → reset → restore_from_save fast-forwards to the saved quest).
## Run WITHOUT --headless (it awaits frames):  -- story2 [seed]
func _run_story2(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)   # now resets + begins the story
	await _settle(20)
	var first_active := StoryManager.active
	var first_idx := StoryManager._quest_index
	# Simulate progress: advance three quests (index 0 -> 3).
	StoryManager._advance_quest()
	StoryManager._advance_quest()
	StoryManager._advance_quest()
	var advanced_idx := StoryManager._quest_index
	var saved: Dictionary = StoryManager.get_state()
	# Simulate quit→menu→NEW game (reset then a fresh begin_story).
	StoryManager.reset()
	var reset_active := StoryManager.active
	var reset_idx := StoryManager._quest_index
	StoryManager.begin_story()
	var replay_idx := StoryManager._quest_index
	var replay_later_done: bool = StoryManager.quests[advanced_idx].completed
	# Simulate CONTINUE from the saved progress.
	StoryManager.reset()
	var restored: bool = StoryManager.restore_from_save(saved)
	var restored_idx := StoryManager._quest_index
	var prior_done: bool = StoryManager.quests[advanced_idx - 1].completed if advanced_idx > 0 else false
	print("STORY2 | begin active=%s idx=%d (want true,0)" % [str(first_active), first_idx])
	print("STORY2 | after reset active=%s idx=%d (want false,-1)" % [str(reset_active), reset_idx])
	print("STORY2 | replay idx=%d laterQuestDone=%s (want 0,false)  <- 2nd-run soft-lock fix" % [replay_idx, str(replay_later_done)])
	print("STORY2 | restore ok=%s idx=%d priorDone=%s (want true,%d,true)  <- save round-trip" % [
		str(restored), restored_idx, str(prior_done), advanced_idx])
	var ok: bool = first_active and first_idx == 0 and not reset_active and reset_idx == -1 \
		and replay_idx == 0 and not replay_later_done \
		and restored and restored_idx == advanced_idx and prior_done
	print("STORY2 | RESULT=%s" % ("PASS" if ok else "FAIL"))
	get_tree().quit()


## Save→load round-trip test: mutate permanent upgrades + a block, save, load, and
## assert they persist (Life Crystal HP, mana, block diff) and HP is clamped.
func _run_saveload(args: Array) -> void:
	var seed_v : int = int(args[1]) if args.size() > 1 else 7
	_on_start_requested(seed_v)
	var player = _world.get_player()
	var cm = _world._chunk_manager
	await _settle(20)
	player.base_max_hp = 180
	player.max_mana = 60
	player.mana = 55
	player.hp = 9999                       # over-max on purpose; load must clamp it
	var px := int(player.global_position.x / Blocks.BLOCK_SIZE)
	var py := int(player.global_position.y / Blocks.BLOCK_SIZE) + 3
	cm.set_block(px, py, Blocks.STONE)     # a player change to persist
	var changes_before : int = cm.changes.size()
	_world.save_game()
	var data: Dictionary = SaveSystem.load_data()
	_world.apply_save(data)
	await _settle(10)
	var emax := player.effective_max_hp()
	print("SAVELOAD base_max_hp=%d (want 180) max_mana=%d (want 60) mana=%d (<=60) hp=%d (<=%d) changes %d->%d" % [
		player.base_max_hp, player.max_mana, player.mana, player.hp, emax,
		changes_before, cm.changes.size()])
	get_tree().quit()


## Looping ~7s timeline so a longer run keeps exercising the game: walk+mine right
## → hop → sword swings → walk+mine left → brief idle, repeating.
func _drive_demo(inv, e: float) -> void:
	var t := fmod(e, 7.0)
	if t < 2.2:
		inv.set_selected(0); _release("move_left"); _press("move_right"); _press("mine")
	elif t < 2.5:
		_release("mine"); _press("jump")
	elif t < 2.7:
		_release("jump")
	elif t < 4.4:
		_release("move_right"); inv.set_selected(2); _press("mine")   # sword swings
	elif t < 6.6:
		_release("mine"); inv.set_selected(0); _release("move_right"); _press("move_left"); _press("mine")
	else:
		_release("move_left"); _release("mine")


func _press(a: String) -> void:
	if not Input.is_action_pressed(a):
		Input.action_press(a)


func _release(a: String) -> void:
	if Input.is_action_pressed(a):
		Input.action_release(a)


func _screen_image() -> Image:
	var image := get_viewport().get_texture().get_image()
	if image.get_format() in [Image.FORMAT_RGBH,Image.FORMAT_RGBAH,Image.FORMAT_RGBAF]:
		image.convert(Image.FORMAT_RGBA8)
		image.linear_to_srgb()
	return image


func _studio_check() -> void:
	var check = preload("res://scripts/StudioCheck.gd").new()
	add_child(check)
	await check.run(self)


func _run_capture(args: Array) -> void:
	var scene  : String = args[1] if args.size() > 1 else "menu"
	var frames : int    = int(args[2]) if args.size() > 2 else 90
	var seed_v : int    = int(args[3]) if args.size() > 3 else 12345

	if scene in ["world","dawn","night","sunset","desk","pack","landing"]:
		_on_start_requested(seed_v)
		Progression.play_time = {"world":210.0,"dawn":112.0,"night":12.0,"sunset":312.0}.get(scene,112.0)
		if scene == "pack":
			_world._inv_ui._toggle()
		if scene == "desk":
			var pause = _world.find_children("*","PauseMenu",true,false)[0]
			pause._toggle()
			pause._on_options()
	else:
		_show_menu()
		if scene == "look":
			_menu._open_customizer_for_capture()
		elif scene == "settings":
			_menu._open_options()

	# Wait for genuinely rendered frames (this signal only fires when the GPU
	# actually draws — so if nothing renders, we hang and the launcher times out,
	# which itself tells us the environment can't render).
	for _i in range(frames):
		await RenderingServer.frame_post_draw

	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var img := _screen_image()
	var path := dir + "/" + scene + ".png"
	var err := img.save_png(path)
	print("CAPTURE %s -> %s (err=%d) abs=%s" % [scene, path, err, ProjectSettings.globalize_path(path)])
	await _shutdown()


# ── Menu ──────────────────────────────────────────────────────────────────────

func _show_menu() -> void:
	get_tree().paused = false
	_menu = MainMenu.new()
	_menu.start_requested.connect(_on_start_requested)
	_menu.quit_requested.connect(_shutdown)
	_menu.continue_requested.connect(_on_continue_requested)
	add_child(_menu)
	if not Events.quit_to_menu.is_connected(_on_back_to_menu):
		Events.quit_to_menu.connect(_on_back_to_menu)


func _on_start_requested(seed_val: int) -> void:
	_menu = null   # already queue_free()d itself

	# World (owns its own HUD, inventory, drops)
	_world = World.new()
	add_child(_world)
	_world.start(seed_val)
	# Open in a bright morning: the first impression should be daylight + safe
	# (surface enemies are night-only), not waking up in the dark with monsters.
	Progression.play_time = 112.0

	# Hand the same inventory to the narrative spine and activate the Core-9
	# storyline. StoryManager is a global autoload and becomes the SINGLE source
	# of Events.quest_updated (the legacy QuestSystem chain is retired as a HUD
	# source but keeps driving XP/leveling).
	StoryManager.setup(_world._inventory)
	# reset() first: StoryManager is a process-lifetime autoload, so a replay (after
	# quit-to-menu / game over) must clear `active` or begin_story() would no-op and
	# the Core-9 quest spine would be dead on every run after the first.
	StoryManager.reset()
	StoryManager.begin_story()

	# Game over listener
	if not Events.game_over.is_connected(_on_game_over):
		Events.game_over.connect(_on_game_over)
	if not Events.game_won.is_connected(_on_game_won):
		Events.game_won.connect(_on_game_won)


func _on_continue_requested() -> void:
	_menu = null
	var data := SaveSystem.load_data()
	if data.is_empty():
		_show_menu()
		return
	_world = World.new()
	add_child(_world)
	_world.start(int(data.get("seed", 0)),int(data.get("grove_version",1))<2)
	_world.apply_save(data)
	# Same wiring as a fresh run: StoryManager owns the quest HUD, QuestSystem keeps XP.
	# Restore the saved story progress; only fall back to a fresh begin_story() when the
	# save predates story persistence (restore_from_save returns false).
	StoryManager.setup(_world._inventory)
	StoryManager.reset()
	if not StoryManager.restore_from_save(data.get("story", {})):
		StoryManager.begin_story()
	if not Events.game_over.is_connected(_on_game_over):
		Events.game_over.connect(_on_game_over)
	if not Events.game_won.is_connected(_on_game_won):
		Events.game_won.connect(_on_game_won)


# ── Game Over ─────────────────────────────────────────────────────────────────

func _on_game_over() -> void:
	# Disconnect so it doesn't fire twice
	if Events.game_over.is_connected(_on_game_over):
		Events.game_over.disconnect(_on_game_over)

	_gameover = GameOverUI.new()
	_gameover.respawn_requested.connect(_on_respawn)
	_gameover.menu_requested.connect(_on_back_to_menu)
	add_child(_gameover)


func _on_respawn() -> void:
	if _gameover:
		_gameover.queue_free()
		_gameover = null
	if _world:
		_world.respawn_player()
	Events.game_over.connect(_on_game_over)


func _on_game_won() -> void:
	var layer := CanvasLayer.new()
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	layer.layer = 30
	add_child(layer)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.04, 0.12, 0.92)
	layer.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.position = Vector2(-200, -120)
	box.custom_minimum_size = Vector2(400, 0)
	box.add_theme_constant_override("separation", 16)
	layer.add_child(box)
	var title := Label.new()
	title.text = "VOCÊ VENCEU!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color("#ffee88"))
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Você derrubou os três chefes e voltou vivo à superfície de Core-9.\nTempo: %s  •  Mortes: %d" % [
		"%d:%02d" % [int(Progression.elapsed) / 60, int(Progression.elapsed) % 60],
		Progression.death_count]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color("#aaccdd"))
	box.add_child(sub)
	var btn := Button.new()
	btn.text = "MENU PRINCIPAL"
	btn.custom_minimum_size = Vector2(220, 48)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(func():
		layer.queue_free()
		_on_back_to_menu())
	box.add_child(btn)
	btn.grab_focus()
	# A finished colony stays explorable. Restoring _won prevents a second ending.
	if not _world.save_game():
		sub.text += "\nFalha ao salvar. Verifique o espaço em disco."


func _on_back_to_menu() -> void:
	if _gameover:
		_gameover.queue_free()
		_gameover = null
	if _world:
		_world.queue_free()
		_world = null
	if Events.game_over.is_connected(_on_game_over):
		Events.game_over.disconnect(_on_game_over)
	if Events.game_won.is_connected(_on_game_won):
		Events.game_won.disconnect(_on_game_won)
	Progression.stop_run()
	StoryManager.reset()
	_show_menu()

var _closing := false

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		_shutdown()

func _shutdown(code: int = 0) -> void:
	if _closing:
		return
	_closing = true
	get_tree().paused = true
	if is_instance_valid(_menu):
		_menu.stop_theme()
	AudioManager.shutdown()
	# Allow queued stream stops to reach the mixer before the scene is freed.
	var end := Time.get_ticks_msec() + 200
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
	get_tree().quit(code)

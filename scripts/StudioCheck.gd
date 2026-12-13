## Integration smoke test. Run in editor builds as: godot --path . -- studio_check
## Refuse to touch any pre-existing expedition or the normal game directory.
extends Node

var failures: int = 0
var count: int = 0
var main: Node

func expect(test: bool, what: String) -> void:
	count += 1
	if not test:
		failures += 1
	print(("PASS " if test else "FAIL ")+what)

func snap(key: String) -> void:
	var dir := "user://shots/test"
	DirAccess.make_dir_recursive_absolute(dir)
	var img: Image = main._screen_image()
	img.save_png(dir+"/"+key+".png")

func run(app: Node) -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("Core9_QA_") or SaveSystem.has_save():
		push_error("Use a fresh Core9_QA_ project name override and an isolated app-data directory.")
		get_tree().quit(2)
		return
	main = app
	main._show_menu()
	await main._settle(35)
	snap("menu")
	var menu = main._menu
	expect(menu._nav.get_child(0).has_focus(),"initial keyboard focus")
	menu._open_customizer_for_capture()
	menu._toggle_preview()
	await main._settle(9)
	expect(menu._cust_preview.texture!=null,"animated preview")
	menu._restore()
	menu._open_options()
	await main._settle(5)
	expect(menu._options.visible,"options")
	menu._options._close()
	await main._settle(3)
	menu._seed_field.text = "777"
	menu._on_start_pressed()
	await main._settle(79)
	var world = main._world
	expect(world != null and Progression.world_seed==777,"title to world")
	snap("arrival")
	await main._settle(206)
	snap("hints")
	expect(Progression.play_time>112.0 and Progression.elapsed<12.0,"daylight separate from play time")
	world._inv_ui._toggle()
	await main._settle(6)
	expect(Events.is_modal_open(),"inventory input gate")
	snap("inventory")
	world._inv_ui._search_field.text = "tocha"
	world._inv_ui._search_field.text_changed.emit("tocha")
	await main._settle(3)
	expect(world._inv_ui._craft_list.get_child_count()>=2,"search")
	world._inv_ui._toggle()
	expect(not Events.is_modal_open(),"release inventory input gate")
	var pause = world.find_children("*","PauseMenu",true,false)[0]
	pause._toggle()
	await main._settle(5)
	expect(get_tree().paused,"pause")
	snap("pause")
	pause._on_options()
	await main._settle(4)
	pause._settings._close()
	await main._settle(4)
	expect(get_tree().paused and pause._root.visible,"options return to pause")
	pause._on_howto()
	await main._settle(3)
	snap("guide")
	pause._on_howto()
	pause._confirm_menu()
	pause._cancel_menu()
	await main._settle(3)
	expect(get_tree().paused and pause._root.visible,"cancel exit")
	var bed: Vector2 = world._spawn_pos+Vector2(16.0,-16.0)
	world._spawn_pos = bed
	Survival.hunger = 34.0
	Survival.thirst = 59.0
	Survival.canteen_water = 66.0
	Progression.death_count = 2
	expect(world.save_game(),"initial save")
	Survival.hunger = 47.0
	expect(world.save_game(),"rotate save")
	var saved := SaveSystem.load_data()
	expect(int(saved.survival.hunger)==47 and FileAccess.file_exists(SaveSystem.BACKUP),"backup and latest")
	var broken := FileAccess.open(SaveSystem.PATH,FileAccess.WRITE)
	broken.store_string("{")
	broken.close()
	expect(int(SaveSystem.load_data().survival.hunger)==34,"fallback after interrupted write")
	expect(SaveSystem.save(saved),"recover interrupted save")
	pause._on_menu()
	await main._settle(40)
	snap("continue")
	expect(main._menu != null and not get_tree().paused,"back to menu")
	main._menu._on_start_pressed()
	await main._settle(3)
	expect(is_instance_valid(main._menu._confirm),"new expedition warning")
	main._menu._cancel_new()
	await main._settle(3)
	expect(main._menu._page.visible and SaveSystem.has_save(),"cancel preserves expedition")
	main._menu._depart(true)
	await main._settle(46)
	world = main._world
	expect(world._spawn_pos.is_equal_approx(bed),"saved bed")
	expect(Progression.death_count==2 and Survival.canteen_water==66,"stats and water")
	expect(absf(Survival.thirst-59.0)<1.0 and absf(Survival.hunger-47.0)<1.0,"survival save")
	expect(Events.game_won.is_connected(main._on_game_won),"victory listener on reload")
	expect(StoryManager.active,"story restored")
	for key in ["grove_version","survival","death_count","elapsed","spawn"]:
		saved.erase(key)
	Events.quit_to_menu.emit()
	await main._settle(5)
	expect(SaveSystem.save(saved),"legacy format")
	main._menu._depart(true)
	await main._settle(35)
	expect(main._world._generator.legacy_grove and Survival.hunger>99,"older save defaults")
	main._world._won = true
	main._on_game_won()
	await main._settle(2)
	expect(get_tree().paused and SaveSystem.load_data().get("won",false),"post-victory save")
	main._world._won = false
	main._world.apply_save(SaveSystem.load_data())
	expect(main._world._won,"completed world remains playable")
	print("STUDIO_CHECK %d/%d" % [count-failures,count])
	await main._shutdown(0 if failures==0 else 1)

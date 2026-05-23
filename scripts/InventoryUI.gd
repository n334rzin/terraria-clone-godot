## InventoryUI.gd
## Toggle with E. Shows the full backpack grid + a crafting list filtered by the
## workstations near the player. Click a recipe to craft it.

class_name InventoryUI
extends CanvasLayer

var _inventory   : Inventory
var _player      : Player
var _drop_manager
var _equipment   : Equipment

var _root        : Control
var _backpack_grid : GridContainer
var _equip_row   : HBoxContainer
var _craft_list  : VBoxContainer
var _station_label : Label

const COLS := 8


func setup(inv: Inventory, plyr: Player, dm, eq: Equipment) -> void:
	_inventory    = inv
	_player       = plyr
	_drop_manager = dm
	_equipment    = eq


func _ready() -> void:
	layer = 15
	_build()
	_root.visible = false
	Events.inventory_changed.connect(func():
		if _root.visible: _refresh())
	Events.equipment_changed.connect(func():
		if _root.visible: _refresh())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		_toggle()


func _toggle() -> void:
	_root.visible = not _root.visible
	if _root.visible:
		_refresh()


# ── Build ──────────────────────────────────────────────────────────────────────

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.45)
	_root.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(720, 460)
	panel.position = Vector2(-360, -230)
	_root.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	panel.add_child(hbox)

	# ── Left: backpack ─────────────────────────────────────────────────────────
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(380, 0)
	hbox.add_child(left)

	var inv_title := Label.new()
	inv_title.text = "INVENTÁRIO"
	inv_title.add_theme_font_size_override("font_size", 18)
	inv_title.add_theme_color_override("font_color", Color("#ffe566"))
	left.add_child(inv_title)

	# Equipped gear row
	var equip_title := Label.new()
	equip_title.text = "Equipado (clique p/ remover):"
	equip_title.add_theme_font_size_override("font_size", 11)
	equip_title.add_theme_color_override("font_color", Color("#aaccff"))
	left.add_child(equip_title)

	_equip_row = HBoxContainer.new()
	_equip_row.add_theme_constant_override("separation", 3)
	left.add_child(_equip_row)

	var sep := HSeparator.new()
	left.add_child(sep)

	_backpack_grid = GridContainer.new()
	_backpack_grid.columns = COLS
	_backpack_grid.add_theme_constant_override("h_separation", 3)
	_backpack_grid.add_theme_constant_override("v_separation", 3)
	left.add_child(_backpack_grid)

	var hint := Label.new()
	hint.text = "Clique: equipar/usar • Q usa o selecionado • números/scroll trocam slot"
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	left.add_child(hint)

	# ── Right: crafting ─────────────────────────────────────────────────────────
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(300, 0)
	hbox.add_child(right)

	var craft_title := Label.new()
	craft_title.text = "FABRICAÇÃO"
	craft_title.add_theme_font_size_override("font_size", 18)
	craft_title.add_theme_color_override("font_color", Color("#88ccff"))
	right.add_child(craft_title)

	_station_label = Label.new()
	_station_label.add_theme_font_size_override("font_size", 11)
	_station_label.add_theme_color_override("font_color", Color("#aaccaa"))
	right.add_child(_station_label)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(300, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)

	_craft_list = VBoxContainer.new()
	_craft_list.add_theme_constant_override("separation", 3)
	_craft_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_craft_list)


# ── Refresh ────────────────────────────────────────────────────────────────────

func _refresh() -> void:
	_refresh_equip()
	_refresh_backpack()
	_refresh_crafting()


func _refresh_equip() -> void:
	for c in _equip_row.get_children():
		c.queue_free()
	for slot_key in Equipment.SLOTS:
		var id: String = _equipment.worn.get(slot_key, "")
		var btn := _make_icon_button(id, slot_key.left(3).to_upper())
		if id != "":
			btn.pressed.connect(_equipment.unequip.bind(slot_key))
		_equip_row.add_child(btn)


func _refresh_backpack() -> void:
	for c in _backpack_grid.get_children():
		c.queue_free()
	for i in range(Inventory.TOTAL_SIZE):
		var slot := _inventory.get_slot(i)
		var btn := _make_icon_button(slot["id"], "", int(slot["count"]))
		if slot["id"] != "":
			btn.pressed.connect(_on_slot_click.bind(slot["id"]))
		_backpack_grid.add_child(btn)


## A 42×42 button showing an item icon (+ count / placeholder text).
func _make_icon_button(item_id: String, placeholder: String, count: int = 0) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(42, 42)
	btn.focus_mode = Control.FOCUS_NONE
	if item_id != "":
		btn.icon = Items.get_icon(item_id)
		btn.expand_icon = true
		btn.tooltip_text = Items.item_name(item_id)
		if count > 1:
			btn.text = str(count)
			btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
			btn.add_theme_font_size_override("font_size", 10)
	elif placeholder != "":
		btn.text = placeholder
		btn.add_theme_font_size_override("font_size", 9)
		btn.add_theme_color_override("font_color", Color(1, 1, 1, 0.3))
	return btn


func _on_slot_click(item_id: String) -> void:
	var d := Items.get_item(item_id)
	# --- ADDED: progression --- permanent crystals; only remove if upgrade applied.
	if item_id == "life_crystal":
		if _player.apply_life_crystal():
			_inventory.remove_item(item_id, 1)
		return
	if item_id == "mana_crystal":
		if _player.apply_mana_crystal():
			_inventory.remove_item(item_id, 1)
		return
	if d.has("slot"):
		_equipment.equip(item_id)
	elif d.get("type", "") == Items.TYPE_CONSUMABLE:
		if d.has("heal") and _player.hp < _player.effective_max_hp():
			_player.heal(int(d["heal"]))
			_inventory.remove_item(item_id, 1)
		elif d.has("buff_id") and _player.buffs:
			_player.buffs.apply(d["buff_id"])
			_inventory.remove_item(item_id, 1)


func _refresh_crafting() -> void:
	for c in _craft_list.get_children():
		c.queue_free()

	var stations := _player.nearby_stations() if _player else {}
	var names := ["Mãos"]
	for st in stations:
		names.append(st.capitalize())
	_station_label.text = "Estações: " + ", ".join(names)

	for recipe_id in Items.RECIPES:
		var recipe: Dictionary = Items.RECIPES[recipe_id]
		var station: String = recipe.get("station", "")
		if station != "" and not stations.has(station):
			continue
		_craft_list.add_child(_make_recipe_row(recipe_id, recipe))


func _make_recipe_row(recipe_id: String, recipe: Dictionary) -> Button:
	var materials: Dictionary = recipe.get("materials", {})
	var can := _inventory.has_materials(materials)

	var mat_parts := []
	for mid in materials:
		mat_parts.append("%s x%d" % [Items.item_name(mid), int(materials[mid])])
	var yield_n := int(recipe.get("yield", 1))
	var suffix := (" (x%d)" % yield_n) if yield_n > 1 else ""

	var btn := Button.new()
	btn.text = "%s%s\n   %s" % [Items.item_name(recipe_id), suffix, ", ".join(mat_parts)]
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(0, 44)
	btn.icon = Items.get_icon(recipe_id)
	btn.add_theme_font_size_override("font_size", 12)
	btn.disabled = not can
	btn.add_theme_color_override("font_color", Color("#cfe9cf") if can else Color("#aa6666"))
	btn.pressed.connect(_on_craft.bind(recipe_id))
	return btn


func _on_craft(recipe_id: String) -> void:
	var recipe: Dictionary = Items.RECIPES.get(recipe_id, {})
	var materials: Dictionary = recipe.get("materials", {})
	if not _inventory.has_materials(materials):
		return
	# Re-check station (player may have moved)
	var station: String = recipe.get("station", "")
	if station != "" and not _player.nearby_stations().has(station):
		Events.toast.emit("Estação necessária: " + station, Color("#ffaa44"))
		return

	_inventory.consume_materials(materials)
	var yield_n := int(recipe.get("yield", 1))
	var leftover := _inventory.add_item(recipe_id, yield_n)
	if leftover > 0 and _drop_manager != null:
		_drop_manager.spawn(recipe_id, leftover, _player.global_position)
	Events.toast.emit("Fabricado: " + Items.item_name(recipe_id), Color("#88ff88"))
	_refresh()

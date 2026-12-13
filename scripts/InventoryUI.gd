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
var _equip_totals : Label   # summed defence / stat bonuses from worn gear
var _craft_list  : VBoxContainer
var _station_label : Label
var _search_field : LineEdit
var _craft_filter : String = ""

# Rich hover tooltip (built once, shown over the hovered item).
var _tip_panel   : PanelContainer
var _tip_box     : VBoxContainer

const UI := preload("res://scripts/FrontUI.gd")
var _craftable_only := false
const COLS := 10   # 10 wide → the top row IS the hotbar (matches the HUD)

var _move_src : int = -1   # slot picked up for moving (left-click), -1 = none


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
	if _root.visible and event.is_action_pressed("ui_cancel"):
		_toggle()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory") and (_root.visible or not Events.is_modal_open()):
		_toggle()
		get_viewport().set_input_as_handled()


func _toggle() -> void:
	_root.visible = not _root.visible
	_move_src = -1
	# Tell the input gate a non-pausing panel is open so the player doesn't mine/
	# place/attack the world behind it while clicking slots.
	Events.set_modal(self, _root.visible)
	if _root.visible:
		_refresh()
	else:
		_search_field.release_focus()
		_hide_tooltip()


# ── Build ──────────────────────────────────────────────────────────────────────

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color("#040d20b8")
	# Click the backdrop while holding a picked-up stack to DROP it into the world.
	dim.gui_input.connect(_on_backdrop_input)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",UI.panel(22))
	center.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	panel.add_child(hbox)

	# ── Left: backpack ─────────────────────────────────────────────────────────
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(467, 0)
	hbox.add_child(left)

	var inv_title := Label.new()
	inv_title.text = "Mochila"
	inv_title.add_theme_font_size_override("font_size", 31)
	inv_title.add_theme_color_override("font_color", Color("#ffe566"))
	left.add_child(inv_title)

	# Equipped gear row
	var equip_title := Label.new()
	equip_title.text = "Equipamento  /  Clique para remover"
	equip_title.add_theme_font_size_override("font_size", 18)
	equip_title.add_theme_color_override("font_color", Color("#aaccff"))
	left.add_child(equip_title)

	_equip_row = HBoxContainer.new()
	_equip_row.add_theme_constant_override("separation", 3)
	left.add_child(_equip_row)

	# Summed defence + stat bonuses from worn gear (so the loadout's payoff is legible).
	_equip_totals = Label.new()
	_equip_totals.add_theme_font_size_override("font_size", 18)
	_equip_totals.add_theme_color_override("font_color", Color("#bfe9c8"))
	_equip_totals.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_equip_totals.custom_minimum_size = Vector2(467, 0)
	left.add_child(_equip_totals)

	var sep := HSeparator.new()
	left.add_child(sep)

	_backpack_grid = GridContainer.new()
	_backpack_grid.columns = COLS
	_backpack_grid.add_theme_constant_override("h_separation", 3)
	_backpack_grid.add_theme_constant_override("v_separation", 3)
	left.add_child(_backpack_grid)

	var hint := Label.new()
	hint.text = "A primeira fileira é a barra de atalhos.\nClique para mover ou trocar. Use o botão direito para equipar ou usar. Clique fora da mochila para soltar o item."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(467, 0)
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	left.add_child(hint)
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(space)
	var close := UI.button("Voltar ao jogo   [Esc]",_toggle,Vector2(200,38))
	left.add_child(close)

	# ── Right: crafting ─────────────────────────────────────────────────────────
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(464, 0)
	hbox.add_child(right)

	var craft_title := Label.new()
	craft_title.text = "Fabricação"
	craft_title.add_theme_font_size_override("font_size", 31)
	craft_title.add_theme_color_override("font_color", Color("#88ccff"))
	right.add_child(craft_title)

	_station_label = Label.new()
	_station_label.add_theme_font_size_override("font_size", 18)
	_station_label.add_theme_color_override("font_color", Color("#aaccaa"))
	_station_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_station_label)

	# Search / filter field — type to narrow the recipe list by name.
	_search_field = LineEdit.new()
	_search_field.placeholder_text = "Buscar receita..."
	_search_field.clear_button_enabled = true
	_search_field.custom_minimum_size = Vector2(300, 30)
	_search_field.text_changed.connect(func(t: String):
		_craft_filter = t.strip_edges().to_lower()
		_refresh_crafting())
	var search := HBoxContainer.new()
	_search_field.add_theme_stylebox_override("normal",UI.box(Color("#102b3f"),Color("#34596b"),6,1))
	_search_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_field.add_theme_font_size_override("font_size",21)
	search.add_child(_search_field)
	var toggle := Button.new()
	UI.skin(toggle,19)
	toggle.toggle_mode = true
	toggle.text = "Só disponíveis"
	toggle.custom_minimum_size.x = 148
	toggle.toggled.connect(func(pressed):
		_craftable_only = pressed
		toggle.add_theme_color_override("font_focus_color",UI.INK if pressed else UI.TEXT)
		_refresh_crafting())
	search.add_child(toggle)
	right.add_child(search)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(450, 388)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	right.add_child(scroll)

	_craft_list = VBoxContainer.new()
	_craft_list.add_theme_constant_override("separation", 3)
	_craft_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_craft_list)

	_build_tooltip()


# ── Rich hover tooltip ───────────────────────────────────────────────────────

func _build_tooltip() -> void:
	_tip_panel = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.06, 0.09, 0.97)
	st.set_corner_radius_all(8)
	st.set_border_width_all(2)
	st.border_color = Color(0.45, 0.55, 0.8, 0.7)
	st.set_content_margin_all(10)
	st.shadow_color = Color(0, 0, 0, 0.6)
	st.shadow_size = 8
	_tip_panel.add_theme_stylebox_override("panel", st)
	_tip_panel.custom_minimum_size = Vector2(252, 0)
	_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_panel.visible = false
	_tip_panel.z_index = 100
	# Add to root last so it draws above the grids.
	_root.add_child(_tip_panel)

	_tip_box = VBoxContainer.new()
	_tip_box.add_theme_constant_override("separation", 2)
	_tip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_panel.add_child(_tip_box)


func _tip_line(text: String, size: int, color: Color, italic: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size+5)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(180, 0)
	return l


## Human-readable type label for the tooltip header.
func _type_text(d: Dictionary) -> String:
	match d.get("type", ""):
		Items.TYPE_TOOL:
			return "Ferramenta" if d.get("tool_kind", "") != "axe" else "Machado"
		Items.TYPE_WEAPON:
			if d.get("magic", false): return "Arma Mágica"
			if d.get("ranged", false): return "Arma à Distância"
			return "Arma Corpo a Corpo"
		Items.TYPE_BLOCK:    return "Bloco"
		Items.TYPE_LIGHT:    return "Iluminação"
		Items.TYPE_CONSUMABLE: return "Consumível"
		Items.TYPE_AMMO:     return "Munição"
		Items.TYPE_MATERIAL: return "Material"
		Items.TYPE_SPECIAL:
			if d.has("slot"): return "Armadura" if d.get("slot", "") != "accessory" else "Acessório"
			return "Especial"
	return "Item"


func _build_tooltip_for(item_id: String) -> void:
	for c in _tip_box.get_children():
		c.queue_free()
	var d := Items.get_item(item_id)
	if d.is_empty():
		return

	# Name in rarity color.
	_tip_box.add_child(_tip_line(Items.item_name(item_id), 16, Items.rarity_color(item_id)))
	# Type subtitle.
	_tip_box.add_child(_tip_line(_type_text(d), 11, Color("#9fb3cc")))

	# Stats — only those present.
	var stats: Array[String] = []
	if d.has("damage"):     stats.append("Dano: %d" % int(d["damage"]))
	if d.has("knockback"):  stats.append("Recuo: %d" % int(d["knockback"]))
	if d.has("attack_speed"): stats.append("Vel. ataque: %.2fs" % float(d["attack_speed"]))
	if d.has("mana_cost"):  stats.append("Custo de mana: %d" % int(d["mana_cost"]))
	if d.has("mine_speed"): stats.append("Veloc. mineração: %.1fx" % float(d["mine_speed"]))
	if d.has("defense"):    stats.append("Defesa: %d" % int(d["defense"]))
	if d.has("heal"):       stats.append("Cura: %d HP" % int(d["heal"]))
	if d.has("maxhp_bonus"): stats.append("+%d vida máx." % int(d["maxhp_bonus"]))
	if d.has("mine_bonus"): stats.append("+%d%% mineração" % int(round(float(d["mine_bonus"]) * 100.0)))
	if d.has("move_bonus"): stats.append("+%d%% velocidade" % int(round(float(d["move_bonus"]) * 100.0)))
	if d.has("crit_bonus"): stats.append("+%d%% crítico" % int(round(float(d["crit_bonus"]) * 100.0)))
	if d.has("mana_bonus"): stats.append("+%d mana máx." % int(d["mana_bonus"]))
	if d.has("mana_regen_bonus"): stats.append("+%.1f mana/s" % float(d["mana_regen_bonus"]))
	if d.has("regen"): stats.append("+%.1f vida/s" % float(d["regen"]))
	if d.has("jump_bonus"): stats.append("+%d%% pulo" % int(round(float(d["jump_bonus"]) * 100.0)))
	if d.get("ammo_kind", "") != "" and d.has("proj_bonus") and int(d["proj_bonus"]) > 0:
		stats.append("+%d dano de projétil" % int(d["proj_bonus"]))
	for s in stats:
		_tip_box.add_child(_tip_line(s, 13, Color("#d6e4ff")))

	# Consumable buff: show its effect + duration (read from Buffs.DEFS) so potions
	# read clearly instead of being mystery drinks.
	if d.has("buff_id"):
		var bdef: Dictionary = Buffs.DEFS.get(String(d["buff_id"]), {})
		if not bdef.is_empty():
			var eff := _buff_effect_text(bdef)
			if eff != "":
				_tip_box.add_child(_tip_line(eff, 13, Color("#b9ffd0")))
			_tip_box.add_child(_tip_line("Duração: %ds" % int(round(float(bdef.get("duration", 0.0)))), 12, Color("#9fd6b3")))

	# Sell value (if any).
	var sv := Items.sell_value(item_id)
	if sv > 0:
		_tip_box.add_child(_tip_line("Vende por: %d moedas" % sv, 11, Color("#ffe080")))

	# Lore, italicised feel via a softer purple.
	if d.has("lore"):
		var sep := HSeparator.new()
		sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tip_box.add_child(sep)
		_tip_box.add_child(_tip_line(str(d["lore"]), 12, Color("#c2a8e6")))


## Human-readable PT-BR effect summary for a Buffs.DEFS entry (used in potion tooltips).
func _buff_effect_text(bdef: Dictionary) -> String:
	var p: Array[String] = []
	if float(bdef.get("hp_per_sec", 0.0)) > 0.0:
		p.append("Regenera %d vida/s" % int(round(float(bdef["hp_per_sec"]))))
	if float(bdef.get("defense", 0.0)) != 0.0:
		p.append("+%d defesa" % int(round(float(bdef["defense"]))))
	if float(bdef.get("move", 1.0)) != 1.0:
		p.append("%+d%% velocidade" % int(round((float(bdef["move"]) - 1.0) * 100.0)))
	if float(bdef.get("mine", 1.0)) != 1.0:
		p.append("%+d%% mineração" % int(round((float(bdef["mine"]) - 1.0) * 100.0)))
	if float(bdef.get("ranged_mult", 1.0)) != 1.0:
		p.append("%+d%% dano à distância" % int(round((float(bdef["ranged_mult"]) - 1.0) * 100.0)))
	if float(bdef.get("magic_mult", 1.0)) != 1.0:
		p.append("%+d%% dano mágico" % int(round((float(bdef["magic_mult"]) - 1.0) * 100.0)))
	if float(bdef.get("maxhp_mult", 0.0)) != 0.0:
		p.append("%+d%% vida máxima" % int(round(float(bdef["maxhp_mult"]) * 100.0)))
	return "  ·  ".join(p)


func _show_tooltip(item_id: String, at: Vector2) -> void:
	if item_id == "":
		_tip_panel.visible = false
		return
	_build_tooltip_for(item_id)
	_tip_panel.visible = true
	# Position near the cursor, clamped to stay on-screen.
	_tip_panel.reset_size()
	var vp := _root.size
	var sz := _tip_panel.get_combined_minimum_size()
	var pos := at + Vector2(18, 12)
	pos.x = clampf(pos.x, 0.0, maxf(0.0, vp.x - sz.x - 4.0))
	pos.y = clampf(pos.y, 0.0, maxf(0.0, vp.y - sz.y - 4.0))
	_tip_panel.position = pos


func _hide_tooltip() -> void:
	if _tip_panel:
		_tip_panel.visible = false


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
		var btn := _make_icon_button(id, EQUIP_SLOT_LABELS.get(slot_key, slot_key.capitalize()))
		if id != "":
			btn.pressed.connect(_equipment.unequip.bind(slot_key))
		_equip_row.add_child(btn)
	_refresh_equip_totals()


## Summed defence + stat bonuses from the worn gear, so the loadout's payoff is clear.
func _refresh_equip_totals() -> void:
	if _equip_totals == null or _equipment == null:
		return
	var parts: Array[String] = []
	var defv := _equipment.total_defense()
	if defv != 0:
		parts.append("Defesa %d" % defv)
	var hpb := _equipment.max_hp_bonus()
	if hpb != 0:
		parts.append("+%d vida máx." % hpb)
	var mineb := _equipment.mine_bonus()
	if mineb != 0.0:
		parts.append("+%d%% mineração" % int(round(mineb * 100.0)))
	var moveb := _equipment.move_bonus()
	if moveb != 0.0:
		parts.append("+%d%% velocidade" % int(round(moveb * 100.0)))
	var critb := _equipment.crit_bonus()
	if critb != 0.0:
		parts.append("+%d%% crítico" % int(round(critb * 100.0)))
	var manab := _equipment.mana_bonus()
	if manab != 0:
		parts.append("+%d mana" % manab)
	var regenb := _equipment.regen_bonus()
	if regenb != 0.0:
		parts.append("+%.1f vida/s" % regenb)
	var jumpb := _equipment.jump_bonus()
	if jumpb != 0.0:
		parts.append("+%d%% pulo" % int(round(jumpb * 100.0)))
	_equip_totals.text = ("Sem bônus de equipamento." if parts.is_empty()
		else "Bônus: " + "   ·   ".join(parts))


func _refresh_backpack() -> void:
	for c in _backpack_grid.get_children():
		c.queue_free()
	for i in range(Inventory.TOTAL_SIZE):
		var slot := _inventory.get_slot(i)
		var btn := _make_icon_button(slot["id"], "", int(slot["count"]))
		# Left-click = pick up / move / swap (lets you drop items onto the hotbar row);
		# right-click = use / equip. Handled by index so moves work on empty slots too.
		btn.gui_input.connect(_on_slot_gui_input.bind(i))
		if i == _move_src:
			_mark_move_source(btn)
		_backpack_grid.add_child(btn)


## Inventory slot interaction: LEFT picks up / drops / swaps a stack (so you can
## reorganize and place items on the hotbar — the top row); RIGHT uses or equips it.
func _on_slot_gui_input(event: InputEvent, idx: int) -> void:
	if not (event is InputEventMouseButton) or not event.pressed:
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if _move_src == -1:
			if _inventory.get_slot(idx)["id"] != "":
				_move_src = idx
				AudioManager.play_sfx("ui")
				_refresh_backpack()
		else:
			if idx != _move_src:
				_inventory.move_slot(_move_src, idx)
			_move_src = -1
			_refresh()
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		_move_src = -1
		var id: String = _inventory.get_slot(idx)["id"]
		if id != "":
			_on_slot_click(id)
			_refresh_backpack()


## Clicking the dim backdrop while holding a picked-up stack drops it into the world
## (so the inventory can't clog with junk — there's finally a way to discard).
func _on_backdrop_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton) or not event.pressed:
		return
	if event.button_index != MOUSE_BUTTON_LEFT or _move_src < 0:
		return
	var slot := _inventory.get_slot(_move_src)
	if slot["id"] != "" and _drop_manager != null and _player != null:
		_drop_manager.spawn(slot["id"], int(slot["count"]), _player.global_position)
		_inventory.slots[_move_src] = { "id": "", "count": 0 }
		Events.inventory_changed.emit()
		AudioManager.play_sfx("ui")
	_move_src = -1
	_refresh_backpack()


## Bright highlight on the stack the player has "picked up" for moving.
func _mark_move_source(btn: Button) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.26, 0.32, 0.14, 0.96)
	s.set_corner_radius_all(5)
	s.set_border_width_all(3)
	s.border_color = Color("#ffe566")
	btn.add_theme_stylebox_override("normal", s)
	btn.add_theme_stylebox_override("hover", s)
	btn.add_theme_stylebox_override("pressed", s)


## A 44×44 slot button. Always framed — even empty slots read as a proper slot,
## so the grid looks like a complete inventory instead of a few floating icons.
## Filled slots get a rarity border + bottom-right stack count; empty equip slots
## show a faint centred label (HEAD/CHEST/…).
func _make_icon_button(item_id: String, placeholder: String, count: int = 0) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(65 if placeholder != "" else 44, 44)
	btn.focus_mode = Control.FOCUS_NONE
	btn.clip_contents = true
	if item_id != "":
		btn.icon = Items.get_icon(item_id)
		btn.expand_icon = true
		# Rarity-tinted slot border so the grid reads as a loadout at a glance.
		_tint_slot_border(btn, Items.rarity_color(item_id))
		# Rich custom tooltip on hover (+ subtle ui blip).
		btn.mouse_entered.connect(func():
			AudioManager.play_sfx("ui")
			_show_tooltip(item_id, btn.global_position + Vector2(btn.size.x, 0)))
		btn.mouse_exited.connect(_hide_tooltip)
		if count > 1:
			btn.add_child(_count_label(count))
	else:
		_empty_slot_style(btn)
		if placeholder != "":
			var pl := Label.new()
			pl.text = placeholder
			pl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			pl.add_theme_font_size_override("font_size", 14)
			pl.add_theme_color_override("font_color", Color(0.55, 0.70, 0.95, 0.5))
			pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(pl)
	return btn


## Bottom-right stack-count badge for a filled slot.
func _count_label(n: int) -> Label:
	var l := Label.new()
	l.text = str(n)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	l.offset_right = -3
	l.offset_bottom = -1
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Neutral framed skin for an EMPTY slot, so the grid stays visible/complete.
func _empty_slot_style(btn: Button) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.09, 0.11, 0.155, 0.88)
	s.set_corner_radius_all(5)
	s.set_border_width_all(1)
	s.border_color = Color(0.45, 0.6, 0.85, 0.22)
	s.shadow_color = Color(0, 0, 0, 0.25)
	s.shadow_size = 1
	btn.add_theme_stylebox_override("normal", s)
	var h := s.duplicate() as StyleBoxFlat
	h.bg_color = Color(0.14, 0.17, 0.23, 0.92)
	h.border_color = Color(0.5, 0.66, 0.95, 0.45)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", h)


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
	if item_id == "recall_mirror":
		Events.recall_requested.emit()   # reusable warp home (not consumed)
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


# Friendly Portuguese names for crafting station groups.
const STATION_LABELS := {
	"":         "À mão",
	"workbench":"Bancada de Trabalho",
	"furnace":  "Fornalha",
	"anvil":    "Bigorna",
	"alchemy":  "Mesa de Alquimia",
}

# Short PT-BR placeholder labels for empty equipment slots (the cryptic "HEA"/"CHE"/
# three identical "ACC"s were unreadable; accessories are now numbered so they differ).
const EQUIP_SLOT_LABELS := {
	"head":       "Cabeça",
	"chest":      "Peito",
	"legs":       "Pernas",
	"accessory1": "Acess. 1",
	"accessory2": "Acess. 2",
	"accessory3": "Acess. 3",
}


func _tint_slot_border(btn: Button, col: Color) -> void:
	# Rarity-coded slot skin: a tinted backdrop + a bold colored border so the
	# whole grid reads as a loadout and each item's tier pops at a glance.
	# The backdrop is a dark wash of the rarity hue (keeps the icon legible);
	# the border is the full-saturation rarity color at a strong alpha.
	var s := StyleBoxFlat.new()
	# Dark, slightly rarity-tinted backdrop (mix toward the rarity hue).
	var bgc := Color(0.10, 0.11, 0.14).lerp(col, 0.16)
	bgc.a = 0.92
	s.bg_color = bgc
	s.set_corner_radius_all(5)
	s.set_border_width_all(2)
	var b := col
	b.a = 0.95
	s.border_color = b
	# Subtle drop so brighter rarities visually lift off the panel.
	s.shadow_color = Color(col.r, col.g, col.b, 0.30)
	s.shadow_size = 2
	btn.add_theme_stylebox_override("normal", s)
	# Hover: brighten the backdrop and thicken the border for clear feedback.
	var h := s.duplicate() as StyleBoxFlat
	h.bg_color = Color(0.18, 0.20, 0.26).lerp(col, 0.22)
	h.set_border_width_all(3)
	h.shadow_size = 4
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", h)


func _refresh_crafting() -> void:
	for c in _craft_list.get_children():
		c.queue_free()

	var stations := _player.nearby_stations() if _player else {}
	var names := ["Mãos"]
	for st in stations:
		names.append(STATION_LABELS.get(st,st.capitalize()))
	_station_label.text = "Estações: " + ", ".join(names)

	# Group ALL recipes by station (including stations you're NOT near) so the crafting
	# book shows the whole progression — locked groups are clearly marked, instead of
	# silently hidden (which left players unaware the furnace/anvil tier even exists).
	var groups : Dictionary = {}   # station -> Array[recipe_id]
	for recipe_id in Items.RECIPES:
		# Apply the name search filter.
		if _craft_filter != "" and not Items.item_name(recipe_id).to_lower().contains(_craft_filter):
			continue
		var station: String = Items.RECIPES[recipe_id].get("station", "")
		if _craftable_only:
			if station!="" and not stations.has(station) and not Progression.station_unlocked(station):
				continue
			if not _inventory.has_materials(Items.RECIPES[recipe_id].get("materials",{})):
				continue
		if not groups.has(station):
			groups[station] = []
		groups[station].append(recipe_id)

	var any := false
	# Hands first, then the station tiers in progression order, then anything else.
	var order : Array = ["", "workbench", "furnace", "anvil", "alchemy"]
	for st in groups:
		if not order.has(st):
			order.append(st)
	for station in order:
		if not groups.has(station):
			continue
		any = true
		# Craftable if you're near the station OR have unlocked it (stood near it once).
		var near : bool = station == "" or stations.has(station) or Progression.station_unlocked(station)
		var hdr : String = STATION_LABELS.get(station, station.capitalize())
		if not near:
			hdr += "   /   Descubra a estação"
		_craft_list.add_child(_group_header(hdr))
		for recipe_id in groups[station]:
			_craft_list.add_child(_make_recipe_row(recipe_id, Items.RECIPES[recipe_id], near))

	if not any:
		var note := Label.new()
		note.text = "Faltam materiais para fabricar." if _craftable_only else "Nenhuma receita corresponde."
		note.add_theme_font_size_override("font_size", 18)
		note.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
		_craft_list.add_child(note)


func _group_header(text: String) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color("#88ccff"))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 2)
	return l


func _make_recipe_row(recipe_id: String, recipe: Dictionary, near: bool = true) -> Button:
	var materials: Dictionary = recipe.get("materials", {})
	var can := _inventory.has_materials(materials) and near

	# Build a have/need string per material so shortfalls are obvious.
	var mat_parts := []
	for mid in materials:
		var need := int(materials[mid])
		var have := _inventory.count_item(mid)
		var mark := "" if have >= need else " (falta)"
		mat_parts.append("%s %d/%d%s" % [Items.item_name(mid), have, need, mark])
	var yield_n := int(recipe.get("yield", 1))
	var suffix := (" (x%d)" % yield_n) if yield_n > 1 else ""

	var btn := Button.new()
	btn.text = "%s%s\n   %s" % [Items.item_name(recipe_id), suffix, ", ".join(mat_parts)]
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(0, 54)
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.add_theme_stylebox_override("normal",UI.box(Color("#123642") if can else Color("#0f2537"),Color("#317164") if can else Color("#223d4d"),6,1))
	btn.add_theme_stylebox_override("hover",UI.box(Color("#1d4154"),UI.ICE,6,1))
	btn.add_theme_constant_override("outline_size",0)
	btn.add_theme_constant_override("h_separation",12)
	btn.icon = Items.get_icon(recipe_id)
	btn.add_theme_font_size_override("font_size", 18)
	# NOT disabled even when uncraftable — a disabled Button emits no mouse_entered, so the
	# player could never inspect a locked recipe's tooltip. The click is gated in _on_craft
	# instead (with a reason toast); the greyed-red text signals it's not yet craftable.
	btn.add_theme_color_override("font_color", Items.rarity_color(recipe_id) if can else Color("#e3b195"))
	btn.pressed.connect(_on_craft.bind(recipe_id))
	# Rich tooltip describing the crafted result.
	btn.mouse_entered.connect(func():
		_show_tooltip(recipe_id, btn.global_position + Vector2(-200, 0)))
	btn.mouse_exited.connect(_hide_tooltip)
	return btn


func _on_craft(recipe_id: String) -> void:
	var recipe: Dictionary = Items.RECIPES.get(recipe_id, {})
	var materials: Dictionary = recipe.get("materials", {})
	# Station gate first (most useful reason for a locked recipe), then materials — both
	# now give the player a toast instead of failing silently (rows are no longer disabled).
	var station: String = recipe.get("station", "")
	if station != "" and not _player.nearby_stations().has(station) and not Progression.station_unlocked(station):
		Events.toast.emit("Descubra a estação primeiro: " + station, Color("#ffaa44"))
		return
	if not _inventory.has_materials(materials):
		Events.toast.emit("Faltam materiais.", Color("#ffaa44"))
		return

	_inventory.consume_materials(materials)
	var yield_n := int(recipe.get("yield", 1))
	var leftover := _inventory.add_item(recipe_id, yield_n)
	if leftover > 0 and _drop_manager != null:
		_drop_manager.spawn(recipe_id, leftover, _player.global_position)
	AudioManager.play_sfx("craft")   # --- ADDED: UX polish wave (audio hook) ---
	if leftover > 0:
		Events.toast.emit("Inventário cheio — o item caiu no chão!", Color("#ffcc55"))
	else:
		Events.toast.emit("Fabricado: " + Items.item_name(recipe_id), Color("#88ff88"))
	_refresh()

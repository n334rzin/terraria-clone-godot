## ChestUI.gd
## Opens when the player presses [F] (interact) next to a placed chest. Shows the
## chest's slots and the player inventory side by side; click a slot to move that
## whole stack between them. Click outside reach or press F/E/Esc to close.

class_name ChestUI
extends CanvasLayer

const REACH := 3   # blocks

var _player
var _chunk_manager
var _inventory : Inventory
var _storage   : ChestStorage

var _root       : Control
var _chest_grid : GridContainer
var _inv_grid   : GridContainer
var _open_pos   : Vector2i = Vector2i(-99999, -99999)
var _is_open    : bool = false

# Hover tooltip that follows the mouse and shows the item's name (in rarity color)
# + count. Mirrors InventoryUI's tooltip so the two panels feel consistent.
var _tip_panel  : PanelContainer
var _tip_box    : VBoxContainer


func setup(player, cm, inv: Inventory, storage: ChestStorage) -> void:
	_player = player
	_chunk_manager = cm
	_inventory = inv
	_storage = storage


func _ready() -> void:
	layer = 16
	_build()
	_root.visible = false
	Events.inventory_changed.connect(func():
		if _is_open:
			_refresh())


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open and Events.is_modal_open():
		return
	if event.is_action_pressed("interact"):
		if _is_open:
			_close()
			get_viewport().set_input_as_handled()
			return
		var pos := _find_chest()
		if pos.x != -99999:
			_open(pos)
			get_viewport().set_input_as_handled()
	elif _is_open and (event.is_action_pressed("inventory") or event.is_action_pressed("ui_cancel")):
		_close()
		get_viewport().set_input_as_handled()


func _process(_dt: float) -> void:
	# Auto-close if the player walks away from the chest.
	if _is_open and _player and _open_pos.distance_to(_player_block()) > REACH + 1.5:
		_close()


func _player_block() -> Vector2:
	return Vector2(floori(_player.global_position.x / Blocks.BLOCK_SIZE),
				   floori(_player.global_position.y / Blocks.BLOCK_SIZE))


func _find_chest() -> Vector2i:
	if _chunk_manager == null or _player == null:
		return Vector2i(-99999, -99999)
	var pb := _player_block()
	var best := Vector2i(-99999, -99999)
	var bestd := 9999
	for dy in range(-REACH, REACH + 1):
		for dx in range(-REACH, REACH + 1):
			if _chunk_manager.get_block(int(pb.x) + dx, int(pb.y) + dy) == Blocks.CHEST:
				var d: int = abs(dx) + abs(dy)
				if d < bestd:
					bestd = d
					best = Vector2i(int(pb.x) + dx, int(pb.y) + dy)
	return best


# ── Open / close ──────────────────────────────────────────────────────────────

func _open(pos: Vector2i) -> void:
	_open_pos = pos
	_is_open = true
	_storage.ensure(pos)
	_root.visible = true
	Events.set_modal(self, true)   # block world interaction behind the panel
	_refresh()


func _close() -> void:
	_is_open = false
	_root.visible = false
	_hide_tooltip()
	Events.set_modal(self, false)


# ── UI ────────────────────────────────────────────────────────────────────────

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			_close())
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.07, 0.05, 0.98)
	st.set_corner_radius_all(12)
	st.set_border_width_all(2)
	st.border_color = Color(0.8, 0.6, 0.3, 0.6)
	st.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", st)
	# Swallow clicks on the panel so they don't fall through to the dim (close).
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	vb.add_child(_heading("BAÚ  —  clique para pegar"))
	_chest_grid = GridContainer.new()
	_chest_grid.columns = 5
	_chest_grid.add_theme_constant_override("h_separation", 4)
	_chest_grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(_chest_grid)

	vb.add_child(_heading("INVENTÁRIO  —  clique para guardar"))
	_inv_grid = GridContainer.new()
	_inv_grid.columns = 10
	_inv_grid.add_theme_constant_override("h_separation", 4)
	_inv_grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(_inv_grid)

	# Discreet hint so the hidden Shift-click-for-half and close keys are discoverable.
	var hint := Label.new()
	hint.text = "Shift+clique move metade da pilha  ·  [F]/[E]/Esc para fechar"
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	vb.add_child(hint)

	_build_tooltip()


# ── Hover tooltip ───────────────────────────────────────────────────────────
# A small panel that follows the cursor and names the hovered item. Built once;
# MOUSE_FILTER_IGNORE everywhere so it never eats slot clicks. Added to _root
# last so it draws above the grids. Visual style mirrors InventoryUI's tooltip.

func _build_tooltip() -> void:
	_tip_panel = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.05, 0.04, 0.97)
	st.set_corner_radius_all(8)
	st.set_border_width_all(2)
	st.border_color = Color(0.8, 0.6, 0.3, 0.7)
	st.set_content_margin_all(10)
	st.shadow_color = Color(0, 0, 0, 0.6)
	st.shadow_size = 8
	_tip_panel.add_theme_stylebox_override("panel", st)
	_tip_panel.custom_minimum_size = Vector2(150, 0)
	_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_panel.visible = false
	_tip_panel.z_index = 100
	_root.add_child(_tip_panel)

	_tip_box = VBoxContainer.new()
	_tip_box.add_theme_constant_override("separation", 2)
	_tip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_panel.add_child(_tip_box)


func _tip_line(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(140, 0)
	return l


func _show_tooltip(item_id: String, at: Vector2, count: int = 0) -> void:
	if item_id == "" or _tip_panel == null:
		_hide_tooltip()
		return
	for c in _tip_box.get_children():
		c.queue_free()
	# Name in rarity color (matches InventoryUI), plus a count line when stacked.
	_tip_box.add_child(_tip_line(Items.item_name(item_id), 15, Items.rarity_color(item_id)))
	if count > 1:
		_tip_box.add_child(_tip_line("x%d" % count, 12, Color(1, 1, 1, 0.65)))
	_tip_panel.visible = true
	_position_tooltip(at)


## Place the tooltip near the cursor, clamped to stay on-screen.
func _position_tooltip(at: Vector2) -> void:
	if _tip_panel == null or not _tip_panel.visible:
		return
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


func _heading(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color("#ffd98a"))
	return l


func _refresh() -> void:
	# Slots are freed & rebuilt below; drop any lingering hover tooltip so it can't
	# point at a button that no longer exists.
	_hide_tooltip()
	for c in _chest_grid.get_children():
		c.queue_free()
	for c in _inv_grid.get_children():
		c.queue_free()

	var chest := _storage.get_slots(_open_pos)
	for i in range(chest.size()):
		_chest_grid.add_child(_slot_button(chest[i], _withdraw.bind(i)))
	for i in range(_inventory.slots.size()):
		_inv_grid.add_child(_slot_button(_inventory.slots[i], _deposit.bind(i)))


func _slot_button(slot: Dictionary, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(42, 42)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.16, 0.15, 0.13, 0.9)
	st.set_corner_radius_all(4)
	st.set_border_width_all(1)
	st.border_color = Color(0.45, 0.4, 0.3, 0.5)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)

	var id: String = slot.get("id", "")
	if id != "":
		b.icon = Items.get_icon(id)
		b.expand_icon = true
		var cnt := int(slot.get("count", 0))
		if cnt > 1:
			var c := Label.new()
			c.text = str(cnt)
			c.add_theme_font_size_override("font_size", 11)
			c.add_theme_color_override("font_color", Color.WHITE)
			c.add_theme_constant_override("outline_size", 3)
			c.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
			c.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			c.position = Vector2(-14, -16)
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(c)
		# Hover → name tooltip following the cursor. The handlers only READ the
		# motion event (never set_input_as_handled), so clicks still reach pressed.
		b.mouse_entered.connect(func(): _show_tooltip(id, b.get_global_mouse_position(), cnt))
		b.mouse_exited.connect(_hide_tooltip)
		b.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseMotion:
				_position_tooltip(b.get_global_mouse_position()))
	b.pressed.connect(cb)
	return b


# ── Transfers ─────────────────────────────────────────────────────────────────

func _withdraw(i: int) -> void:
	var chest := _storage.get_slots(_open_pos)
	if i < 0 or i >= chest.size():
		return
	var s = chest[i]
	if s["id"] == "" or int(s["count"]) <= 0:
		return
	var want := int(s["count"])
	if Input.is_key_pressed(KEY_SHIFT) and want > 1:
		want = (want + 1) / 2          # Shift-click = move HALF the stack (rounded up)
	var leftover := _inventory.add_item(s["id"], want)
	var taken := want - leftover
	if taken > 0:
		s["count"] -= taken
		if int(s["count"]) <= 0:
			s["id"] = ""
		Events.item_pickup.emit()
	_refresh()


func _deposit(i: int) -> void:
	var s := _inventory.get_slot(i)
	if s["id"] == "" or int(s["count"]) <= 0:
		return
	var want := int(s["count"])
	if Input.is_key_pressed(KEY_SHIFT) and want > 1:
		want = (want + 1) / 2          # Shift-click = move HALF the stack (rounded up)
	var leftover := _storage.add(_open_pos, s["id"], want)
	var deposited := want - leftover
	if deposited > 0:
		_inventory.consume_slot(i, deposited)   # emits inventory_changed → _refresh
	else:
		_refresh()

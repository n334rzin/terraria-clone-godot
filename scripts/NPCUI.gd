## NPCUI.gd
## Opens when the player presses F near an NPC. Shows a dialogue line and, for
## merchants/engineers, a buy list. Prices scale with reputation.

class_name NPCUI
extends CanvasLayer

const TALK_RANGE := 48.0

var _player     : Player
var _inventory  : Inventory

var _root       : Control
var _name_label : Label
var _line_label : Label
var _rep_label  : Label
var _shop_list  : VBoxContainer
var _current_npc : NPC


func setup(player: Player, inv: Inventory) -> void:
	_player    = player
	_inventory = inv


func _ready() -> void:
	layer = 16
	_build()
	_root.visible = false
	Events.reputation_changed.connect(func(_v): if _root.visible: _refresh())
	Events.inventory_changed.connect(func(): if _root.visible: _refresh())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if _root.visible:
			_close()
		else:
			_open_nearest()


func _open_nearest() -> void:
	var best : NPC = null
	var best_d := TALK_RANGE
	for n in get_tree().get_nodes_in_group("npcs"):
		var d: float = n.global_position.distance_to(_player.global_position)
		if d < best_d:
			best_d = d
			best = n
	if best:
		_current_npc = best
		_root.visible = true
		_line_label.text = "\"" + best.random_line() + "\""
		_refresh()


func _close() -> void:
	_root.visible = false
	_current_npc = null


# ── Build ──────────────────────────────────────────────────────────────────────

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.4)
	_root.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(440, 380)
	panel.position = Vector2(-220, -190)
	_root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 20)
	_name_label.add_theme_color_override("font_color", Color("#ffe566"))
	vbox.add_child(_name_label)

	_line_label = Label.new()
	_line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line_label.custom_minimum_size = Vector2(420, 0)
	_line_label.add_theme_color_override("font_color", Color("#dde6ff"))
	vbox.add_child(_line_label)

	_rep_label = Label.new()
	_rep_label.add_theme_font_size_override("font_size", 12)
	_rep_label.add_theme_color_override("font_color", Color("#aaccaa"))
	vbox.add_child(_rep_label)

	vbox.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(420, 240)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_shop_list = VBoxContainer.new()
	_shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_shop_list)

	var hint := Label.new()
	hint.text = "F fecha • compre clicando • moedas: vendendo inimigos"
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	vbox.add_child(hint)


# ── Refresh ────────────────────────────────────────────────────────────────────

func _refresh() -> void:
	if _current_npc == null:
		return
	_name_label.text = _current_npc.npc_name
	_rep_label.text = "Reputação: %d   |   Moedas: %d" % [Progression.reputation, _inventory.count_item("coin")]

	for c in _shop_list.get_children():
		c.queue_free()

	if _current_npc.shop.is_empty():
		var none := Label.new()
		none.text = "(Sem itens à venda)"
		none.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
		_shop_list.add_child(none)
		return

	var mult := Progression.price_multiplier()
	for entry in _current_npc.shop:
		var price := int(ceil(float(entry["price"]) * mult))
		var afford := _inventory.count_item("coin") >= price
		var btn := Button.new()
		btn.text = "%s — %d moedas" % [Items.item_name(entry["id"]), price]
		btn.icon = Items.get_icon(entry["id"])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 40)
		btn.disabled = not afford
		btn.add_theme_color_override("font_color", Color("#cfe9cf") if afford else Color("#aa6666"))
		btn.pressed.connect(_buy.bind(entry["id"], price))
		_shop_list.add_child(btn)


func _buy(item_id: String, price: int) -> void:
	if _inventory.count_item("coin") < price:
		return
	_inventory.remove_item("coin", price)
	_inventory.add_item(item_id, 1)
	Progression.add_reputation(1)
	Events.toast.emit("Comprado: " + Items.item_name(item_id), Color("#88ff88"))
	_refresh()

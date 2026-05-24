## NPCUI.gd
## Opens when the player presses F near an NPC. Shows a dialogue line and a shop:
##   • COMPRAR tab — the NPC's stock; click to buy (deducts coins).
##   • VENDER  tab — the player's sellable items; click to sell for coins.
##   • The Nurse shows a "CURAR" button instead — heals for a cost that scales
##     with the player's missing HP.
## Prices scale with reputation (Progression.price_multiplier()).

class_name NPCUI
extends CanvasLayer

const TALK_RANGE := 48.0

# --- ADDED: NPCs, Housing & Economy wave --- a shop NPC keeps a flat margin: it
# BUYS player items at a fraction of their sell_value so trading isn't free money.
const SELL_RATE := 1.0           # player receives full Items.sell_value() when selling
const NURSE_HEAL_PER_HP := 0.4   # coins charged per missing HP (rounded up, min 1)

var _player     : Player
var _inventory  : Inventory

var _root       : Control
var _name_label : Label
var _line_label : Label
var _rep_label  : Label
var _shop_list  : VBoxContainer
var _current_npc : NPC
var _tab        : String = "buy"   # "buy" | "sell"
var _buy_btn    : Button
var _sell_btn   : Button


func setup(player: Player, inv: Inventory) -> void:
	_player    = player
	_inventory = inv


func _ready() -> void:
	layer = 16
	_build()
	_root.visible = false
	Events.reputation_changed.connect(func(_v): if _root.visible: _refresh())
	Events.inventory_changed.connect(func(): if _root.visible: _refresh())
	Events.player_hp_changed.connect(func(_c, _m): if _root.visible: _refresh())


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
		_tab = "buy"
		_root.visible = true
		_line_label.text = "\"" + best.contextual_line() + "\""
		_refresh()
		# Talking to a villager satisfies any "FALAR com X" story objective (e.g. the
		# intro quest now asks the player to speak with the Guide).
		StoryManager.notify_talked_to(best.npc_type)


func _close() -> void:
	_root.visible = false
	_current_npc = null


func _process(_dt: float) -> void:
	# Auto-close the shop if its NPC is gone or the player walks away (like ChestUI),
	# so it can't linger open — and you can't keep buying/selling from across the map.
	if not _root.visible:
		return
	if _current_npc == null or not is_instance_valid(_current_npc):
		_close()
	elif _current_npc.global_position.distance_to(_player.global_position) > TALK_RANGE + 32.0:
		_close()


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
	panel.custom_minimum_size = Vector2(460, 420)
	panel.position = Vector2(-230, -210)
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
	_line_label.custom_minimum_size = Vector2(440, 0)
	_line_label.add_theme_color_override("font_color", Color("#dde6ff"))
	vbox.add_child(_line_label)

	_rep_label = Label.new()
	_rep_label.add_theme_font_size_override("font_size", 12)
	_rep_label.add_theme_color_override("font_color", Color("#aaccaa"))
	vbox.add_child(_rep_label)

	# Buy / Sell tab buttons (hidden for the Nurse).
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	vbox.add_child(tabs)
	_buy_btn = Button.new()
	_buy_btn.text = "COMPRAR"
	_buy_btn.custom_minimum_size = Vector2(120, 30)
	_buy_btn.pressed.connect(func(): _tab = "buy"; _refresh())
	tabs.add_child(_buy_btn)
	_sell_btn = Button.new()
	_sell_btn.text = "VENDER"
	_sell_btn.custom_minimum_size = Vector2(120, 30)
	_sell_btn.pressed.connect(func(): _tab = "sell"; _refresh())
	tabs.add_child(_sell_btn)

	vbox.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 250)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_shop_list = VBoxContainer.new()
	_shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_shop_list)

	var hint := Label.new()
	hint.text = "F fecha • COMPRAR/VENDER troca a aba • clique num item para negociar"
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

	# The Nurse offers healing instead of a buy/sell shop.
	if _current_npc.is_nurse:
		_buy_btn.visible = false
		_sell_btn.visible = false
		_build_nurse()
		return

	_buy_btn.visible = true
	_sell_btn.visible = true
	_highlight_tabs()

	if _tab == "sell":
		_build_sell_list()
	else:
		_build_buy_list()


func _highlight_tabs() -> void:
	var on := Color("#ffe566")
	var off := Color("#cccccc")
	_buy_btn.add_theme_color_override("font_color", on if _tab == "buy" else off)
	_sell_btn.add_theme_color_override("font_color", on if _tab == "sell" else off)


func _build_buy_list() -> void:
	if _current_npc.shop.is_empty():
		_add_note("(Sem itens à venda)")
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


func _build_sell_list() -> void:
	# List every sellable stack the player carries (coins excluded).
	var seen : Dictionary = {}
	var any := false
	for s in _inventory.slots:
		var id: String = s["id"]
		if id == "" or id == "coin" or seen.has(id):
			continue
		var unit := Items.sell_value(id)
		if unit <= 0:
			continue
		seen[id] = true
		any = true
		var count := _inventory.count_item(id)
		var btn := Button.new()
		btn.text = "%s x%d — %d moedas/un" % [Items.item_name(id), count, unit]
		btn.icon = Items.get_icon(id)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 40)
		btn.add_theme_color_override("font_color", Color("#e9e0cf"))
		btn.pressed.connect(_sell.bind(id, unit))
		_shop_list.add_child(btn)
	if not any:
		_add_note("(Nada para vender)")


func _build_nurse() -> void:
	var max_hp := _player.effective_max_hp()
	var missing := max_hp - _player.hp
	if missing <= 0:
		_add_note("Você está com a vida cheia. Vá com cuidado lá fora.")
		return
	var cost := _nurse_cost(missing)
	var afford := _inventory.count_item("coin") >= cost
	var btn := Button.new()
	btn.text = "CURAR %d de vida — %d moedas" % [missing, cost]
	btn.custom_minimum_size = Vector2(0, 46)
	btn.disabled = not afford
	btn.add_theme_color_override("font_color", Color("#ffd0dd") if afford else Color("#aa6666"))
	btn.pressed.connect(_heal.bind(missing, cost))
	_shop_list.add_child(btn)
	# The nurse also stocks a couple of potions (buy list under the heal button).
	for entry in _current_npc.shop:
		var price := int(ceil(float(entry["price"]) * Progression.price_multiplier()))
		var ok := _inventory.count_item("coin") >= price
		var b := Button.new()
		b.text = "%s — %d moedas" % [Items.item_name(entry["id"]), price]
		b.icon = Items.get_icon(entry["id"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 40)
		b.disabled = not ok
		b.add_theme_color_override("font_color", Color("#cfe9cf") if ok else Color("#aa6666"))
		b.pressed.connect(_buy.bind(entry["id"], price))
		_shop_list.add_child(b)


func _add_note(text: String) -> void:
	var none := Label.new()
	none.text = text
	none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	none.custom_minimum_size = Vector2(420, 0)
	none.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	_shop_list.add_child(none)


# ── Transactions ─────────────────────────────────────────────────────────────

func _buy(item_id: String, price: int) -> void:
	if _inventory.count_item("coin") < price:
		return
	_inventory.remove_item("coin", price)
	# If the pack is full the item won't fit — refund the coins instead of charging
	# the player for an item that silently vanishes.
	if _inventory.add_item(item_id, 1) > 0:
		_inventory.add_item("coin", price)
		Events.toast.emit("Inventário cheio!", Color("#ffaa44"))
		return
	Progression.add_reputation(1)
	var ntype: String = _current_npc.npc_type if _current_npc else ""
	Events.shop_transaction.emit(ntype, item_id, -price)
	Events.toast.emit("Comprado: " + Items.item_name(item_id), Color("#88ff88"))
	_refresh()


func _sell(item_id: String, unit: int) -> void:
	if _inventory.count_item(item_id) <= 0:
		return
	var gain := int(ceil(float(unit) * SELL_RATE))
	_inventory.remove_item(item_id, 1)
	_inventory.add_item("coin", gain)
	var ntype: String = _current_npc.npc_type if _current_npc else ""
	Events.shop_transaction.emit(ntype, item_id, gain)
	Events.toast.emit("Vendido: %s (+%d moedas)" % [Items.item_name(item_id), gain], Color("#ffe080"))
	_refresh()


func _nurse_cost(missing: int) -> int:
	# Cost scales with missing HP and (favourably) with reputation.
	var raw := int(ceil(float(missing) * NURSE_HEAL_PER_HP * Progression.price_multiplier()))
	return maxi(1, raw)


func _heal(missing: int, cost: int) -> void:
	if _inventory.count_item("coin") < cost or missing <= 0:
		return
	_inventory.remove_item("coin", cost)
	_player.heal(missing)
	Progression.add_reputation(1)
	var ntype: String = _current_npc.npc_type if _current_npc else "nurse"
	Events.shop_transaction.emit(ntype, "heal", -cost)
	Events.toast.emit("Enfermeira: pronto, como novo!", Color("#ff99bb"))
	_refresh()

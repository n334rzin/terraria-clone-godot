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
var _role_label : Label
var _portrait   : ColorRect
var _line_label : Label
var _rep_label  : Label

# Trade subtitle per NPC type — gives the shop header some personality.
const ROLE_DESC := {
	"guide": "Conselheiro da colônia",
	"merchant": "Comércio & suprimentos",
	"nurse": "Cuidados & poções",
	"arms_dealer": "Armas & munição",
	"engineer": "Mecânica & ferramentas",
	"wizard": "Arcano & cristais",
}
var _shop_list  : VBoxContainer
var _current_npc : NPC
var _tab        : String = "buy"   # "buy" | "sell"
var _buy_btn    : Button
var _sell_btn   : Button
var _negociar_btn : Button   # label flips between "Negociar" / "Fechar Loja"

# --- ADDED: Repeatable Bounties wave --- the "Missão" affordance on the dialogue card:
# a title + progress line, and one context button (Pedir missão / Coletar recompensa).
var _bounty_box   : VBoxContainer
var _bounty_text  : Label
var _bounty_prog  : Label
var _bounty_btn   : Button

# Terraria-style anchored dialogue: the card floats above the NPC (positioned each
# frame), the world stays visible (no full-screen dim), and the buy/sell shop only
# appears once the player chooses "Negociar".
var _panel      : PanelContainer
var _shop_box   : VBoxContainer
var _shop_open  : bool = false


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
	if _root.visible and event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and (_root.visible or not Events.is_modal_open()):
		if _root.visible:
			_close()
			get_viewport().set_input_as_handled()
		else:
			_open_nearest()
			if _root.visible:
				get_viewport().set_input_as_handled()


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
		_shop_open = false   # open on the dialogue first; "Negociar" reveals the shop
		_root.visible = true
		Events.set_modal(self, true)   # block world interaction behind the dialogue
		_line_label.text = "\"" + best.contextual_line() + "\""
		_refresh()
		_anchor_panel()
		# Talking to a villager satisfies any "FALAR com X" story objective (e.g. the
		# intro quest now asks the player to speak with the Guide).
		StoryManager.notify_talked_to(best.npc_type)


func _close() -> void:
	_root.visible = false
	_current_npc = null
	Events.set_modal(self, false)   # release the world-input gate (was latched on close)


func _process(_dt: float) -> void:
	# Auto-close the shop if its NPC is gone or the player walks away (like ChestUI),
	# so it can't linger open — and you can't keep buying/selling from across the map.
	if not _root.visible:
		return
	if _current_npc == null or not is_instance_valid(_current_npc):
		_close()
	elif _current_npc.global_position.distance_to(_player.global_position) > TALK_RANGE + 32.0:
		_close()
	else:
		_anchor_panel()   # keep the card floating above the NPC as both move


# ── Build ──────────────────────────────────────────────────────────────────────

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	# No full-screen dim — the world stays visible behind the floating card
	# (Terraria-style). NPCUI registers as modal while open, so clicking its buttons
	# can't mine/place the world; only the card (a STOP-filter panel) catches clicks.
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# The dialogue card itself — positioned above the NPC each frame by _anchor_panel.
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(360, 0)
	var pst := StyleBoxFlat.new()
	pst.bg_color = Color(0.06, 0.08, 0.13, 0.97)
	pst.set_corner_radius_all(10)
	pst.set_border_width_all(2)
	pst.border_color = Color("#7fe0ff")
	pst.border_width_left = 4
	pst.set_content_margin_all(12)
	pst.shadow_color = Color(0, 0, 0, 0.55)
	pst.shadow_size = 10
	_panel.add_theme_stylebox_override("panel", pst)
	_root.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_panel.add_child(vbox)

	# Header: a colour "portrait" swatch + the NPC's name and trade.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)
	_portrait = ColorRect.new()
	_portrait.custom_minimum_size = Vector2(42, 42)
	header.add_child(_framed_portrait(_portrait))
	var head_txt := VBoxContainer.new()
	head_txt.add_theme_constant_override("separation", 0)
	head_txt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(head_txt)
	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 21)
	_name_label.add_theme_color_override("font_color", Color("#ffe566"))
	head_txt.add_child(_name_label)
	_role_label = Label.new()
	_role_label.add_theme_font_size_override("font_size", 11)
	_role_label.add_theme_color_override("font_color", Color("#9fb3cc"))
	head_txt.add_child(_role_label)

	# Dialogue line — the NPC speaking.
	_line_label = Label.new()
	_line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line_label.custom_minimum_size = Vector2(336, 0)
	_line_label.add_theme_color_override("font_color", Color("#dde6ff"))
	vbox.add_child(_line_label)

	# Option buttons (Terraria-style): say more / open shop / leave.
	var opts := HBoxContainer.new()
	opts.add_theme_constant_override("separation", 6)
	vbox.add_child(opts)
	opts.add_child(_option_btn("Conversar", _on_conversar))
	# Label reflects state so the toggle is clear (updated in _refresh whenever the shop opens/closes).
	_negociar_btn = _option_btn("Negociar", _on_negociar)
	opts.add_child(_negociar_btn)
	opts.add_child(_option_btn("Sair", _close))

	# ── Missão (repeatable bounty) — a framed mini-card under the dialogue options.
	# Every shop NPC (incl. the Guide) can hold ONE bounty: ask for one, watch the
	# progress, then claim coins + a small rep bump and a fresh one rolls. ──────────
	_bounty_box = VBoxContainer.new()
	_bounty_box.add_theme_constant_override("separation", 3)
	var bst := StyleBoxFlat.new()
	bst.bg_color = Color(0.10, 0.09, 0.05, 0.92)
	bst.set_corner_radius_all(7)
	bst.set_border_width_all(1)
	bst.border_width_left = 3
	bst.border_color = Color("#ffcf6a")
	bst.set_content_margin_all(8)
	var bpanel := PanelContainer.new()
	bpanel.add_theme_stylebox_override("panel", bst)
	var btitle := Label.new()
	btitle.text = "Missão"
	btitle.add_theme_font_size_override("font_size", 13)
	btitle.add_theme_color_override("font_color", Color("#ffcf6a"))
	_bounty_box.add_child(btitle)
	_bounty_text = Label.new()
	_bounty_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bounty_text.custom_minimum_size = Vector2(320, 0)
	_bounty_text.add_theme_color_override("font_color", Color("#f0e6cc"))
	_bounty_box.add_child(_bounty_text)
	_bounty_prog = Label.new()
	_bounty_prog.add_theme_font_size_override("font_size", 12)
	_bounty_prog.add_theme_color_override("font_color", Color("#bfd6a8"))
	_bounty_box.add_child(_bounty_prog)
	_bounty_btn = _option_btn("Pedir missão", _on_bounty_action)
	_bounty_box.add_child(_bounty_btn)
	bpanel.add_child(_bounty_box)
	vbox.add_child(bpanel)

	_rep_label = Label.new()
	_rep_label.add_theme_font_size_override("font_size", 11)
	_rep_label.add_theme_color_override("font_color", Color("#ffe0a0"))
	vbox.add_child(_rep_label)

	# Shop area — revealed only while "negotiating" (keeps the dialogue compact).
	_shop_box = VBoxContainer.new()
	_shop_box.add_theme_constant_override("separation", 6)
	_shop_box.visible = false
	vbox.add_child(_shop_box)

	# Buy / Sell tab buttons (hidden for the Nurse).
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	_shop_box.add_child(tabs)
	_buy_btn = Button.new()
	_buy_btn.text = "COMPRAR"
	_buy_btn.custom_minimum_size = Vector2(110, 28)
	_buy_btn.pressed.connect(func(): _tab = "buy"; _refresh())
	tabs.add_child(_buy_btn)
	_sell_btn = Button.new()
	_sell_btn.text = "VENDER"
	_sell_btn.custom_minimum_size = Vector2(110, 28)
	_sell_btn.pressed.connect(func(): _tab = "sell"; _refresh())
	tabs.add_child(_sell_btn)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(336, 210)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_shop_box.add_child(scroll)
	_shop_list = VBoxContainer.new()
	_shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_shop_list)


# ── Refresh ────────────────────────────────────────────────────────────────────

func _refresh() -> void:
	if _current_npc == null:
		return
	_name_label.text = _current_npc.npc_name
	_role_label.text = ROLE_DESC.get(_current_npc.npc_type, "Aldeão")
	if _portrait:
		_portrait.color = _current_npc._color
	_rep_label.text = "Moedas: %d     ·     Reputação: %d" % [_inventory.count_item("coin"), Progression.reputation]

	_refresh_bounty()

	# Keep the toggle's label in sync with the shop state.
	if _negociar_btn:
		_negociar_btn.text = "Fechar Loja" if _shop_open else "Negociar"

	_shop_box.visible = _shop_open
	if not _shop_open:
		return   # compact dialogue: just the line + option buttons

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


## A compact option button for the dialogue row (Conversar / Negociar / Sair).
func _option_btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 30)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 14)
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.10, 0.13, 0.20, 0.95)
	s.set_corner_radius_all(5)
	s.set_border_width_all(1)
	s.border_color = Color(0.4, 0.55, 0.8, 0.5)
	s.set_content_margin_all(5)
	var h := s.duplicate() as StyleBoxFlat
	h.bg_color = Color(0.16, 0.26, 0.42, 0.97)
	h.border_color = Color("#7fe0ff")
	h.set_border_width_all(2)
	b.add_theme_stylebox_override("normal", s)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", h)
	b.add_theme_color_override("font_color", Color("#cfe0f0"))
	b.add_theme_color_override("font_hover_color", Color("#ffffff"))
	b.pressed.connect(cb)
	return b


## "Conversar": the NPC offers another contextual line.
func _on_conversar() -> void:
	if _current_npc:
		_line_label.text = "\"" + _current_npc.contextual_line() + "\""


## "Negociar": toggles the buy/sell (or nurse) shop open beneath the dialogue.
func _on_negociar() -> void:
	_shop_open = not _shop_open
	_refresh()


# ── Missão (repeatable bounty) ──────────────────────────────────────────────────
## Syncs the bounty mini-card to the current NPC's active bounty: shows the mission
## text + live progress, and flips the action button between "Pedir missão" (none
## active), a disabled progress hint (in progress), and "Coletar recompensa" (met).
func _refresh_bounty() -> void:
	if _bounty_box == null or _current_npc == null:
		return
	var nt: String = _current_npc.npc_type
	if not Progression.has_bounty(nt):
		_bounty_text.text = "Nenhuma missão ativa. Peça uma tarefa para ganhar moedas."
		_bounty_prog.text = ""
		_bounty_btn.text = "Pedir missão"
		_bounty_btn.disabled = false
		return
	_bounty_text.text = Progression.bounty_text(nt)
	_bounty_prog.text = Progression.bounty_progress_text(nt, _inventory)
	if Progression.bounty_met(nt, _inventory):
		_bounty_btn.text = "Coletar recompensa (%d moedas)" % Progression.bounty_reward(nt)
		_bounty_btn.disabled = false
	else:
		_bounty_btn.text = "Em andamento…"
		_bounty_btn.disabled = true


## The bounty button: roll a new one when none is active, or pay out + reroll when the
## active one is complete. (Disabled mid-progress, so this only fires in those two states.)
func _on_bounty_action() -> void:
	if _current_npc == null:
		return
	var nt: String = _current_npc.npc_type
	if not Progression.has_bounty(nt):
		Progression.roll_bounty(nt)
		Events.toast.emit("Nova missão: " + Progression.bounty_text(nt), Color("#ffcf6a"))
		if _current_npc:
			_current_npc.say("Tenho uma tarefa pra você.")
		_refresh()
		return
	if Progression.bounty_met(nt, _inventory):
		var reward: int = Progression.claim_bounty(nt, _inventory)
		if reward <= 0:
			_refresh()
			return
		# Credit coins; if the pack is genuinely full the coins drop nowhere, so guard it
		# by only awarding what fits and warning otherwise (coins stack high, so rare).
		var leftover := _inventory.add_item("coin", reward)
		var ntype: String = nt
		Events.shop_transaction.emit(ntype, "bounty", reward - leftover)
		if leftover > 0:
			Events.toast.emit("Recompensa parcial — inventário cheio!", Color("#ffaa44"))
		else:
			Events.toast.emit("Missão concluída! +%d moedas" % reward, Color("#ffe066"))
		if _current_npc:
			_current_npc.say("Bom trabalho, catador!")
		# Immediately roll the NEXT bounty so the NPC always has something on offer.
		Progression.roll_bounty(nt)
		_refresh()


## Floats the card just above the NPC's head, clamped to stay fully on-screen.
func _anchor_panel() -> void:
	if _panel == null or _current_npc == null:
		return
	var xf := get_viewport().get_canvas_transform()
	var screen: Vector2 = xf * (_current_npc.global_position + Vector2(0.0, -30.0))
	var vp := get_viewport().get_visible_rect().size
	var sz := _panel.get_combined_minimum_size()
	var px := clampf(screen.x - sz.x * 0.5, 8.0, maxf(8.0, vp.x - sz.x - 8.0))
	var py := clampf(screen.y - sz.y, 8.0, maxf(8.0, vp.y - sz.y - 8.0))
	_panel.position = Vector2(px, py)


## Wraps the colour swatch in a bordered frame so it reads as a little portrait.
func _framed_portrait(swatch: ColorRect) -> PanelContainer:
	var pc := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.04, 0.05, 0.08, 1.0)
	st.set_corner_radius_all(8)
	st.set_border_width_all(2)
	st.border_color = Color(0.5, 0.62, 0.9, 0.7)
	st.set_content_margin_all(3)
	pc.add_theme_stylebox_override("panel", st)
	swatch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	swatch.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pc.add_child(swatch)
	return pc


## Tab styling: the active tab gets a bright filled chip, the inactive one a dim one.
func _style_tab(btn: Button, active: bool) -> void:
	var s := StyleBoxFlat.new()
	s.set_corner_radius_all(6)
	s.set_content_margin_all(6)
	s.bg_color = Color(0.20, 0.30, 0.52, 0.95) if active else Color(0.10, 0.12, 0.18, 0.9)
	s.set_border_width_all(2 if active else 1)
	s.border_color = Color("#ffe566") if active else Color(0.4, 0.5, 0.7, 0.4)
	btn.add_theme_stylebox_override("normal", s)
	btn.add_theme_stylebox_override("hover", s)
	btn.add_theme_stylebox_override("pressed", s)
	btn.add_theme_color_override("font_color", Color("#fff3c0") if active else Color("#aab6cc"))


func _highlight_tabs() -> void:
	_style_tab(_buy_btn, _tab == "buy")
	_style_tab(_sell_btn, _tab == "sell")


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

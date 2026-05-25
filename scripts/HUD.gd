## HUD.gd
## In-game heads-up display: HP / mana / XP bars, item hotbar (real icons +
## counts), depth indicator, FPS, buff/cooldown chips, boss bar and transient
## toast messages. Driven by the Inventory + Events bus.
## Polished pass: styled gradient bars, framed stat panel, animated bar fills,
## clearer selected-slot highlight, and a low-health screen vignette/pulse.

class_name HUD
extends CanvasLayer

const SLOT_COUNT := Inventory.HOTBAR_SIZE
const SLOT_SIZE  := 46
const SLOT_GAP   := 4
const BAR_WIDTH  := 208

const FONT_PATH := "res://assets/fonts/VT323-Regular.ttf"

# Palette
const C_HP_HI   := Color("#ff5a5a")
const C_HP_LO   := Color("#a01818")
const C_MANA_HI := Color("#5aa6ff")
const C_MANA_LO := Color("#2452b8")
const C_XP_HI   := Color("#ffe566")
const C_XP_LO   := Color("#c79a18")
# --- ADDED: survival --- hunger = warm orange/brown, thirst = blue.
const C_FOOD_HI := Color("#ffae52")
const C_FOOD_LO := Color("#9a531a")
const C_WATER_HI := Color("#52b4ff")
const C_WATER_LO := Color("#1f5aa8")
const C_PANEL   := Color(0.05, 0.07, 0.11, 0.72)
const C_GOLD    := Color("#ffe566")
# Core-9 cyan accent — the signature color threaded through the whole HUD.
const C_ACCENT  := Color("#7fe0ff")

# PT-BR names for the active-buff chips (hover tooltip), so the colored timers
# aren't mystery icons. Keyed by Buffs.DEFS id; unknown ids fall back gracefully.
const BUFF_NAMES := {
	"regen":          "Regeneração",
	"alchemy_regen":  "Regeneração (alquimia)",
	"burn":           "Queimadura",
	"slow":           "Lentidão",
	"alchemy_swift":  "Agilidade",
	"alchemy_shield": "Escudo alquímico",
	"mine_haste":     "Mineração acelerada",
	"archery":        "Arquearia",
	"magic_power":    "Poder mágico",
	"ironskin":       "Pele de ferro",
	"lifeforce":      "Força vital",
	"cozy_fire":      "Fogueira aconchegante",
}

var _font : Font = null

var _inventory : Inventory

var _hp_bar      : ProgressBar
var _hp_label    : Label
var _mana_bar    : ProgressBar   # --- ADDED: progression ---
var _mana_label  : Label
var _oxygen_bar  : ProgressBar   # breath underwater (hidden when full)
# --- ADDED: survival --- hunger + thirst meters
var _hunger_bar   : ProgressBar
var _hunger_label : Label
var _thirst_bar   : ProgressBar
var _thirst_label : Label
var _zone_label : Label
var _depth_label : Label
var _fps_label   : Label
var _toast_panel : PanelContainer
var _toast_label : Label
var _toast_timer : float = 0.0
# FIFO of pending toasts (each entry: [text:String, color:Color]) so a burst of
# messages is shown one-at-a-time for its full readable duration instead of being
# instantly overwritten. Capped so it can never back up forever.
var _toast_queue : Array = []
const _TOAST_QUEUE_MAX : int = 6
var _buffs_box   : HBoxContainer
var _quest_label : Label
var _level_label : Label
var _xp_bar      : ProgressBar
var _boss_box    : VBoxContainer
var _boss_bar    : ProgressBar
var _boss_name   : Label

var _hotbar       : HBoxContainer
var _slot_panels  : Array = []   # Panel
var _slot_icons   : Array = []   # TextureRect
var _slot_counts  : Array = []   # Label
var _item_name    : Label        # selected item name, shown above the hotbar (Terraria-style)

# Low-health vignette (red pulse when critically wounded)
var _low_vig      : TextureRect
var _low_active   : bool = false
var _low_t        : float = 0.0

# Smoothed bar display values (tween toward the real value for juicy fills)
var _hp_shown   : float = -1.0
var _mana_shown : float = -1.0


func _ready() -> void:
	layer = 10
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH)
	_build_low_vignette()
	_build_stat_panel()
	_build_hotbar()
	_build_labels()
	_connect_events()
	_refresh_hotbar()


func set_inventory(inv: Inventory) -> void:
	_inventory = inv
	if is_inside_tree():
		_refresh_hotbar()


# ── Style helpers ────────────────────────────────────────────────────────────

## A rounded, vertically-shaded fill stylebox (gives bars a gel/gradient feel).
## A bright top edge + darker bottom border reads as a glossy gradient sheen.
func _bar_fill(hi: Color, lo: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = hi
	s.set_corner_radius_all(3)
	# Faux gradient: bright top highlight, darker grounded bottom.
	s.border_width_top    = 1
	s.border_width_bottom = 3
	s.border_color = lo
	# A soft inner glow gives the fill a lit, energized feel.
	s.shadow_color = Color(hi.r, hi.g, hi.b, 0.35)
	s.shadow_size  = 2
	return s


func _bar_bg() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.02, 0.04, 0.06, 0.70)
	s.set_corner_radius_all(3)
	s.set_border_width_all(1)
	s.border_color = Color(C_ACCENT.r, C_ACCENT.g, C_ACCENT.b, 0.22)
	return s


func _style_bar(bar: ProgressBar, hi: Color, lo: Color) -> void:
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _bar_bg())
	bar.add_theme_stylebox_override("fill", _bar_fill(hi, lo))


## Shared Core-9 panel skin: subtle rounded border, slight transparency, a faint
## cyan accent rim so every framed cluster reads as one cohesive system.
func _panel_style() -> StyleBoxFlat:
	var pst := StyleBoxFlat.new()
	pst.bg_color = C_PANEL
	pst.set_corner_radius_all(7)
	pst.set_border_width_all(1)
	pst.border_color = Color(C_ACCENT.r, C_ACCENT.g, C_ACCENT.b, 0.28)
	pst.set_content_margin_all(10)
	# A thin cyan accent stripe down the left edge ties the panels together.
	pst.border_width_left = 3
	pst.shadow_color = Color(0, 0, 0, 0.45)
	pst.shadow_size  = 6
	return pst


func _stat_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	if _font != null:
		l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	return l


# ── Build ──────────────────────────────────────────────────────────────────────

func _build_stat_panel() -> void:
	# A framed, semi-opaque panel groups the vital bars in the top-left corner.
	var frame := PanelContainer.new()
	frame.position = Vector2(14, 14)
	frame.add_theme_stylebox_override("panel", _panel_style())
	add_child(frame)

	var container := VBoxContainer.new()
	container.add_theme_constant_override("separation", 4)
	frame.add_child(container)

	_hp_label = _stat_label("HP  100 / 100", 19, Color("#ffd7d7"))
	container.add_child(_hp_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(BAR_WIDTH, 16)
	_hp_bar.min_value = 0.0
	_hp_bar.max_value = 100.0
	_hp_bar.value     = 100.0
	_style_bar(_hp_bar, C_HP_HI, C_HP_LO)
	container.add_child(_hp_bar)

	# --- ADDED: progression --- mana bar just under the HP bar.
	_mana_label = _stat_label("MP  20 / 20", 16, Color("#bcd6ff"))
	container.add_child(_mana_label)

	_mana_bar = ProgressBar.new()
	_mana_bar.custom_minimum_size = Vector2(BAR_WIDTH, 11)
	_mana_bar.min_value = 0.0
	_mana_bar.max_value = float(Player.MAX_MANA_START)
	_mana_bar.value     = float(Player.MAX_MANA_START)
	_style_bar(_mana_bar, C_MANA_HI, C_MANA_LO)
	container.add_child(_mana_bar)

	# Air/breath bar — only visible while underwater (hidden when full).
	_oxygen_bar = ProgressBar.new()
	_oxygen_bar.custom_minimum_size = Vector2(BAR_WIDTH, 9)
	_oxygen_bar.min_value = 0.0
	_oxygen_bar.max_value = Player.MAX_OXYGEN
	_oxygen_bar.value     = Player.MAX_OXYGEN
	_oxygen_bar.show_percentage = false
	_style_bar(_oxygen_bar, Color("#7fe0ff"), Color("#1f5a78"))
	_oxygen_bar.visible = false
	container.add_child(_oxygen_bar)

	# --- ADDED: survival --- hunger + thirst sit side-by-side under the vitals so the
	# two needs read as a paired "survival" cluster (warm food / cool water). Each is a
	# compact labelled bar matching the framed HP/MP language above.
	var sep := HSeparator.new()
	var sep_st := StyleBoxFlat.new()
	sep_st.bg_color = Color(C_ACCENT.r, C_ACCENT.g, C_ACCENT.b, 0.16)
	sep_st.content_margin_top = 2
	sep_st.content_margin_bottom = 2
	sep.add_theme_stylebox_override("separator", sep_st)
	container.add_child(sep)

	var needs := HBoxContainer.new()
	needs.add_theme_constant_override("separation", 10)
	container.add_child(needs)

	var food_col := VBoxContainer.new()
	food_col.add_theme_constant_override("separation", 2)
	needs.add_child(food_col)
	_hunger_label = _stat_label("Fome  100%", 15, Color("#ffd9ad"))
	food_col.add_child(_hunger_label)
	_hunger_bar = ProgressBar.new()
	_hunger_bar.custom_minimum_size = Vector2((BAR_WIDTH - 10) * 0.5, 12)
	_hunger_bar.min_value = 0.0
	_hunger_bar.max_value = 100.0
	_hunger_bar.value     = 100.0
	_style_bar(_hunger_bar, C_FOOD_HI, C_FOOD_LO)
	food_col.add_child(_hunger_bar)

	var water_col := VBoxContainer.new()
	water_col.add_theme_constant_override("separation", 2)
	needs.add_child(water_col)
	_thirst_label = _stat_label("Sede  100%", 15, Color("#b9defb"))
	water_col.add_child(_thirst_label)
	_thirst_bar = ProgressBar.new()
	_thirst_bar.custom_minimum_size = Vector2((BAR_WIDTH - 10) * 0.5, 12)
	_thirst_bar.min_value = 0.0
	_thirst_bar.max_value = 100.0
	_thirst_bar.value     = 100.0
	_style_bar(_thirst_bar, C_WATER_HI, C_WATER_LO)
	water_col.add_child(_thirst_bar)

	_buffs_box = HBoxContainer.new()
	_buffs_box.add_theme_constant_override("separation", 4)
	container.add_child(_buffs_box)


func _build_hotbar() -> void:
	_hotbar = HBoxContainer.new()
	_hotbar.add_theme_constant_override("separation", SLOT_GAP)
	_hotbar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	# Center horizontally, sit near the bottom
	_hotbar.position = Vector2(-(SLOT_COUNT * (SLOT_SIZE + SLOT_GAP)) * 0.5, -SLOT_SIZE - 14)
	add_child(_hotbar)

	for i in range(SLOT_COUNT):
		var panel := Panel.new()
		panel.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)

		var icon := TextureRect.new()
		icon.position           = Vector2(6, 6)
		icon.size               = Vector2(SLOT_SIZE - 12, SLOT_SIZE - 12)
		icon.expand_mode        = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode       = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter     = CanvasItem.TEXTURE_FILTER_NEAREST
		panel.add_child(icon)

		var slot_num := Label.new()
		slot_num.text = str((i + 1) % 10)
		slot_num.position = Vector2(4, 0)
		if _font != null:
			slot_num.add_theme_font_override("font", _font)
		slot_num.add_theme_font_size_override("font_size", 14)
		slot_num.add_theme_color_override("font_color", Color(C_ACCENT.r, C_ACCENT.g, C_ACCENT.b, 0.55))
		slot_num.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		slot_num.add_theme_constant_override("outline_size", 2)
		panel.add_child(slot_num)

		var cnt := Label.new()
		cnt.position           = Vector2(0, SLOT_SIZE - 19)
		cnt.size               = Vector2(SLOT_SIZE - 5, 16)
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if _font != null:
			cnt.add_theme_font_override("font", _font)
		cnt.add_theme_font_size_override("font_size", 16)
		cnt.add_theme_color_override("font_color", Color.WHITE)
		cnt.add_theme_color_override("font_outline_color", Color.BLACK)
		cnt.add_theme_constant_override("outline_size", 3)
		panel.add_child(cnt)

		_hotbar.add_child(panel)
		_slot_panels.append(panel)
		_slot_icons.append(icon)
		_slot_counts.append(cnt)

	# Selected-item name floating just above the hotbar — a Terraria touch so you can
	# always read what you're holding; it gives a soft pop when you switch slots.
	_item_name = Label.new()
	_item_name.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_item_name.custom_minimum_size = Vector2(360, 0)
	_item_name.position = Vector2(-180, -SLOT_SIZE - 14 - 30)
	_item_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_item_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _font != null:
		_item_name.add_theme_font_override("font", _font)
	_item_name.add_theme_font_size_override("font_size", 20)
	_item_name.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_item_name.add_theme_constant_override("outline_size", 4)
	_item_name.pivot_offset = Vector2(180, 12)   # centre pivot so the pop scales in place
	add_child(_item_name)


func _build_labels() -> void:
	# Top-right column: depth, level/XP, quest tracker — framed for legibility.
	var frame := PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	frame.position = Vector2(-282, 14)
	frame.add_theme_stylebox_override("panel", _panel_style())
	add_child(frame)

	var tr := VBoxContainer.new()
	tr.add_theme_constant_override("separation", 4)
	tr.custom_minimum_size = Vector2(248, 0)
	frame.add_child(tr)

	# Terraria-style depth ZONE headline (aligned to the biome bands), with the exact
	# block depth as a smaller sub-line beneath it.
	_zone_label = _stat_label("Superfície de Ferro", 22, C_ACCENT)
	tr.add_child(_zone_label)
	_depth_label = _stat_label("Prof: 0 blocos", 15, Color("#9fc0d2"))
	tr.add_child(_depth_label)

	# A faint cyan rule separates the depth readout from progression below.
	var rule := HSeparator.new()
	var rule_st := StyleBoxFlat.new()
	rule_st.bg_color = Color(C_ACCENT.r, C_ACCENT.g, C_ACCENT.b, 0.18)
	rule_st.content_margin_top = 1
	rule_st.content_margin_bottom = 1
	rule.add_theme_stylebox_override("separator", rule_st)
	tr.add_child(rule)

	_level_label = _stat_label("Nível 1", 19, C_GOLD)
	# Pivot at center so the level-up pop scales without drifting.
	_level_label.pivot_offset = Vector2(40, 12)
	tr.add_child(_level_label)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(248, 9)
	_xp_bar.min_value = 0
	_xp_bar.max_value = 30
	_xp_bar.value = 0
	_style_bar(_xp_bar, C_XP_HI, C_XP_LO)
	tr.add_child(_xp_bar)

	_quest_label = Label.new()
	if _font != null:
		_quest_label.add_theme_font_override("font", _font)
	_quest_label.add_theme_font_size_override("font_size", 17)
	_quest_label.add_theme_color_override("font_color", Color("#cfe9ff"))
	_quest_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_quest_label.add_theme_constant_override("outline_size", 3)
	_quest_label.add_theme_constant_override("line_spacing", 0)
	_quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_label.custom_minimum_size = Vector2(248, 0)
	_quest_label.text = ""
	tr.add_child(_quest_label)

	# FPS — discreet, bottom-left, out of the way of the stat panel.
	_fps_label = Label.new()
	_fps_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_fps_label.position = Vector2(10, -24)
	if _font != null:
		_fps_label.add_theme_font_override("font", _font)
	_fps_label.add_theme_font_size_override("font_size", 15)
	_fps_label.add_theme_color_override("font_color", Color(C_ACCENT.r, C_ACCENT.g, C_ACCENT.b, 0.5))
	_fps_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_fps_label.add_theme_constant_override("outline_size", 2)
	add_child(_fps_label)

	# Toast: a framed, semi-opaque chip centered near the top — pops in on event.
	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.position = Vector2(-200, 86)
	_toast_panel.custom_minimum_size = Vector2(400, 0)
	var tst := StyleBoxFlat.new()
	tst.bg_color = Color(0.04, 0.06, 0.10, 0.82)
	tst.set_corner_radius_all(6)
	tst.set_border_width_all(1)
	tst.border_color = Color(C_ACCENT.r, C_ACCENT.g, C_ACCENT.b, 0.45)
	tst.set_content_margin_all(8)
	tst.shadow_color = Color(0, 0, 0, 0.5)
	tst.shadow_size  = 8
	_toast_panel.add_theme_stylebox_override("panel", tst)
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.modulate.a = 0.0
	add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _font != null:
		_toast_label.add_theme_font_override("font", _font)
	_toast_label.add_theme_font_size_override("font_size", 21)
	_toast_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast_label.add_theme_constant_override("outline_size", 5)
	_toast_panel.add_child(_toast_label)

	# Boss bar (top-center, hidden until a boss spawns)
	_boss_box = VBoxContainer.new()
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_box.position = Vector2(-220, 14)
	_boss_box.custom_minimum_size = Vector2(440, 0)
	_boss_box.add_theme_constant_override("separation", 2)
	_boss_box.visible = false
	add_child(_boss_box)

	_boss_name = _stat_label("", 20, Color("#ff8a78"))
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_box.add_child(_boss_name)

	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(440, 15)
	_style_bar(_boss_bar, Color("#ff5544"), Color("#7a1410"))
	_boss_box.add_child(_boss_bar)


func _build_low_vignette() -> void:
	# Red radial vignette layered above the world; pulses when HP is critical.
	var grad := Gradient.new()
	grad.set_color(0, Color(0.6, 0.0, 0.0, 0.0))
	grad.add_point(0.55, Color(0.6, 0.0, 0.0, 0.0))
	grad.set_color(1, Color(0.7, 0.0, 0.0, 0.85))
	var gt := GradientTexture2D.new()
	gt.gradient  = grad
	gt.fill      = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to   = Vector2(1.0, 1.0)
	gt.width  = 256
	gt.height = 256
	_low_vig = TextureRect.new()
	_low_vig.texture      = gt
	_low_vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	_low_vig.stretch_mode = TextureRect.STRETCH_SCALE
	_low_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_low_vig.modulate.a   = 0.0
	add_child(_low_vig)


# ── Events ────────────────────────────────────────────────────────────────────

func _connect_events() -> void:
	Events.player_hp_changed.connect(_on_hp_changed)
	Events.mana_changed.connect(_on_mana_changed)   # --- ADDED: progression ---
	Events.oxygen_changed.connect(_on_oxygen_changed)
	Events.hunger_changed.connect(_on_hunger_changed)   # --- ADDED: survival ---
	Events.thirst_changed.connect(_on_thirst_changed)   # --- ADDED: survival ---
	Events.player_depth_changed.connect(_on_depth_changed)
	Events.inventory_changed.connect(_refresh_hotbar)
	Events.selected_slot_changed.connect(func(_i): _refresh_hotbar(); _pop_item_name())
	if not Events.toast.is_connected(_on_toast):
		Events.toast.connect(_on_toast)
	Events.buffs_changed.connect(_on_buffs_changed)
	Events.xp_changed.connect(_on_xp_changed)
	Events.quest_updated.connect(_on_quest_updated)
	Events.boss_spawned.connect(_on_boss_spawned)
	Events.boss_health.connect(_on_boss_health)
	Events.boss_defeated.connect(func(_id): _boss_box.visible = false)
	Events.boss_despawned.connect(func(): _boss_box.visible = false)
	Events.level_up.connect(_on_level_up)


func _on_boss_spawned(boss_name: String, max_hp: int) -> void:
	_boss_box.visible = true
	_boss_box.modulate.a = 0.0
	_boss_name.text   = boss_name
	_boss_bar.max_value = max_hp
	_boss_bar.value     = max_hp
	create_tween().tween_property(_boss_box, "modulate:a", 1.0, 0.4)


func _on_boss_health(current: int, maximum: int) -> void:
	_boss_bar.max_value = maximum
	create_tween().tween_property(_boss_bar, "value", float(current), 0.25)


func _on_xp_changed(current: int, needed: int, level: int) -> void:
	_level_label.text = "Nível %d" % level
	_xp_bar.max_value = needed
	create_tween().tween_property(_xp_bar, "value", float(current), 0.3)


func _on_level_up(_level: int) -> void:
	# A quick gold flash on the level label to celebrate the level-up.
	var t := create_tween()
	t.tween_property(_level_label, "scale", Vector2(1.35, 1.35), 0.12)
	t.tween_property(_level_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_quest_updated(q: Dictionary) -> void:
	if q.get("done", false) and q.get("id", "") == "":
		_quest_label.text = "✓ " + q.get("title", "")
		return
	var progress := ""
	if q.get("target", 0) > 0:
		progress = "  (%d/%d)" % [int(q.get("progress", 0)), int(q.get("target", 0))]
	_quest_label.text = "★ %s%s\n%s" % [q.get("title", ""), progress, q.get("desc", "")]


func _on_buffs_changed(active: Array) -> void:
	for c in _buffs_box.get_children():
		c.queue_free()
	for b in active:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(38, 22)
		# Hover tooltip names the buff + remaining time, so the colored chip is readable.
		var bname: String = BUFF_NAMES.get(String(b.get("id", "")), String(b.get("id", "")))
		p.tooltip_text = "%s — %ds" % [bname, int(ceil(b["time_left"]))]
		var style := StyleBoxFlat.new()
		style.bg_color = b["color"]
		style.set_corner_radius_all(4)
		style.set_border_width_all(1)
		style.border_color = Color(1, 1, 1, 0.35)
		p.add_theme_stylebox_override("panel", style)
		var lbl := Label.new()
		lbl.text = "%ds" % int(ceil(b["time_left"]))
		if _font != null:
			lbl.add_theme_font_override("font", _font)
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", Color.BLACK)
		lbl.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.4))
		lbl.add_theme_constant_override("outline_size", 1)
		lbl.position = Vector2(5, 2)
		# A subtle warning blink when the buff is about to expire.
		if float(b.get("time_left", 99.0)) <= 3.0:
			p.modulate.a = 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.012)
		p.add_child(lbl)
		_buffs_box.add_child(p)


func _on_hp_changed(current: int, maximum: int) -> void:
	_hp_bar.max_value = maximum
	if _hp_shown < 0.0:
		_hp_shown = float(current)
		_hp_bar.value = float(current)
	else:
		create_tween().tween_property(_hp_bar, "value", float(current), 0.22)
		_hp_shown = float(current)
	_hp_label.text = "HP  %d / %d" % [current, maximum]
	# Arm the low-health vignette below 30%.
	_low_active = maximum > 0 and float(current) / float(maximum) <= 0.30 and current > 0


# --- ADDED: progression ---
func _on_mana_changed(current: int, maximum: int) -> void:
	_mana_bar.max_value = maximum
	if _mana_shown < 0.0:
		_mana_shown = float(current)
		_mana_bar.value = float(current)
	else:
		create_tween().tween_property(_mana_bar, "value", float(current), 0.18)
		_mana_shown = float(current)
	_mana_label.text = "MP  %d / %d" % [current, maximum]


## Air bar: only on-screen while underwater / recovering (hidden when full).
func _on_oxygen_changed(current: float, maximum: float) -> void:
	if _oxygen_bar == null:
		return
	_oxygen_bar.max_value = maximum
	_oxygen_bar.value = current
	_oxygen_bar.visible = current < maximum - 0.05


# --- ADDED: survival ─────────────────────────────────────────────────────────
## Hunger meter: smooth fill + percentage readout. The label flashes a warning tint
## when the stomach is nearly empty (so the looming starvation DoT is legible).
func _on_hunger_changed(current: float, maximum: float) -> void:
	if _hunger_bar == null:
		return
	_hunger_bar.max_value = maximum
	create_tween().tween_property(_hunger_bar, "value", current, 0.25)
	var pct: int = 0 if maximum <= 0.0 else int(round(current / maximum * 100.0))
	_hunger_label.text = "Fome  %d%%" % pct
	_hunger_label.add_theme_color_override("font_color",
		Color("#ff7a52") if current <= maximum * 0.20 else Color("#ffd9ad"))


## Thirst meter: mirror of hunger, in the cool water palette.
func _on_thirst_changed(current: float, maximum: float) -> void:
	if _thirst_bar == null:
		return
	_thirst_bar.max_value = maximum
	create_tween().tween_property(_thirst_bar, "value", current, 0.25)
	var pct: int = 0 if maximum <= 0.0 else int(round(current / maximum * 100.0))
	_thirst_label.text = "Sede  %d%%" % pct
	_thirst_label.add_theme_color_override("font_color",
		Color("#ff7a52") if current <= maximum * 0.20 else Color("#b9defb"))


func _on_depth_changed(depth_blocks: int) -> void:
	var zi := _zone_info(depth_blocks)
	var zname: String = zi[0]
	var zcol: Color = zi[1]
	_zone_label.text = zname
	_zone_label.add_theme_color_override("font_color", zcol)
	_depth_label.text = "Prof: %d blocos" % depth_blocks


## Geological depth zone for an absolute block row, aligned to the world's biome
## wall bands (silicon ≥179, flesh ≥317) and the underworld row (≥419), themed to
## Core-9. Returns [name, colour]. The surface/cave split is an absolute band (like
## Terraria's layers), so it is approximate over uneven terrain.
func _zone_info(by: int) -> Array:
	if by >= 419:
		return ["O Abismo Senciente", Color("#ff6a5a")]
	if by >= 317:
		return ["Câmaras de Carne", Color("#e8675f")]
	if by >= 179:
		return ["Jardins de Silício", Color("#79d68a")]
	if by >= 110:
		return ["Cavernas de Ferro", Color("#cfe9ff")]
	return ["Superfície de Ferro", C_ACCENT]


# How long a toast stays fully on-screen: a comfortable base read time plus a
# little extra for longer messages (capped) so a wall of text isn't cut off.
func _toast_duration(text: String) -> float:
	return 3.0 + min(float(text.length()) * 0.03, 2.5)


func _on_toast(text: String, color: Color) -> void:
	# A toast is already showing: don't clobber it.
	if _toast_timer > 0.0:
		# A repeated identical message just refreshes the hold (no duplicate queued).
		if text == _toast_label.text:
			_toast_timer = max(_toast_timer, _toast_duration(text))
			return
		# Otherwise queue it (FIFO) so it gets its own full read time.
		if _toast_queue.size() < _TOAST_QUEUE_MAX:
			_toast_queue.append([text, color])
		else:
			# Queue is full — replace the oldest pending entry so the newest
			# (most relevant) message still gets through without backing up.
			_toast_queue[0] = [text, color]
		return
	_show_toast(text, color)


# Actually display a toast right now (also drives the pop-in animation).
func _show_toast(text: String, color: Color) -> void:
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", color)
	_toast_panel.modulate.a = 1.0
	# A small pop-in (scale from the panel center) so toasts feel alive.
	_toast_panel.pivot_offset = _toast_panel.size * 0.5
	_toast_panel.scale = Vector2(0.85, 0.85)
	create_tween().tween_property(_toast_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_timer = _toast_duration(text)


# ── Per-frame ─────────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	_fps_label.text = "FPS: %d" % Engine.get_frames_per_second()
	if _toast_timer > 0.0:
		_toast_timer -= delta
		# Last 0.6s fades out (kept from before, just over a longer hold).
		if _toast_timer < 0.6:
			_toast_panel.modulate.a = max(_toast_timer, 0.0) / 0.6
		# Current toast finished — advance to the next pending one (if any).
		if _toast_timer <= 0.0 and not _toast_queue.is_empty():
			var next_toast: Array = _toast_queue.pop_front()
			_show_toast(next_toast[0], next_toast[1])

	# Low-health vignette pulse.
	if _low_active:
		_low_t += delta
		var pulse: float = 0.45 + 0.35 * (0.5 - 0.5 * cos(_low_t * 6.0))
		_low_vig.modulate.a = move_toward(_low_vig.modulate.a, pulse, delta * 4.0)
	else:
		_low_vig.modulate.a = move_toward(_low_vig.modulate.a, 0.0, delta * 3.0)


# ── Hotbar rendering ──────────────────────────────────────────────────────────

func _refresh_hotbar() -> void:
	if _inventory == null:
		return
	for i in range(SLOT_COUNT):
		var slot := _inventory.get_slot(i)
		var icon : TextureRect = _slot_icons[i]
		var cnt  : Label       = _slot_counts[i]
		if slot["id"] == "":
			icon.texture = null
			cnt.text     = ""
		else:
			icon.texture = Items.get_icon(slot["id"])
			cnt.text     = str(slot["count"]) if slot["count"] > 1 else ""
		_style_slot(_slot_panels[i], i == _inventory.selected, slot["id"])
	_refresh_item_name()


## Shows the currently-selected item's name above the hotbar, tinted by its rarity.
func _refresh_item_name() -> void:
	if _item_name == null or _inventory == null:
		return
	var id: String = _inventory.get_slot(_inventory.selected)["id"]
	if id == "":
		_item_name.text = ""
		return
	_item_name.text = Items.item_name(id)
	_item_name.add_theme_color_override("font_color", Items.rarity_color(id))


## A quick scale pop when the selection changes, so the readout feels responsive.
func _pop_item_name() -> void:
	if _item_name == null or _item_name.text == "":
		return
	_item_name.scale = Vector2(1.18, 1.18)
	create_tween().tween_property(_item_name, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _style_slot(panel: Panel, selected: bool, item_id: String) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.11, 0.82)
	style.set_corner_radius_all(5)
	if selected:
		# Bright cyan Core-9 frame + lit fill so the active slot pops at a glance.
		style.bg_color = Color(0.08, 0.18, 0.24, 0.92)
		style.set_border_width_all(2)
		style.border_color = C_ACCENT
		style.shadow_color = Color(C_ACCENT.r, C_ACCENT.g, C_ACCENT.b, 0.5)
		style.shadow_size  = 7
	else:
		style.set_border_width_all(1)
		# Tint the border faintly by item rarity so the bar reads as a loadout.
		if item_id != "":
			style.border_color = Items.rarity_color(item_id).lerp(Color(1, 1, 1, 0.25), 0.35)
			style.border_color.a = 0.5
		else:
			style.border_color = Color(C_ACCENT.r, C_ACCENT.g, C_ACCENT.b, 0.18)
	panel.add_theme_stylebox_override("panel", style)

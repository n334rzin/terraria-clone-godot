## HUD.gd
## In-game heads-up display: HP bar, item hotbar (real icons + counts),
## depth indicator, FPS, and transient toast messages.
## Driven by the Inventory + Events bus.

class_name HUD
extends CanvasLayer

const SLOT_COUNT := Inventory.HOTBAR_SIZE
const SLOT_SIZE  := 44
const BAR_WIDTH  := 200

var _inventory : Inventory

var _hp_bar      : ProgressBar
var _hp_label    : Label
var _mana_bar    : ProgressBar   # --- ADDED: progression ---
var _mana_label  : Label
var _depth_label : Label
var _fps_label   : Label
var _toast_label : Label
var _toast_timer : float = 0.0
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


func _ready() -> void:
	layer = 10
	_build_hp_bar()
	_build_hotbar()
	_build_labels()
	_connect_events()
	_refresh_hotbar()


func set_inventory(inv: Inventory) -> void:
	_inventory = inv
	if is_inside_tree():
		_refresh_hotbar()


# ── Build ──────────────────────────────────────────────────────────────────────

func _build_hp_bar() -> void:
	var container := VBoxContainer.new()
	container.position = Vector2(12, 12)
	add_child(container)

	_hp_label = Label.new()
	_hp_label.text = "HP  100 / 100"
	_hp_label.add_theme_color_override("font_color", Color.WHITE)
	container.add_child(_hp_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(BAR_WIDTH, 16)
	_hp_bar.min_value = 0.0
	_hp_bar.max_value = 100.0
	_hp_bar.value     = 100.0
	_hp_bar.show_percentage = false
	container.add_child(_hp_bar)

	# --- ADDED: progression --- small mana bar just under the HP bar.
	_mana_label = Label.new()
	_mana_label.text = "MP  20 / 20"
	_mana_label.add_theme_font_size_override("font_size", 11)
	_mana_label.add_theme_color_override("font_color", Color("#88bbff"))
	container.add_child(_mana_label)

	_mana_bar = ProgressBar.new()
	_mana_bar.custom_minimum_size = Vector2(BAR_WIDTH, 10)
	_mana_bar.min_value = 0.0
	_mana_bar.max_value = float(Player.MAX_MANA_START)
	_mana_bar.value     = float(Player.MAX_MANA_START)
	_mana_bar.show_percentage = false
	var mana_style := StyleBoxFlat.new()
	mana_style.bg_color = Color("#3a6fd8")
	mana_style.set_corner_radius_all(2)
	_mana_bar.add_theme_stylebox_override("fill", mana_style)
	container.add_child(_mana_bar)

	_buffs_box = HBoxContainer.new()
	_buffs_box.add_theme_constant_override("separation", 4)
	container.add_child(_buffs_box)


func _build_hotbar() -> void:
	_hotbar = HBoxContainer.new()
	_hotbar.add_theme_constant_override("separation", 3)
	_hotbar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	# Center horizontally, sit near the bottom
	_hotbar.position = Vector2(-(SLOT_COUNT * (SLOT_SIZE + 3)) * 0.5, -SLOT_SIZE - 12)
	add_child(_hotbar)

	for i in range(SLOT_COUNT):
		var panel := Panel.new()
		panel.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)

		var icon := TextureRect.new()
		icon.position           = Vector2(5, 5)
		icon.size               = Vector2(SLOT_SIZE - 10, SLOT_SIZE - 10)
		icon.expand_mode        = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode       = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter     = CanvasItem.TEXTURE_FILTER_NEAREST
		panel.add_child(icon)

		var slot_num := Label.new()
		slot_num.text = str((i + 1) % 10)
		slot_num.position = Vector2(3, 0)
		slot_num.add_theme_font_size_override("font_size", 9)
		slot_num.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
		panel.add_child(slot_num)

		var cnt := Label.new()
		cnt.position           = Vector2(0, SLOT_SIZE - 16)
		cnt.size               = Vector2(SLOT_SIZE - 4, 14)
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cnt.add_theme_font_size_override("font_size", 11)
		cnt.add_theme_color_override("font_color", Color.WHITE)
		cnt.add_theme_color_override("font_outline_color", Color.BLACK)
		cnt.add_theme_constant_override("outline_size", 3)
		panel.add_child(cnt)

		_hotbar.add_child(panel)
		_slot_panels.append(panel)
		_slot_icons.append(icon)
		_slot_counts.append(cnt)


func _build_labels() -> void:
	# Top-right column: depth, level/XP, quest tracker
	var tr := VBoxContainer.new()
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.position = Vector2(-258, 12)
	tr.custom_minimum_size = Vector2(246, 0)
	add_child(tr)

	_depth_label = Label.new()
	_depth_label.add_theme_color_override("font_color", Color.WHITE)
	_depth_label.text = "Prof: 0 blocos"
	tr.add_child(_depth_label)

	_level_label = Label.new()
	_level_label.add_theme_color_override("font_color", Color("#ffe566"))
	_level_label.text = "Nível 1"
	tr.add_child(_level_label)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(246, 10)
	_xp_bar.show_percentage = false
	_xp_bar.min_value = 0
	_xp_bar.max_value = 30
	_xp_bar.value = 0
	tr.add_child(_xp_bar)

	_quest_label = Label.new()
	_quest_label.add_theme_font_size_override("font_size", 12)
	_quest_label.add_theme_color_override("font_color", Color("#cfe9ff"))
	_quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_label.custom_minimum_size = Vector2(246, 0)
	_quest_label.text = ""
	tr.add_child(_quest_label)

	_fps_label = Label.new()
	_fps_label.position = Vector2(12, 64)
	_fps_label.add_theme_color_override("font_color", Color(1, 1, 0))
	add_child(_fps_label)

	_toast_label = Label.new()
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.position = Vector2(-150, 90)
	_toast_label.size = Vector2(300, 24)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 14)
	_toast_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast_label.add_theme_constant_override("outline_size", 4)
	_toast_label.modulate.a = 0.0
	add_child(_toast_label)

	# Boss bar (top-center, hidden until a boss spawns)
	_boss_box = VBoxContainer.new()
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_box.position = Vector2(-220, 14)
	_boss_box.custom_minimum_size = Vector2(440, 0)
	_boss_box.visible = false
	add_child(_boss_box)

	_boss_name = Label.new()
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.add_theme_font_size_override("font_size", 14)
	_boss_name.add_theme_color_override("font_color", Color("#ff7766"))
	_boss_box.add_child(_boss_name)

	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(440, 14)
	_boss_bar.show_percentage = false
	_boss_box.add_child(_boss_bar)


# ── Events ────────────────────────────────────────────────────────────────────

func _connect_events() -> void:
	Events.player_hp_changed.connect(_on_hp_changed)
	Events.mana_changed.connect(_on_mana_changed)   # --- ADDED: progression ---
	Events.player_depth_changed.connect(_on_depth_changed)
	Events.inventory_changed.connect(_refresh_hotbar)
	Events.selected_slot_changed.connect(func(_i): _refresh_hotbar())
	if not Events.toast.is_connected(_on_toast):
		Events.toast.connect(_on_toast)
	Events.buffs_changed.connect(_on_buffs_changed)
	Events.xp_changed.connect(_on_xp_changed)
	Events.quest_updated.connect(_on_quest_updated)
	Events.boss_spawned.connect(_on_boss_spawned)
	Events.boss_health.connect(_on_boss_health)
	Events.boss_defeated.connect(func(_id): _boss_box.visible = false)


func _on_boss_spawned(boss_name: String, max_hp: int) -> void:
	_boss_box.visible = true
	_boss_name.text   = boss_name
	_boss_bar.max_value = max_hp
	_boss_bar.value     = max_hp


func _on_boss_health(current: int, maximum: int) -> void:
	_boss_bar.max_value = maximum
	_boss_bar.value     = current


func _on_xp_changed(current: int, needed: int, level: int) -> void:
	_level_label.text = "Nível %d" % level
	_xp_bar.max_value = needed
	_xp_bar.value     = current


func _on_quest_updated(q: Dictionary) -> void:
	if q.get("done", false) and q.get("id", "") == "":
		_quest_label.text = "✓ " + q.get("title", "")
		return
	var progress := ""
	if q.get("target", 0) > 0:
		progress = "  (%d/%d)" % [q["progress"], q["target"]]
	_quest_label.text = "★ %s%s\n%s" % [q.get("title", ""), progress, q.get("desc", "")]


func _on_buffs_changed(active: Array) -> void:
	for c in _buffs_box.get_children():
		c.queue_free()
	for b in active:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(34, 22)
		var style := StyleBoxFlat.new()
		style.bg_color = b["color"]
		style.set_corner_radius_all(3)
		p.add_theme_stylebox_override("panel", style)
		var lbl := Label.new()
		lbl.text = "%ds" % int(ceil(b["time_left"]))
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", Color.BLACK)
		lbl.position = Vector2(4, 2)
		p.add_child(lbl)
		_buffs_box.add_child(p)


func _on_hp_changed(current: int, maximum: int) -> void:
	_hp_bar.max_value = maximum
	_hp_bar.value     = current
	_hp_label.text    = "HP  %d / %d" % [current, maximum]


# --- ADDED: progression ---
func _on_mana_changed(current: int, maximum: int) -> void:
	_mana_bar.max_value = maximum
	_mana_bar.value     = current
	_mana_label.text    = "MP  %d / %d" % [current, maximum]


func _on_depth_changed(depth_blocks: int) -> void:
	_depth_label.text = "Prof: %d blocos" % depth_blocks


func _on_toast(text: String, color: Color) -> void:
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", color)
	_toast_label.modulate.a = 1.0
	_toast_timer = 2.0


# ── Per-frame ─────────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	_fps_label.text = "FPS: %d" % Engine.get_frames_per_second()
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer < 0.6:
			_toast_label.modulate.a = _toast_timer / 0.6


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
		_style_slot(_slot_panels[i], i == _inventory.selected)


func _style_slot(panel: Panel, selected: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.12, 0.14, 0.80)
	style.set_corner_radius_all(3)
	if selected:
		style.bg_color = Color(0.30, 0.26, 0.10, 0.90)
		style.set_border_width_all(2)
		style.border_color = Color("#ffe566")
	else:
		style.set_border_width_all(1)
		style.border_color = Color(1, 1, 1, 0.18)
	panel.add_theme_stylebox_override("panel", style)

## Event-driven, screen-space cockpit. Each panel has its own draw list so that
## changing one counter never rebuilds the hotbar or all the other controls.
class_name HUD
extends CanvasLayer

const Ink := preload("res://scripts/HudInk.gd")
const SLOT_COUNT := Inventory.HOTBAR_SIZE
const SLOT_SIZE := 50
const SLOT_GAP := 4
const BELT_WIDTH := SLOT_COUNT * (SLOT_SIZE + SLOT_GAP) - SLOT_GAP + 16
const UNIT := 310
const EDGE := 18
const NOTICE_MAX := 538
const MAX_PENDING := 6

const BUFF_NAMES := {
	"regen": "Regeneração", "alchemy_regen": "Regeneração (alquimia)",
	"burn": "Queimadura", "slow": "Lentidão", "alchemy_swift": "Agilidade",
	"alchemy_shield": "Escudo alquímico", "mine_haste": "Mineração acelerada",
	"archery": "Arquearia", "magic_power": "Poder mágico", "ironskin": "Pele de ferro",
	"lifeforce": "Força vital", "cozy_fire": "Fogueira aconchegante",
}
const BUFF_ICONS := {
	"regen": "cross", "alchemy_regen": "cross", "burn": "flame", "slow": "slow",
	"alchemy_swift": "fast", "alchemy_shield": "shield", "mine_haste": "pick",
	"archery": "arrow", "magic_power": "spark", "ironskin": "shield",
	"lifeforce": "heart", "cozy_fire": "flame",
}

var _ink := Ink.new()
var _inventory: Inventory
var _vitals: Control
var _track: Control
var _belt: Control
var _boss: Control
var _notice: Control
var _fps: Control
var _buffs_box: Control
var _scene: Control
var _portrait: Texture2D
var _low_vig: TextureRect
var _hp := Vector2i(Player.MAX_HP, Player.MAX_HP)
var _mana := Vector2i(Player.MAX_MANA_START, Player.MAX_MANA_START)
var _oxygen := 1.0
var _hunger := 1.0
var _thirst := 1.0
var _level := 1
var _xp := Vector2i(0, 30)
var _xp_display := 0.0
var _mana_display := 1.0
var _health_tail := 1.0
var _hurt_flash := 0.0
var _level_flash := 0.0
var _dash_timer := 0.0
var _selection_pop := 0.0
var _critical_time := 0.0
var _depth := 0
var _minute := -1
var _quest := {}
var _quest_flash := 0.0
var _boss_hp := Vector2i(1, 1)
var _boss_tail := 1.0
var _boss_name := ""
var _boss_timer := 0.0
var _toast_queue: Array = []
var _toast_text := ""
var _toast_color := Color.WHITE
var _toast_timer := 0.0
var _toast_age := 0.0
var _fps_seconds := 0.0
var _buff_values: Array = []
var _buff_hover := -1


func _ready() -> void:
	layer = 10
	_scene = Control.new()
	_scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_scene)
	_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_low_vignette()
	_vitals = _canvas("Vitals", _draw_vitals)
	_track = _canvas("Navigator", _draw_track)
	_belt = _canvas("QuickAccess", _draw_belt)
	_buffs_box = _canvas("Modifiers", _draw_buffs)
	_boss = _canvas("Boss", _draw_boss)
	_boss.visible = false
	_notice = _canvas("Notice", _draw_notice)
	_notice.visible = false
	_fps = _canvas("Performance", _draw_fps)
	_fps.visible = false
	_scene.resized.connect(_layout)
	_layout()
	_connect_events()
	_refresh_portrait()
	# World spawns the player BEFORE the HUD and finishes applying a saved
	# inventory later in the same tick. Sample both vitals after that transaction.
	call_deferred("_sync_player")


func _canvas(title: String, painter: Callable) -> Control:
	var node := Control.new()
	node.name = title
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(node)
	node.draw.connect(painter)
	return node


func _layout() -> void:
	var s := _scene.size.floor()
	_vitals.position = Vector2(EDGE, EDGE)
	_vitals.size = Vector2(UNIT, 158)
	_track.position = Vector2(s.x - EDGE - UNIT, EDGE)
	_track.size = Vector2(UNIT, 170)
	_belt.position = Vector2(floorf((s.x - BELT_WIDTH) * 0.5), s.y - EDGE - 66)
	_belt.size = Vector2(BELT_WIDTH, 66)
	_buffs_box.size = Vector2(UNIT, 120)
	_layout_buffs()
	_boss.position = Vector2(floorf(s.x * 0.5) - 229, EDGE)
	_boss.size = Vector2(458, 56)
	_notice.position.x = floorf((s.x - _notice.size.x) * 0.5)
	_fps.position = Vector2(EDGE, s.y - EDGE - 20)
	_fps.size = Vector2(112, 20)


func _layout_buffs() -> void:
	_buffs_box.position = Vector2(EDGE, EDGE + (166 if _oxygen < 0.995 else 138))


func set_inventory(inv: Inventory) -> void:
	_inventory = inv
	if is_node_ready():
		_refresh_hotbar()


func _sync_player() -> void:
	var world := get_parent()
	if world == null or not world.has_method("get_player"):
		return
	var player: Player = world.get_player()
	if not is_instance_valid(player):
		return
	_on_hp_changed(player.hp, player.effective_max_hp())
	_on_mana_changed(player.mana, player.effective_max_mana())
	_on_oxygen_changed(player.oxygen, Player.MAX_OXYGEN)
	_hurt_flash = 0.0
	_health_tail = _ratio(_hp)
	_mana_display = _ratio(_mana)


func _connect_events() -> void:
	Appearance.changed.connect(_refresh_portrait)
	Events.player_hp_changed.connect(_on_hp_changed)
	Events.mana_changed.connect(_on_mana_changed)
	Events.oxygen_changed.connect(_on_oxygen_changed)
	Events.hunger_changed.connect(_on_hunger_changed)
	Events.thirst_changed.connect(_on_thirst_changed)
	Events.player_depth_changed.connect(_on_depth_changed)
	Events.inventory_changed.connect(_refresh_hotbar)
	Events.selected_slot_changed.connect(_on_select)
	Events.player_dashed.connect(func(_pos): _dash_timer = Player.DASH_CD)
	Events.buffs_changed.connect(_on_buffs_changed)
	Events.xp_changed.connect(_on_xp_changed)
	Events.quest_updated.connect(_on_quest_updated)
	Events.boss_spawned.connect(_on_boss_spawned)
	Events.boss_health.connect(_on_boss_health)
	Events.boss_defeated.connect(func(_id): _boss.hide())
	Events.boss_despawned.connect(_boss.hide)
	Events.level_up.connect(_on_level_up)
	Events.toast.connect(_on_toast)


func _refresh_portrait() -> void:
	_portrait = HeroRonin.texture(Appearance.sel)
	_vitals.queue_redraw()


func _build_low_vignette() -> void:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(Ink.CORAL, 0), Color(Ink.CORAL, 0), Color("#b12c36")])
	grad.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1, 1)
	tex.width = 192
	tex.height = 192
	_low_vig = TextureRect.new()
	_low_vig.texture = tex
	_low_vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_low_vig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_low_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_low_vig.modulate.a = 0
	_scene.add_child(_low_vig)
	_low_vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ratio(pair: Vector2i) -> float:
	return clampf(float(pair.x) / maxi(1, pair.y), 0.0, 1.0)


func _on_hp_changed(current: int, maximum: int) -> void:
	if current < _hp.x:
		_hurt_flash = 0.24
	_hp = Vector2i(current, maximum)
	_health_tail = maxf(_health_tail, _ratio(_hp))
	_vitals.queue_redraw()


func _on_mana_changed(current: int, maximum: int) -> void:
	_mana = Vector2i(current, maximum)
	_vitals.queue_redraw()


func _on_xp_changed(current: int, needed: int, level: int) -> void:
	_xp = Vector2i(current, needed)
	_level = level
	_vitals.queue_redraw()


func _on_level_up(level: int) -> void:
	_level = level
	_level_flash = 0.65
	_xp_display = 0.0


func _on_oxygen_changed(current: float, maximum: float) -> void:
	_oxygen = clampf(current / maxf(maximum, 0.01), 0.0, 1.0)
	_layout_buffs()
	_vitals.queue_redraw()


func _on_hunger_changed(current: float, maximum: float) -> void:
	_hunger = clampf(current / maxf(maximum, 0.01), 0.0, 1.0)
	_vitals.queue_redraw()


func _on_thirst_changed(current: float, maximum: float) -> void:
	_thirst = clampf(current / maxf(maximum, 0.01), 0.0, 1.0)
	_vitals.queue_redraw()


func _draw_vitals() -> void:
	var c := _vitals
	var flash := _hurt_flash / 0.24
	var xp_tint := Ink.AMBER.lerp(Ink.IVORY, _level_flash / 0.65)
	var air := _oxygen < 0.995
	Ink.panel(c, Rect2(0, 0, UNIT, 158 if air else 130), Ink.TURQUOISE.lerp(Ink.CORAL, flash))
	# A cropped bust from the player's actual customisation. The frame is 3×
	# native scale; no filtering or fractional sampling of the sprite.
	Ink.plate(c, Rect2(12, 11, 62, 58), Ink.RIM)
	Ink.plate(c, Rect2(14, 13, 58, 54), Color("#214452").lerp(Ink.CORAL, flash))
	for j in range(4):
		Ink.rect(c, 16, 18 + j * 12, 54, 1, Color(Ink.TURQUOISE, 0.16))
	if _portrait:
		c.draw_texture_rect_region(_portrait, Rect2(16, 13, 54, 54), Rect2(floorf(_portrait.get_width() * 0.5) - 9, 0, 18, 18))
	Ink.rect(c, 20, 67, 46, 2, Ink.TURQUOISE)
	Ink.label(c, "NV. %d" % _level, Rect2(8, 70, 70, 20), 20, xp_tint, HORIZONTAL_ALIGNMENT_CENTER)
	_ink.icon(c, "heart", 82, 11, Ink.CORAL.lerp(Ink.IVORY, flash))
	Ink.meter(c, Rect2(111, 16, 112, 13), _ratio(_hp), Ink.CORAL, 8, _health_tail)
	Ink.label(c, "%d/%d" % [_hp.x, _hp.y], Rect2(226, 11, 70, 22), 20, Ink.IVORY, HORIZONTAL_ALIGNMENT_RIGHT)
	_ink.icon(c, "bolt", 82, 39, Ink.TURQUOISE)
	Ink.meter(c, Rect2(111, 45, 112, 10), _mana_display, Ink.TURQUOISE, 4)
	Ink.label(c, "%d/%d" % [_mana.x, _mana.y], Rect2(226, 39, 70, 22), 20, Ink.IVORY, HORIZONTAL_ALIGNMENT_RIGHT)
	Ink.label(c, "XP", Rect2(83, 68, 26, 21), 20, xp_tint)
	Ink.meter(c, Rect2(111, 76, 112, 6), _xp_display, xp_tint)
	Ink.label(c, "%d/%d" % [_xp.x, _xp.y], Rect2(226, 68, 70, 21), 19, Ink.SOFT, HORIZONTAL_ALIGNMENT_RIGHT)
	Ink.rect(c, 13, 93, UNIT - 26, 1, Ink.LINE)
	_draw_need(c, 14, "food", "Fome", _hunger, Ink.AMBER)
	Ink.rect(c, 154, 101, 1, 19, Ink.LINE)
	_draw_need(c, 166, "drop", "Sede", _thirst, Ink.SKY)
	if air:
		var air_color := Ink.SKY if _oxygen > 0.24 else Ink.CORAL
		_ink.icon(c, "air", 14, 125, air_color)
		Ink.label(c, "Ar", Rect2(44, 125, 28, 22), 20, Ink.IVORY)
		Ink.meter(c, Rect2(72, 132, 165, 8), _oxygen, air_color, 5)
		Ink.label(c, "%d%%" % roundi(_oxygen * 100), Rect2(240, 125, 56, 22), 20, air_color, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_need(c: Control, x: int, glyph: String, title: String, fill: float, tint: Color) -> void:
	var col := tint if fill > 0.20 else Ink.CORAL
	_ink.icon(c, glyph, x, 98, col)
	Ink.label(c, title, Rect2(x + 27, 97, 55, 18), 19, Ink.SOFT)
	Ink.label(c, "%d%%" % roundi(fill * 100), Rect2(x + 79, 97, 49, 18), 19, col, HORIZONTAL_ALIGNMENT_RIGHT)
	Ink.meter(c, Rect2(x + 27, 116, 101, 4), fill, col)


# Buffs can re-emit every frame. Cache what is actually visible (id and
# rounded seconds) rather than constructing/deleting Control trees on each tick.
func _on_buffs_changed(active: Array) -> void:
	var dirty := _buff_values.size() != active.size()
	if not dirty:
		for i in range(active.size()):
			if active[i].id != _buff_values[i].id or ceili(active[i].time_left) != ceili(_buff_values[i].time_left):
				dirty = true
				break
	if dirty:
		_buff_values = active.duplicate(true)
		_buff_hover = -1
		_buffs_box.queue_redraw()


func _buff_pos(index: int) -> Vector2:
	return Vector2((index % 5) * 63, floorf(index / 5.0) * 30)


func _draw_buffs() -> void:
	var c := _buffs_box
	for i in range(_buff_values.size()):
		var b: Dictionary = _buff_values[i]
		var p := _buff_pos(i)
		var tint: Color = b.color
		var seconds := ceili(b.time_left)
		var chip := Rect2(p, Vector2(58, 25))
		Ink.plate(c, chip, tint if i == _buff_hover else Ink.RIM)
		Ink.plate(c, chip.grow(-1), Ink.INK)
		_ink.icon(c, BUFF_ICONS.get(b.id, "spark"), int(p.x) + 7, int(p.y) + 6, tint, 1)
		Ink.label(c, "%ds" % seconds, Rect2(p.x + 17, p.y, 35, 24), 19, Ink.IVORY, HORIZONTAL_ALIGNMENT_RIGHT)
		var ratio := clampf(seconds / maxf(b.duration, 1.0), 0, 1)
		Ink.rect(c, p.x + 5, p.y + 23, maxf(2, roundf(48 * ratio)), 2, tint)
	if _buff_hover >= 0 and _buff_hover < _buff_values.size():
		var effect: Dictionary = _buff_values[_buff_hover]
		var y := ceili(_buff_values.size() / 5.0) * 30
		var caption: String = BUFF_NAMES.get(effect.id, effect.id)
		var w := ceilf(UITheme.body_font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x) + 24
		Ink.plate(c, Rect2(0, y, w, 30), Ink.INK)
		Ink.label(c, caption, Rect2(12, y, w - 20, 30), 20, Ink.IVORY)


func _hover_buffs() -> void:
	if _buff_values.is_empty():
		return
	var point := _buffs_box.get_local_mouse_position()
	var idx := -1
	for i in range(_buff_values.size()):
		if Rect2(_buff_pos(i), Vector2(58, 25)).has_point(point):
			idx = i
			break
	if idx != _buff_hover:
		_buff_hover = idx
		_buffs_box.queue_redraw()

func _on_depth_changed(depth_blocks: int) -> void:
	if _depth != depth_blocks:
		_depth = depth_blocks
		_track.queue_redraw()


func _zone_info(by: int) -> Array:
	if by >= 419:
		return ["O Abismo Senciente", Ink.CORAL]
	if by >= 317:
		return ["Câmaras de Carne", Color("#ff9d99")]
	if by >= 179:
		return ["Jardins de Silício", Color("#9ce2a1")]
	if by >= 110:
		return ["Cavernas de Ferro", Color("#b8d1ff")]
	return ["Superfície de Ferro", Ink.TURQUOISE]


func _on_quest_updated(q: Dictionary) -> void:
	if q == _quest:
		return
	if q.get("id") != _quest.get("id") or q.get("desc") != _quest.get("desc"):
		_quest_flash = 0.5
	_quest = q.duplicate()
	_track.queue_redraw()


## The Guide can wander or spawn on either side of the landing site. Use the
## actual nearest Guide rather than assuming the first hut is on the right.
func _guide_offset() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return Vector2.INF
	var best := Vector2.INF
	for npc in get_tree().get_nodes_in_group("npcs"):
		if not npc is NPC or npc.npc_type != "guide":
			continue
		var to_npc: Vector2 = npc.global_position - player.global_position
		if to_npc.length_squared() < best.length_squared():
			best = to_npc
	return best


func _draw_guide_hint(desc: String) -> void:
	var c := _track
	var offset := _guide_offset()
	var near := offset.length() < NPCUI.TALK_RANGE
	var key := Rect2(16, 100, 23, 21)
	Ink.plate(c, key, Ink.TURQUOISE if near else Ink.RIM)
	Ink.label(c, "F", key, 20, Ink.INK if near else Ink.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.label(c, desc, Rect2(46, 100, 148, 21), 20)
	if not near and offset.is_finite():
		var dist := ceili(offset.length() / Blocks.BLOCK_SIZE)
		Ink.label(c, "%d blocos" % dist, Rect2(194, 100, 78, 21), 18, Ink.AMBER, HORIZONTAL_ALIGNMENT_RIGHT)
		var tip := Vector2(289, 110)
		var dir := offset.normalized()
		var side := dir.orthogonal() * 5
		c.draw_colored_polygon(PackedVector2Array([
			(tip + dir * 6).round(), (tip - dir * 6 + side).round(),
			(tip - dir * 3).round(), (tip - dir * 6 - side).round()
		]), Ink.AMBER)


func _draw_track() -> void:
	var c := _track
	var zone := _zone_info(_depth)
	var tint: Color = zone[1]
	var desc: String = _quest.get("desc", "")
	var q_height := ceilf(UITheme.body_font.get_multiline_string_size(desc, HORIZONTAL_ALIGNMENT_LEFT, UNIT - 32, 20).y)
	Ink.panel(c, Rect2(0, 0, UNIT, 69 if _quest.is_empty() else 111 + q_height), tint)
	Ink.label(c, zone[0], Rect2(16, 10, UNIT - 24, 26), 25, tint)
	var mins := maxi(_minute, 0)
	var daytime := mins >= 266 and mins < 1174
	_ink.icon(c, "sun" if daytime else "moon", 15, 37, Ink.AMBER if daytime else Ink.SKY)
	Ink.label(c, "%02d:%02d" % [floori(mins / 60.0), mins % 60], Rect2(44, 37, 56, 23), 20)
	Ink.rect(c, 103, 40, 1, 17, Ink.LINE)
	# Use the same conversion as story quests and bounties.
	var meters := Progression.depth_meters(_depth)
	Ink.label(c, "Prof. %d m" % meters, Rect2(117, 37, 104, 23), 20, Ink.SOFT)
	Ink.label(c, "Y %d" % _depth, Rect2(226, 37, 68, 23), 20, Ink.SOFT, HORIZONTAL_ALIGNMENT_RIGHT)
	if _quest.is_empty():
		return
	var gold := Ink.AMBER.lerp(Ink.IVORY, _quest_flash * 2)
	Ink.rect(c, 16, 67, UNIT - 32, 1, Ink.LINE)
	_ink.icon(c, "marker", 15, 77, gold)
	var title: String = _quest.get("title", "")
	var target := int(_quest.get("target", 0))
	var current := int(_quest.get("progress", 0))
	var count := "%d/%d" % [current, target] if target > 1 else ""
	var count_w := ceilf(UITheme.body_font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x)
	var available := UNIT - 60 - count_w
	var point_size := 22
	while point_size > 16 and UITheme.body_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size).x > available:
		point_size -= 1
	Ink.label(c, title, Rect2(44, 75, available, 25), point_size, gold)
	Ink.label(c, count, Rect2(UNIT - 18 - count_w, 75, count_w + 2, 25), 19, Ink.IVORY, HORIZONTAL_ALIGNMENT_RIGHT)
	if _quest.get("id", "") == "chamado_de_sam":
		_draw_guide_hint(desc)
		return
	c.draw_multiline_string(UITheme.body_font, Vector2(16, 100 + UITheme.body_font.get_ascent(20)), desc,
			HORIZONTAL_ALIGNMENT_LEFT, UNIT - 32, 20, -1, Ink.IVORY)


func _refresh_hotbar() -> void:
	_belt.queue_redraw()


func _on_select(_index: int) -> void:
	_selection_pop = 0.18
	_refresh_hotbar()


func _draw_belt() -> void:
	if _inventory == null:
		return
	var c := _belt
	Ink.panel(c, Rect2(0, 0, BELT_WIDTH, 66))
	var lift := roundi(4 * _selection_pop / 0.18)
	for i in range(SLOT_COUNT):
		var selected := i == _inventory.selected
		var x := 8 + i * (SLOT_SIZE + SLOT_GAP)
		var y := 8 - (4 + lift if selected else 0)
		var slot := _inventory.get_slot(i)
		var id: String = slot["id"]
		var rarity: Color = Items.rarity_color(id) if id != "" else Ink.SOFT
		var r := Rect2(x, y, SLOT_SIZE, SLOT_SIZE)
		var edge := Ink.AMBER if selected else Ink.LINE
		var fill := Color("#163042") if id != "" else Color("#0a1b2a")
		Ink.plate(c, r, edge)
		Ink.plate(c, r.grow(-2 if selected else -1), Color("#443533") if selected else fill)
		if selected:
			Ink.rect(c, x + 8, y, SLOT_SIZE - 16, 2, Ink.IVORY)
			Ink.rect(c, x + 12, 58, SLOT_SIZE - 24, 3, Ink.AMBER)
		if id != "":
			var icon: Texture2D = Items.get_icon(id)
			if icon:
				var dest := Rect2(x + 10, y + 9, 32, 32)
				c.draw_texture_rect(icon, Rect2(dest.position + Vector2(0, 2), dest.size), false, Ink.SHADOW)
				c.draw_texture_rect(icon, dest, false)
			if int(slot["count"]) > 1:
				Ink.label(c, str(slot["count"]), Rect2(x + 2, y + 29, 43, 19), 19, Ink.IVORY, HORIZONTAL_ALIGNMENT_RIGHT, 4)
			if Items.get_rarity(id) != Items.RARITY_WHITE:
				Ink.rect(c, x + 5, y + SLOT_SIZE - 7, 7, 3, rarity)
		Ink.label(c, str((i + 1) % 10), Rect2(x + 5, y + 1, 16, 17), 17,
				Ink.AMBER if selected else Ink.SOFT, HORIZONTAL_ALIGNMENT_LEFT, 3)
	var item := _inventory.selected_item()
	if not item.is_empty():
		var text := Items.item_name(item)
		var col: Color = Items.rarity_color(item).lerp(Ink.IVORY, 0.3)
		var w := ceilf(UITheme.body_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x) + 34
		var chip := Rect2(floorf((BELT_WIDTH - w) * 0.5), -34 - lift, w, 28)
		Ink.plate(c, chip, Color(Ink.INK, 0.93))
		Ink.label(c, text, chip, 21, col, HORIZONTAL_ALIGNMENT_CENTER)
	# The peripheral shortcuts stay out of the aiming area. The left-hand
	# charge indicator sweeps back to full as the dash becomes available.
	var charge := 1.0 - _dash_timer / Player.DASH_CD
	Ink.plate(c, Rect2(-76, 9, 68, 52), Color(Ink.INK, 0.92))
	_ink.icon(c, "fast", -71, 17, Ink.TURQUOISE if charge >= 1.0 else Ink.SOFT, 1)
	Ink.label(c, "Shift", Rect2(-57, 11, 45, 24), 19, Ink.TURQUOISE if charge >= 1.0 else Ink.SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.meter(c, Rect2(-66, 47, 48, 5), charge, Ink.TURQUOISE, 3)
	var x_key := BELT_WIDTH + 8
	Ink.plate(c, Rect2(x_key, 9, 63, 52), Color(Ink.INK, 0.92))
	_ink.icon(c, "pocket", x_key + 8, 12, Ink.SOFT)
	_ink.icon(c, "map", x_key + 8, 36, Ink.SOFT)
	Ink.label(c, "E", Rect2(x_key + 40, 12, 16, 22), 20, Ink.IVORY)
	Ink.label(c, "M", Rect2(x_key + 40, 36, 16, 22), 20, Ink.IVORY)


func _on_boss_spawned(boss_name: String, max_hp: int) -> void:
	_boss_name = boss_name
	_boss_hp = Vector2i(max_hp, max_hp)
	_boss_tail = 1.0
	_boss_timer = 0.3
	_boss.modulate.a = 0.0
	_boss.show()
	_boss.queue_redraw()


func _on_boss_health(current: int, maximum: int) -> void:
	_boss_hp = Vector2i(current, maximum)
	_boss.queue_redraw()


func _draw_boss() -> void:
	var c := _boss
	Ink.panel(c, Rect2(0, 0, c.size.x, 56), Ink.CORAL)
	_ink.icon(c, "boss", 15, 9, Ink.CORAL)
	Ink.label(c, _boss_name, Rect2(45, 7, 278, 26), 23)
	Ink.label(c, "%d/%d" % [_boss_hp.x, _boss_hp.y], Rect2(319, 7, 123, 26), 20, Ink.CORAL, HORIZONTAL_ALIGNMENT_RIGHT)
	Ink.meter(c, Rect2(16, 36, c.size.x - 32, 10), _ratio(_boss_hp), Ink.CORAL, 4, _boss_tail)


func _toast_duration(text: String) -> float:
	return clampf(1.85 + text.length() * 0.04, 2.5, 6.0)


func _on_toast(text: String, color: Color) -> void:
	if text.strip_edges().is_empty():
		return
	if _toast_timer <= 0.0:
		_show_toast(text, color)
		return
	if text == _toast_text:
		_toast_timer = _toast_duration(text)
		return
	for item in _toast_queue:
		if item[0] == text:
			return
	if _toast_queue.size() >= MAX_PENDING:
		_toast_queue.pop_front()
	_toast_queue.append([text, color])


func _show_toast(text: String, color: Color) -> void:
	_toast_text = text
	_toast_color = color
	_toast_timer = _toast_duration(text)
	_toast_age = 0.0
	_notice.modulate.a = 0
	var content := UITheme.body_font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, NOTICE_MAX - 62, 21)
	_notice.size = Vector2(minf(NOTICE_MAX, ceilf(content.x) + 62), maxf(46, ceilf(content.y) + 24))
	_notice.position.x = floorf((_scene.size.x - _notice.size.x) * 0.5)
	_notice.show()
	_notice.queue_redraw()


func _draw_notice() -> void:
	var c := _notice
	Ink.panel(c, Rect2(Vector2.ZERO, c.size), _toast_color)
	_ink.icon(c, "radio", 14, floori(c.size.y * 0.5) - 11, _toast_color)
	c.draw_multiline_string(UITheme.body_font, Vector2(46, 12 + UITheme.body_font.get_ascent(21)),
			_toast_text, HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 60, 21, -1, _toast_color.lerp(Ink.IVORY, 0.6))


func _update_notice(dt: float) -> void:
	if _toast_timer <= 0:
		return
	_toast_timer -= dt
	_toast_age += dt
	var intro := minf(1, _toast_age * 6)
	_notice.modulate.a = clampf(minf(intro, _toast_timer * 2.5), 0.0, 1.0)
	# Reserve the first row for a boss or the interactive first-run hints.
	_notice.position.y = 86 - roundi(6 * (1.0 - intro) ** 2)
	if _toast_timer <= 0.0:
		_notice.hide()
		if not _toast_queue.is_empty():
			var next: Array = _toast_queue.pop_front()
			_show_toast(next[0], next[1])


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		_fps.visible = not _fps.visible
		get_viewport().set_input_as_handled()


func _draw_fps() -> void:
	Ink.label(_fps, "%d FPS" % Engine.get_frames_per_second(), Rect2(0, 0, 112, 20), 19, Ink.SOFT, HORIZONTAL_ALIGNMENT_LEFT, 3)


func _process(delta: float) -> void:
	if _fps.visible:
		_fps_seconds -= delta
		if _fps_seconds <= 0.0:
			_fps_seconds = 0.4
			_fps.queue_redraw()
	var minute := floori(fposmod(Progression.play_time / Lighting.DAY_DURATION, 1.0) * 1440.0)
	if minute != _minute or _quest_flash > 0.0:
		_minute = minute
		_quest_flash = maxf(0.0, _quest_flash - delta)
		_track.queue_redraw()
	if _hurt_flash > 0.0 or _level_flash > 0.0 or _health_tail != _ratio(_hp) or _xp_display != _ratio(_xp) or _mana_display != _ratio(_mana):
		_hurt_flash = maxf(0.0, _hurt_flash - delta)
		_level_flash = maxf(0.0, _level_flash - delta)
		if _hurt_flash < 0.12:
			_health_tail = move_toward(_health_tail, _ratio(_hp), delta * 0.9)
		_mana_display = move_toward(_mana_display, _ratio(_mana), delta * 3.2)
		_xp_display = move_toward(_xp_display, _ratio(_xp), delta * 2.6)
		_vitals.queue_redraw()
	if _dash_timer > 0.0 or _selection_pop > 0.0:
		_dash_timer = maxf(0, _dash_timer - delta)
		_selection_pop = maxf(0, _selection_pop - delta)
		_belt.queue_redraw()
	if _boss.visible and (_boss_tail != _ratio(_boss_hp) or _boss_timer > 0.0):
		_boss_timer = maxf(0, _boss_timer - delta)
		_boss.modulate.a = 1.0 - _boss_timer / 0.3
		_boss_tail = move_toward(_boss_tail, _ratio(_boss_hp), delta * 0.7)
		_boss.queue_redraw()
	_hover_buffs()
	_update_notice(delta)
	if _hp.x > 0 and _ratio(_hp) <= 0.30:
		_critical_time += delta
		var pulse := 0.39 - 0.13 * cos(_critical_time * 5.0)
		_low_vig.modulate.a = move_toward(_low_vig.modulate.a, pulse, delta * 3)
	elif _low_vig.modulate.a > 0.0:
		_low_vig.modulate.a = move_toward(_low_vig.modulate.a, 0.0, delta * 3)

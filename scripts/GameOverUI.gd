## GameOverUI.gd
## Full-screen game-over overlay with stats and two action buttons.
## Mirrors the HTML5 GameOverScreen in look and functionality.

class_name GameOverUI
extends CanvasLayer

signal respawn_requested
signal menu_requested


func _ready() -> void:
	layer = 30   # topmost

	var stats := Progression.get_stats()

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	# Dark semi-transparent overlay
	var overlay := ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0.82)
	root.add_child(overlay)

	# Centre VBox
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.custom_minimum_size    = Vector2(480, 360)
	vbox.position               = Vector2(-240, -180)
	vbox.alignment              = BoxContainer.ALIGNMENT_CENTER
	root.add_child(vbox)

	# "FIM DE JOGO" title
	var title := Label.new()
	title.text                  = "FIM DE JOGO"
	title.horizontal_alignment  = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color("#ff3311"))
	vbox.add_child(title)

	# Spacer
	_spacer(vbox, 12)

	# Stats panel
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color     = Color(0.06, 0.02, 0.02, 0.90)
	style.border_color = Color(0.6, 0.15, 0.14, 0.55)
	style.border_width_left   = 1
	style.border_width_right  = 1
	style.border_width_top    = 1
	style.border_width_bottom = 1
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(440, 130)
	vbox.add_child(panel)

	var grid := GridContainer.new()
	grid.columns = 2
	panel.add_child(grid)

	var m  := int(stats["play_time"]) / 60
	var s  := int(stats["play_time"]) % 60

	_stat_row(grid, "⏱  Tempo",         "%d:%02d" % [m, s])
	_stat_row(grid, "💀  Mortes",        str(stats["death_count"]))
	_stat_row(grid, "⚔  Bosses",        "%d / 3" % mini(int(stats["boss_count"]), 3))
	_stat_row(grid, "📍  Prof. máxima",  "%d blocos" % stats["max_depth"])
	_stat_row(grid, "⛏  Minerados",     "%d blocos" % stats["blocks_mined"])

	# Spacer
	_spacer(vbox, 20)

	# Buttons row
	var hbox := HBoxContainer.new()
	hbox.alignment              = BoxContainer.ALIGNMENT_CENTER
	hbox.size_flags_horizontal  = Control.SIZE_SHRINK_CENTER
	vbox.add_child(hbox)

	var btn_respawn := _make_button("💫  RENASCER",       Color("#ff5533"))
	btn_respawn.pressed.connect(func(): respawn_requested.emit())
	hbox.add_child(btn_respawn)

	_spacer_h(hbox, 16)

	var btn_menu := _make_button("🏠  MENU PRINCIPAL", Color("#4488cc"))
	btn_menu.pressed.connect(func(): menu_requested.emit())
	hbox.add_child(btn_menu)

	# Tip
	_spacer(vbox, 12)
	var tip := Label.new()
	tip.text                    = "Renascer mantém todos os seus itens."
	tip.horizontal_alignment    = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size", 12)
	tip.add_theme_color_override("font_color", Color(0.8, 0.53, 0.4, 0.7))
	vbox.add_child(tip)


# ── Helpers ───────────────────────────────────────────────────────────────────

func _stat_row(grid: GridContainer, label: String, value: String) -> void:
	var lbl := Label.new()
	lbl.text = label
	lbl.add_theme_color_override("font_color", Color("#ddaa88"))
	lbl.add_theme_font_size_override("font_size", 13)
	grid.add_child(lbl)

	var val := Label.new()
	val.text = value
	val.add_theme_color_override("font_color", Color.WHITE)
	val.add_theme_font_size_override("font_size", 13)
	grid.add_child(val)


func _make_button(text: String, accent: Color) -> Button:
	var btn := Button.new()
	btn.text                 = text
	btn.custom_minimum_size  = Vector2(200, 50)

	var style := StyleBoxFlat.new()
	style.bg_color          = Color(0.14, 0.03, 0.02, 0.88)
	style.border_color      = accent
	style.border_width_left   = 2
	style.border_width_right  = 2
	style.border_width_top    = 2
	style.border_width_bottom = 2
	btn.add_theme_stylebox_override("normal",  style)
	btn.add_theme_stylebox_override("hover",   _hover_style(accent))
	btn.add_theme_stylebox_override("pressed", _hover_style(accent))
	btn.add_theme_color_override("font_color",       Color("#cc9977"))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	return btn


func _hover_style(accent: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color        = Color(0.35, 0.07, 0.04, 0.95)
	s.border_color    = accent
	s.border_width_left   = 2
	s.border_width_right  = 2
	s.border_width_top    = 2
	s.border_width_bottom = 2
	return s


func _spacer(parent: Control, height: int) -> void:
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, height)
	parent.add_child(sp)


func _spacer_h(parent: Control, width: int) -> void:
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(width, 0)
	parent.add_child(sp)

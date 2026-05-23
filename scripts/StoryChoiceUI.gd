## StoryChoiceUI.gd
## Endgame binary-choice screen. A dark full-screen overlay that shows a prompt
## and one button per option. Pressing an option emits Events.story_choice_made
## with that option's id, then frees the overlay.
##
## Auto-driven: connects to Events.story_choice_requested in _ready() and opens
## itself when that fires. The payload shape is:
##   { "prompt":String, "options":[ {"id","label","desc"}, ... ] }

extends CanvasLayer

var _root: Control = null


func _ready() -> void:
	layer = 40                                  # above the GameOver overlay (30)
	process_mode = Node.PROCESS_MODE_ALWAYS     # works while the game is paused
	visible = false

	if Events != null and Events.has_signal("story_choice_requested"):
		Events.connect("story_choice_requested", Callable(self, "open"))


## Builds and shows the choice overlay for the given payload.
func open(data: Dictionary) -> void:
	# Rebuild fresh each time so re-opens never stack.
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
		_root = null

	var prompt: String = String(data.get("prompt", ""))
	var options: Array = []
	var raw_options: Variant = data.get("options", [])
	if raw_options is Array:
		options = raw_options

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP   # eat clicks behind it
	add_child(_root)

	# Dark full-screen overlay.
	var overlay := ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0.88)
	_root.add_child(overlay)

	# Centred content column.
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.custom_minimum_size = Vector2(620, 0)
	vbox.position            = Vector2(-310, -200)
	vbox.alignment           = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(vbox)

	# Prompt text.
	var prompt_lbl := Label.new()
	prompt_lbl.text                  = prompt
	prompt_lbl.horizontal_alignment  = HORIZONTAL_ALIGNMENT_CENTER
	prompt_lbl.autowrap_mode         = TextServer.AUTOWRAP_WORD_SMART
	prompt_lbl.custom_minimum_size   = Vector2(600, 0)
	prompt_lbl.add_theme_font_size_override("font_size", 26)
	prompt_lbl.add_theme_color_override("font_color", Color("#cfeaff"))
	vbox.add_child(prompt_lbl)

	_spacer(vbox, 28)

	# One button per option.
	for opt in options:
		if not (opt is Dictionary):
			continue
		var opt_dict: Dictionary = opt
		var opt_id: String   = String(opt_dict.get("id", ""))
		var label: String    = String(opt_dict.get("label", opt_id))
		var desc: String     = String(opt_dict.get("desc", ""))

		var btn := _make_choice_button(label, desc)
		btn.pressed.connect(_on_option_pressed.bind(opt_id))
		vbox.add_child(btn)
		_spacer(vbox, 14)

	visible = true


# ── Internals ────────────────────────────────────────────────────────────────

func _on_option_pressed(option_id: String) -> void:
	if Events != null and Events.has_signal("story_choice_made"):
		Events.story_choice_made.emit(option_id)
	_close()


func _close() -> void:
	visible = false
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null


# Button styled after GameOverUI._make_button: dark bg, accent border, hover glow.
# Stacks a bold label + smaller description so each option reads clearly.
func _make_choice_button(label: String, desc: String) -> Button:
	var accent := Color("#7fe0ff")

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(560, 64)
	btn.clip_text           = false

	var style := StyleBoxFlat.new()
	style.bg_color            = Color(0.04, 0.10, 0.16, 0.90)
	style.border_color        = accent
	style.border_width_left   = 2
	style.border_width_right  = 2
	style.border_width_top    = 2
	style.border_width_bottom = 2
	style.content_margin_left   = 16
	style.content_margin_right  = 16
	style.content_margin_top    = 10
	style.content_margin_bottom = 10
	btn.add_theme_stylebox_override("normal",  style)
	btn.add_theme_stylebox_override("hover",   _hover_style(accent))
	btn.add_theme_stylebox_override("pressed", _hover_style(accent))

	# Compose label + description inside the button via a non-blocking VBox.
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE   # let clicks reach the button
	col.alignment    = BoxContainer.ALIGNMENT_CENTER
	btn.add_child(col)

	var title := Label.new()
	title.text                 = label
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter         = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("#eaf8ff"))
	col.add_child(title)

	if desc != "":
		var sub := Label.new()
		sub.text                 = desc
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.autowrap_mode        = TextServer.AUTOWRAP_WORD_SMART
		sub.mouse_filter         = Control.MOUSE_FILTER_IGNORE
		sub.add_theme_font_size_override("font_size", 12)
		sub.add_theme_color_override("font_color", Color(0.62, 0.82, 0.95, 0.78))
		col.add_child(sub)

	return btn


func _hover_style(accent: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color            = Color(0.10, 0.26, 0.38, 0.95)
	s.border_color        = accent
	s.border_width_left   = 2
	s.border_width_right  = 2
	s.border_width_top    = 2
	s.border_width_bottom = 2
	s.content_margin_left   = 16
	s.content_margin_right  = 16
	s.content_margin_top    = 10
	s.content_margin_bottom = 10
	return s


func _spacer(parent: Control, height: int) -> void:
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, height)
	parent.add_child(sp)

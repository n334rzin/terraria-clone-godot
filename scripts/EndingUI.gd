## EndingUI.gd
## Endgame ENDING SEQUENCE screen — the emotional payoff after the binary choice.
##
## A full-screen overlay that fades/slides a title in for drama, shows evocative
## pt-BR ending narration themed per ending, and a "Voltar ao Menu" button that
## emits Events.quit_to_menu.
##
## Auto-driven: connects to StoryManager.ending_reached in _ready() and shows
## itself when that fires with "fuga" or "sacrificio". Unknown strings fall back
## to a neutral default theme/text.

extends CanvasLayer

var _root: Control = null
var _tween: Tween = null


func _ready() -> void:
	layer = 50                                  # above every other overlay
	process_mode = Node.PROCESS_MODE_ALWAYS     # works while the game is paused
	visible = false

	if StoryManager != null and StoryManager.has_signal("ending_reached"):
		StoryManager.connect("ending_reached", Callable(self, "show_ending"))


## Builds and shows the ending sequence for the given ending id.
func show_ending(ending: String) -> void:
	# Rebuild fresh each time so re-opens never stack.
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null

	var theme := _theme_for(ending)

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP   # eat clicks behind it
	add_child(_root)

	# Dark full-screen overlay tinted toward the ending's palette.
	var overlay := ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = theme["overlay"]
	_root.add_child(overlay)

	# Centred content column.
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.custom_minimum_size = Vector2(660, 0)
	vbox.position            = Vector2(-330, -220)
	vbox.alignment           = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(vbox)

	# Title — animated in for drama.
	var title := Label.new()
	title.text                  = String(theme["title"])
	title.horizontal_alignment  = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", theme["title_color"])
	vbox.add_child(title)

	_spacer(vbox, 28)

	# Evocative narration lines — start hidden, revealed one at a time by the tween.
	var lines: Array = theme["lines"]
	var line_labels: Array = []
	for line in lines:
		var lbl := Label.new()
		lbl.text                  = String(line)
		lbl.horizontal_alignment  = HORIZONTAL_ALIGNMENT_CENTER
		lbl.autowrap_mode         = TextServer.AUTOWRAP_WORD_SMART
		lbl.custom_minimum_size   = Vector2(640, 0)
		lbl.add_theme_font_size_override("font_size", 20)
		lbl.add_theme_color_override("font_color", theme["body_color"])
		lbl.modulate.a            = 0.0
		vbox.add_child(lbl)
		line_labels.append(lbl)
		_spacer(vbox, 10)

	_spacer(vbox, 28)

	# "Voltar ao Menu" button (styled after GameOverUI's button pattern).
	var hbox := HBoxContainer.new()
	hbox.alignment             = BoxContainer.ALIGNMENT_CENTER
	hbox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(hbox)

	var btn := _make_button("Voltar ao Menu", theme["accent"])
	btn.pressed.connect(_on_menu_pressed)
	btn.modulate.a = 0.0
	hbox.add_child(btn)

	visible = true

	# Staged cinematic reveal: a beat of black, the title fades + slides in, then each
	# narration line appears in turn, and finally the button — so the ending lands as
	# a paced sequence instead of dumping all the text at once.
	title.modulate = Color(1, 1, 1, 0)
	var slide_from := title.position + Vector2(0, -28)
	var slide_to   := title.position
	title.position = slide_from

	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.tween_interval(0.9)                                   # hold on black
	_tween.tween_property(title, "modulate:a", 1.0, 1.3)        # title fades in...
	_tween.parallel().tween_property(title, "position", slide_to, 1.3)  # ...and slides
	for lbl in line_labels:
		_tween.tween_property(lbl, "modulate:a", 1.0, 0.55)     # one narration line at a time
	_tween.tween_property(btn, "modulate:a", 1.0, 0.9)          # button last


# ── Internals ────────────────────────────────────────────────────────────────

func _on_menu_pressed() -> void:
	if Events != null and Events.has_signal("quit_to_menu"):
		Events.quit_to_menu.emit()
	_close()


func _close() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	visible = false
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null


## Returns the palette + text bundle for a given ending id.
func _theme_for(ending: String) -> Dictionary:
	match ending:
		"fuga":
			# Cold / bittersweet — escape, but the core dies and the planet goes silent.
			return {
				"title": "FUGA",
				"title_color": Color("#aac4d8"),
				"body_color": Color(0.74, 0.82, 0.88, 0.92),
				"accent": Color("#6f93ad"),
				"overlay": Color(0.03, 0.05, 0.07, 1.0),
				"lines": [
					"O elevador dispara rumo à superfície num rugido de aço frio.",
					"Você emerge sob um céu pálido — vivo, respirando, sozinho.",
					"Lá embaixo, o núcleo vivo de Core-9 detona em silêncio.",
					"A consciência do planeta se apaga. Nunca mais haverá um eco.",
				],
			}
		"sacrificio":
			# Solemn / transcendent — fusion with the core, guardian forever.
			return {
				"title": "SACRIFÍCIO",
				"title_color": Color("#7fe0ff"),
				"body_color": Color(0.82, 0.93, 0.98, 0.94),
				"accent": Color("#7fe0ff"),
				"overlay": Color(0.02, 0.06, 0.09, 1.0),
				"lines": [
					"Você funde sua armadura e S.A.M. ao coração de Core-9.",
					"A Corrupção recua, dissolvida pela luz dourada que você se tornou.",
					"O planeta volta a respirar — cada veia de cristal pulsa em paz.",
					"E ali, no centro de tudo, você permanece: o guardião eterno do eco.",
				],
			}
		_:
			# Unknown ending — neutral, graceful fallback.
			return {
				"title": "FIM",
				"title_color": Color("#dddddd"),
				"body_color": Color(0.82, 0.82, 0.82, 0.92),
				"accent": Color("#888888"),
				"overlay": Color(0.04, 0.04, 0.05, 1.0),
				"lines": [
					"A jornada chega ao fim.",
					"O eco de Core-9 segue ressoando, em algum lugar.",
				],
			}


func _make_button(text: String, accent: Color) -> Button:
	var btn := Button.new()
	btn.text                = text
	btn.custom_minimum_size = Vector2(240, 52)

	var style := StyleBoxFlat.new()
	style.bg_color            = Color(0.04, 0.08, 0.12, 0.90)
	style.border_color        = accent
	style.border_width_left   = 2
	style.border_width_right  = 2
	style.border_width_top    = 2
	style.border_width_bottom = 2
	btn.add_theme_stylebox_override("normal",  style)
	btn.add_theme_stylebox_override("hover",   _hover_style(accent))
	btn.add_theme_stylebox_override("pressed", _hover_style(accent))
	btn.add_theme_color_override("font_color",       Color("#cfeaff"))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	return btn


func _hover_style(accent: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color            = Color(0.10, 0.22, 0.32, 0.95)
	s.border_color        = accent
	s.border_width_left   = 2
	s.border_width_right  = 2
	s.border_width_top    = 2
	s.border_width_bottom = 2
	return s


func _spacer(parent: Control, height: int) -> void:
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, height)
	parent.add_child(sp)

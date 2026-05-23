## UITheme.gd — Autoload singleton
## Installs a project-wide font + default theme so every Control looks consistent
## without bundling font assets (uses SystemFont with sensible fallbacks).
extends Node

func _ready() -> void:
	var ui_font := SystemFont.new()
	ui_font.font_names = PackedStringArray(["Segoe UI", "Arial", "Noto Sans", "DejaVu Sans"])
	ui_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED

	# Monospace for numbers/HUD readouts (falls back gracefully)
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Consolas", "Cascadia Mono", "DejaVu Sans Mono", "monospace"])

	ThemeDB.fallback_font = ui_font
	ThemeDB.fallback_font_size = 16

	# A shared theme with a subtle outline on labels/buttons for legibility over
	# the busy game world. Assigned to the root window → applies everywhere.
	var theme := Theme.new()
	theme.default_font = ui_font
	theme.default_font_size = 16

	for t in ["Label", "Button"]:
		theme.set_color("font_outline_color", t, Color(0, 0, 0, 0.85))
		theme.set_constant("outline_size", t, 4)

	# Defer until the window exists, then apply globally.
	call_deferred("_apply", theme, mono)


func _apply(theme: Theme, _mono: SystemFont) -> void:
	var win := get_window()
	if win:
		win.theme = theme

## UITheme.gd — Autoload singleton
## Installs a project-wide pixel font + default theme so every Control shares the
## retro identity. VT323 is the readable body/HUD font; Press Start 2P is the
## chunky display font for titles (exposed as `display_font`). Falls back to a
## SystemFont if the bundled .ttf files fail to load.
extends Node

const BODY_PATH    := "res://assets/fonts/VT323-Regular.ttf"
const DISPLAY_PATH := "res://assets/fonts/PressStart2P-Regular.ttf"

var body_font    : Font
var display_font : Font


func _ready() -> void:
	body_font    = _load_font(BODY_PATH)
	display_font = _load_font(DISPLAY_PATH)
	if body_font == null:
		var sys := SystemFont.new()
		sys.font_names = PackedStringArray(["Segoe UI", "Arial", "Noto Sans", "DejaVu Sans"])
		body_font = sys
	if display_font == null:
		display_font = body_font

	# Render crisp (no antialiasing / subpixel) so the pixel fonts read as pixels.
	for fnt in [body_font, display_font]:
		if fnt is FontFile:
			fnt.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			fnt.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			fnt.hinting = TextServer.HINTING_NONE

	ThemeDB.fallback_font = body_font
	ThemeDB.fallback_font_size = 20

	# Shared theme with a subtle outline on labels/buttons for legibility over the
	# busy game world. Assigned to the root window → applies everywhere.
	var theme := Theme.new()
	theme.default_font = body_font
	theme.default_font_size = 20
	for t in ["Label", "Button"]:
		theme.set_color("font_outline_color", t, Color(0, 0, 0, 0.85))
		theme.set_constant("outline_size", t, 4)

	call_deferred("_apply", theme)


func _load_font(path: String) -> Font:
	if not ResourceLoader.exists(path):
		return null
	var f = load(path)
	return f if f is Font else null


func _apply(theme: Theme) -> void:
	var win := get_window()
	if win:
		win.theme = theme

## Shared pixel geometry and focus styles for title, pause and equipment menus.
extends RefCounted

const INK := Color("#071729")
const TEXT := Color("#fff1cf")
const ICE := Color("#7ef1dd")
const PALE := Color("#d4e6e8")
const SUN := Color("#ffbd69")

static func box(bg: Color, stroke: Color, pad: int, border: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = stroke
	s.set_border_width_all(border)
	s.set_content_margin_all(pad)
	s.set_corner_radius_all(3)
	s.anti_aliasing = false
	return s

static func panel(pad := 24) -> StyleBoxFlat:
	var s := box(Color("#091b2cfb"), Color("#426679"), pad)
	s.border_width_top = 3
	s.shadow_size = 14
	s.shadow_color = Color(0.01,0.02,0.08,0.5)
	s.shadow_offset = Vector2(0,6)
	return s

static func label(value: String, px: int, tint: Color, centered := false) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = value
	l.add_theme_font_override("font", UITheme.body_font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", tint)
	l.add_theme_constant_override("outline_size", 0)
	if centered:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

static func skin(b: Button, px: int = 24) -> void:
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", UITheme.body_font)
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_constant_override("outline_size", 0)
	b.add_theme_color_override("font_color", PALE)
	b.add_theme_color_override("font_hover_color", TEXT)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_focus_color", TEXT)
	b.add_theme_color_override("font_hover_pressed_color", INK)
	var a := box(Color("#10293bdd"), Color("#345567"), 3, 1)
	var h := box(Color("#174254"), ICE, 3, 1)
	var p := box(ICE, ICE, 3, 1)
	b.add_theme_stylebox_override("normal", a)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("hover_pressed", p)
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, SUN, 0, 2))
	b.pressed.connect(func(): AudioManager.play_sfx("ui"))

static func button(value: String, action: Callable, dims := Vector2(260,45)) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size = dims
	skin(b)
	b.pressed.connect(action)
	return b

static func centered(parent: Node, min_width: float, gap: int = 12) -> VBoxContainer:
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.004,0.014,0.045,0.73)
	parent.add_child(shade)
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(holder)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", panel())
	holder.add_child(card)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = min_width
	v.add_theme_constant_override("separation", gap)
	card.add_child(v)
	return v

## Wordmark drawn on a fixed grid, with a continuous light ramp and inset cuts.
const LETTERS := [
	["0111110","1111111","1100011","1100000","1100000","1100000","1100011","1111111","0111110"],
	["0111110","1111111","1100011","1100011","1100011","1100011","1100011","1111111","0111110"],
	["1111110","1111111","1100011","1100011","1111110","1111100","1101110","1100111","1100011"],
	["1111111","1111111","1100000","1100000","1111110","1100000","1100000","1111111","1111111"],
	["0000","0000","0000","0000","1111","1111","0000","0000","0000"],
	["0111110","1111111","1100011","1100011","1111111","0111111","0000011","0111111","0111110"]
]

static func logo(c: Control) -> void:
	var w := 8
	var x := 0
	for g in range(LETTERS.size()):
		for y in range(9):
			var row: String = LETTERS[g][y]
			for u in range(row.length()):
				if row[u] != "1":
					continue
				var p := Vector2(x+u*w,y*w)
				var tint := Color("#fff6da").lerp(Color("#a9ecea"),float(maxi(y-3,0))/5.0)
				if g > 3:
					tint = Color("#ffe4a6").lerp(Color("#ff7950"),float(y)/8.0)
				c.draw_rect(Rect2(p+Vector2(0,6),Vector2(w,w)), Color("#19475b") if g < 4 else Color("#8e4041"))
				c.draw_rect(Rect2(p,Vector2(w,w)), tint)
				if y == 0 or LETTERS[g][y-1][u] != "1":
					c.draw_rect(Rect2(p,Vector2(w,2)),Color("#fffbe5"))
		x += (LETTERS[g][0].length()+1)*w

## Draw cursor and pictograms from contiguous pixel runs. One draw per icon row.
const ICONS := {
	"start": ["010000000","011100000","011111000","011111110","011111111","011111110","011111000","011100000","010000000"],
	"resume":["000111100","001000010","010000001","010010001","010011101","010000001","001000010","000111100","000000000"],
	"person":["000111000","001111100","001111100","001111100","000111000","000000000","011111110","111111111","110000011"],
	"options":["000000000","001100000","111111111","001100000","000001100","111111111","000001100","000000000","000000000"],
	"exit":["111110000","100010000","100000100","100000010","100111111","100000010","100000100","100010000","111110000"],
	"guide":["111101111","100111001","101010101","100010001","101010101","100010001","100010001","111101111","000111000"]
}

static func glyph(c: Control, key: String, origin: Vector2, col: Color, unit: int = 2) -> void:
	var rows: Array = ICONS[key]
	for y in range(rows.size()):
		var a := -1
		var row: String = rows[y]+"0"
		for x in range(row.length()):
			if row[x] == "1" and a == -1:
				a = x
			if row[x] == "0" and a >= 0:
				c.draw_rect(Rect2(origin+Vector2(a,y)*unit,Vector2((x-a)*unit,unit)), col)
				a = -1

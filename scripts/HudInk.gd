## Small-format pixel art and drawing primitives shared by the dashboard and map.
## Screen-space sizes are integer logical pixels, so the in-game camera never
## changes the size of a letter, icon, or hairline.
extends RefCounted

const INK := Color("#07131f")
const GLASS := Color("#102333f7")
const RIM := Color("#456777")
const LINE := Color("#2b4758")
const IVORY := Color("#fff7df")
const SOFT := Color("#b4ccd7")
const TURQUOISE := Color("#6af0d8")
const AMBER := Color("#ffca6b")
const CORAL := Color("#ff706d")
const SKY := Color("#69bfff")
const SHADOW := Color(0.0, 0.025, 0.08, 0.46)

# One mask per 11×11 pictogram. Numbers are palette indices from dusk to light.
const GLYPHS := {
	"heart": [
		"...........", ".3333.3333.", "34433333332", "34333333332",
		"33333333332", "23333333321", ".233333321.", "..2333321..",
		"...23321...", "....221....", ".....1....."],
	"bolt": [
		".....33334.", "....34332..", "...34332...", "..34332....",
		".343333332.", ".22223332..", "....2332...", "...2332....",
		"..2332.....", "..232......", ".22........"],
	"food": [
		".......22..", ".....232...", "....23.....", "..3322233..",
		".343333332.", ".343333332.", ".333333332.", ".233333321.",
		"..2333321..", "..2333321..", "...22.21..."],
	"drop": [
		".....3.....", "....332....", "....332....", "...33332...",
		"..3333332..", ".334333332.", ".344333332.", ".343333332.",
		".233333321.", "..2333321..", "...12221..."],
	"moon": [
		"....333....", "..3332.....", ".3432....3.", ".3432...343",
		"34332....3.", "343332.....", "3333332....", ".333333332.",
		".23333332..", "..233332...", "....222...."],
	"sun": [
		".....3.....", ".3...3...3.", "..3.....3..", "....333....",
		"...34433...", "33.34333.33", "...33332...", "....222....",
		"..3.....3..", ".3...3...3.", ".....3....."],
	"marker": [
		".....3.....", "....343....", "...33.33...", "..33...33..",
		".33..3..33.", "33..343..32", ".23..3..32.", "..23...32..",
		"...23.32...", "....232....", ".....2....."],
	"pocket": [
		"...33333...", "..32...23..", ".344333332.", ".333333332.",
		"23322222331", "23233333231", "23222222231", "23233333231",
		"23233333231", ".222222221.", "..1111111.."],
	"map": [
		"...33...33.", ".33433.3332", "33332333332", "33232332332",
		"33232322332", "33232322332", "33232322332", "33232322332",
		"33333333332", "332..33321.", "1.....21..."],
	"air": [
		"......333..", ".....3...3.", ".....3...3.", ".....3...2.",
		"..33..222..", ".34.3......", "34...3..32.", "3....2..21.",
		"3....2.....", ".3..2......", "..22......."],
	"radio": [
		".....3.....", ".....2.....", ".....2.....", "..3333333..",
		".344333332.", "33111111132", "23144144132", "23144144132",
		".311111113.", "..2222222..", "....111...."],
	"boss": [
		".3.......3.", ".33.....33.", ".233333332.", "..3322233..",
		".333333333.", ".311232113.", ".231131132.", "..3332333..",
		"...23332...", "...2.3.2...", ".....2....."],
	"flame": [
		"......3....", ".....32....", "....332....", "...33332.3.",
		".3.3433332.", ".333443332.", ".334414332.", ".234111432.",
		"..2311142..", "...22122...", "..........."],
	"cross": [
		"...........", "....444....", "....333....", "....333....",
		".433333332.", ".333333332.", ".222333222.", "....332....",
		"....332....", "....222....", "..........."],
	"shield": [
		".....4.....", "..3344433..", ".343333332.", ".333323322.",
		".333323222.", ".333322222.", "..3332222..", "..3332222..",
		"...33222...", "....322....", ".....2....."],
	"fast": [
		"...........", ".33...33...", "..33...33..", "...33...33.",
		"....33...33", "....33...33", "...33...33.", "..33...33..",
		".33...33...", "...........", "..........."],
	"slow": [
		"...........", ".33.....33.", ".333...333.", "..333.333..",
		"...33333...", ".33.333.33.", ".333.3.333.", "..333.333..",
		"...33333...", "....333....", ".....3....."],
	"spark": [
		".....3.....", ".....3.....", "..2..3..2..", "...34343...",
		"...33333...", "33344144333", "...33333...", "...34343...",
		"..2..3..2..", ".....3.....", ".....3....."],
	"pick": [
		"...........", ".34433..3..", "....33332..", ".....332...",
		".....3332..", "....33.32..", "...33...32.", "..33....32.",
		".23.....22.", "........2..", "..........."],
	"arrow": [
		"...........", ".....34433.", ".......332.", "......3322.",
		".....33..2.", "....33...2.", ".3.33......", ".333.......",
		".3333......", ".2.........", "..........."],
}

# Keep the cache owned by the HUD so GPU resources are freed on return to menu.
var _icons: Dictionary = {}


func icon(c: CanvasItem, glyph: String, x: int, y: int, tint: Color, scale: int = 2) -> void:
	if not _icons.has(glyph):
		var shades := [Color.TRANSPARENT, Color("#687e8f"), Color("#bdd2da"), Color.WHITE, Color(1.55, 1.55, 1.55)]
		var img := Image.create(11, 11, false, Image.FORMAT_RGBAH)
		for row in range(11):
			var pixels: String = GLYPHS[glyph][row]
			for col in range(11):
				var shade := int(pixels[col]) if pixels[col] != "." else 0
				if shade:
					img.set_pixel(col, row, shades[shade])
		_icons[glyph] = ImageTexture.create_from_image(img)
	c.draw_texture_rect(_icons[glyph], Rect2(x, y, 11 * scale, 11 * scale), false, tint)


static func rect(c: CanvasItem, x: float, y: float, w: float, h: float, color: Color) -> void:
	c.draw_rect(Rect2(x, y, w, h), color)


# Pixel-stepped chamfers. Use a single polygon to avoid double-blending the glass.
static func plate(c: CanvasItem, r: Rect2, color: Color, cut: int = 4) -> void:
	var x := r.position.x
	var y := r.position.y
	var u := r.end.x
	var v := r.end.y
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(x + cut, y), Vector2(u - cut, y), Vector2(u - cut, y + 2),
		Vector2(u - 2, y + 2), Vector2(u - 2, y + cut), Vector2(u, y + cut),
		Vector2(u, v - cut), Vector2(u - 2, v - cut), Vector2(u - 2, v - 2),
		Vector2(u - cut, v - 2), Vector2(u - cut, v), Vector2(x + cut, v),
		Vector2(x + cut, v - 2), Vector2(x + 2, v - 2), Vector2(x + 2, v - cut),
		Vector2(x, v - cut), Vector2(x, y + cut), Vector2(x + 2, y + cut),
		Vector2(x + 2, y + 2), Vector2(x + cut, y + 2)
	]), color)


static func panel(c: CanvasItem, r: Rect2, accent: Color = TURQUOISE) -> void:
	plate(c, Rect2(r.position + Vector2(0, 4), r.size), SHADOW, 6)
	plate(c, r, INK, 6)
	plate(c, r.grow(-2), RIM)
	plate(c, r.grow(-3), GLASS)
	rect(c, r.position.x + 8, r.position.y + 2, 32, 2, accent)
	rect(c, r.position.x + 42, r.position.y + 2, 4, 2, accent)
	rect(c, r.end.x - 14, r.position.y + 7, 6, 2, RIM)


## Vertically align by the font's actual ascender, not an approximate baseline.
static func label(c: CanvasItem, text: String, area: Rect2, size: int, color: Color = IVORY,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, outline: int = 0) -> void:
	if text.is_empty():
		return
	var font: Font = UITheme.body_font
	var pos := area.position
	pos.y += roundf((area.size.y - font.get_height(size)) * 0.5 + font.get_ascent(size))
	if outline > 0:
		c.draw_string_outline(font, pos, text, align, area.size.x, size, outline, INK)
	c.draw_string(font, pos, text, align, area.size.x, size, color)


static func meter(c: CanvasItem, r: Rect2, fraction: float, tint: Color, n: int = 0, delayed: float = 0.0) -> void:
	var w := roundf(clampf(fraction, 0.0, 1.0) * r.size.x)
	var track := r.grow(1)
	c.draw_rect(track, INK)
	c.draw_rect(r, Color("#284052"))
	var x := r.position.x
	var y := r.position.y
	if delayed > fraction:
		rect(c, x, y, roundf(minf(delayed, 1.0) * r.size.x), r.size.y, IVORY)
	if w >= 1:
		rect(c, x, y, w, r.size.y, tint)
		rect(c, x, y, w, 1, tint.lightened(0.55))
		rect(c, x, r.end.y - 2, w, 2, tint.darkened(0.32))
		if w < r.size.x and w > 2:
			rect(c, x + w - 2, y, 2, r.size.y - 1, IVORY)
	for i in range(1, n):
		rect(c, x + roundf(r.size.x * i / n) - 1, y, 2, r.size.y, INK)

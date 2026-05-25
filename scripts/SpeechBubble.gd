## SpeechBubble.gd — a comic-style speech balloon that pops above an NPC's head.
## Added as a child Node2D of an NPC (world space, so it scales/moves with the NPC
## and the camera like a real comic bubble). Call show_text(line) to pop a balloon
## with a little tail pointing down toward the mouth; it auto-sizes to the wrapped
## text, holds, then fades out. No assets — drawn procedurally to match the game.
extends Node2D

const MAX_WIDTH := 138.0          # wrap width in px (world space)
const PAD       := Vector2(7.0, 5.0)
const HOLD      := 3.8            # seconds fully visible (slower, lets dialogue breathe)
const FADE      := 0.7           # seconds to fade out
const RISE      := 26.0          # bubble bottom sits this far above the NPC origin
const TAIL_DROP := 10.0          # how far the tail dips toward the mouth
const FONT_SIZE := 13

# Muted kraft-paper tone (NOT near-white): the world's WorldEnvironment has
# glow_bloom on, which makes any bright fill blow out into a white glare blob. A
# mid-tone parchment stays clearly below that, so the balloon reads as paper, not a
# light source. Dark ink + outline keep it legible.
const BG      := Color("#b9a87f")   # parchment (~0.66 luma — below bloom glare)
const OUTLINE := Color("#241a10")   # dark ink border
const INK     := Color("#221a10")   # text

var _text : String = ""
var _t    : float  = 0.0            # time left (hold + fade)
var _font : Font


func _ready() -> void:
	z_index = 90                     # ABOVE the DarknessOverlay (z80) so dialogue stays
	z_as_relative = false            # readable underground/at night, not buried in black
	# UNSHADED so the dynamic 2D lights (torches, windows, the player's carry-light)
	# can NOT additively push the parchment fill past the bloom threshold (1.0) and
	# blow the balloon out into a glowing white blob inside a lit house. The bubble
	# always renders at its authored tone, well below glare — no matter the lighting.
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
	_font = ThemeDB.fallback_font
	visible = false


func show_text(line: String) -> void:
	if line == "" or line == "...":
		return
	_text = line
	_t = HOLD + FADE
	modulate.a = 1.0
	visible = true
	queue_redraw()


func _process(dt: float) -> void:
	if not visible:
		return
	_t -= dt
	if _t <= 0.0:
		visible = false
		_text = ""
		queue_redraw()
		return
	# Only the last FADE seconds change the bubble's look (alpha ramps to 0). During the
	# HOLD phase alpha stays pinned at 1.0 and the text is static, so skip the redraw —
	# no need to repaint an unchanging balloon every frame.
	if _t <= FADE:
		modulate.a = clampf(_t / FADE, 0.0, 1.0)
		queue_redraw()
	else:
		modulate.a = 1.0


func _draw() -> void:
	if _text == "" or not visible or _font == null:
		return
	var size := _font.get_multiline_string_size(
		_text, HORIZONTAL_ALIGNMENT_CENTER, MAX_WIDTH, FONT_SIZE)
	var w : float = size.x + PAD.x * 2.0
	var h : float = size.y + PAD.y * 2.0
	var top : float = -RISE - h                 # bubble's top edge
	var bottom : float = -RISE                   # bubble's bottom edge
	var rect := Rect2(-w * 0.5, top, w, h)
	# Body with a dark outline (outline = a slightly grown rect drawn behind).
	_blob(rect.grow(2.0), OUTLINE)
	_blob(rect, BG)
	# Tail: a small triangle dipping from the bubble's bottom toward the mouth.
	var tail_bg := PackedVector2Array([
		Vector2(-6.0, bottom - 1.0), Vector2(6.0, bottom - 1.0), Vector2(0.0, bottom + TAIL_DROP)])
	draw_colored_polygon(tail_bg, BG)
	draw_line(Vector2(-6.0, bottom - 1.0), Vector2(0.0, bottom + TAIL_DROP), OUTLINE, 2.0)
	draw_line(Vector2(6.0, bottom - 1.0), Vector2(0.0, bottom + TAIL_DROP), OUTLINE, 2.0)
	# Text, centred inside the bubble.
	draw_multiline_string(_font, Vector2(-size.x * 0.5, top + PAD.y + FONT_SIZE * 0.85),
		_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, -1, INK)


## A "rounded" rectangle: a wide bar + a tall bar overlapped, clipping the corners
## for a soft balloon silhouette without per-pixel rounding.
func _blob(r: Rect2, col: Color) -> void:
	var c := 3.0
	draw_rect(Rect2(r.position.x + c, r.position.y, r.size.x - c * 2.0, r.size.y), col)
	draw_rect(Rect2(r.position.x, r.position.y + c, r.size.x, r.size.y - c * 2.0), col)

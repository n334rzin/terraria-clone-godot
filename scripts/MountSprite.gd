## MountSprite.gd
## Procedural pixel-art for the active mount, so you can actually see what you're riding.
## Created + driven by MountManager; added as a child of the Player. The player node's
## ORIGIN is its top-left (collision centred at (W/2,H/2), feet at (W/2,H)), so on setup
## we move this sprite to the player's FOOT-CENTRE and draw everything around (0,0)=feet.
extends Node2D

var mount_type : String = ""
var level : int = 0
var _t : float = 0.0
var _face : float = 1.0
var _player
# Which half this instance draws. "back" sits BEHIND the player (z=-1: tub interior,
# wheels, far rim); "front" sits IN FRONT (z=+1: the cart's near wall) so the rider's
# lower body is hidden behind it and reads as sitting INSIDE the cart. MountManager
# spawns one of each. Non-cart mounts only draw on the "back" layer.
var layer : String = "back"


func setup(player, which: String = "back") -> void:
	_player = player
	layer = which
	# Anchor at the player's foot-centre so the mount sits under/around the body, not at
	# the player's top-left origin (which made the cart float off to the side).
	position = Vector2(float(player.W) * 0.5, float(player.H))


func _ready() -> void:
	# back → behind the player's body; front → in front of it (rider sits inside).
	z_index = 1 if layer == "front" else -1


func set_mount(t: String, lvl: int) -> void:
	mount_type = t
	level = lvl
	visible = (t != "")
	queue_redraw()


func _process(dt: float) -> void:
	if mount_type == "":
		return
	_t += dt
	if _player != null and absf(_player.velocity.x) > 6.0:
		_face = signf(_player.velocity.x)
	queue_redraw()


func _draw() -> void:
	# (0,0) is the player's foot-centre: -y is up into the body, +y is the ground below.
	match mount_type:
		"log_cart":
			if layer == "front": _draw_cart_front()
			else:                _draw_cart_back()
		"slime":    if layer == "back": _draw_slime()
		"bat":      if layer == "back": _draw_bat()
		"golem":    if layer == "back": _draw_golem()


# ── Ore cart ──────────────────────────────────────────────────────────────────
# A proper mine cart the rider sits INSIDE: the BACK layer draws the wheels, axle,
# rail and the far rim that peeks behind the torso; the FRONT layer draws the riveted
# wood-and-steel near wall that hides the rider's lower body. Wheel palette shared.
const _CART_WOOD   := Color("#6e4423")
const _CART_WOOD_D := Color("#46290f")
const _CART_WOOD_L := Color("#8f5c30")
const _CART_STEEL  := Color("#8b9099")
const _CART_STEEL_D:= Color("#52565e")
const _CART_STEEL_L:= Color("#c6ccd4")

func _draw_cart_back() -> void:
	# Lift the whole cart so the wheels sit on the ground line (the player's feet, at 0)
	# instead of sinking into the dirt below it. No rail — the cart rides on open ground.
	draw_set_transform(Vector2(0, -5.0))
	var roll := _t * 9.0
	# Far rim of the tub — a sliver behind the rider for depth.
	draw_rect(Rect2(-14, -12.0, 28, 2.2), _CART_WOOD_D)
	# Axle + the two spoked steel wheels.
	draw_rect(Rect2(-9, 4.6, 18, 1.8), _CART_STEEL_D)
	for wx: float in [-8.5, 8.5]:
		_cart_wheel(Vector2(wx, 6.2), roll)

## One steel cart wheel: dark iron tyre, bright hub, four spokes spun by `roll`.
func _cart_wheel(c: Vector2, roll: float) -> void:
	draw_circle(c, 4.3, _CART_STEEL_D)            # tyre rim
	draw_circle(c, 3.4, Color("#26282e"))         # iron tread
	for k in range(4):
		var a := roll + float(k) * (PI * 0.5)
		draw_line(c, c + Vector2(cos(a), sin(a)) * 3.1, _CART_STEEL, 1.0)
	draw_circle(c, 1.7, _CART_STEEL)              # hub
	draw_circle(c, 0.8, _CART_STEEL_L)            # hub shine

func _draw_cart_front() -> void:
	draw_set_transform(Vector2(0, -5.0))   # match the back layer's lift (wheels on the ground)
	# Trapezoidal near wall (wider at the top), drawn in front of the rider's legs.
	var tl := Vector2(-14, -11.0)
	var tr := Vector2(14, -11.0)
	var br := Vector2(10.5, 4.6)
	var bl := Vector2(-10.5, 4.6)
	draw_colored_polygon(PackedVector2Array([tl, tr, br, bl]), _CART_WOOD)
	# Warm lit strip down the left of the face for volume.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-13.4, -10.0), Vector2(-9.4, -10.0), Vector2(-7.4, 3.8), Vector2(-10.2, 3.8)]),
		_CART_WOOD_L)
	# Vertical plank seams (fan slightly with the trapezoid).
	for i in range(-2, 3):
		var fx := float(i) * 5.0
		draw_line(Vector2(fx, -10.0), Vector2(fx * 0.75, 4.0), _CART_WOOD_D, 1.0)
	# Lower steel band.
	draw_rect(Rect2(-11, 1.4, 22, 1.5), _CART_STEEL_D)
	# Steel top band (rim) with a shine + shadow line, then rivets along it.
	draw_rect(Rect2(-14, -12.2, 28, 3.0), _CART_STEEL)
	draw_rect(Rect2(-14, -12.2, 28, 1.0), _CART_STEEL_L)
	draw_rect(Rect2(-14, -9.8, 28, 0.8), _CART_STEEL_D)
	for i in range(-3, 4):
		draw_circle(Vector2(float(i) * 4.0, -10.6), 0.85, _CART_STEEL_L)


## Bouncy translucent slime the player rides on top of: a squash-and-stretch gel blob
## (below the feet) with an inner core, a glossy shine, rising bubbles + a cute face.
func _draw_slime() -> void:
	var sq := sin(_t * 7.0)                       # bounce (squash ↔ stretch)
	var rx := 13.0 + sq * 1.6
	var ry := 8.5 - sq * 1.3
	var cy := 6.0
	var body := Color(0.40, 0.88, 0.46, 0.82)
	Art.ellipse(self, Vector2(0, cy + ry * 0.7), rx * 0.9, ry * 0.4, Color(0, 0, 0, 0.18))    # ground shadow
	Art.ellipse(self, Vector2(0, cy), rx, ry, Color(0.24, 0.60, 0.30, 0.85))                  # gel rim
	Art.ellipse(self, Vector2(0, cy - 0.5), rx * 0.9, ry * 0.86, body)                        # gel body
	Art.ellipse(self, Vector2(rx * 0.18, cy + ry * 0.26), rx * 0.5, ry * 0.42, Color(0.20, 0.48, 0.26, 0.4))  # inner core
	Art.ellipse(self, Vector2(-rx * 0.34, cy - ry * 0.44), rx * 0.26, ry * 0.3, Color(0.74, 1.0, 0.76, 0.55)) # glossy shine
	for i in range(3):                            # rising bubbles
		var bx := (float(i) - 1.0) * rx * 0.42
		var by := cy + sin(_t * 3.0 + float(i) * 1.7) * 2.0
		Art.ellipse(self, Vector2(bx, by), 1.1, 1.1, Color(0.74, 1.0, 0.78, 0.4))
	Art.eye(self, Vector2(-3.6, cy - 1.4), 1.5, Vector2(_face, 0.2))                           # cute eyes
	Art.eye(self, Vector2(3.6, cy - 1.4), 1.5, Vector2(_face, 0.2))
	draw_line(Vector2(-2.6, cy + 2.2), Vector2(2.6, cy + 2.2), Color(0.10, 0.26, 0.13, 0.6), 1.0)  # mouth


## A small bat clinging to the player's upper back with two scalloped membrane wings on
## finger-bones that flap. Little ears + glowing eyes sell the creature.
func _draw_bat() -> void:
	var flap := sin(_t * 15.0)
	var memb   := Color("#5a3a72")
	var memb_d := Color("#3c2452")
	var bone   := Color("#2a1838")
	var fur    := Color("#46305c")
	Art.ellipse(self, Vector2(0, -12.5), 3.0, 4.4, fur)        # body
	Art.ellipse(self, Vector2(0, -16.2), 2.3, 2.1, fur)        # head
	draw_colored_polygon(PackedVector2Array([Vector2(-2.2, -17.4), Vector2(-1.0, -20.6), Vector2(0.2, -17.6)]), fur)  # ear
	draw_colored_polygon(PackedVector2Array([Vector2(2.2, -17.4), Vector2(1.0, -20.6), Vector2(-0.2, -17.6)]), fur)
	Art.eye(self, Vector2(-1.0, -16.4), 0.7, Vector2(0, 0), Color(1.0, 0.85, 0.25))
	Art.eye(self, Vector2(1.0, -16.4), 0.7, Vector2(0, 0), Color(1.0, 0.85, 0.25))
	for sx: float in [-1.0, 1.0]:
		var sho := Vector2(sx * 2.4, -13.5)
		var wrist := Vector2(sx * 16.0, -19.0 - flap * 5.0)
		var f1 := Vector2(sx * 13.0, -13.0 - flap * 3.0)
		var f2 := Vector2(sx * 11.0, -8.5 + flap * 1.5)
		var low := Vector2(sx * 6.0, -9.0)
		draw_colored_polygon(PackedVector2Array([sho, wrist, f1, f2, low]), memb)
		draw_colored_polygon(PackedVector2Array([sho, wrist, f1]), memb_d)   # upper-panel shade
		draw_line(sho, wrist, bone, 1.4)        # arm bone
		draw_line(sho, f1, bone, 1.0)           # finger
		draw_line(sho, f2, bone, 1.0)


## A stout faceted stone golem the player rides on the shoulders of (body below the feet):
## blocky torso with lit/shadow facets, cracks, glowing runes, moss, heavy fists + eyes.
func _draw_golem() -> void:
	var st   := Color("#73757e")
	var st_d := Color("#43454c")
	var st_l := Color("#9a9da7")
	var moss := Color("#5a7a3a")
	var rune := Color(0.4, 1.5, 1.4)
	for sx: float in [-1.0, 1.0]:                 # heavy arms + fists (behind the torso)
		Art.limb(self, Vector2(sx * 11.5, 2.0), Vector2(sx * 14.5, 13.0), 4.0, st_d)
		Art.ellipse(self, Vector2(sx * 15.0, 14.5), 3.8, 3.4, st)
	draw_colored_polygon(PackedVector2Array([Vector2(-12, 1), Vector2(12, 1), Vector2(10, 16), Vector2(-10, 16)]), st)       # torso
	draw_colored_polygon(PackedVector2Array([Vector2(-12, 1), Vector2(12, 1), Vector2(11, 4), Vector2(-11, 4)]), st_l)       # lit shoulder slab
	draw_colored_polygon(PackedVector2Array([Vector2(3, 2), Vector2(10, 1.5), Vector2(9, 16), Vector2(3, 16)]), st_d)        # shadow facet
	draw_line(Vector2(-6, 4), Vector2(-3, 11), st_d, 1.0)    # cracks
	draw_line(Vector2(-3, 11), Vector2(-5, 15), st_d, 1.0)
	draw_line(Vector2(5, 5), Vector2(3, 12), st_d, 1.0)
	Art.ellipse(self, Vector2(-9, 2.5), 2.0, 1.2, moss)      # moss tufts
	Art.ellipse(self, Vector2(7, 2.5), 2.4, 1.3, moss)
	draw_line(Vector2(-2, 8), Vector2(2, 10), rune, 1.0)     # glowing rune
	Art.ellipse(self, Vector2(-2, 8), 1.0, 1.0, rune)
	Art.ellipse(self, Vector2(2, 10), 1.0, 1.0, rune)
	draw_colored_polygon(PackedVector2Array([Vector2(-9, 15), Vector2(-3, 15), Vector2(-3, 19), Vector2(-10, 19)]), st_d)    # legs
	draw_colored_polygon(PackedVector2Array([Vector2(3, 15), Vector2(9, 15), Vector2(10, 19), Vector2(3, 19)]), st_d)
	Art.ellipse(self, Vector2(-4, 0.5), 1.4, 1.4, rune)      # glowing eyes peering up
	Art.ellipse(self, Vector2(4, 0.5), 1.4, 1.4, rune)

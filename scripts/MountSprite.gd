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
	var roll := _t * 9.0
	# Rail the wheels ride on.
	draw_rect(Rect2(-18, 8.0, 36, 2.0), Color("#5f636b"))
	draw_rect(Rect2(-18, 9.8, 36, 1.0), Color("#363941"))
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


## Bouncy slime the player rides on top of (blob bulges below the feet).
func _draw_slime() -> void:
	var bob := sin(_t * 7.0) * 1.6
	var c := Color(0.38, 0.86, 0.42, 0.85)
	draw_circle(Vector2(-4, 5), 8.0 + bob, c)
	draw_circle(Vector2(4, 5), 8.0 + bob, c)
	draw_circle(Vector2(0, 6), 9.5 + bob, c)
	draw_circle(Vector2(-4, 3), 1.5, Color(0.05, 0.12, 0.05))   # eyes
	draw_circle(Vector2(4, 3), 1.5, Color(0.05, 0.12, 0.05))
	draw_circle(Vector2(-5, 1), 2.0, Color(0.75, 1.0, 0.8, 0.5))# shine


## Flapping membrane wings on the player's back, up at torso/shoulder height.
func _draw_bat() -> void:
	var flap := sin(_t * 16.0) * 5.0
	var w := Color("#4a2f5e")
	var wd := Color("#321f44")
	draw_colored_polygon(PackedVector2Array([
		Vector2(-2, -16), Vector2(-16, -21 - flap), Vector2(-18, -8), Vector2(-3, -9)]), w)
	draw_colored_polygon(PackedVector2Array([
		Vector2(2, -16), Vector2(16, -21 - flap), Vector2(18, -8), Vector2(3, -9)]), w)
	draw_line(Vector2(-3, -13), Vector2(-16, -20 - flap), wd, 1.0)
	draw_line(Vector2(3, -13), Vector2(16, -20 - flap), wd, 1.0)


## Stout stone golem the player rides on the shoulders of (body below the feet).
func _draw_golem() -> void:
	var st := Color("#6b6e76")
	var sd := Color("#3f4248")
	draw_rect(Rect2(-13, 0, 26, 16), st)                  # torso below the feet
	draw_rect(Rect2(-13, 0, 26, 3), st.lightened(0.18))   # shoulders (player stands here)
	draw_rect(Rect2(-16, 4, 5, 12), sd)                   # arms
	draw_rect(Rect2(11, 4, 5, 12), sd)
	draw_rect(Rect2(-11, 15, 7, 4), sd)                   # feet
	draw_rect(Rect2(4, 15, 7, 4), sd)
	draw_circle(Vector2(-4, 4), 1.7, Color(0.4, 1.6, 1.4))# glowing eyes
	draw_circle(Vector2(4, 4), 1.7, Color(0.4, 1.6, 1.4))

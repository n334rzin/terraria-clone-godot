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


func setup(player) -> void:
	_player = player
	# Anchor at the player's foot-centre so the mount sits under/around the body, not at
	# the player's top-left origin (which made the cart float off to the side).
	position = Vector2(float(player.W) * 0.5, float(player.H))


func _ready() -> void:
	z_index = -1   # relative → behind the player's body (the rider sits on top / inside)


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
		"log_cart": _draw_cart()
		"slime":    _draw_slime()
		"bat":      _draw_bat()
		"golem":    _draw_golem()


## Wooden ore-cart: a box that wraps the player's lower body (rim above the feet) with
## spinning wheels on the ground below — so the player rides INSIDE it.
func _draw_cart() -> void:
	var wood := Color("#7a4a22")
	var dark := Color("#4a2a12")
	var roll := _t * 9.0
	draw_rect(Rect2(-11, -8, 22, 12), wood)               # box straddling the feet
	draw_rect(Rect2(-11, -8, 22, 2), wood.lightened(0.25))# top rim
	draw_rect(Rect2(-11, -8, 2, 12), dark)                # left wall
	draw_rect(Rect2(9, -8, 2, 12), dark)                  # right wall
	draw_rect(Rect2(-11, 2, 22, 2), dark)                 # floor
	for wx: float in [-7.0, 7.0]:
		var c := Vector2(wx, 6)
		draw_circle(c, 3.4, Color("#2a2a2a"))
		draw_circle(c, 1.5, Color("#9a9aa0"))
		var sp := Vector2(cos(roll), sin(roll)) * 2.7
		draw_line(c - sp, c + sp, Color("#555555"), 1.0)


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

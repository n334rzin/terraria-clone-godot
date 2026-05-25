## MountSprite.gd
## Procedural pixel-art for the active mount, drawn UNDER/BEHIND the player so you can
## actually see what you're riding. Created + driven by MountManager; added as a child
## of the Player (so it follows automatically). z behind the player, animates idle.
extends Node2D

var mount_type : String = ""
var level : int = 0
var _t : float = 0.0
var _face : float = 1.0
var _player


func setup(player) -> void:
	_player = player


func _ready() -> void:
	z_index = -1   # relative → behind the player's body (the rider sits on top)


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
	match mount_type:
		"log_cart": _draw_cart()
		"slime":    _draw_slime()
		"bat":      _draw_bat()
		"golem":    _draw_golem()


## Wooden ore-cart with spinning wheels under the player's feet.
func _draw_cart() -> void:
	var wood := Color("#7a4a22")
	var dark := Color("#4a2a12")
	var roll := _t * 9.0
	draw_rect(Rect2(-11, 9, 22, 9), wood)
	draw_rect(Rect2(-11, 9, 22, 2), wood.lightened(0.25))
	draw_rect(Rect2(-11, 9, 2, 9), dark)
	draw_rect(Rect2(9, 9, 2, 9), dark)
	for wx: float in [-7.0, 7.0]:
		var c := Vector2(wx, 19)
		draw_circle(c, 3.2, Color("#2a2a2a"))
		draw_circle(c, 1.4, Color("#9a9aa0"))
		var sp := Vector2(cos(roll), sin(roll)) * 2.6
		draw_line(c - sp, c + sp, Color("#555555"), 1.0)


## Bouncy slime blob that squishes as it idles.
func _draw_slime() -> void:
	var bob := sin(_t * 7.0) * 1.6
	var c := Color(0.38, 0.86, 0.42, 0.85)
	draw_circle(Vector2(-3, 15), 8.0 + bob, c)
	draw_circle(Vector2(3, 15), 8.0 + bob, c)
	draw_circle(Vector2(0, 15), 9.5 + bob, c)
	draw_circle(Vector2(-3 + _face, 13), 1.4, Color(0.05, 0.12, 0.05))
	draw_circle(Vector2(4 + _face, 13), 1.4, Color(0.05, 0.12, 0.05))
	draw_circle(Vector2(-4, 11), 2.0, Color(0.75, 1.0, 0.8, 0.5))


## Flapping membrane wings behind the player's shoulders (a flying mount).
func _draw_bat() -> void:
	var flap := sin(_t * 16.0) * 5.0
	var w := Color("#4a2f5e")
	var wd := Color("#321f44")
	draw_colored_polygon(PackedVector2Array([
		Vector2(-2, -4), Vector2(-15, -9 - flap), Vector2(-17, 3), Vector2(-3, 3)]), w)
	draw_colored_polygon(PackedVector2Array([
		Vector2(2, -4), Vector2(15, -9 - flap), Vector2(17, 3), Vector2(3, 3)]), w)
	draw_line(Vector2(-3, 0), Vector2(-15, -8 - flap), wd, 1.0)
	draw_line(Vector2(3, 0), Vector2(15, -8 - flap), wd, 1.0)


## Stout stone golem the player rides on.
func _draw_golem() -> void:
	var st := Color("#6b6e76")
	var sd := Color("#3f4248")
	draw_rect(Rect2(-13, 6, 26, 14), st)
	draw_rect(Rect2(-13, 6, 26, 3), st.lightened(0.18))
	draw_rect(Rect2(-16, 9, 5, 12), sd)   # arms
	draw_rect(Rect2(11, 9, 5, 12), sd)
	draw_rect(Rect2(-11, 18, 7, 4), sd)   # feet
	draw_rect(Rect2(4, 18, 7, 4), sd)
	draw_circle(Vector2(-4, 5), 1.6, Color(0.4, 1.6, 1.4))   # glowing eyes
	draw_circle(Vector2(4, 5), 1.6, Color(0.4, 1.6, 1.4))

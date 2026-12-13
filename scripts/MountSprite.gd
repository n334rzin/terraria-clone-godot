## MountSprite.gd
## Procedural pixel-art for the active mount, so you can actually see what you're riding.
## Created + driven by MountManager; added as a child of the Player. The player node's
## ORIGIN is its top-left (collision centred at (W/2,H/2), feet at (W/2,H)), so on setup
## we move this sprite to the player's FOOT-CENTRE and draw everything around (0,0)=feet.
extends Node2D

var mount_type : String = ""
var level : int = 0
# Evolution tier (0,1,2,3): a higher tier renders a BIGGER / more-equipped / flashier
# version of the SAME mount, so the rider clearly SEES the upgrade each time it ticks up.
# Tier 0 is byte-identical to the original art (no upgrades). Tier 3 is the "maxed" look
# with HDR glow accents (the project runs hdr_2d so >1.0 colours bloom). MountManager
# passes this based on the PLAYER's level; it defaults to 0 so nothing breaks if unset.
var tier : int = 0
var _t : float = 0.0
var _face : float = 1.0
var _travel := 0.0
var _last_x := 0.0
const CART_LIFT := 10.5
const GOLEM_LIFT := 19.0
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
	_last_x = _player.global_position.x
	if which == "back" and player.has_method("bind_mount_visual"):
		player.bind_mount_visual(self)


## Ground line is the bottom of the mount. The rider uses this same geometry
## rather than burying the entire mount underneath opaque terrain.
func rider_height() -> float:
	match mount_type:
		"log_cart":
			return 12.0 + 0.6 * sin(_travel * 0.23)
		"slime":
			return _gel_height() * 1.58 - 4.0
		"golem":
			return GOLEM_LIFT - 6.0 + sin(_travel * 0.33)
	return 0.0


func _gel_height() -> float:
	return (8.5 - sin(_t * 7.0) * 1.3) * (1.0 + 0.16 * float(tier))


func _ready() -> void:
	# Use the same ambient-only lighting as the rider. Additive illumination
	# from the carry light would bleach the animated eyes and metal trim.
	light_mask = 0
	# back → behind the player's body; front → in front of it (rider sits inside).
	z_index = 1 if layer == "front" else -1


## Set the active mount. `new_tier` (0,1,2,3) selects the evolution look; it is optional and
## defaults to 0 so existing two-arg callers render exactly as before.
func set_mount(t: String, lvl: int, new_tier: int = 0) -> void:
	if _player != null and mount_type != t:
		_last_x = _player.global_position.x
	mount_type = t
	level = lvl
	tier = new_tier
	visible = (t != "")
	queue_redraw()


## Update only the evolution tier (0,1,2,3) (e.g. when the player levels up mid-ride).
func set_tier(new_tier: int) -> void:
	tier = new_tier
	queue_redraw()


func _process(dt: float) -> void:
	if mount_type == "":
		return
	_t += dt
	if _player != null:
		# Wheels and legs stop at rest, reverse correctly and do not spin on a warp.
		modulate = _player.ambient_gain
		var dx: float = _player.global_position.x - _last_x
		_last_x = _player.global_position.x
		if absf(dx) < 64.0:
			_travel += dx
		if absf(_player.velocity.x) > 6.0:
			_face = signf(_player.velocity.x)
	queue_redraw()


func _draw() -> void:
	# (0,0) is the player's foot-centre: -y is up into the body, +y is the ground below.
	# `tier` (0,1,2,3) is threaded into each per-mount draw so higher tiers add upgrades;
	# tier 0 is the original art unchanged, tier 3 is the maxed/glowing look.
	var t: int = clampi(tier, 0, 3)
	match mount_type:
		"log_cart":
			if layer == "front": _draw_cart_front(t)
			else:                _draw_cart_back(t)
		"slime":    if layer == "back": _draw_slime(t)
		"bat":      if layer == "back": _draw_bat(t)
		"golem":    if layer == "back": _draw_golem(t)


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
# Tier-3 accents: warm gold trim + an HDR ember glow (values >1.0 bloom under hdr_2d).
const _CART_GOLD   := Color("#e8b54a")
const _CART_GOLD_L := Color("#ffe27a")
const _CART_EMBER  := Color(1.7, 0.85, 0.35)   # HDR — blooms as a glowing rim/trim

func _draw_cart_back(tier: int = 0) -> void:
	# Lift the whole cart so the wheels sit on the ground line (the player's feet, at 0)
	# instead of sinking into the dirt below it. No rail — the cart rides on open ground.
	draw_set_transform(Vector2(0, -CART_LIFT))
	var roll := _travel / 4.3
	# Far rim of the tub — a sliver behind the rider for depth.
	draw_rect(Rect2(-14, -12.0, 28, 2.2), _CART_WOOD_D)
	# T1+: a heavier reinforced under-frame brace spanning the wheels.
	if tier >= 1:
		draw_rect(Rect2(-12.5, 2.4, 25, 1.4), _CART_STEEL_D)
		draw_rect(Rect2(-12.5, 2.4, 25, 0.5), _CART_STEEL)
	# Axle + the two spoked steel wheels.
	draw_rect(Rect2(-9, 4.6, 18, 1.8), _CART_STEEL_D)
	for wx: float in [-8.5, 8.5]:
		_cart_wheel(Vector2(wx, 6.2), roll, tier)
	# T2+: a swinging lantern hung off the rear corner, casting a warm glow. At T3 the
	# flame burns HDR-bright (blooms) with a wider halo — a beacon on a maxed war-cart.
	if tier >= 2:
		var sway: float = sin(_t * 2.4) * 1.6
		var lc: Vector2 = Vector2(-15.5 + sway, -6.0)
		draw_line(Vector2(-13.5, -11.0), lc + Vector2(0, -2.2), _CART_STEEL_D, 1.0)  # hook arm
		var halo_r: float = 4.2 if tier < 3 else 6.0
		var halo: Color = Color(1.0, 0.8, 0.35, 0.22) if tier < 3 else Color(_CART_EMBER.r, _CART_EMBER.g, _CART_EMBER.b, 0.30)
		var pane: Color = Color(1.0, 0.84, 0.4) if tier < 3 else _CART_EMBER
		Art.ellipse(self, lc, halo_r, halo_r, halo)                                  # glow halo
		draw_rect(Rect2(lc.x - 1.6, lc.y - 2.2, 3.2, 4.4), _CART_STEEL_D)            # lantern frame
		draw_rect(Rect2(lc.x - 1.0, lc.y - 1.6, 2.0, 3.2), pane)                     # flame pane
		draw_rect(Rect2(lc.x - 1.6, lc.y - 2.6, 3.2, 0.7), _CART_STEEL_L if tier < 3 else _CART_GOLD_L)  # lantern cap
	# T3: an ornate glowing under-frame trim spanning the wheels — the cart reads "maxed".
	if tier >= 3:
		draw_rect(Rect2(-13.5, 3.9, 27, 0.7), _CART_EMBER)        # hot glowing belly trim (blooms)
		draw_rect(Rect2(-13.5, 2.2, 27, 0.6), _CART_GOLD)         # gold band above it

## One steel cart wheel: dark iron tyre, bright hub, four spokes spun by `roll`.
## At tier 1+ the wheel gains extra spokes (8) and a ring of rim bolts so the cart
## reads as more heavily engineered; at tier 3 the hub turns to glowing gold so the
## maxed wheels catch the eye even while spinning. Tier 0 is unchanged.
func _cart_wheel(c: Vector2, roll: float, tier: int = 0) -> void:
	draw_circle(c, 4.3, _CART_STEEL_D)            # tyre rim
	draw_circle(c, 3.4, Color("#26282e"))         # iron tread
	if tier <= 0:
		# Original four spokes — kept verbatim so tier 0 is byte-identical.
		for k in range(4):
			var a := roll + float(k) * (PI * 0.5)
			draw_line(c, c + Vector2(cos(a), sin(a)) * 3.1, _CART_STEEL, 1.0)
	else:
		# T1+: eight spokes + a ring of rim bolts → a more heavily engineered wheel.
		var spoke_col: Color = _CART_STEEL if tier < 3 else _CART_GOLD
		for k in range(8):
			var a := roll + float(k) * (PI * 0.25)
			draw_line(c, c + Vector2(cos(a), sin(a)) * 3.1, spoke_col, 1.0)
		for k in range(8):
			var ba: float = roll * 0.5 + float(k) * (PI * 0.25)
			draw_circle(c + Vector2(cos(ba), sin(ba)) * 3.8, 0.5, _CART_STEEL_L if tier < 3 else _CART_GOLD_L)
	if tier >= 3:
		# T3: a glowing gold hub (HDR halo blooms) — the centrepiece of the maxed wheel.
		draw_circle(c, 2.4, Color(_CART_EMBER.r, _CART_EMBER.g, _CART_EMBER.b, 0.30))
		draw_circle(c, 1.7, _CART_GOLD)           # gold hub
		draw_circle(c, 0.8, _CART_GOLD_L)         # bright hub shine
	else:
		draw_circle(c, 1.7, _CART_STEEL)          # hub
		draw_circle(c, 0.8, _CART_STEEL_L)        # hub shine

func _draw_cart_front(tier: int = 0) -> void:
	draw_set_transform(Vector2(0, -CART_LIFT))   # match the back layer's lift (wheels on the ground)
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
	# T1+: a riveted steel armour plate bolted across the cart face for a tougher look.
	if tier >= 1:
		draw_rect(Rect2(-12.5, -6.0, 25, 5.0), _CART_STEEL)
		draw_rect(Rect2(-12.5, -6.0, 25, 1.2), _CART_STEEL_L)     # plate highlight
		draw_rect(Rect2(-12.5, -1.6, 25, 0.7), _CART_STEEL_D)     # plate shadow line
		for i in range(-3, 4):                                    # plate rivets
			draw_circle(Vector2(float(i) * 3.6, -5.2), 0.7, _CART_STEEL_L)
			draw_circle(Vector2(float(i) * 3.6, -1.9), 0.7, _CART_STEEL_D)
	# Lower steel band.
	draw_rect(Rect2(-11, 1.4, 22, 1.5), _CART_STEEL_D)
	# Steel top band (rim) with a shine + shadow line, then rivets along it.
	draw_rect(Rect2(-14, -12.2, 28, 3.0), _CART_STEEL)
	draw_rect(Rect2(-14, -12.2, 28, 1.0), _CART_STEEL_L)
	draw_rect(Rect2(-14, -9.8, 28, 0.8), _CART_STEEL_D)
	# T1+ packs the rim with twice the rivets; tier 0 keeps the original 7.
	if tier >= 1:
		for i in range(-7, 8):
			draw_circle(Vector2(float(i) * 1.9, -10.6), 0.7, _CART_STEEL_L)
	else:
		for i in range(-3, 4):
			draw_circle(Vector2(float(i) * 4.0, -10.6), 0.85, _CART_STEEL_L)
	# T2: a spiked steel crest ridge crowning the rim — the fully kitted war-cart.
	if tier >= 2:
		for i in range(-3, 4):
			var sx: float = float(i) * 4.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(sx - 1.4, -12.2), Vector2(sx, -15.4), Vector2(sx + 1.4, -12.2)]),
				_CART_STEEL_L if i % 2 == 0 else _CART_STEEL)


## Bouncy translucent slime the player rides on top of: a squash-and-stretch gel blob
## (below the feet) with an inner core, a glossy shine, rising bubbles + a cute face.
func _draw_slime(tier: int = 0) -> void:
	# Higher tiers grow a bigger, glossier blob. `gs` scales the silhouette; `glo` boosts
	# the gloss/colour. Both are 1.0 at tier 0 so the original art is untouched.
	var gs: float = 1.0 + 0.16 * float(tier)
	var sq := sin(_t * 7.0)                       # bounce (squash ↔ stretch)
	var rx := (13.0 + sq * 1.6) * gs
	var ry := _gel_height()
	var cy := -ry
	# Tier 1+ deepens the gel saturation/opacity so it reads as denser, glossier goo.
	var body: Color = Color(0.40, 0.88, 0.46, 0.82)
	if tier >= 1:
		body = Color(0.42, 0.95, 0.52, 0.88)
	Art.ellipse(self, Vector2(0, cy + ry * 0.7), rx * 0.9, ry * 0.4, Color(0, 0, 0, 0.18))    # ground shadow
	Art.ellipse(self, Vector2(0, cy), rx, ry, Color(0.24, 0.60, 0.30, 0.85))                  # gel rim
	Art.ellipse(self, Vector2(0, cy - 0.5), rx * 0.9, ry * 0.86, body)                        # gel body
	Art.ellipse(self, Vector2(rx * 0.18, cy + ry * 0.26), rx * 0.5, ry * 0.42, Color(0.20, 0.48, 0.26, 0.4))  # inner core
	Art.ellipse(self, Vector2(-rx * 0.34, cy - ry * 0.44), rx * 0.26, ry * 0.3, Color(0.74, 1.0, 0.76, 0.55)) # glossy shine
	# T1+: a second broad sheen smear for a wetter, glassier surface.
	if tier >= 1:
		Art.ellipse(self, Vector2(rx * 0.30, cy - ry * 0.30), rx * 0.34, ry * 0.18, Color(0.86, 1.0, 0.88, 0.45))
	var bubbles: int = 3 + tier                   # more rising bubbles as it grows
	for i in range(bubbles):
		var bx := (float(i) - float(bubbles - 1) * 0.5) * rx * 0.42
		var by := cy + sin(_t * 3.0 + float(i) * 1.7) * 2.0
		Art.ellipse(self, Vector2(bx, by), 1.1, 1.1, Color(0.74, 1.0, 0.78, 0.4))
	# T2: a small glowing core nucleus deep in the gel — an "elite" slime.
	if tier >= 2:
		var pulse: float = 0.5 + 0.5 * sin(_t * 4.0)
		Art.ellipse(self, Vector2(0, cy + ry * 0.1), rx * 0.22, ry * 0.22, Color(0.7, 1.0, 0.8, 0.35 + pulse * 0.3))
		Art.ellipse(self, Vector2(0, cy + ry * 0.1), rx * 0.10, ry * 0.10, Color(0.95, 1.0, 0.95, 0.8))
	Art.eye(self, Vector2(-3.6, cy - 1.4), 1.5, Vector2(_face, 0.2))                           # cute eyes
	Art.eye(self, Vector2(3.6, cy - 1.4), 1.5, Vector2(_face, 0.2))
	draw_line(Vector2(-2.6, cy + 2.2), Vector2(2.6, cy + 2.2), Color(0.10, 0.26, 0.13, 0.6), 1.0)  # mouth


## A small bat clinging to the player's upper back with two scalloped membrane wings on
## finger-bones that flap. Little ears + glowing eyes sell the creature.
func _draw_bat(tier: int = 0) -> void:
	var flap := sin(_t * 15.0)
	var memb   := Color("#5a3a72")
	var memb_d := Color("#3c2452")
	var bone   := Color("#2a1838")
	var fur    := Color("#46305c")
	# Higher tiers grow a bigger creature with a longer wingspan. `bs` scales the body,
	# `ws` the wing reach; both are 1.0 at tier 0 (multiply-by-one is exact → unchanged).
	var bs: float = 1.0 + 0.18 * float(tier)
	var ws: float = 1.0 + 0.28 * float(tier)
	Art.ellipse(self, Vector2(0, -12.5), 3.0 * bs, 4.4 * bs, fur)        # body
	Art.ellipse(self, Vector2(0, -16.2), 2.3 * bs, 2.1 * bs, fur)        # head
	draw_colored_polygon(PackedVector2Array([Vector2(-2.2, -17.4), Vector2(-1.0, -20.6), Vector2(0.2, -17.6)]), fur)  # ear
	draw_colored_polygon(PackedVector2Array([Vector2(2.2, -17.4), Vector2(1.0, -20.6), Vector2(-0.2, -17.6)]), fur)
	# T2: a small membrane tail tucked under the body.
	if tier >= 2:
		draw_colored_polygon(PackedVector2Array([
			Vector2(-1.6, -8.6), Vector2(1.6, -8.6), Vector2(0, -4.6 + flap * 1.0)]), memb_d)
	Art.eye(self, Vector2(-1.0, -16.4), 0.7, Vector2(0, 0), Color(1.0, 0.85, 0.25))
	Art.eye(self, Vector2(1.0, -16.4), 0.7, Vector2(0, 0), Color(1.0, 0.85, 0.25))
	for sx: float in [-1.0, 1.0]:
		var sho := Vector2(sx * 2.4, -13.5)
		var wrist := Vector2(sx * 16.0 * ws, -19.0 - flap * 5.0)
		var f1 := Vector2(sx * 13.0 * ws, -13.0 - flap * 3.0)
		var f2 := Vector2(sx * 11.0 * ws, -8.5 + flap * 1.5)
		var low := Vector2(sx * 6.0, -9.0)
		if tier <= 0:
			# Original three-finger wing, untouched.
			draw_colored_polygon(PackedVector2Array([sho, wrist, f1, f2, low]), memb)
			draw_colored_polygon(PackedVector2Array([sho, wrist, f1]), memb_d)   # upper-panel shade
			draw_line(sho, wrist, bone, 1.4)        # arm bone
			draw_line(sho, f1, bone, 1.0)           # finger
			draw_line(sho, f2, bone, 1.0)
		else:
			# T1+: an extra finger (f0) above the wrist makes a broader, more elaborate
			# scalloped membrane — a fourth panel + bone.
			var f0 := Vector2(sx * 14.5 * ws, -16.5 - flap * 4.2)
			draw_colored_polygon(PackedVector2Array([sho, f0, wrist, f1, f2, low]), memb)
			draw_colored_polygon(PackedVector2Array([sho, f0, wrist, f1]), memb_d)   # upper-panel shade
			draw_line(sho, wrist, bone, 1.4)        # arm bone
			draw_line(sho, f0, bone, 1.0)           # extra finger
			draw_line(sho, f1, bone, 1.0)           # finger
			draw_line(sho, f2, bone, 1.0)
			# T2: claw tips at the wing fingers for a fiercer silhouette.
			if tier >= 2:
				draw_line(f0, f0 + Vector2(sx * 1.8, -1.2), bone, 1.0)
				draw_line(wrist, wrist + Vector2(sx * 2.0, -1.0), bone, 1.0)


## A stout faceted stone golem the player rides on the shoulders of (body below the feet):
## blocky torso with lit/shadow facets, cracks, glowing runes, moss, heavy fists + eyes.
func _draw_golem(tier: int = 0) -> void:
	draw_set_transform(Vector2(0, -GOLEM_LIFT))
	var gait := sin(_travel * 0.165)
	var st   := Color("#73757e")
	var st_d := Color("#43454c")
	var st_l := Color("#9a9da7")
	var moss := Color("#5a7a3a")
	var rune := Color(0.4, 1.14, 1.08)
	# T1+: bulkier mass — broad stone pauldrons behind the shoulders widen the silhouette.
	# Drawn FIRST so the torso/arms layer over their inner edge. Tier 0 skips this entirely.
	if tier >= 1:
		for sx: float in [-1.0, 1.0]:
			draw_colored_polygon(PackedVector2Array([
				Vector2(sx * 9.0, 0.0), Vector2(sx * 16.5, 1.0),
				Vector2(sx * 15.0, 6.5), Vector2(sx * 9.5, 5.5)]), st_d)
			draw_colored_polygon(PackedVector2Array([
				Vector2(sx * 9.0, 0.0), Vector2(sx * 16.5, 1.0), Vector2(sx * 15.5, 2.6)]), st_l)
	for sx: float in [-1.0, 1.0]:                 # heavy arms + fists (behind the torso)
		var hand := Vector2(sx * 15.0 - gait * 1.5, 14.5 + sx * gait * 1.6)
		Art.limb(self, Vector2(sx * 11.5, 2.0), hand, 4.0, st_d)
		Art.ellipse(self, hand, 3.8, 3.4, st)
		Art.ellipse(self, hand - Vector2(0, 1.6), 2.3, 0.8, st_l)
	draw_colored_polygon(PackedVector2Array([Vector2(-12, 1), Vector2(12, 1), Vector2(10, 16), Vector2(-10, 16)]), st)       # torso
	draw_colored_polygon(PackedVector2Array([Vector2(-12, 1), Vector2(12, 1), Vector2(11, 4), Vector2(-11, 4)]), st_l)       # lit shoulder slab
	draw_colored_polygon(PackedVector2Array([Vector2(3, 2), Vector2(10, 1.5), Vector2(9, 16), Vector2(3, 16)]), st_d)        # shadow facet
	# T1+: jagged stone spikes erupting from the shoulders/back — spikier profile.
	if tier >= 1:
		for spk: Array in [[-10.5, 1.5, -3.2], [10.5, 1.5, 3.2], [-6.0, 1.0, -1.6], [6.0, 1.0, 1.6]]:
			var bx: float = spk[0]
			var by: float = spk[1]
			var tipdx: float = spk[2]
			draw_colored_polygon(PackedVector2Array([
				Vector2(bx - 1.6, by), Vector2(bx + 1.6, by), Vector2(bx + tipdx, by - 5.5)]), st_d)
			draw_colored_polygon(PackedVector2Array([
				Vector2(bx - 1.6, by), Vector2(bx + tipdx, by - 5.5), Vector2(bx - 0.2, by - 1.0)]), st)
	draw_line(Vector2(-6, 4), Vector2(-3, 11), st_d, 1.0)    # cracks
	draw_line(Vector2(-3, 11), Vector2(-5, 15), st_d, 1.0)
	draw_line(Vector2(5, 5), Vector2(3, 12), st_d, 1.0)
	Art.ellipse(self, Vector2(-9, 2.5), 2.0, 1.2, moss)      # moss tufts
	Art.ellipse(self, Vector2(7, 2.5), 2.4, 1.3, moss)
	draw_line(Vector2(-2, 8), Vector2(2, 10), rune, 1.0)     # glowing rune
	Art.ellipse(self, Vector2(-2, 8), 1.0, 1.0, rune)
	Art.ellipse(self, Vector2(2, 10), 1.0, 1.0, rune)
	# T1+: extra glowing runes carved across the chest; T2 pulses brighter + adds a halo.
	if tier >= 1:
		var glow: Color = rune
		if tier >= 2:
			glow = Color(0.48, 1.12, 1.02) * (1.0 + 0.10 * sin(_t * 3.5))
		draw_line(Vector2(-6, 7), Vector2(-4, 12), glow, 1.0)
		draw_line(Vector2(6, 6), Vector2(4, 11), glow, 1.0)
		Art.ellipse(self, Vector2(-5, 9.5), 0.9, 0.9, glow)
		Art.ellipse(self, Vector2(5, 8.5), 0.9, 0.9, glow)
		if tier >= 2:                              # core glow bloom in the chest
			Art.ellipse(self, Vector2(0, 9), 3.4, 3.4, Color(0.4, 1.5, 1.4, 0.22))
			Art.ellipse(self, Vector2(0, 9), 1.3, 1.3, Color(0.7, 1.9, 1.8, 0.9))
	for side: float in [-1.0, 1.0]:
		var lift := maxf(0.0, side * gait * 2.5)
		var foot := Vector2(6.5 * side + cos(_travel * 0.165) * side * 2.0, 19.0 - lift)
		draw_rect(Rect2(foot.x - 3.5, foot.y - 4.0, 7.0, 4.0), st_d)
		draw_rect(Rect2(foot.x - 3.5, foot.y - 2.0, 7.0, 1.0), st)
	Art.ellipse(self, Vector2(-4, 0.5), 1.4, 1.4, rune)      # glowing eyes peering up
	Art.ellipse(self, Vector2(4, 0.5), 1.4, 1.4, rune)

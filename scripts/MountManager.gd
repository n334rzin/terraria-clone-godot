## MountManager.gd
## Press G to mount/dismount using the selected mount item. While mounted the
## player gains stat bonuses (move/jump/defense/maxHP) that scale with the
## mount's level. Mounts gain XP while the player moves; L2 at 100, L3 at 300.

class_name MountManager
extends Node

# type → per-level [move_bonus, jump_bonus, defense, maxhp]
const STATS := {
	"log_cart": [ [0.25, 0.00, 0, 0], [0.40, 0.10, 0, 0], [0.55, 0.20, 0, 0] ],
	"slime":    [ [0.20, 0.30, 0, 0], [0.30, 0.45, 0, 0], [0.40, 0.60, 0, 0] ],
	"bat":      [ [0.50, 0.40, 0, 0], [0.70, 0.55, 2, 0], [0.90, 0.70, 4, 0] ],
	"golem":    [ [0.10, 0.00, 6, 20],[0.15, 0.00, 10, 40],[0.20, 0.00, 16, 60] ],
}
const L2_XP := 100.0
const L3_XP := 300.0

var _player    : Player
var _inventory : Inventory

var active_type : String = ""
var _xp : Dictionary = {}     # type → accumulated XP
var _sprite                   # MountSprite (back) — drawn BEHIND the player
var _sprite_front             # MountSprite (front) — drawn IN FRONT (cart near wall)
var _shown_tier : int = -1    # player-level tier last pushed to the sprites (-1 = none yet)


## Player-level → mount visual TIER. The mount sprite upgrades its look as the player
## levels up (independent of the mount's own XP "level"): tier 0 below lvl 8, tier 1 for
## levels 8–15, tier 2 from 16 up. Reads the player's level (Player.player_level, which
## mirrors QuestSystem and is updated on Events.level_up / set_level).
func _player_tier() -> int:
	var lvl : int = 1
	if _player != null:
		lvl = int(_player.player_level)
	if lvl >= 16:
		return 2
	if lvl >= 8:
		return 1
	return 0


## Lazily create the mount visuals as children of the player (so they follow + sort with
## it). Two layers so a cart can wrap the rider: a back half (wheels/interior, z=-1) and a
## front half (near wall, z=+1) with the player's body sandwiched between them.
func _ensure_sprite() -> void:
	if is_instance_valid(_sprite) and is_instance_valid(_sprite_front):
		return
	var src := load("res://scripts/MountSprite.gd") as GDScript
	_sprite = src.new()
	_sprite.setup(_player, "back")
	_player.add_child(_sprite)
	_sprite_front = src.new()
	_sprite_front.setup(_player, "front")
	_player.add_child(_sprite_front)


## Push the current mount + level + player-level tier to BOTH layers.
func _refresh_sprites() -> void:
	var tier : int = _player_tier()
	_shown_tier = tier
	if is_instance_valid(_sprite):
		_sprite.set_mount(active_type, _level(), tier)
	if is_instance_valid(_sprite_front):
		_sprite_front.set_mount(active_type, _level(), tier)


func setup(player: Player, inv: Inventory) -> void:
	_player    = player
	_inventory = inv
	# Upgrade the mount's look when the player levels up: re-push the tier if it changed
	# (only matters while mounted; _ensure_sprite/_refresh_sprites are no-ops otherwise).
	if Events.has_signal("level_up") and not Events.level_up.is_connected(_on_player_level_up):
		Events.level_up.connect(_on_player_level_up)


## On player level-up, rebuild the mount visuals if the player-level TIER changed.
func _on_player_level_up(_new_level: int) -> void:
	if active_type == "":
		return
	if _player_tier() != _shown_tier:
		_refresh_sprites()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mount"):
		if active_type != "":
			_dismount()
		else:
			_try_mount()


func _try_mount() -> void:
	var id := _inventory.selected_item()
	var def := Items.get_item(id)
	var mtype: String = def.get("mount_type", "")
	if mtype == "" or not STATS.has(mtype):
		Events.toast.emit("Selecione uma montaria para usar (G)", Color("#cccccc"))
		return
	active_type = mtype
	_apply()
	_ensure_sprite()
	_refresh_sprites()
	Events.toast.emit("Montou: " + Items.item_name(id), Color("#aaffaa"))


func _dismount() -> void:
	active_type = ""
	_shown_tier = -1          # next mount re-pushes the player-level tier from scratch
	_player.mount_move_mult = 1.0
	_player.mount_jump_mult = 1.0
	_player.mount_defense   = 0.0
	_player.mount_maxhp     = 0
	if is_instance_valid(_sprite):
		_sprite.set_mount("", 0)
	if is_instance_valid(_sprite_front):
		_sprite_front.set_mount("", 0)
	Events.toast.emit("Desmontou", Color("#cccccc"))


func _level() -> int:
	var xp: float = _xp.get(active_type, 0.0)
	if xp >= L3_XP: return 2
	if xp >= L2_XP: return 1
	return 0


func _apply() -> void:
	var s: Array = STATS[active_type][_level()]
	_player.mount_move_mult = 1.0 + float(s[0])
	_player.mount_jump_mult = 1.0 + float(s[1])
	_player.mount_defense   = float(s[2])
	_player.mount_maxhp     = int(s[3])


func _process(dt: float) -> void:
	if active_type == "" or _player == null:
		return
	# Gain XP while actually moving
	if absf(_player.velocity.x) > 10.0:
		var before := _level()
		_xp[active_type] = float(_xp.get(active_type, 0.0)) + dt * 12.0
		if _level() != before:
			_apply()
			_refresh_sprites()   # re-push level + current player-level tier to both layers
			Events.toast.emit("Montaria evoluiu para nível %d!" % (_level() + 1), Color("#ffe566"))

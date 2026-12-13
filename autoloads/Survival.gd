## Survival.gd — Autoload singleton
## Hunger + thirst survival meters. Deplete gently while a run is active; refilled
## by eating food (Survival.eat) and drinking/standing in water (Survival.drink).
## Broadcasts changes on the Events bus (hunger_changed / thirst_changed) so the HUD
## can render the bars. The Player reads is_starving()/is_dehydrated() to gate regen
## and apply a mild starvation/dehydration DoT.
extends Node

const MAXV := 100.0

# Depletion rates (per second): hunger drains full→empty in ~12 min, thirst in ~9 min
# (thirst a bit faster, like Terraria/most survival games). MAXV/seconds.
const HUNGER_RATE := MAXV / 720.0   # ~0.139/s  → ~12 min full→empty
const THIRST_RATE := MAXV / 540.0   # ~0.185/s  → ~9 min  full→empty

var hunger : float = MAXV
var thirst : float = MAXV

# --- ADDED: canteen (cantil) --- stored water charges the player carries. The
# canteen item drinks one charge (use_canteen); a rain collector tops it back up
# (refill_canteen). Lives outside hunger/thirst so it survives them hitting zero.
const CANTEEN_MAX := 100.0
const CANTEEN_DRINK_THIRST := 35.0   # thirst restored per sip
const CANTEEN_CHARGE_COST := 34.0    # water spent per sip (~3 sips from full)
var canteen_water : float = 0.0

# Only deplete while a run is live (set by game_started; cleared on game_over/quit).
var _active : bool = false
# Last broadcast (rounded) values, so we only emit on a visible change — not every frame.
var _last_hunger_sent : int = -1
var _last_thirst_sent : int = -1

# id → { "h": hunger restored, "t": thirst restored }. Cooked/meaty dishes fill more
# hunger; juicy foods (fish, berries, stew, jam) also quench some thirst.
const FOOD := {
	"carne":         {"h": 18.0, "t": 0.0},
	"carne_assada":  {"h": 42.0, "t": 0.0},
	"peixe":         {"h": 16.0, "t": 10.0},
	"peixe_assado":  {"h": 38.0, "t": 8.0},
	"peixe_dourado": {"h": 50.0, "t": 18.0},
	"berry":         {"h": 12.0, "t": 14.0},
	"mushroom":      {"h": 10.0, "t": 0.0},
	"ensopado":      {"h": 60.0, "t": 22.0},
	"geleia":        {"h": 30.0, "t": 16.0},
	"honey":         {"h": 20.0, "t": 6.0},
	"tuberculo":     {"h": 26.0, "t": 0.0},
}

# Fallback hunger restore for an unknown/edible id not in FOOD.
const DEFAULT_HUNGER := 8.0


func _ready() -> void:
	Events.game_started.connect(_on_game_started)
	Events.game_over.connect(_on_game_over)
	Events.player_respawned.connect(func(): _active = true)
	Events.quit_to_menu.connect(_on_game_over)


func _on_game_started(_seed: int) -> void:
	restore_state({})


func get_state() -> Dictionary:
	return {"hunger":hunger, "thirst":thirst, "water":canteen_water}


func restore_state(data: Dictionary) -> void:
	hunger = clampf(float(data.get("hunger",MAXV)),0,MAXV)
	thirst = clampf(float(data.get("thirst",MAXV)),0,MAXV)
	canteen_water = clampf(float(data.get("water",0)),0,CANTEEN_MAX)
	_active = true
	# Force a fresh broadcast so the HUD shows the reset values.
	_last_hunger_sent = -1
	_last_thirst_sent = -1
	_emit_hunger()
	_emit_thirst()


func _on_game_over() -> void:
	_active = false


func _process(delta: float) -> void:
	if not _active:
		return
	hunger = clampf(hunger - HUNGER_RATE * delta, 0.0, MAXV)
	thirst = clampf(thirst - THIRST_RATE * delta, 0.0, MAXV)
	_emit_hunger()
	_emit_thirst()


# ── Public API ──────────────────────────────────────────────────────────────────

## Eat a food item by id: restores hunger (and thirst for juicy foods) from FOOD.
## Unknown ids restore a small default amount of hunger so any "edible" still counts.
func eat(item_id: String) -> void:
	var entry: Dictionary = FOOD.get(item_id, {"h": DEFAULT_HUNGER, "t": 0.0})
	hunger = clampf(hunger + float(entry.get("h", DEFAULT_HUNGER)), 0.0, MAXV)
	thirst = clampf(thirst + float(entry.get("t", 0.0)), 0.0, MAXV)
	_emit_hunger()
	_emit_thirst()


## Drink: restores thirst by `amount` (used by the Player while standing in water).
func drink(amount: float) -> void:
	thirst = clampf(thirst + amount, 0.0, MAXV)
	_emit_thirst()


## Use the canteen: if it holds water, sip it (restore thirst), spend a charge and
## report success. Returns false when empty so the Player can toast "cantil vazio".
func use_canteen() -> bool:
	if canteen_water <= 0.0:
		return false
	drink(CANTEEN_DRINK_THIRST)
	canteen_water = clampf(canteen_water - CANTEEN_CHARGE_COST, 0.0, CANTEEN_MAX)
	return true


## Refill the canteen to full (the player interacted with a rain collector).
func refill_canteen() -> void:
	canteen_water = CANTEEN_MAX
	Events.toast.emit("Cantil cheio", Color(0.5, 0.8, 1.0))


func is_starving() -> bool:
	return hunger <= 0.0


func is_dehydrated() -> bool:
	return thirst <= 0.0


## Well-nourished gate for the Player's passive HP regen: eating fills hunger →
## fed → HP may regenerate; let hunger fall below this and regen stops (food, not
## the act of eating, is what heals). Survival itself never touches HP.
func is_fed() -> bool:
	return hunger >= 30.0


# ── Emit helpers (only on a rounded-value change) ────────────────────────────────

func _emit_hunger() -> void:
	var r := int(round(hunger))
	if r != _last_hunger_sent:
		_last_hunger_sent = r
		Events.hunger_changed.emit(hunger, MAXV)


func _emit_thirst() -> void:
	var r := int(round(thirst))
	if r != _last_thirst_sent:
		_last_thirst_sent = r
		Events.thirst_changed.emit(thirst, MAXV)

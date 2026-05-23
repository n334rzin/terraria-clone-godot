## QuestResource.gd
## Strongly-typed quest definition for the "O Eco de Core-9" story line.
##
## A quest groups one or more Objectives of four kinds (COLETAR / FALAR_NPC /
## ATINGIR_PROFUNDIDADE / DERROTAR_CHEFE). StoryManager builds these in code (they
## can also be authored as .tres), tracks their progress, and summarizes the active
## objective into the existing Events.quest_updated({id,title,desc,progress,target,
## done}) dictionary so the legacy HUD displays them with zero new UI.
class_name QuestResource
extends Resource

## The four objective kinds in the design brief.
enum ObjectiveType {
	COLETAR,              ## gather N of an item   -> target = item id, required = amount
	FALAR_NPC,           ## talk to an NPC        -> target = npc id (e.g. "sam")
	ATINGIR_PROFUNDIDADE,## reach a depth         -> required = meters below surface
	DERROTAR_CHEFE,      ## defeat a boss         -> target = boss_id (Events.boss_defeated)
}

## One tracked objective inside a quest. Kept as an inner class so the whole quest
## structure lives in this single file; objectives are built via add_objective().
class Objective extends RefCounted:
	var type: int = 0          ## an ObjectiveType value (0 == COLETAR); set via add_objective()
	var target: String = ""    ## item id / npc id / boss id ("" for depth objectives)
	var required: int = 1      ## amount to collect / meters to reach / 1 for talk+boss
	var progress: int = 0      ## current amount / current meters reached
	var done: bool = false
	var label: String = ""     ## HUD line, e.g. "Coletar 12 Sucata de Ferro"

	func ratio() -> float:
		if required <= 0:
			return 1.0
		return clampf(float(progress) / float(required), 0.0, 1.0)

	## Sets progress and recomputes done. Returns true if it JUST completed.
	func set_progress(value: int) -> bool:
		progress = clampi(value, 0, required)
		if not done and progress >= required:
			done = true
			return true
		return false


@export var id: String = ""
@export var title: String = ""
@export_multiline var description: String = ""
@export var act: int = 0                  ## StoryManager.Act value this quest belongs to
@export var start_beat: String = ""       ## SAM_Companion beat id played when the quest starts
@export var complete_beat: String = ""    ## SAM_Companion beat id played when the quest is done

var objectives: Array = []                ## Array of Objective (untyped for inner-class safety)
var started: bool = false
var completed: bool = false


## Builds and appends an objective; returns it so the caller can tweak it further.
func add_objective(obj_type: ObjectiveType, target_id: String, required_amount: int, label_text: String) -> Objective:
	var o := Objective.new()
	o.type = obj_type
	o.target = target_id
	o.required = maxi(1, required_amount)
	o.label = label_text
	objectives.append(o)
	return o


## The first not-yet-done objective (what the player is currently working on), or
## the last objective if all are done, or null if the quest has none.
func active_objective() -> Objective:
	for o in objectives:
		if not o.done:
			return o
	if objectives.is_empty():
		return null
	return objectives.back()


func is_complete() -> bool:
	for o in objectives:
		if not o.done:
			return false
	return true


## Summarizes the active objective into the legacy Events.quest_updated dict shape.
func to_hud_dict() -> Dictionary:
	var o := active_objective()
	if o == null:
		return { "id": id, "title": title, "desc": description, "progress": 0, "target": 0, "done": completed }
	return {
		"id": id,
		"title": title,
		"desc": o.label if o.label != "" else description,
		"progress": o.progress,
		"target": o.required,
		"done": completed,
	}

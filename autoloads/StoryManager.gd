## StoryManager.gd — Autoload singleton
## ============================================================================
## Narrative spine for "O ECO DE CORE-9".
##
## Owns the three-Act structure, the story flags, and the ordered Core-9 quest
## line (built from QuestResource). It LISTENS to the existing Events bus
## (depth / boss / inventory) to advance objectives, and FEEDS the existing quest
## HUD via Events.quest_updated — so it reuses the whole mining-sandbox engine and
## the legacy HUD with no new UI.
##
## DORMANT BY DEFAULT: on boot it only builds its data and connects signals; it
## emits NOTHING and tracks nothing visible until begin_story() is called. This is
## deliberate so registering it as an autoload never fights the legacy QuestSystem
## chain until we explicitly switch the game over to the Core-9 storyline.
##
## Depth model: Events.player_depth_changed reports a block-row (0 = sky top,
## WORLD_HEIGHT-1 = bedrock). We convert that to "meters below surface" for the
## narrative. The SURFACE_ROW / CORE_DEPTH_METERS constants are calibration knobs.
## ============================================================================
extends Node

## Preloaded by path so the type resolves in headless/CLI runs and exports too,
## without depending on the editor-maintained global class-name cache.
const QuestResource = preload("res://scripts/QuestResource.gd")

# ── Acts ────────────────────────────────────────────────────────────────────
enum Act { ATO_1, ATO_2, ATO_3 }

const ACT_TITLES := {
	Act.ATO_1: "Ato I — A Superfície de Ferro",
	Act.ATO_2: "Ato II — Os Jardins de Silício",
	Act.ATO_3: "Ato III — O Abismo Senciente",
}

# ── Endings ─────────────────────────────────────────────────────────────────
const ENDING_FUGA := "fuga"            # ativar o elevador, fugir, destruir Core-9
const ENDING_SACRIFICIO := "sacrificio" # fundir-se ao núcleo, curar o planeta

# ── Depth calibration (tunable) ─────────────────────────────────────────────
const WORLD_HEIGHT_BLOCKS := 512   # mirrors WorldGenerator.WORLD_HEIGHT
const SURFACE_ROW := 78            # spawn/surface block-row (calibrated to observed ~76-78 spawn depth)
const CORE_ROW := 511              # bedrock floor row
const CORE_DEPTH_METERS := 1500.0  # narrative depth at the core

# Depth (meters below surface) at which each Act's content begins.
const ACT_START_METERS := {
	Act.ATO_1: 0.0,
	Act.ATO_2: 300.0,
	Act.ATO_3: 800.0,
}

# ── Signals ─────────────────────────────────────────────────────────────────
signal story_started
signal act_changed(act: int)
signal story_flag_set(flag: String)
signal quest_started(quest_id: String)
signal quest_completed(quest_id: String)
signal story_beat(beat_id: String)        # SAM_Companion listens and plays the transmission
signal ending_reached(ending: String)     # "fuga" | "sacrificio"

# ── Runtime state ───────────────────────────────────────────────────────────
var active: bool = false
var current_act: int = Act.ATO_1
var flags: Dictionary = {}                 # String flag -> true
var quests: Array = []                     # ordered Array[QuestResource]
var ending: String = ""

var _by_id: Dictionary = {}                # quest id -> QuestResource
var _quest_index: int = -1
var _depth_meters: float = 0.0
var _inventory: Object = null              # Inventory ref for COLETAR counting (lazy)
var _sam: Node = null                      # SAMCompanion sub-node (delivers dialogue)
var _sam_entity: Node2D = null             # SAMEntity — the floating companion VISUAL in-world
var _choice_ui: Node = null                # StoryChoiceUI — endgame binary-choice screen
var _ending_ui: Node = null                # EndingUI — endgame ending-sequence screen


var _contact_timer := Timer.new()

func _ready() -> void:
	_contact_timer.one_shot = true
	_contact_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	_contact_timer.timeout.connect(_auto_establish_contact)
	add_child(_contact_timer)
	_build_quest_line()
	# S.A.M. no longer joins at the start (it was an annoying, useless early companion).
	# It will be re-introduced later as an earned discovery; for now the story is carried
	# by the Guide + the StoryBeatUI cards. _spawn_companion()/_spawn_sam_entity() are kept
	# for that future unlock but are NOT called on a fresh run.
	# We only ever READ from the Events bus until begin_story() flips `active`.
	Events.player_depth_changed.connect(_on_depth_changed)
	Events.boss_defeated.connect(_on_boss_defeated)
	Events.inventory_changed.connect(_on_inventory_changed)
	Events.game_started.connect(_on_game_started)
	Events.story_choice_made.connect(_on_choice_made)
	_spawn_choice_ui()
	_spawn_ending_ui()
	_spawn_beat_ui()


# ── Public API ──────────────────────────────────────────────────────────────

## Injects the player's Inventory so COLETAR objectives can count items. Optional;
## if never called, StoryManager will try to resolve it lazily from the "player" group.
func setup(inv: Object) -> void:
	_inventory = inv


## Activates the Core-9 storyline: enters Act I and starts the first quest. Call
## this once the run has begun (e.g. from Main after the world is generated).
func begin_story() -> void:
	if active:
		return
	active = true
	current_act = Act.ATO_1
	_quest_index = -1
	ending = ""
	story_started.emit()
	emit_signal("act_changed", current_act)
	_advance_quest()
	# Fallback so the intro FALAR_NPC quest can't soft-lock if the player wanders off
	# before talking to the Guide: after a short beat, first contact counts as made.
	# (Talking to the Guide — pressing "interact" near it — completes it sooner.)
	_contact_timer.start(10.0)


## Marks a one-shot story flag (idempotent) and notifies listeners.
func set_flag(flag: String) -> void:
	if flags.get(flag, false):
		return
	flags[flag] = true
	story_flag_set.emit(flag)


func has_flag(flag: String) -> bool:
	return flags.get(flag, false)


## Called by S.A.M. / an NPC interaction to satisfy FALAR_NPC objectives.
func notify_talked_to(npc_id: String) -> void:
	if not active:
		return
	var q := _current_quest()
	if q == null:
		return
	var changed := false
	for o in q.objectives:
		if not o.done and o.type == QuestResource.ObjectiveType.FALAR_NPC and o.target == npc_id:
			o.set_progress(o.required)
			changed = true
	if changed:
		_after_progress(q)


## Records the player's final decision in the Elevator of Mass room.
## `choice` should be ENDING_FUGA or ENDING_SACRIFICIO.
func choose_ending(choice: String) -> void:
	if ending != "":
		return
	ending = choice
	set_flag("ending_" + choice)
	story_beat.emit("ending_" + choice)
	ending_reached.emit(choice)


## Current narrative depth in meters below the surface (0 at/above surface).
func depth_meters() -> float:
	return _depth_meters


## Returns the story to its dormant pre-begin state. The StoryManager is a
## process-lifetime autoload, so without an explicit reset `active` would stay true
## across runs and begin_story() would no-op on every game after the first — leaving
## the HUD stuck on a finished/stale quest. Called before begin_story() on each run.
func reset() -> void:
	_contact_timer.stop()
	active = false
	current_act = Act.ATO_1
	flags = {}
	ending = ""
	_quest_index = -1
	for q in quests:
		q.started = false
		q.completed = false
		for o in q.objectives:
			o.progress = 0
			o.done = false


## Serializes live story progress for the save file (paired with restore_from_save).
## Earlier quests are implied complete by quest_index; we persist the CURRENT quest's
## objective progress so FALAR/boss objectives — which don't re-derive from world
## state on load — survive the round-trip.
func get_state() -> Dictionary:
	var obj_progress: Array = []
	var cur := _current_quest()
	if cur != null:
		for o in cur.objectives:
			obj_progress.append(int(o.progress))
	return {
		"active": active,
		"quest_index": _quest_index,
		"current_act": int(current_act),
		"ending": ending,
		"flags": flags.keys(),
		"objectives": obj_progress,
	}


## Restores story progress saved by get_state(), fast-forwarding to the saved quest
## WITHOUT replaying the earlier acts' beats. Returns false (so the caller can run a
## fresh begin_story()) when there's nothing valid to restore — e.g. an old save from
## before story state was persisted. Call after reset().
func restore_from_save(data: Dictionary) -> bool:
	if data.is_empty() or not bool(data.get("active", false)):
		return false
	active = true
	for f in data.get("flags", []):
		flags[str(f)] = true
	current_act = int(data.get("current_act", Act.ATO_1))
	ending = str(data.get("ending", ""))
	_quest_index = clampi(int(data.get("quest_index", 0)), 0, maxi(0, quests.size() - 1))
	for i in range(quests.size()):
		var q: QuestResource = quests[i]
		var prior: bool = i < _quest_index
		q.started = i <= _quest_index
		q.completed = prior
		for o in q.objectives:
			o.progress = o.required if prior else 0
			o.done = prior
	story_started.emit()
	act_changed.emit(current_act)
	var cur := _current_quest()
	if cur != null:
		var saved: Array = data.get("objectives", [])
		for j in range(cur.objectives.size()):
			if j < saved.size():
				cur.objectives[j].set_progress(int(saved[j]))
		if cur.id == "escolha_final":
			_request_final_choice()
	_emit_current_quest()
	# Re-arm the intro contact-timer guard only if we loaded into a still-open FALAR
	# objective, then re-derive COLETAR/DEPTH objectives from the restored world.
	if cur != null and _has_open_falar(cur):
		_contact_timer.start(10.0)
	_reevaluate(cur)
	return true


func _has_open_falar(q: QuestResource) -> bool:
	for o in q.objectives:
		if not o.done and o.type == QuestResource.ObjectiveType.FALAR_NPC:
			return true
	return false


# ── Quest line construction ───────────────────────────────────────────────────
## Builds the Core-9 spine: 10 quests across 3 acts. Boss objectives target the
## EXISTING boss_ids (probe/golem/eye) so they fire on the real Events.boss_defeated
## while displaying the new Core-9 names. Item ids marked NEW are placeholders to be
## added to Items.gd in the content phase; COLETAR on a NEW id simply won't progress
## until that item exists (the system tolerates this).
func _build_quest_line() -> void:
	# ───────────── ATO I — A Superfície de Ferro (0 a -300m) ─────────────
	var q1 := _new_quest("chamado_de_sam", Act.ATO_1,
		"Primeiro Contato",
		"Sua nave caiu na crosta de Core-9. Um colono te recebe na superfície — fale com o Guia.",
		"intro", "act1_briefing")
	q1.add_objective(QuestResource.ObjectiveType.FALAR_NPC, "guide", 1, "Falar com o Guia")

	var q2 := _new_quest("reparar_antena", Act.ATO_1,
		"Voz na Tundra",
		"Conserte a antena de S.A.M. e sintetize a primeira broca avançada.",
		"act1_briefing", "antena_reparada")
	q2.add_objective(QuestResource.ObjectiveType.COLETAR, "iron_ore", 12, "Coletar 12 de Sucata de Ferro")
	q2.add_objective(QuestResource.ObjectiveType.COLETAR, "aetherium_raw", 4, "Coletar 4 de Aetherium Bruto")

	var q3 := _new_quest("vigilante_enferrujado", Act.ATO_1,
		"O Vigilante Enferrujado",
		"Um drone de carga gigante guarda o acesso aos níveis inferiores. Derrube-o.",
		"vigilante_alerta", "vigilante_destruido")
	q3.add_objective(QuestResource.ObjectiveType.DERROTAR_CHEFE, "probe", 1, "Derrotar o Vigilante Enferrujado")

	# ───────────── ATO II — Os Jardins de Silício (-300 a -800m) ─────────────
	var q4 := _new_quest("descer_aos_jardins", Act.ATO_2,
		"Os Jardins de Silício",
		"Desça aos biomas onde a fiação se fundiu com a flora.",
		"act2_intro", "chegada_silicio")
	q4.add_objective(QuestResource.ObjectiveType.ATINGIR_PROFUNDIDADE, "", 300, "Alcançar -300m de profundidade")

	var q5 := _new_quest("terminais_de_dados", Act.ATO_2,
		"Memória Fragmentada",
		"Rastreie 3 terminais de dados para descriptografar a segunda trava biométrica.",
		"terminais_tarefa", "terminais_decifrados")
	q5.add_objective(QuestResource.ObjectiveType.COLETAR, "data_terminal", 3, "Acessar 3 Terminais de Dados")

	var q6 := _new_quest("mae_placa", Act.ATO_2,
		"A Mãe-Placa",
		"Uma IA de fusão geotérmica bloqueia a passagem com raízes elétricas. Purifique-a.",
		"mae_placa_alerta", "mae_placa_purificada")
	q6.add_objective(QuestResource.ObjectiveType.DERROTAR_CHEFE, "golem", 1, "Purificar a Mãe-Placa")

	# ───────────── ATO III — O Abismo Senciente (-800 a -1500m) ─────────────
	var q7 := _new_quest("descer_ao_abismo", Act.ATO_3,
		"O Abismo Senciente",
		"As paredes pulsam como carne metálica. Mergulhe rumo ao núcleo.",
		"act3_intro", "chegada_abismo")
	q7.add_objective(QuestResource.ObjectiveType.ATINGIR_PROFUNDIDADE, "", 800, "Alcançar -800m de profundidade")

	var q8 := _new_quest("aetherium_puro", Act.ATO_3,
		"A Chave Viva",
		"Colete fragmentos de Aetherium Puro para forjar a chave da trava final.",
		"chave_tarefa", "chave_forjada")
	q8.add_objective(QuestResource.ObjectiveType.COLETAR, "aetherium_pure", 5, "Coletar 5 de Aetherium Puro")

	var q9 := _new_quest("diretor_infectado", Act.ATO_3,
		"O Hospedeiro",
		"O Diretor da Aethel Corp tornou-se o hospedeiro da Corrupção. Enfrente-o.",
		"diretor_confronto", "diretor_derrotado")
	q9.add_objective(QuestResource.ObjectiveType.DERROTAR_CHEFE, "eye", 1, "Derrotar o Diretor Infectado")

	var q10 := _new_quest("escolha_final", Act.ATO_3,
		"O Eco de Core-9",
		"O Elevador de Massa aguarda. Ativá-lo explodirá o núcleo vivo do planeta. Escolha.",
		"escolha_final", "")
	# Resolved by choose_ending(); no countable objective.


## Helper: creates a QuestResource, registers and appends it.
func _new_quest(id: String, act: int, title: String, desc: String, start_beat: String, complete_beat: String) -> QuestResource:
	var q := QuestResource.new()
	q.id = id
	q.act = act
	q.title = title
	q.description = desc
	q.start_beat = start_beat
	q.complete_beat = complete_beat
	quests.append(q)
	_by_id[id] = q
	return q


# ── Quest flow ────────────────────────────────────────────────────────────────

func _current_quest() -> QuestResource:
	if _quest_index < 0 or _quest_index >= quests.size():
		return null
	return quests[_quest_index]


## Moves to the next quest, handling act transitions + SAM beats + HUD emission.
func _advance_quest() -> void:
	_quest_index += 1
	var q := _current_quest()
	if q == null:
		return   # story line exhausted (final choice resolved elsewhere)

	# Act transition (emit an act intro beat for acts II and III).
	if q.act != current_act:
		current_act = q.act
		act_changed.emit(current_act)

	q.started = true
	quest_started.emit(q.id)
	if q.start_beat != "":
		story_beat.emit(q.start_beat)
	_emit_current_quest()
	if q.id == "escolha_final":
		_request_final_choice()

	# A freshly-started quest might already be satisfied (e.g. depth already passed).
	_reevaluate(q)


func _complete_current() -> void:
	var q := _current_quest()
	if q == null or q.completed:
		return
	q.completed = true
	quest_completed.emit(q.id)
	if q.complete_beat != "":
		story_beat.emit(q.complete_beat)
	Events.toast.emit("Missão concluída: " + q.title, Color("#7fe0ff"))
	_advance_quest()


## After any objective progress, push the HUD update and complete the quest if done.
func _after_progress(q: QuestResource) -> void:
	if q != _current_quest():
		return
	if q.is_complete():
		_complete_current()
	else:
		_emit_current_quest()


func _emit_current_quest() -> void:
	var q := _current_quest()
	if q == null:
		return
	Events.quest_updated.emit(q.to_hud_dict())


## Re-checks every objective of a quest against current world state (used on start
## and whenever a relevant event lands).
func _reevaluate(q: QuestResource) -> void:
	if not active or q == null or q != _current_quest():
		return
	for o in q.objectives:
		if o.done:
			continue
		match o.type:
			QuestResource.ObjectiveType.COLETAR:
				var have := _count_item(o.target)
				if not o.set_progress(have) and have != o.progress:
					# Track partial COLETAR progress (below the required count) for the HUD.
					o.progress = mini(have, o.required)
			QuestResource.ObjectiveType.ATINGIR_PROFUNDIDADE:
				var m := int(_depth_meters)
				if not o.set_progress(m) and m != o.progress:
					# Track partial DEPTH progress so the HUD shows the descent.
					o.progress = mini(m, o.required)
			_:
				pass   # FALAR_NPC / DERROTAR_CHEFE advance via explicit events
	# _after_progress always refreshes the HUD (or completes the quest), so we don't
	# need to separately gate on whether progress numbers changed here.
	_after_progress(q)


# ── Event handlers (only act while `active`) ──────────────────────────────────

func _on_game_started(_seed: int) -> void:
	# Hook point: a future Main.gd can call begin_story() here instead. Left as a
	# no-op so merely registering the autoload changes nothing about the current game.
	pass


func _on_depth_changed(depth_blocks: int) -> void:
	_depth_meters = _blocks_to_meters(depth_blocks)
	if not active:
		return
	var q := _current_quest()
	if q == null:
		return
	for o in q.objectives:
		if not o.done and o.type == QuestResource.ObjectiveType.ATINGIR_PROFUNDIDADE:
			o.set_progress(int(_depth_meters))
	_after_progress(q)


func _on_boss_defeated(boss_id: String) -> void:
	if not active:
		return
	var q := _current_quest()
	if q == null:
		return
	var changed := false
	for o in q.objectives:
		if not o.done and o.type == QuestResource.ObjectiveType.DERROTAR_CHEFE and o.target == boss_id:
			o.set_progress(o.required)
			changed = true
	if changed:
		_after_progress(q)


func _on_inventory_changed() -> void:
	if not active:
		return
	var q := _current_quest()
	if q == null:
		return
	var touches_collect := false
	for o in q.objectives:
		if not o.done and o.type == QuestResource.ObjectiveType.COLETAR:
			touches_collect = true
			break
	if touches_collect:
		_reevaluate(q)


# ── Depth + inventory helpers ─────────────────────────────────────────────────

func _blocks_to_meters(depth_blocks: int) -> float:
	var below := maxf(0.0, float(depth_blocks - SURFACE_ROW))
	var span := maxf(1.0, float(CORE_ROW - SURFACE_ROW))
	return (below / span) * CORE_DEPTH_METERS


func _count_item(item_id: String) -> int:
	if item_id == "":
		return 0
	if _inventory == null:
		var p := get_tree().get_first_node_in_group("player")
		if p != null and "inventory" in p:
			_inventory = p.get("inventory")
	if _inventory != null and _inventory.has_method("count_item"):
		return int(_inventory.call("count_item", item_id))
	return 0


# ── Companion ─────────────────────────────────────────────────────────────────

func _spawn_companion() -> void:
	if not ResourceLoader.exists("res://scripts/SAM_Companion.gd"):
		return
	var sam_script: GDScript = load("res://scripts/SAM_Companion.gd")
	if sam_script == null:
		return
	_sam = sam_script.new() as Node
	if _sam == null:
		return
	_sam.name = "SAMCompanion"
	add_child(_sam)
	# Drive S.A.M.'s transmissions off our story beats.
	if _sam.has_method("play_beat"):
		story_beat.connect(Callable(_sam, "play_beat"))


## Instantiates the endgame choice UI (CanvasLayer). It self-connects to
## Events.story_choice_requested in its own _ready, so we just need it in the tree.
func _spawn_choice_ui() -> void:
	if _choice_ui != null and is_instance_valid(_choice_ui):
		return
	if not ResourceLoader.exists("res://scripts/StoryChoiceUI.gd"):
		return
	var ui_script: GDScript = load("res://scripts/StoryChoiceUI.gd")
	if ui_script == null:
		return
	_choice_ui = ui_script.new() as Node
	if _choice_ui != null:
		add_child(_choice_ui)


## Instantiates the endgame ending-sequence UI. It self-connects to our
## ending_reached signal in its own _ready, so we just need it in the tree.
func _spawn_ending_ui() -> void:
	if _ending_ui != null and is_instance_valid(_ending_ui):
		return
	if not ResourceLoader.exists("res://scripts/EndingUI.gd"):
		return
	var ui_script: GDScript = load("res://scripts/EndingUI.gd")
	if ui_script == null:
		return
	_ending_ui = ui_script.new() as Node
	if _ending_ui != null:
		add_child(_ending_ui)


## Spawns the cinematic story-card overlay (act transitions + key beats).
func _spawn_beat_ui() -> void:
	if not ResourceLoader.exists("res://scripts/StoryBeatUI.gd"):
		return
	var ui_script: GDScript = load("res://scripts/StoryBeatUI.gd")
	if ui_script == null:
		return
	var ui := ui_script.new() as Node
	if ui != null:
		ui.name = "StoryBeatUI"
		add_child(ui)


## Spawns the floating S.A.M. companion VISUAL into the current world scene.
func _spawn_sam_entity() -> void:
	if _sam_entity != null and is_instance_valid(_sam_entity):
		return
	if not ResourceLoader.exists("res://scripts/SAMEntity.gd"):
		return
	var ent_script: GDScript = load("res://scripts/SAMEntity.gd")
	if ent_script == null:
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	_sam_entity = ent_script.new() as Node2D
	if _sam_entity != null:
		scene.add_child(_sam_entity)


## Asks SAM for the endgame choice payload and requests the choice screen.
func _request_final_choice() -> void:
	var data: Dictionary = {}
	if _sam != null and _sam.has_method("final_choice_data"):
		var d: Variant = _sam.call("final_choice_data")
		if d is Dictionary:
			data = d
	if data.is_empty():
		data = {
			"prompt": "O Elevador de Massa aguarda. Ativá-lo explode o núcleo vivo de Core-9; fundir-se a ele cura a infecção para sempre.",
			"options": [
				{ "id": ENDING_FUGA, "label": "Ativar o Elevador (Fuga)", "desc": "Você escapa, mas Core-9 é destruído." },
				{ "id": ENDING_SACRIFICIO, "label": "Fundir-se ao Núcleo (Sacrifício)", "desc": "Você cura o planeta e torna-se seu guardião eterno." },
			],
		}
	Events.story_choice_requested.emit(data)


## Player committed to an ending in the choice UI -> record it.
func _on_choice_made(choice_id: String) -> void:
	choose_ending(choice_id)


## Timer fallback: establishes first contact with S.A.M. if the player hasn't
## already, so the intro FALAR_NPC quest advances on its own after the opening
## transmission rather than soft-locking.
func _auto_establish_contact() -> void:
	if not active:
		return
	var q := _current_quest()
	if q == null:
		return
	# Satisfy whatever NPC the current intro quest asks the player to talk to (now the
	# Guide), so the opening can never soft-lock regardless of who it targets.
	for o in q.objectives:
		if not o.done and o.type == QuestResource.ObjectiveType.FALAR_NPC:
			notify_talked_to(o.target)
			return

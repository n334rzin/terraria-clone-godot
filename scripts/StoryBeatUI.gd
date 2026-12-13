## StoryBeatUI.gd — cinematic story cards for key narrative moments.
## Listens to StoryManager.act_changed (big ACT title cards) and story_beat (a few
## curated high-drama beats) and presents each as a compact overhead card that
## fades in, holds, and fades out — so the story lands as an on-screen MOMENT instead
## of a fleeting toast. Spawned by StoryManager; the rest of the beats stay as S.A.M.
## transmissions so this doesn't spam a card for every line.
extends CanvasLayer

const HOLD     := 2.45
const FADE_IN  := 0.35
const FADE_OUT := 0.65

# Evocative subtitle under each Act title (keyed by StoryManager.Act enum int).
const ACT_SUB := {
	0: "Sua nave caiu. Algo ainda transmite na escuridão lá embaixo.",
	1: "Onde a fiação se fundiu à flora, e as máquinas sonham.",
	2: "No fundo, o Núcleo senciente pulsa — e já sabe que você chegou.",
}

# A few high-drama beats worth a full card (others remain S.A.M. transmissions).
const KEY_BEATS := {
	"diretor_confronto": { "title": "O Diretor Infectado",
		"text": "A Corrupção tomou quem outrora protegeu Core-9." },
	"escolha_final": { "title": "A Escolha",
		"text": "Fugir e silenciar o Núcleo — ou fundir-se a ele para sempre." },
}

# Discoverable lore: mining a Data Terminal recovers one of these Aethel Corp logs,
# so the world's story is READABLE in-world, not only spoken by S.A.M.
const LORE_LOGS := [
	"Arquivo Aethel Corp #017: \"O Aetherium responde quando mineramos. Quase como se cantasse de volta.\"",
	"Log de Síntese #04: \"O Núcleo sincronizou com nossas máquinas. Elas sonham agora. Nós não as desligamos a tempo.\"",
	"Diretiva Selada: \"Se a Corrupção alcançar a superfície, sele os elevadores. Não há evacuação. Sinto muito.\"",
	"Última Transmissão: \"Core-9 não está morrendo. Está ACORDANDO. E acho que sempre esteve viva.\"",
	"Nota Pessoal: \"Enterrei minha equipe com seus terminais. Que alguém, um dia, leia o que fizemos aqui.\"",
]
var _lore_i := 0

var _root  : Control = null
var _tween : Tween = null


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_PAUSABLE
	Events.quit_to_menu.connect(_free_root)
	Events.game_over.connect(_free_root)
	if StoryManager != null:
		if StoryManager.has_signal("act_changed"):
			StoryManager.act_changed.connect(_on_act)
		if StoryManager.has_signal("story_beat"):
			StoryManager.story_beat.connect(_on_beat)
	# Mining a Data Terminal recovers a readable lore log.
	if Events != null and Events.has_signal("block_broken"):
		Events.block_broken.connect(_on_block_broken)
	# The world entering hardmode (the flesh-wall's death) is a major turning point.
	if Events != null and Events.has_signal("hardmode_started"):
		Events.hardmode_started.connect(_on_hardmode)


func _on_hardmode() -> void:
	_show_card("O Mundo Desperta",
		"A Corrupção rompe suas amarras. Modo Difícil — tudo lá fora agora caça você.",
		48, Color("#ff5577"))


func _on_block_broken(_pos: Vector2i, old_id: int) -> void:
	if old_id == Blocks.DATA_TERMINAL:
		_show_card("Arquivo Recuperado", LORE_LOGS[_lore_i % LORE_LOGS.size()], 30, Color("#46e87a"))
		_lore_i += 1


func _on_act(act: int) -> void:
	var title := String(StoryManager.ACT_TITLES.get(act, ""))
	if title != "":
		_show_card(title, String(ACT_SUB.get(act, "")), 54, Color("#7fe0ff"))


func _on_beat(beat_id: String) -> void:
	if KEY_BEATS.has(beat_id):
		var c: Dictionary = KEY_BEATS[beat_id]
		_show_card(String(c["title"]), String(c["text"]), 38, Color("#ffd86a"))


func _show_card(title: String, sub: String, title_size: int, accent: Color) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if _root != null and is_instance_valid(_root):
		_root.queue_free()

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.modulate.a = 0.0
	add_child(_root)

	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	holder.offset_top = 28
	holder.offset_left = -272
	holder.offset_right = 272
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(holder)
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#081a30e9")
	style.border_color = accent
	style.border_width_top = 2
	style.set_content_margin_all(11)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel",style)
	holder.add_child(card)
	var group := VBoxContainer.new()
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(group)
	for line in [title,sub]:
		if line == "":
			continue
		var lbl := Label.new()
		lbl.text = line
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.custom_minimum_size.x = 490
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_color_override("font_color",accent if line==title else Color("#ffedce"))
		lbl.add_theme_font_size_override("font_size",mini(title_size,30) if line==title else 20)
		lbl.add_theme_constant_override("outline_size",0)
		group.add_child(lbl)
	_root.position.y = -14.0
	_tween = create_tween()
	_tween.tween_property(_root, "modulate:a", 1.0, FADE_IN)
	_tween.parallel().tween_property(_root, "position:y", 0.0, FADE_IN).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(HOLD)
	_tween.tween_property(_root, "modulate:a", 0.0, FADE_OUT)
	_tween.tween_callback(_free_root)


func _free_root() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null

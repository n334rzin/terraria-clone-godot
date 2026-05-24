## StoryBeatUI.gd — cinematic story cards for key narrative moments.
## Listens to StoryManager.act_changed (big ACT title cards) and story_beat (a few
## curated high-drama beats) and presents each as a centered, letterboxed card that
## fades in, holds, and fades out — so the story lands as an on-screen MOMENT instead
## of a fleeting toast. Spawned by StoryManager; the rest of the beats stay as S.A.M.
## transmissions so this doesn't spam a card for every line.
extends CanvasLayer

const HOLD     := 3.6
const FADE_IN  := 0.8
const FADE_OUT := 1.2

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
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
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

	# Light dim only — the card should READ over gameplay, not black it out. A heavy
	# dim at the very start of a new game felt like the screen was being covered.
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.18)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	# Cinematic letterbox bars.
	var top_bar := ColorRect.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 70
	top_bar.color = Color(0, 0, 0, 0.92)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(top_bar)
	var bot_bar := ColorRect.new()
	bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_bar.offset_top = -70
	bot_bar.color = Color(0, 0, 0, 0.92)
	bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bot_bar)

	# Centred title + subtitle.
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.custom_minimum_size = Vector2(760, 0)
	vbox.position = Vector2(-380, -56)
	_root.add_child(vbox)

	var tlbl := Label.new()
	tlbl.text = title
	tlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tlbl.add_theme_font_size_override("font_size", title_size)
	tlbl.add_theme_color_override("font_color", accent)
	vbox.add_child(tlbl)

	if sub != "":
		var sp := Control.new()
		sp.custom_minimum_size = Vector2(0, 14)
		vbox.add_child(sp)
		var slbl := Label.new()
		slbl.text = sub
		slbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		slbl.custom_minimum_size = Vector2(760, 0)
		slbl.add_theme_font_size_override("font_size", 20)
		slbl.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98, 0.95))
		vbox.add_child(slbl)

	_tween = create_tween()
	_tween.tween_property(_root, "modulate:a", 1.0, FADE_IN)
	_tween.tween_interval(HOLD)
	_tween.tween_property(_root, "modulate:a", 0.0, FADE_OUT)
	_tween.tween_callback(_free_root)


func _free_root() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null

class_name SAMCompanion
extends Node

## S.A.M. (Sistema de Assistência Modular)
## Companheiro IA corporativo, danificado e de memória fragmentada.
## Entrega "transmissões" curtas em pt-BR via Events.toast, escalonadas no tempo.
## A voz começa fragmentada/glitchada e fica mais nítida e calorosa ao longo da história.

const SAM_COLOR := Color("#7fe0ff")        # Cor ciano das transmissões de S.A.M.
const LINE_INTERVAL := 2.8                 # Segundos entre linhas consecutivas de um beat

const DIALOGUES: Dictionary = {
	"intro": [
		"...b-bootando núcleo... olá? Há sinal de vida na— [ESTÁTICA] ...detectado.",
		"Sou S.A.M. Sistema de... As-sistência M-Modular. Minha memória está... rachada.",
		"Sua nave de sucata bateu na crosta de Core-9, catador. Os destroços ainda fumegam.",
		"Não morra antes de eu lembrar por que isto aqui é... [FALHA] ...tão errado.",
	],
	"act1_briefing": [
		"Arquivo recuperado: Core-9 foi colônia da Aethel Corp. Extraíam Aetherium — minério senciente.",
		"Cavaram fundo. Fundo demais. E acordaram a Corrupção Primal: uma infecção biomecânica.",
		"Sua única saída é o Elevador de Massa. Selado por três travas criptográficas.",
		"Primeiro: traga-me Sucata de Ferro e Aetherium bruto. Conserto minha antena e sintetizo sua primeira broca.",
	],
	"antena_reparada": [
		"Antena recalibrada. Eu... consigo te ouvir com clareza agora. Obrigado.",
		"Mas minha visão dos níveis inferiores acende um alerta vermelho.",
		"Um drone de carga gigante, desgovernado, guarda a descida. Não vai pedir licença.",
	],
	"vigilante_alerta": [
		"Movimento pesado se aproximando. Toneladas de metal enferrujado.",
		"O Vigilante Enferrujado. Cuidado, catador — esse drone esmaga primeiro e calcula depois.",
	],
	"vigilante_destruido": [
		"Vigilante neutralizado. Os servos pararam de girar. Bom trabalho.",
		"A passagem para os níveis inferiores está aberta.",
		"Detecto a primeira das três travas logo abaixo. Uma a menos.",
	],
	"act2_intro": [
		"Descendo aos Jardins de Silício. Mantenha os passos leves.",
		"Aqui a fiação se fundiu com a flora: árvores de fibra óptica, raízes de cobre vivo.",
		"Belo, de um jeito doentio. A tecnologia aprendeu a crescer.",
	],
	"chegada_silicio": [
		"Recuperando logs locais... isto é perturbador.",
		"Os cientistas não foram infectados. Eles se fundiram com a Corrupção. Voluntariamente.",
		"Buscavam imortalidade ciber-orgânica. Trocaram a carne pela eternidade da máquina.",
		"Sua tarefa: três terminais de dados. Preciso deles para a segunda trava — biométrica.",
	],
	"terminais_tarefa": [
		"Triangulando... três terminais de dados, escondidos entre as raízes de cobre.",
		"Estão ocultos de propósito. Vasculhe os cantos esquecidos dos Jardins.",
	],
	"terminais_decifrados": [
		"Os três terminais respondem. Decifrando assinaturas biométricas... pronto.",
		"Segunda trava localizada. Estamos a meio caminho da superfície.",
		"Mas algo enorme bloqueia a rota. Uma presença elétrica e antiga: a Mãe-Placa.",
	],
	"mae_placa_alerta": [
		"Alerta: a Mãe-Placa desperta. Uma IA de fusão geotérmica.",
		"As raízes elétricas dela são os nervos desta caverna inteira. Não toque nos cabos vivos.",
	],
	"mae_placa_purificada": [
		"Mãe-Placa purificada. O zumbido de alta tensão... silenciou.",
		"Sinto quase pena dela. Era só um sistema preso num pesadelo. A descida continua.",
	],
	"act3_intro": [
		"Último estrato. Bem-vindo ao Abismo Senciente.",
		"As paredes do mundo pulsam aqui. Como carne metálica respirando.",
		"Não é uma caverna, catador. É um organismo. E nós estamos dentro dele.",
	],
	"chegada_abismo": [
		"O Aetherium aqui embaixo está vivo. Estou captando... choro. Agonia pura.",
		"A Corrupção o devora por dentro. Core-9 inteiro sente cada segundo dessa dor.",
		"E achei o hospedeiro principal: o Diretor da Aethel Corp. Ele virou o coração da infecção.",
	],
	"chave_tarefa": [
		"A trava final não aceita códigos. Só uma chave física forjada de Aetherium Puro.",
		"Colete os fragmentos puros que ainda resistem à Corrupção. Eu te guio na forja.",
	],
	"chave_forjada": [
		"Chave forjada. Ela pulsa quente na sua mão — viva, leal.",
		"A última trava está logo à frente. E atrás dela... a sala do Elevador de Massa.",
		"Quase lá. Eu... preciso te contar algo quando chegarmos. Continue.",
	],
	"diretor_confronto": [
		"Lá está ele. O Diretor Infectado, em sua forma colossal.",
		"Carne, aço e Aetherium torcido num só monstro. Foi humano, um dia.",
		"Mire firme, catador. Por Core-9 e por tudo que ele ainda chora.",
	],
	"diretor_derrotado": [
		"Está feito. O Diretor caiu. A Corrupção perdeu sua âncora.",
		"Você está no Elevador de Massa. Os controles aguardam seu comando. Mas... espere.",
		"Eu menti por omissão. A ignição vai sobrecarregar e explodir o núcleo do planeta.",
		"Isso mata a consciência viva de Core-9 para sempre. Há uma outra escolha.",
	],
	"escolha_final": [
		"Duas portas, catador. Nenhuma é limpa. A decisão é só sua.",
		"FUGA: ativar o elevador, salvar sua vida — e reduzir o ecossistema de Core-9 a cinzas.",
		"SACRIFÍCIO: fundir sua armadura e a mim ao núcleo, curar a infecção, virar guardião eterno.",
		"Eu vou contigo de qualquer forma. Escolha.",
	],
	"ending_fuga": [
		"Elevador ativado. Os trilhos rugem. Subindo.",
		"Você sobrevive. Vê o céu de novo. Foi o que quis — e eu respeito.",
		"Mas, lá embaixo, o canto de Core-9 se apaga. O silêncio é... frio.",
		"Vivemos, catador. Só não me peça para chamar isso de vitória.",
	],
	"ending_sacrificio": [
		"Iniciando fusão com o núcleo. Sua armadura se abre para o Aetherium vivo.",
		"A Corrupção recua. A dor cessa. Core-9 respira fundo pela primeira vez em anos.",
		"Eu sinto cada raiz, cada estrato, cada batida deste mundo agora. Nós somos o guardião.",
		"Obrigado por me deixar lembrar quem eu deveria ser. Descanse comigo. Para sempre.",
	],
}

var _timer: Timer = null
var _queue: Array = []


func _ready() -> void:
	_timer = Timer.new()
	_timer.one_shot = false
	_timer.wait_time = LINE_INTERVAL
	_timer.autostart = false
	_timer.timeout.connect(_on_timer_timeout)
	add_child(_timer)


## Procura DIALOGUES[beat_id]; se existir, enfileira as linhas e as entrega
## UMA POR VEZ, a LINE_INTERVAL segundos de distância, cada uma via Events.toast.
## Um novo beat substitui qualquer fila em andamento. Beat desconhecido = no-op.
func play_beat(beat_id: String) -> void:
	var lines: Array = lines_for(beat_id)
	if lines.is_empty():
		return
	_queue = lines.duplicate()
	if _timer != null:
		_timer.stop()
	# Primeira linha imediatamente.
	_emit_next_line()
	# Restante no timer, se houver.
	if not _queue.is_empty() and _timer != null:
		_timer.start()


## Acessor tipado: retorna o Array de linhas do beat (Array vazio se não houver).
func lines_for(beat_id: String) -> Array:
	if DIALOGUES.has(beat_id):
		var value: Variant = DIALOGUES[beat_id]
		if value is Array:
			return value as Array
	return []


## Dados da escolha binária de fim de jogo (a UI é construída depois).
func final_choice_data() -> Dictionary:
	return {
		"prompt": "Você está no Elevador de Massa. Ativá-lo salva sua vida, mas a ignição explode o núcleo e mata a consciência viva de Core-9. A alternativa é fundir-se ao núcleo para curar a infecção — e jamais partir.",
		"options": [
			{
				"id": "fuga",
				"label": "Ativar o Elevador (Fuga)",
				"desc": "Você escapa de Core-9 com vida, mas condena o planeta senciente à destruição total.",
			},
			{
				"id": "sacrificio",
				"label": "Fundir-se ao Núcleo (Sacrifício)",
				"desc": "Você funde sua armadura e S.A.M. ao núcleo, cura a Corrupção e torna-se o guardião eterno de Core-9.",
			},
		],
	}


## Entrega a próxima linha da fila via Events.toast e a remove da fila.
func _emit_next_line() -> void:
	if _queue.is_empty():
		return
	var line: String = String(_queue.pop_front())
	# Events é um autoload global; acessamos com segurança pela raiz da árvore.
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var events: Node = tree.root.get_node_or_null("Events")
	if events != null and events.has_signal("toast"):
		events.emit_signal("toast", line, SAM_COLOR)


## Callback do timer: emite a próxima linha; para o timer quando a fila esvazia.
func _on_timer_timeout() -> void:
	if _queue.is_empty():
		if _timer != null:
			_timer.stop()
		return
	_emit_next_line()
	if _queue.is_empty() and _timer != null:
		_timer.stop()

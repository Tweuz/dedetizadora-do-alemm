extends RefCounted
# ==============================================================================
# SONS DA INTERFACE (menu inicial, dificuldade, configurações, créditos, pausa)
# ==============================================================================
# Uso (ui/menu.gd e ui/pausa.gd):
#   SomUI.botao(b)                 passar por cima / foco = tic, apertar = clique
#   SomUI.botao(b, "voltar")       apertar = som de voltar (mais suave)
#   SomUI.slider(s)                tique curto a cada passo (com intervalo mínimo)
#   SomUI.caixa(cb)                marcar e desmarcar com sons diferentes
#   SomUI.opcoes(ob)               lista (OptionButton)
#   SomUI.tocar(no, "pausa_abre")  toca um som direto
#   SomUI.silenciar(0.15)          cala tic/tique/caixas por um instante (troca de tela)
# Os sons tocam no barramento Master: o "Volume geral" manda neles. Como o tique do
# slider é ligado DEPOIS do callback que muda o volume, ele já toca no volume novo.
# Arquivos: res://audio/ui/ui_<KIT>_<nome>.ogg (fontes em assets/LICENCAS.md).

# Kit de sons. Para trocar, mude só este valor:
#   "a" = madeira e ferro (RPG Audio do Kenney, CC0, recortado e afinado)
#   "b" = sintetizado, mais grave e sombrio (feito para o jogo)
const KIT := "a"

const PASTA := "res://audio/ui/"
const VOLUME_DB := {
	"tic": -13.0, "clique": -5.0, "voltar": -9.0, "marca": -8.0, "desmarca": -9.0,
	"slider": -11.0, "pausa_abre": -5.0, "pausa_fecha": -7.0,
}
const INTERVALO_SLIDER_MS := 70   # no máximo ~14 tiques por segundo
const INTERVALO_TIC_MS := 45      # mouse e foco no mesmo botão não tocam dobrado
const SILENCIAVEIS := ["tic", "slider", "marca", "desmarca"]
const VOZES := 6

static var _cache: Dictionary = {}
static var _ultimo: Dictionary = {}
static var _mudo_ate: int = 0
static var _vez: int = 0

static func tocar(no: Node, nome: String, pitch: float = 1.0) -> void:
	if no == null or not no.is_inside_tree():
		return
	var agora := Time.get_ticks_msec()
	if nome in SILENCIAVEIS and agora < _mudo_ate:
		return
	var intervalo := INTERVALO_SLIDER_MS if nome == "slider" else (INTERVALO_TIC_MS if nome == "tic" else 0)
	if intervalo > 0 and agora - int(_ultimo.get(nome, -100000)) < intervalo:
		return
	_ultimo[nome] = agora
	var s := _som(nome)
	if s == null:
		return
	var p := _voz(no)
	if p == null:
		return
	p.stream = s
	p.volume_db = VOLUME_DB.get(nome, -8.0)
	p.pitch_scale = pitch
	p.play()

static func silenciar(segundos: float) -> void:
	_mudo_ate = Time.get_ticks_msec() + int(segundos * 1000.0)

static func botao(b: BaseButton, tipo: String = "clique") -> void:
	b.set_meta("som_ui", tipo)
	b.focus_entered.connect(func() -> void: tocar(b, "tic"))
	b.mouse_entered.connect(func() -> void:
		if not b.disabled and not b.has_focus():
			tocar(b, "tic"))
	b.pressed.connect(func() -> void:
		var t := str(b.get_meta("som_ui", "clique"))
		if t != "":
			tocar(b, t))

static func slider(s: Range) -> void:
	s.focus_entered.connect(func() -> void: tocar(s, "tic"))
	s.value_changed.connect(func(v: float) -> void:
		# um pouco mais agudo quanto mais alto o valor (dá noção do nível)
		var r := 0.5
		if s.max_value > s.min_value:
			r = (v - s.min_value) / (s.max_value - s.min_value)
		tocar(s, "slider", lerpf(0.85, 1.25, r)))

static func caixa(cb: BaseButton) -> void:
	cb.focus_entered.connect(func() -> void: tocar(cb, "tic"))
	cb.toggled.connect(func(on: bool) -> void: tocar(cb, "marca" if on else "desmarca"))

static func opcoes(ob: OptionButton) -> void:
	ob.focus_entered.connect(func() -> void: tocar(ob, "tic"))
	ob.pressed.connect(func() -> void: tocar(ob, "tic"))
	ob.item_selected.connect(func(_i: int) -> void: tocar(ob, "clique"))
	ob.get_popup().id_focused.connect(func(_i: int) -> void: tocar(ob, "tic"))

static func _som(nome: String) -> AudioStream:
	var k := KIT + "_" + nome
	if _cache.has(k):
		return _cache[k]
	var caminho := PASTA + "ui_" + k + ".ogg"
	var s: AudioStream = load(caminho) if ResourceLoader.exists(caminho) else null
	_cache[k] = s
	return s

# Algumas vozes fixas na raiz da árvore: continuam tocando quando a cena recarrega
# (voltar ao menu) e quando o jogo está pausado. preparar() cria (menu e pausa chamam
# no _ready); se ainda não estiverem na árvore, o som é pulado.
static func preparar(no: Node) -> void:
	var raiz := no.get_tree().root
	if raiz.get_node_or_null("SomUI") != null:
		return
	var pasta := Node.new()
	pasta.name = "SomUI"
	pasta.process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(VOZES):
		var p := AudioStreamPlayer.new()
		p.bus = &"Master"
		pasta.add_child(p)
	raiz.add_child.call_deferred(pasta)

static func _voz(no: Node) -> AudioStreamPlayer:
	var pasta := no.get_tree().root.get_node_or_null("SomUI")
	if pasta == null:
		preparar(no)
		return null
	_vez = (_vez + 1) % pasta.get_child_count()
	return pasta.get_child(_vez) as AudioStreamPlayer

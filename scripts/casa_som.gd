extends Node3D
## Som de ambiente da casa de velório, em camadas e posicionado em 3D (nó "Som" da casa).
##   - vento: 4 fontes em laço nas janelas/frestas (baixo, longe)
##   - relógio: tique-taque no relógio de pêndulo do hall (alcance curto: ouve-se do hall/sala)
##   - goteira: gotas soltas no porão, intervalo aleatório
##   - rangido: madeira rangendo num ponto aleatório da casa, de vez em quando (silêncios longos)
##   - sino das horas: tocar_horas(n) -> n badaladas (6 variações), na sineta do quintal
## Sem música: o plano pede poucas músicas e silêncios longos (a lógica decide quando tocar algo).
## Tudo é local (cada máquina sorteia o seu); o sino das horas a lógica chama em todos (rpc dela).

signal horas_terminaram
signal badalou            # cada batida: a sineta balança (chamados_visual.gd)

const DIR := "res://audio/casa/"
const VENTO := [Vector3(-8.3, 1.8, 3.0), Vector3(8.3, 1.6, 0.0), Vector3(-3.0, 4.8, 6.3), Vector3(3.0, 4.6, -6.3)]
const GOTEIRAS := [Vector3(-6.5, -2.0, -4.6), Vector3(6.0, -1.9, 4.2), Vector3(-1.2, -1.9, 3.6)]
const RANGIDOS := [Vector3(0, 3.3, 0.0), Vector3(-1.4, 1.6, -3.0), Vector3(-5, 3.3, 2.0), Vector3(5, 6.3, -2.0),
		Vector3(5, 3.3, 2.5), Vector3(0, 6.3, 4.0), Vector3(-5.5, 6.3, -3.5), Vector3(1.4, -1.5, -3.0)]

var _rng := RandomNumberGenerator.new()
var _goteira: Array[AudioStreamPlayer3D] = []
var _rangido: AudioStreamPlayer3D
var _sino: AudioStreamPlayer3D
var _relogio: AudioStreamPlayer3D
var _t_goteira := 0.0
var _t_rangido := 0.0
var _tocando_horas := false
var _faltam := 0


func _ready() -> void:
	_rng.randomize()
	if DisplayServer.get_name() == "headless":
		pass   # os nós existem do mesmo jeito (os testes contam), só não fazem diferença
	for i in VENTO.size():
		var v := _fonte("Vento%d" % i, VENTO[i], _laco("vento_casa"), -16.0, 6.0, 30.0)
		v.play(_rng.randf() * 20.0)
	var casa := get_parent()
	var pos_relogio := Vector3(-1.75, 1.6, 3.0)
	if casa:
		for n in casa.find_children("*grandfather*", "Node3D", true, false):
			pos_relogio = (n as Node3D).global_position - casa.global_position + Vector3(0, 1.6, 0)
			break
	_relogio = _fonte("Relogio", pos_relogio, _laco("relogio"), -14.0, 1.2, 9.0)
	_relogio.play()
	for i in GOTEIRAS.size():
		_goteira.append(_fonte("Goteira%d" % i, GOTEIRAS[i], null, -8.0, 1.5, 12.0))
	_rangido = _fonte("Rangido", RANGIDOS[0], null, -9.0, 2.5, 22.0)
	var sino_pos := Vector3(6.6, 2.1, -7.6)
	if casa and "SINO" in casa:
		sino_pos = casa.SINO + Vector3(0, 2.1, 0)
	_sino = _fonte("SinoHoras", sino_pos, null, -2.0, 12.0, 120.0)
	_t_goteira = _rng.randf_range(2.0, 6.0)
	_t_rangido = _rng.randf_range(12.0, 30.0)


func _process(delta: float) -> void:
	_t_goteira -= delta
	if _t_goteira <= 0.0:
		_t_goteira = _rng.randf_range(2.5, 9.0)
		var p := _goteira[_rng.randi() % _goteira.size()]
		p.stream = load(DIR + "goteira_%d.ogg" % _rng.randi_range(1, 3))
		p.pitch_scale = _rng.randf_range(0.85, 1.15)
		p.play()
	_t_rangido -= delta
	if _t_rangido <= 0.0:
		_t_rangido = _rng.randf_range(18.0, 55.0)
		_rangido.position = RANGIDOS[_rng.randi() % RANGIDOS.size()]
		_rangido.stream = load(DIR + "rangido_%d.ogg" % _rng.randi_range(1, 3))
		_rangido.pitch_scale = _rng.randf_range(0.8, 1.1)
		_rangido.play()


## Sino das horas: n badaladas (1..12), cada uma com uma das 6 variações, ~3,2 s entre elas.
func tocar_horas(n: int = 6) -> void:
	if _tocando_horas:
		_faltam = mini(_faltam + n, 12)   # tocaram a sineta no meio das horas: soma, não ignora
		return
	_tocando_horas = true
	_faltam = clampi(n, 1, 12)
	var i := -1
	while _faltam > 0:
		_faltam -= 1
		i += 1
		if not is_inside_tree():
			return
		badalou.emit()
		_sino.stream = load(DIR + "badalada_%d.ogg" % (i % 6 + 1))
		_sino.play()
		await get_tree().create_timer(3.2).timeout
		if not is_instance_valid(self):
			return
	_tocando_horas = false
	horas_terminaram.emit()


func _fonte(nome: String, pos: Vector3, stream: AudioStream, db: float, unidade: float, alcance: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = nome
	p.position = pos
	p.stream = stream
	p.volume_db = db
	p.unit_size = unidade
	p.max_distance = alcance
	p.attenuation_filter_cutoff_hz = 3500.0
	p.attenuation_filter_db = -18.0
	add_child(p)
	return p


func _laco(nome: String) -> AudioStream:
	var s: AudioStream = load(DIR + nome + ".ogg")
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	return s

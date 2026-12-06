extends Node3D
# ==============================================================================
# OLHOS ESPIANDO ATRÁS DAS ÁRVORES (criado por exterior_detalhes.gd)
# ==============================================================================
# Pares de olhos na beira do tronco das árvores secas do fundo do cemitério, na
# altura de uma pessoa, virados para a pista, como se o corpo estivesse escondido
# atrás da árvore. Só árvores a mais de DIST_PISTA da pista (eixo x = 0).
# - Jogador a menos de DIST_SOME ou olhando de frente: piscam e apagam devagar.
# - De vez em quando um par troca de árvore, sempre fora da vista da câmera.
# Só visual e local (cada PC sorteia os seus, sem rede). Sem luz de verdade:
# usa os olhos de scripts/olhos.gd (no estilo escolhido em Olhos.ESTILO).

const Olhos := preload("res://scripts/olhos.gd")

const PARES := 8
const DIST_PISTA := 25.0       # árvore a mais disto da pista
const DIST_SOME := 12.0        # jogador mais perto que isto: somem
const ANG_FRENTE := 12.0       # olhando a menos disto (graus) = olhando de frente
const ANG_VISTA := 55.0        # fora disto = a câmera não está vendo (pode trocar de árvore)
const DIST_MAX := 75.0         # mais longe que isto: escondido (não gasta nada)
const ALTURA := 1.6
const RAIO_TRONCO := 0.3
const RAIO_OLHO := 0.032
const COR := Color(1.0, 0.08, 0.02)
const TROCA_MIN := 9.0         # segundos entre trocas de árvore
const TROCA_MAX := 20.0
const TEMPO_VOLTA := 6.0       # depois de sumir, espera isto antes de reaparecer em outra árvore
const PASSO := 0.1             # o teste de distância/ângulo roda 10x por segundo
const ESCALA_DIST := 12.0      # de longe o par cresce (dist / isto, até ESCALA_MAX) para não virar menos de 1 pixel
const ESCALA_MAX := 4.0

var arvores: Node = null       # nó "ArvoresSecas" do mapa (exterior_detalhes passa)

var _troncos: Array[Vector3] = []
var _pares: Array = []         # {no, arvore, estado, espera, tween}
var _rng := RandomNumberGenerator.new()
var _acc := 0.0
var _troca := 0.0

func _ready() -> void:
	name = "OlhosEspiando"
	_rng.randomize()
	_troca = _rng.randf_range(TROCA_MIN, TROCA_MAX)
	_juntar_arvores.call_deferred()

func _juntar_arvores() -> void:
	if arvores == null:
		return
	for c in arvores.get_children():
		if c is Node3D:
			var p := (c as Node3D).global_position
			if _dist_pista(p) > DIST_PISTA:
				_troncos.append(p)
	var n := mini(PARES, _troncos.size())
	var livres := range(_troncos.size())
	for i in range(n):
		var k: int = livres.pop_at(_rng.randi_range(0, livres.size() - 1))
		var par := _criar_par()
		add_child(par)
		var d := {"no": par, "arvore": k, "estado": "visivel", "espera": 0.0, "tween": null}
		_pares.append(d)
		_colocar(d, k)
	set_process(n > 0)

# Distância (no chão) até a pista: o eixo x = 0 do portão (z 35) até o fundo (z -96)
static func _dist_pista(p: Vector3) -> float:
	var z := clampf(p.z, -96.0, 35.0)
	return Vector2(p.x, p.z).distance_to(Vector2(0.0, z))

func _criar_par() -> Node3D:
	var par := Node3D.new()
	var cabeca := Node3D.new()      # inclinada, como quem espia pela beira do tronco
	cabeca.name = "Cabeca"
	par.add_child(cabeca)
	for lado in [-1.0, 1.0]:
		var o := Olhos.criar(COR, RAIO_OLHO)
		o.position = Vector3(0.034 * lado, 0, 0)
		cabeca.add_child(o)
	return par

# Põe o par na beira do tronco k, do lado de um dos cantos, virado para a pista
func _colocar(d: Dictionary, k: int) -> void:
	var t := _troncos[k]
	var alvo := Vector3(0.0, ALTURA, clampf(t.z, -96.0, 35.0))
	var para_pista := Vector3(alvo.x - t.x, 0, alvo.z - t.z).normalized()
	var lado := Vector3(-para_pista.z, 0, para_pista.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var par: Node3D = d["no"]
	# metade do rosto para fora do tronco: o olho de dentro fica rente à casca
	par.global_position = t + Vector3(0, ALTURA + _rng.randf_range(-0.12, 0.1), 0) + lado * (RAIO_TRONCO + 0.01) + para_pista * 0.06
	var olhar := par.global_position + para_pista * 10.0 - lado * 1.5
	par.look_at(Vector3(olhar.x, par.global_position.y, olhar.z), Vector3.UP)
	var cab: Node3D = par.get_node("Cabeca")
	# cabeça deitada para o lado do tronco (só o rosto aparece na beira)
	var sinal := signf(lado.dot(par.global_transform.basis.x))
	cab.rotation.z = -sinal * _rng.randf_range(0.35, 0.6)
	cab.position.x = 0.0
	d["arvore"] = k

func _process(dt: float) -> void:
	_acc += dt
	if _acc < PASSO:
		return
	var passo := _acc
	_acc = 0.0
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cpos := cam.global_position
	var frente := -cam.global_transform.basis.z
	_troca -= passo
	var trocar_um := _troca <= 0.0
	if trocar_um:
		_troca = _rng.randf_range(TROCA_MIN, TROCA_MAX)
	for d in _pares:
		var par: Node3D = d["no"]
		if not is_instance_valid(par):
			continue
		var para := par.global_position - cpos
		var dist := para.length()
		var ang := rad_to_deg(frente.angle_to(para / maxf(dist, 0.001)))
		var vendo := ang < ANG_VISTA and dist < DIST_MAX
		par.scale = Vector3.ONE * clampf(dist / ESCALA_DIST, 1.0, ESCALA_MAX)
		match d["estado"]:
			"visivel":
				par.visible = dist < DIST_MAX
				if dist < DIST_SOME or (ang < ANG_FRENTE and dist < DIST_MAX):
					_sumir(d)
				elif trocar_um and not vendo:
					trocar_um = false
					_mudar(d, cpos, frente)
			"apagado":
				d["espera"] -= passo
				if d["espera"] <= 0.0:
					_mudar(d, cpos, frente)

# Pisca duas vezes e apaga devagar (sem som)
func _sumir(d: Dictionary) -> void:
	d["estado"] = "sumindo"
	var par: Node3D = d["no"]
	var cab: Node3D = par.get_node("Cabeca")
	_matar_tween(d)
	var t := par.create_tween()
	d["tween"] = t
	t.tween_property(cab, "scale:y", 0.05, 0.12)
	t.tween_property(cab, "scale:y", 1.0, 0.14)
	t.tween_interval(0.35)
	t.tween_property(cab, "scale:y", 0.05, 0.12)
	t.tween_property(cab, "scale:y", 1.0, 0.18)
	t.tween_interval(0.2)
	t.tween_property(cab, "scale", Vector3(0.6, 0.02, 0.6), 0.9).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:
		if not is_instance_valid(par):
			return
		par.visible = false
		d["estado"] = "apagado"
		d["espera"] = TEMPO_VOLTA + _rng.randf_range(0.0, 4.0))

# Vai para outra árvore livre que a câmera não esteja vendo e acende devagar
func _mudar(d: Dictionary, cpos: Vector3, frente: Vector3) -> void:
	var ocupadas := {}
	for o in _pares:
		ocupadas[o["arvore"]] = true
	var opcoes: Array = []
	for k in range(_troncos.size()):
		if ocupadas.has(k):
			continue
		var p := _troncos[k] + Vector3(0, ALTURA, 0)
		var para := p - cpos
		var dist := para.length()
		if dist < DIST_SOME + 6.0 or dist > DIST_MAX:
			continue
		if rad_to_deg(frente.angle_to(para.normalized())) < ANG_VISTA:
			continue
		opcoes.append(k)
	var par: Node3D = d["no"]
	if opcoes.is_empty():
		# nenhuma árvore boa agora: tenta de novo daqui a pouco (continua onde está)
		if d["estado"] == "apagado":
			d["espera"] = 2.0
		return
	_matar_tween(d)
	_colocar(d, opcoes[_rng.randi_range(0, opcoes.size() - 1)])
	var cab: Node3D = par.get_node("Cabeca")
	cab.scale = Vector3(0.6, 0.02, 0.6)
	par.visible = true
	d["estado"] = "visivel"
	var t := par.create_tween()
	d["tween"] = t
	t.tween_property(cab, "scale", Vector3.ONE, 1.6).set_trans(Tween.TRANS_SINE)

func _matar_tween(d: Dictionary) -> void:
	var t = d.get("tween")
	if t is Tween and (t as Tween).is_valid():
		(t as Tween).kill()
	d["tween"] = null

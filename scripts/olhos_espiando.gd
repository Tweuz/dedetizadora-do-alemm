extends Node3D
# ==============================================================================
# VULTOS ESPIANDO ATRÁS DAS ÁRVORES (criado por exterior_detalhes.gd)
# ==============================================================================
# Só nas árvores secas das BORDAS e do FUNDO do mapa (as mais longe da pista, em
# largura e em comprimento). Cada uma pode ter um vulto: silhueta escura de cabeça
# e ombro saindo de trás do tronco (só um pedaço), cabeça inclinada, dedos compridos
# agarrados na casca e os olhos dentro do rosto, olhando para o caminho.
# - Jogador a menos de DIST_SOME ou olhando de frente: pisca e se esconde atrás do
#   tronco devagar (desliza para trás), depois some.
# - De vez em quando um vulto troca de árvore, sempre fora da vista da câmera.
# Só visual e local (cada PC sorteia os seus, sem rede). Sem luz de verdade.

const Olhos := preload("res://scripts/olhos.gd")

const PARES := 6
const DIST_PISTA := 25.0       # árvore a mais disto da pista
const BORDA_X := 36.0          # "fundo" = |x| acima disto (bordas leste/oeste)...
const FUNDO_Z := -80.0         # ...ou z abaixo disto (fim do cemitério)
const DIST_SOME := 12.0        # jogador mais perto que isto: some
const ANG_FRENTE := 12.0       # olhando a menos disto (graus) = olhando de frente
const ANG_VISTA := 55.0        # fora disto = a câmera não está vendo (pode trocar de árvore)
const DIST_MAX := 75.0         # mais longe que isto: escondido (não gasta nada)
const ALTURA := 1.6
const RAIO_TRONCO := 0.25      # se a árvore não tiver malha de cilindro
const RAIO_CABECA := 0.12
const RAIO_OLHO := 0.03
const COR := Color(1.0, 0.08, 0.02)
const TROCA_MIN := 9.0         # segundos entre trocas de árvore
const TROCA_MAX := 20.0
const TEMPO_VOLTA := 6.0       # depois de sumir, espera isto antes de reaparecer em outra árvore
const PASSO := 0.1             # o teste de distância/ângulo roda 10x por segundo
const ESCALA_DIST := 15.0      # de longe os olhos crescem um pouco (até OLHO_MAX) para não sumir no pixel
const OLHO_MAX := 2.6

var arvores: Node = null       # nó "ArvoresSecas" do mapa (exterior_detalhes passa)

var _troncos: Array[Vector3] = []
var _raios: Array[float] = []
var _pares: Array = []         # {no, arvore, estado, espera, tween, lado}
var _rng := RandomNumberGenerator.new()
var _acc := 0.0
var _troca := 0.0

static var _mat_vulto: StandardMaterial3D
static var _mat_mao: StandardMaterial3D

func _ready() -> void:
	name = "OlhosEspiando"
	_rng.randomize()
	_troca = _rng.randf_range(TROCA_MIN, TROCA_MAX)
	_juntar_arvores.call_deferred()

static func _e_fundo(p: Vector3) -> bool:
	return _dist_pista(p) > DIST_PISTA and (absf(p.x) >= BORDA_X or p.z <= FUNDO_Z)

func _juntar_arvores() -> void:
	if arvores == null:
		return
	for c in arvores.get_children():
		if c is Node3D:
			var p := (c as Node3D).global_position
			if _e_fundo(p):
				_troncos.append(p)
				_raios.append(_raio_tronco(c))
	var n := mini(PARES, _troncos.size())
	var livres := range(_troncos.size())
	for i in range(n):
		var k: int = livres.pop_at(_rng.randi_range(0, livres.size() - 1))
		var par := _criar_vulto()
		add_child(par)
		var d := {"no": par, "arvore": k, "estado": "visivel", "espera": 0.0, "tween": null, "lado": 1.0}
		_pares.append(d)
		_colocar(d, k)
	set_process(n > 0)

# Raio do tronco na altura da cabeça (o tronco é um cone: largo embaixo, fino em cima)
static func _raio_tronco(arvore: Node) -> float:
	for mi in arvore.find_children("*", "MeshInstance3D", true, false):
		var m = (mi as MeshInstance3D).mesh
		if m is CylinderMesh:
			var c := m as CylinderMesh
			var t := clampf(ALTURA / maxf(c.height, 0.1), 0.0, 1.0)
			return lerpf(c.bottom_radius, c.top_radius, t)
	return RAIO_TRONCO

# Distância (no chão) até a pista: o eixo x = 0 do portão (z 35) até o fundo (z -96)
static func _dist_pista(p: Vector3) -> float:
	var z := clampf(p.z, -96.0, 35.0)
	return Vector2(p.x, p.z).distance_to(Vector2(0.0, z))

# par (no eixo do tronco, -Z virado para a pista)
#   Vulto (desliza para fora/para trás do tronco)
#     Cabeca (inclinada) -> malha + Olhos
#     Ombro, Mao (dedos na casca)
func _criar_vulto() -> Node3D:
	if _mat_vulto == null:
		_mat_vulto = StandardMaterial3D.new()
		_mat_vulto.albedo_color = Color(0.05, 0.048, 0.05)
		_mat_vulto.roughness = 1.0
		# um fio de luar (sem luz de verdade): no breu o vulto ainda se destaca do céu preto
		_mat_vulto.emission_enabled = true
		_mat_vulto.emission = Color(0.11, 0.12, 0.16)
		_mat_mao = StandardMaterial3D.new()
		_mat_mao.albedo_color = Color(0.11, 0.1, 0.095)
		_mat_mao.roughness = 0.9
		_mat_mao.emission_enabled = true
		_mat_mao.emission = Color(0.1, 0.1, 0.11)
	var par := Node3D.new()
	var vulto := Node3D.new()
	vulto.name = "Vulto"
	par.add_child(vulto)
	var cab := Node3D.new()
	cab.name = "Cabeca"
	vulto.add_child(cab)
	var esf := SphereMesh.new()
	esf.radius = RAIO_CABECA
	esf.height = RAIO_CABECA * 2.5      # cabeça comprida
	esf.radial_segments = 8
	esf.rings = 5
	var mc := MeshInstance3D.new()
	mc.mesh = esf
	mc.material_override = _mat_vulto
	mc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cab.add_child(mc)
	var olhos := Node3D.new()
	olhos.name = "Olhos"
	cab.add_child(olhos)
	for lado in [-1.0, 1.0]:
		var o := Olhos.criar(COR, RAIO_OLHO)
		o.position = Vector3(0.045 * lado, 0.025, -RAIO_CABECA * 0.86)
		olhos.add_child(o)
	# ombro: um pedaço só, quase todo atrás do tronco
	var om := SphereMesh.new()
	om.radius = 0.2
	om.height = 0.2
	om.radial_segments = 8
	om.rings = 4
	var mo := MeshInstance3D.new()
	mo.name = "Ombro"
	mo.mesh = om
	mo.material_override = _mat_vulto
	mo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vulto.add_child(mo)
	# pescoço comprido, um pouco para a frente
	var pe := CylinderMesh.new()
	pe.top_radius = 0.045
	pe.bottom_radius = 0.07
	pe.height = 0.24
	pe.radial_segments = 6
	pe.rings = 1
	var mp := MeshInstance3D.new()
	mp.name = "Pescoco"
	mp.mesh = pe
	mp.material_override = _mat_vulto
	mp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vulto.add_child(mp)
	# dedos compridos agarrados na frente do tronco
	var mao := Node3D.new()
	mao.name = "Mao"
	vulto.add_child(mao)
	for i in range(4):
		var b := BoxMesh.new()
		b.size = Vector3(0.15 + 0.03 * sin(i * 1.7), 0.016, 0.022)
		var md := MeshInstance3D.new()
		md.mesh = b
		md.material_override = _mat_mao
		md.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		md.position = Vector3(0, -0.36 - 0.034 * i, 0)
		md.rotation.z = 0.12 * (i - 1.5)
		mao.add_child(md)
	return par

# Põe o vulto no tronco k, de um dos lados, virado para a pista
func _colocar(d: Dictionary, k: int) -> void:
	var t := _troncos[k]
	var r := _raios[k]
	var alvo := Vector3(0.0, 0.0, clampf(t.z, -96.0, 35.0))
	var par: Node3D = d["no"]
	par.global_position = t + Vector3(0, ALTURA + _rng.randf_range(-0.12, 0.08), 0)
	par.look_at(Vector3(alvo.x, par.global_position.y, alvo.z), Vector3.UP)
	var s := 1.0 if _rng.randf() < 0.5 else -1.0
	d["lado"] = s
	d["arvore"] = k
	var vulto: Node3D = par.get_node("Vulto")
	var cab: Node3D = vulto.get_node("Cabeca")
	var mao: Node3D = vulto.get_node("Mao")
	var ombro: Node3D = vulto.get_node("Ombro")
	# cabeça: 2/3 para fora da beira do tronco, um pouco atrás; inclinada, topo para fora
	cab.position = Vector3.ZERO
	cab.rotation = Vector3(0.1, s * 0.25, -s * _rng.randf_range(0.4, 0.6))
	ombro.position = Vector3(-s * 0.06, -0.34, 0.1)
	ombro.scale = Vector3(1.35, 1.0, 0.9)
	ombro.rotation.z = s * 0.25          # ombro caído para fora
	var pescoco: Node3D = vulto.get_node("Pescoco")
	pescoco.position = Vector3(-s * 0.03, -0.18, 0.05)
	pescoco.rotation = Vector3(-0.2, 0, s * 0.3)
	# dedos na frente da casca, saindo da beira para o meio do tronco
	mao.position = Vector3(-s * 0.1, 0.0, -(sqrt(maxf(r * r - 0.01, 0.0)) + 0.01) - 0.04)
	d["fora"] = Vector3(s * (r + 0.05), 0, 0.04)
	d["dentro"] = Vector3(s * (r - 0.22), 0, 0.32)   # escondido atrás do tronco
	vulto.position = d["fora"]
	(vulto.get_node("Cabeca/Olhos") as Node3D).scale = Vector3.ONE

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
		var esc := clampf(dist / ESCALA_DIST, 1.0, OLHO_MAX)
		for o in par.get_node("Vulto/Cabeca/Olhos").get_children():
			(o as Node3D).scale = Vector3.ONE * esc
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

# Pisca duas vezes e se esconde atrás do tronco devagar (sem som)
func _sumir(d: Dictionary) -> void:
	d["estado"] = "sumindo"
	var par: Node3D = d["no"]
	var vulto: Node3D = par.get_node("Vulto")
	var olhos: Node3D = vulto.get_node("Cabeca/Olhos")
	_matar_tween(d)
	var t := par.create_tween()
	d["tween"] = t
	t.tween_property(olhos, "scale:y", 0.05, 0.12)
	t.tween_property(olhos, "scale:y", 1.0, 0.14)
	t.tween_interval(0.35)
	t.tween_property(olhos, "scale:y", 0.05, 0.12)
	t.tween_property(olhos, "scale:y", 1.0, 0.18)
	t.tween_interval(0.2)
	t.tween_property(vulto, "position", d["dentro"], 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(func() -> void:
		if not is_instance_valid(par):
			return
		par.visible = false
		d["estado"] = "apagado"
		d["espera"] = TEMPO_VOLTA + _rng.randf_range(0.0, 4.0))

# Vai para outra árvore livre que a câmera não esteja vendo e sai de trás do tronco devagar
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
	var vulto: Node3D = par.get_node("Vulto")
	vulto.position = d["dentro"]
	par.visible = true
	d["estado"] = "visivel"
	var t := par.create_tween()
	d["tween"] = t
	t.tween_property(vulto, "position", d["fora"], 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _matar_tween(d: Dictionary) -> void:
	var t = d.get("tween")
	if t is Tween and (t as Tween).is_valid():
		(t as Tween).kill()
	d["tween"] = null

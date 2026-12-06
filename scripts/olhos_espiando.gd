extends Node3D
# ==============================================================================
# VULTOS ATRÁS DAS ÚLTIMAS ÁRVORES DA ESTRADA (criado por entrada_detalhes.gd)
# ==============================================================================
# Dois vultos, um de cada lado da estrada de entrada, nas árvores mortas mais
# longe da van (as últimas antes do portão). Cada um fica de lado, com o corpo
# escondido atrás do tronco, só a cabeça, um pedaço do ombro e os dedos na casca
# aparecendo. NÃO some: fica ali o tempo todo, virando a cabeça para seguir o
# jogador que passa, e pisca de vez em quando.
# Não existe olho sem corpo no jogo: este é o único lugar com olhos na floresta.
# Só visual e local (cada PC vira a cabeça para a própria câmera, sem rede).
# Sem luz de verdade.

const Olhos := preload("res://scripts/olhos.gd")

const ALTURA := 1.62            # altura da cabeça
const RAIO_TRONCO := 0.24       # se não der para medir a malha
const RAIO_CABECA := 0.12
const RAIO_OLHO := 0.03
const COR := Color(1.0, 0.08, 0.02)
const ESCALA_DIST := 15.0       # de longe os olhos crescem um pouco (até OLHO_MAX) para não sumir no pixel
const OLHO_MAX := 2.6
const GIRO_MAX := 1.35          # quanto a cabeça vira para os lados (rad, a partir da pista)
const INCL_MAX := 0.5           # quanto olha para cima/baixo
const VEL_CABECA := 2.2         # rapidez com que a cabeça acompanha (devagar = mais sinistro)
const DIST_MAX := 95.0          # mais longe que isto: para de processar

var arvores: Array = []         # MeshInstance3D das árvores (entrada_detalhes passa)

var _vultos: Array = []         # {no, vulto, cab, olhos, lado, roll, piscar}
var _rng := RandomNumberGenerator.new()

static var _mat_vulto: StandardMaterial3D
static var _mat_mao: StandardMaterial3D

func _ready() -> void:
	name = "OlhosEspiando"
	_rng.randomize()
	_montar.call_deferred()

func _montar() -> void:
	for a in arvores:
		if a is MeshInstance3D and is_instance_valid(a):
			var med := _medir_tronco(a)
			var d := _criar_vulto()
			add_child(d["no"])
			_vultos.append(d)
			_colocar(d, med[0], med[1])
	set_process(not _vultos.is_empty())

# Centro e raio do tronco na altura da cabeça, lidos da malha (o tronco é torto)
static func _medir_tronco(mi: MeshInstance3D) -> Array:
	var centro := mi.global_position + Vector3(0, ALTURA, 0)
	var raio := RAIO_TRONCO
	if mi.mesh == null or mi.mesh.get_surface_count() == 0:
		return [centro, raio]
	var esc := maxf(mi.global_transform.basis.get_scale().y, 0.01)
	var y_loc := ALTURA / esc
	var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var soma := Vector3.ZERO
	var pts: Array[Vector3] = []
	for v in verts:
		# só o tronco (perto do eixo), na faixa de altura da cabeça
		if absf(v.y - y_loc) < 0.12 and Vector2(v.x, v.z).length() < 0.5:
			pts.append(v)
			soma += v
	if pts.size() < 3:
		return [centro, raio]
	var m := soma / pts.size()
	var r := 0.0
	for v in pts:
		r = maxf(r, Vector2(v.x - m.x, v.z - m.z).length())
	centro = mi.global_transform * Vector3(m.x, y_loc, m.z)
	return [centro, clampf(r * esc, 0.1, 0.4)]

# par (no eixo do tronco, -Z virado para a estrada)
#   Vulto (atrás/do lado do tronco)
#     Cabeca -> malha + Olhos      (gira seguindo o jogador)
#     Pescoco, Ombro, Tronco (quase todo atrás da árvore), Mao (dedos na casca)
func _criar_vulto() -> Dictionary:
	if _mat_vulto == null:
		_mat_vulto = StandardMaterial3D.new()
		_mat_vulto.albedo_color = Color(0.05, 0.048, 0.05)
		_mat_vulto.roughness = 1.0
		# um fio de luar (sem luz de verdade): no breu o vulto ainda se destaca do fundo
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
	_peca(cab, esf, _mat_vulto, Vector3.ZERO)
	var olhos := Node3D.new()
	olhos.name = "Olhos"
	cab.add_child(olhos)
	for lado in [-1.0, 1.0]:
		var o := Olhos.criar(COR, RAIO_OLHO)
		o.position = Vector3(0.045 * lado, 0.025, -RAIO_CABECA * 0.86)
		olhos.add_child(o)
	var pe := CylinderMesh.new()
	pe.top_radius = 0.045
	pe.bottom_radius = 0.07
	pe.height = 0.26
	pe.radial_segments = 6
	pe.rings = 1
	_peca(vulto, pe, _mat_vulto, Vector3.ZERO).name = "Pescoco"
	var om := SphereMesh.new()
	om.radius = 0.2
	om.height = 0.2
	om.radial_segments = 8
	om.rings = 4
	_peca(vulto, om, _mat_vulto, Vector3.ZERO).name = "Ombro"
	# tronco do corpo, magro e comprido: fica atrás da árvore (de lado aparece um pedaço)
	var tr := CapsuleMesh.new()
	tr.radius = 0.15
	tr.height = 1.3
	tr.radial_segments = 8
	tr.rings = 3
	_peca(vulto, tr, _mat_vulto, Vector3.ZERO).name = "Corpo"
	# dedos compridos agarrados na frente do tronco
	var mao := Node3D.new()
	mao.name = "Mao"
	vulto.add_child(mao)
	for i in range(4):
		var b := BoxMesh.new()
		b.size = Vector3(0.15 + 0.03 * sin(i * 1.7), 0.016, 0.022)
		var md := _peca(mao, b, _mat_mao, Vector3(0, -0.36 - 0.034 * i, 0))
		md.rotation.z = 0.12 * (i - 1.5)
	return {"no": par, "vulto": vulto, "cab": cab, "olhos": olhos, "lado": 1.0, "roll": 0.0,
		"piscar": _rng.randf_range(2.0, 5.0), "giro": 0.0, "incl": 0.0}

static func _peca(pai: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(mi)
	return mi

# Põe o vulto no tronco: -Z virado para a estrada, saindo pelo lado da van (de onde
# o jogador vem), corpo atrás do tronco.
func _colocar(d: Dictionary, centro: Vector3, r: float) -> void:
	var par: Node3D = d["no"]
	par.global_position = centro
	par.look_at(Vector3(0.0, centro.y, centro.z), Vector3.UP)
	# lado (+X ou -X do par) que aponta para a van (+Z do mundo)
	var s := signf(par.global_transform.basis.x.z)
	if s == 0.0:
		s = 1.0
	d["lado"] = s
	d["roll"] = -s * 0.38            # cabeça inclinada, topo para fora do tronco
	var vulto: Node3D = d["vulto"]
	# cabeça 2/3 para fora da beira do tronco, um pouco atrás
	vulto.position = Vector3(s * (r + 0.04), 0, 0.06)
	var cab: Node3D = d["cab"]
	cab.position = Vector3.ZERO
	cab.rotation = Vector3(0.05, 0, d["roll"])
	var pescoco: Node3D = vulto.get_node("Pescoco")
	pescoco.position = Vector3(-s * 0.05, -0.19, 0.06)
	pescoco.rotation = Vector3(-0.2, 0, s * 0.35)
	var ombro: Node3D = vulto.get_node("Ombro")
	ombro.position = Vector3(-s * 0.1, -0.36, 0.14)
	ombro.scale = Vector3(1.35, 1.0, 0.9)
	ombro.rotation.z = s * 0.25          # ombro caído para fora
	var corpo: Node3D = vulto.get_node("Corpo")
	corpo.position = Vector3(-s * 0.16, -0.98, 0.24)
	corpo.rotation.z = s * 0.06
	# dedos na frente da casca, saindo da beira para o meio do tronco
	var mao: Node3D = vulto.get_node("Mao")
	# (no par: x = metade do raio, z = na frente da casca; o vulto está deslocado)
	mao.position = Vector3(-s * (r * 0.5 + 0.04), 0.0, -r * 0.87 - 0.03 - 0.06)

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cpos := cam.global_position
	for d in _vultos:
		var par: Node3D = d["no"]
		if not is_instance_valid(par):
			continue
		var dist := par.global_position.distance_to(cpos)
		if dist > DIST_MAX:
			continue
		var cab: Node3D = d["cab"]
		var vulto: Node3D = d["vulto"]
		# direção da câmera no espaço do vulto (frente = -Z)
		var loc: Vector3 = vulto.global_transform.affine_inverse() * cpos - cab.position
		var giro := clampf(atan2(-loc.x, -loc.z), -GIRO_MAX, GIRO_MAX)
		var incl := clampf(atan2(loc.y, Vector2(loc.x, loc.z).length()), -INCL_MAX, INCL_MAX)
		var k := 1.0 - exp(-VEL_CABECA * dt)
		d["giro"] = lerp_angle(d["giro"], giro, k)
		d["incl"] = lerpf(d["incl"], incl, k)
		cab.rotation = Vector3(0.05 + d["incl"], d["giro"], d["roll"])
		var esc := clampf(dist / ESCALA_DIST, 1.0, OLHO_MAX)
		var olhos: Node3D = d["olhos"]
		for o in olhos.get_children():
			(o as Node3D).scale = Vector3.ONE * esc
		d["piscar"] -= dt
		if d["piscar"] <= 0.0:
			d["piscar"] = _rng.randf_range(3.0, 7.0)
			var t := olhos.create_tween()
			t.tween_property(olhos, "scale:y", 0.05, 0.08)
			t.tween_property(olhos, "scale:y", 1.0, 0.12)

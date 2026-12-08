extends Node3D
# ==============================================================================
# OLHOS ESPIANDO ATRÁS DAS ÁRVORES DA ESTRADA (criado por entrada_detalhes.gd)
# ==============================================================================
# Rodada 10: só um par de olhos e as mãos (dedos agarrados na casca), sem corpo nem
# cabeça. Ficam nas árvores da floresta LONGE da estrada (|x| >= X_MIN), viradas
# para o jogador. Quando o jogador vira e olha direto para eles, piscam e somem; um
# tempo depois reaparecem em outra árvore que esteja FORA da vista dele.
# Olhos pequenos e fracos (de longe crescem só um pouco para não sumir no pixel).
# Só visual e local (cada PC tem os seus, sem rede). Sem luz de verdade.
# Cada espião é um nó "Vulto" (o teste conta olho fora de "Vulto" como olho solto).

const Olhos := preload("res://scripts/olhos.gd")

const ALTURA := 1.55            # altura dos olhos
const RAIO_TRONCO := 0.24       # tronco da floresta na altura dos olhos (antes da escala)
const RAIO_OLHO := 0.019
const COR := Color(0.55, 0.05, 0.02)
const ESCALA_DIST := 10.0       # de longe os olhos crescem um pouco (até OLHO_MAX)
const OLHO_MAX := 2.0
const N_ESPIOES := 2
const X_MIN := 9.0              # longe da estrada (o jogador anda em |x| < 3)
const Z_MIN := 36.0             # só a floresta da estrada (do portão para fora)
const Z_MAX := 100.0
const DIST_MIN := 10.0          # para reaparecer: nem perto demais...
const DIST_MAX := 42.0          # ...nem longe demais
const ANG_VISTO := 16.0         # graus: olhando direto para eles = somem
const ANG_FORA := 70.0          # graus: só reaparecem fora disto (fora da tela)
const ESPERA_MIN := 3.5
const ESPERA_MAX := 8.0
const DIST_PROCESSA := 120.0

var arvores: Array = []         # árvores mortas (MeshInstance3D): reserva, se a floresta não tiver posições
var pontos: Array = []          # [Vector3 base do tronco, raio] (o teste passa direto)

var _spots: Array = []          # [centro na altura dos olhos, raio]
var _esp: Array = []            # {no, vulto, olhos, maos, spot, visivel, timer, piscar}
var _rng := RandomNumberGenerator.new()
var _montado := false

static var _mat_mao: StandardMaterial3D

func _ready() -> void:
	name = "OlhosEspiando"
	_rng.randomize()
	_montar.call_deferred()

func _montar() -> void:
	_spots.clear()
	for p in pontos:
		_spots.append([(p[0] as Vector3) + Vector3(0, ALTURA, 0), float(p[1])])
	if _spots.is_empty():
		_ler_floresta()
	if _spots.is_empty():
		for a in arvores:
			if a is MeshInstance3D and is_instance_valid(a):
				_spots.append(_medir_tronco(a))
	for i in range(N_ESPIOES):
		var d := _criar()
		add_child(d["no"])
		d["timer"] = 0.6 + i * 2.0
		_esp.append(d)
	_montado = true
	set_process(not _spots.is_empty())

# Troncos da floresta (MultiMesh da abertura) longe da estrada
func _ler_floresta() -> void:
	var ab: Node = get_parent()
	while ab and ab.get_node_or_null("Forest") == null:
		ab = ab.get_parent()
	if ab == null:
		return
	for mmi in ab.get_node("Forest").get_children():
		if not mmi is MultiMeshInstance3D:
			continue
		var mm: MultiMesh = (mmi as MultiMeshInstance3D).multimesh
		if mm == null:
			continue
		var gt: Transform3D = (mmi as Node3D).global_transform
		for i in range(mm.instance_count):
			var t: Transform3D = gt * mm.get_instance_transform(i)
			var o := t.origin
			if absf(o.x) < X_MIN or o.z < Z_MIN or o.z > Z_MAX:
				continue
			var esc := Vector2(t.basis.x.length(), t.basis.z.length()).length() / sqrt(2.0)
			_spots.append([o + Vector3(0, ALTURA, 0), RAIO_TRONCO * esc])

# Centro e raio do tronco na altura dos olhos, lidos da malha (o tronco é torto)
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

# par (no eixo do tronco, -Z virado para o jogador)
#   Vulto (deslocado para a beira do tronco)
#     Olhos  (2 olhos)
#     Mao0 (dedos na casca do lado de onde espia), Mao1 (do outro lado, mais baixo)
func _criar() -> Dictionary:
	if _mat_mao == null:
		_mat_mao = StandardMaterial3D.new()
		_mat_mao.albedo_color = Color(0.3, 0.27, 0.24)   # pele morta, clara contra a casca
		_mat_mao.roughness = 0.9
		_mat_mao.emission_enabled = true          # um fio de luar: no breu os dedos ainda aparecem
		_mat_mao.emission = Color(0.06, 0.06, 0.065)
	var par := Node3D.new()
	par.visible = false
	var vulto := Node3D.new()
	vulto.name = "Vulto"
	par.add_child(vulto)
	var olhos := Node3D.new()
	olhos.name = "Olhos"
	vulto.add_child(olhos)
	for lado in [-1.0, 1.0]:
		var o := Olhos.criar(COR, RAIO_OLHO)
		o.position = Vector3(0.032 * lado, 0, 0)
		olhos.add_child(o)
	var maos: Array = []
	for k in range(2):
		var mao := Node3D.new()
		mao.name = "Mao%d" % k
		vulto.add_child(mao)
		for i in range(4):
			var b := BoxMesh.new()
			b.size = Vector3(0.17 + 0.04 * sin(i * 1.7 + k), 0.024, 0.026)
			var md := MeshInstance3D.new()
			md.mesh = b
			md.material_override = _mat_mao
			md.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			md.position = Vector3(0, -0.042 * i, 0)
			md.rotation.z = 0.1 * (i - 1.5)
			mao.add_child(md)
		maos.append(mao)
	return {"no": par, "vulto": vulto, "olhos": olhos, "maos": maos, "spot": -1,
		"visivel": false, "timer": 1.0, "piscar": _rng.randf_range(2.0, 5.0), "lado": 1.0}

# Põe o espião no tronco i, virado para cpos, espiando por um lado
func _colocar(d: Dictionary, i: int, cpos: Vector3) -> void:
	var c: Vector3 = _spots[i][0]
	var r: float = _spots[i][1]
	var par: Node3D = d["no"]
	par.global_position = c
	var alvo := Vector3(cpos.x, c.y, cpos.z)
	if alvo.distance_to(c) > 0.1:
		par.look_at(alvo, Vector3.UP)
	var s := 1.0 if _rng.randf() < 0.5 else -1.0
	d["lado"] = s
	var vulto: Node3D = d["vulto"]
	vulto.position = Vector3.ZERO
	var olhos: Node3D = d["olhos"]
	# olhos na beira do tronco, um quase escondido atrás da casca; cabeça inclinada
	olhos.position = Vector3(s * (r + 0.005), 0, -0.02)
	olhos.rotation = Vector3(0, s * 0.35, -s * 0.35)
	olhos.scale = Vector3.ONE
	# Mao0: do lado de onde espia, um pouco abaixo dos olhos, dedos por cima da casca
	# Mao1: do outro lado, mais baixa (agarrada no tronco)
	for k in range(2):
		var lado := s if k == 0 else -s
		var ang := 0.75                     # posição na volta do tronco (0 = de frente)
		var mao: Node3D = d["maos"][k]
		mao.position = Vector3(lado * sin(ang) * (r + 0.012), -0.17 if k == 0 else -0.5, -cos(ang) * (r + 0.012))
		mao.rotation = Vector3(0, lado * ang, 0)
		for f in mao.get_children():
			(f as Node3D).position.x = -lado * 0.06   # dedos apontando para a frente do tronco
	d["spot"] = i

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not _montado:
		return
	var cpos := cam.global_position
	var frente := -cam.global_transform.basis.z
	var cos_visto := cos(deg_to_rad(ANG_VISTO))
	for d in _esp:
		var par: Node3D = d["no"]
		if not is_instance_valid(par):
			continue
		if d["visivel"]:
			var olhos: Node3D = d["olhos"]
			var p := olhos.global_position
			var dist := p.distance_to(cpos)
			if dist > DIST_PROCESSA:
				_esconder(d, false)
				continue
			var esc := clampf(dist / ESCALA_DIST, 1.0, OLHO_MAX)
			for o in olhos.get_children():
				(o as Node3D).scale = Vector3.ONE * esc
			# olhou direto: pisca e some
			if frente.dot((p - cpos).normalized()) > cos_visto:
				_esconder(d, true)
				continue
			d["piscar"] -= dt
			if d["piscar"] <= 0.0:
				d["piscar"] = _rng.randf_range(3.0, 7.0)
				var t := olhos.create_tween()
				t.tween_property(olhos, "scale:y", 0.05, 0.08)
				t.tween_property(olhos, "scale:y", 1.0, 0.12)
		else:
			d["timer"] -= dt
			if d["timer"] <= 0.0:
				var i := _escolher(cpos, frente)
				if i < 0:
					d["timer"] = 1.0
					continue
				_colocar(d, i, cpos)
				par.visible = true
				d["visivel"] = true
				d["piscar"] = _rng.randf_range(2.0, 5.0)

func _esconder(d: Dictionary, piscando: bool) -> void:
	d["visivel"] = false
	d["timer"] = _rng.randf_range(ESPERA_MIN, ESPERA_MAX)
	d["spot"] = -1
	var par: Node3D = d["no"]
	if not piscando:
		par.visible = false
		return
	var olhos: Node3D = d["olhos"]
	var t := olhos.create_tween()
	t.tween_property(olhos, "scale:y", 0.05, 0.07)
	t.tween_callback(func() -> void:
		if is_instance_valid(par) and not d["visivel"]:
			par.visible = false)

# Árvore fora da vista, nem perto nem longe demais, que nenhum outro espião usa
func _escolher(cpos: Vector3, frente: Vector3) -> int:
	var usados := {}
	for e in _esp:
		usados[e["spot"]] = true
	var cos_fora := cos(deg_to_rad(ANG_FORA))
	var cand: Array[int] = []
	for i in range(_spots.size()):
		if usados.has(i):
			continue
		var c: Vector3 = _spots[i][0]
		var dist := c.distance_to(cpos)
		if dist < DIST_MIN or dist > DIST_MAX:
			continue
		if frente.dot((c - cpos).normalized()) > cos_fora:
			continue
		cand.append(i)
	if cand.is_empty():
		return -1
	return cand[_rng.randi() % cand.size()]

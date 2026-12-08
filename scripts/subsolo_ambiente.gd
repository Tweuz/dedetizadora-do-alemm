extends Node3D
# ==============================================================================
# AMBIENTAÇÃO DO 2º SUBSOLO (rodada 10; criado por mapa_expansao._subsolo_fundo)
# ==============================================================================
# As 4 salas lá embaixo eram caixas vazias. Cada uma ganha um tema:
#   A (casa de força): depósito: gerador, rolo de cabo, cabos na parede, caixotes, sacos, prateleira
#   B (oeste): ossário: nichos com caveiras e ossos nas paredes, pilhas de ossos, caveiras no pedestal
#   C (leste): tortura: mesa de esticar, cadeira com correias, pelourinho, grilhões, balde, mesa de ferramentas
#   D (norte): arquivo: arquivos de aço, estante de pastas, escrivaninha com vela, papéis no chão
# Tudo encostado nas paredes (o meio e as passagens ficam livres para o jogador e o padre),
# longe dos bilhetes (s_sub_6..8), do painel de fusíveis e da cela.
# Cada sala vira UMA malha por material (SurfaceTool). Sem luz nova (só chama emissiva).
# Colisão: uma caixa simples por móvel. Camada visual 2 (a lua não entra no subsolo).

const Sub2 := preload("res://scripts/subsolo2.gd")
const CAMADA := 2
const Y := Sub2.Y

var mapa = null                 # mapa_expansao (helpers _mat, _mat_cor, _colisor)

var _st: Dictionary = {}        # material -> SurfaceTool (da sala atual)
var _mats: Dictionary = {}
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	if mapa == null:
		return
	name = "SubsoloAmbiente"
	_rng.seed = 7071     # igual em todas as máquinas
	_mats = {
		"madeira": mapa._mat("madeira", 1.0, Color(0.85, 0.78, 0.72)),
		"madeira_esc": mapa._mat("madeira", 1.0, Color(0.5, 0.44, 0.4)),
		"ferro": mapa._mat("ferro", 0.8, Color(0.55, 0.52, 0.5)),
		"aco": _cor(Color(0.2, 0.21, 0.22), 0.55, 0.5),
		"osso": _cor(Color(0.62, 0.57, 0.46), 0.85),
		"escuro": _cor(Color(0.02, 0.02, 0.02), 1.0),
		"pano": _cor(Color(0.3, 0.25, 0.18), 1.0),
		"couro": _cor(Color(0.16, 0.09, 0.05), 0.7),
		"papel": _cor(Color(0.55, 0.52, 0.44), 1.0),
		"borracha": _cor(Color(0.04, 0.04, 0.045), 0.6),
		"cera": _cor(Color(0.75, 0.7, 0.58), 0.9),
		"chama": mapa._mat_cor(Color(1.0, 0.6, 0.22), 3.0),
		"sangue": _cor(Color(0.2, 0.02, 0.015), 0.35),
	}
	_sala_a()
	_fechar("AmbienteA")
	_sala_b()
	_fechar("AmbienteB")
	_sala_c()
	_fechar("AmbienteC")
	_sala_d()
	_fechar("AmbienteD")

func _cor(c: Color, rug: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rug
	m.metallic = metal
	return m

# ------------------------------------------------------------------------------
# Malha única por material
# ------------------------------------------------------------------------------
func _add(mat: String, mesh: PrimitiveMesh, t: Transform3D) -> void:
	if not _st.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[mat] = st
	(_st[mat] as SurfaceTool).append_from(mesh, 0, t)

func _fechar(nome: String) -> void:
	var raiz := Node3D.new()
	raiz.name = nome
	add_child(raiz)
	for k in _st:
		var st: SurfaceTool = _st[k]
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.name = k
		mi.mesh = st.commit()
		mi.material_override = _mats[k]
		mi.layers = CAMADA
		if k == "chama" or k == "papel" or k == "sangue":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(mi)
	_st.clear()

static func _T(pos: Vector3, giro: float) -> Transform3D:
	# giro: 0 = frente para +z; PI/2 = frente para +x; -PI/2 = -x; PI = -z
	return Transform3D(Basis(Vector3.UP, giro), pos)

func _caixa(mat: String, t: Transform3D, centro: Vector3, tam: Vector3, rot: Basis = Basis()) -> void:
	var b := BoxMesh.new()
	b.size = tam
	_add(mat, b, t * Transform3D(rot, centro))

func _cil(mat: String, t: Transform3D, centro: Vector3, r0: float, r1: float, alt: float, rot: Basis = Basis(), lados: int = 8) -> void:
	var c := CylinderMesh.new()
	c.bottom_radius = r0
	c.top_radius = r1
	c.height = alt
	c.radial_segments = lados
	c.rings = 0
	_add(mat, c, t * Transform3D(rot, centro))

func _esf(mat: String, t: Transform3D, centro: Vector3, esc: Vector3, seg: int = 8) -> void:
	var e := SphereMesh.new()
	e.radius = 0.5
	e.height = 1.0
	e.radial_segments = seg
	e.rings = maxi(3, seg / 2)
	_add(mat, e, t * Transform3D(Basis().scaled(esc), centro))

# colisão do móvel: caixa no mundo (t = base do móvel; tam/centro locais)
func _col(t: Transform3D, centro: Vector3, tam: Vector3) -> void:
	var c: Vector3 = t * centro
	var eixo_x: Vector3 = t.basis * Vector3(tam.x, 0, 0)
	var eixo_z: Vector3 = t.basis * Vector3(0, 0, tam.z)
	var tam_mundo := Vector3(absf(eixo_x.x) + absf(eixo_z.x), tam.y, absf(eixo_x.z) + absf(eixo_z.z))
	mapa._colisor(self, c, tam_mundo)

# ------------------------------------------------------------------------------
# Móveis
# ------------------------------------------------------------------------------
# Estante: largura em x, fundo em -z, frente em +z. Devolve as alturas das tábuas.
func _estante(t: Transform3D, larg: float, alt: float, prof: float, n: int, mat: String = "madeira") -> Array:
	_caixa(mat, t, Vector3(-larg / 2.0 + 0.03, alt / 2.0, 0), Vector3(0.06, alt, prof))
	_caixa(mat, t, Vector3(larg / 2.0 - 0.03, alt / 2.0, 0), Vector3(0.06, alt, prof))
	_caixa("madeira_esc", t, Vector3(0, alt / 2.0, -prof / 2.0 + 0.01), Vector3(larg, alt, 0.02))
	var ys: Array = []
	for i in range(n):
		var y: float = 0.08 + i * (alt - 0.1) / float(n - 1) if n > 1 else 0.08
		_caixa(mat, t, Vector3(0, y, 0), Vector3(larg - 0.06, 0.04, prof))
		ys.append(y + 0.02)
	_col(t, Vector3(0, alt / 2.0, 0), Vector3(larg, alt, prof))
	return ys

func _caveira(t: Transform3D, p: Vector3, giro: float = 0.0, esc: float = 1.0) -> void:
	var tt := t * Transform3D(Basis(Vector3.UP, giro).scaled(Vector3.ONE * esc), p)
	_esf("osso", tt, Vector3(0, 0.085, -0.01), Vector3(0.17, 0.16, 0.2))
	_caixa("osso", tt, Vector3(0, 0.025, 0.055), Vector3(0.1, 0.05, 0.07))           # maxilar
	for s in [-1.0, 1.0]:
		_esf("escuro", tt, Vector3(0.038 * s, 0.09, 0.075), Vector3(0.05, 0.045, 0.03), 6)   # órbitas
	_esf("escuro", tt, Vector3(0, 0.06, 0.088), Vector3(0.022, 0.03, 0.02), 4)            # nariz

func _osso(t: Transform3D, p: Vector3, giro: float, comp: float = 0.42, incl: float = 0.0) -> void:
	var b := Basis(Vector3.UP, giro) * Basis(Vector3.FORWARD, PI / 2.0 + incl)
	var tt := t * Transform3D(b, p)
	_cil("osso", tt, Vector3.ZERO, 0.022, 0.022, comp, Basis(), 5)
	for s in [-1.0, 1.0]:
		_esf("osso", tt, Vector3(0.025, comp / 2.0 * s, 0), Vector3(0.06, 0.06, 0.05), 5)
		_esf("osso", tt, Vector3(-0.025, comp / 2.0 * s, 0), Vector3(0.06, 0.06, 0.05), 5)

func _pilha_ossos(t: Transform3D, raio: float, n: int) -> void:
	_esf("osso", t, Vector3(0, 0.0, 0), Vector3(raio * 1.6, 0.35, raio * 1.6), 7)    # monte de ossos miúdos
	for i in range(n):
		var a := _rng.randf() * TAU
		var r := _rng.randf() * raio
		_osso(t, Vector3(cos(a) * r, 0.1 + (raio - r) * 0.25, sin(a) * r), _rng.randf() * TAU, _rng.randf_range(0.3, 0.46), _rng.randf_range(-0.25, 0.25))
	for i in range(3):
		var a := i * 2.1 + _rng.randf()
		_caveira(t, Vector3(cos(a) * raio * 0.45, 0.12 + 0.05 * i, sin(a) * raio * 0.45), _rng.randf_range(-0.6, 0.6))
	_col(t, Vector3(0, 0.2, 0), Vector3(raio * 1.7, 0.4, raio * 1.7))

func _caixote(t: Transform3D, p: Vector3, tam: float, giro: float) -> void:
	var tt := t * Transform3D(Basis(Vector3.UP, giro), p)
	_caixa("madeira", tt, Vector3(0, tam / 2.0, 0), Vector3(tam, tam, tam))
	for s in [-1.0, 1.0]:   # ripas
		_caixa("madeira_esc", tt, Vector3(0, tam / 2.0, s * (tam / 2.0 + 0.01)), Vector3(tam * 0.95, 0.08, 0.02))
		_caixa("madeira_esc", tt, Vector3(s * (tam / 2.0 + 0.01), tam / 2.0, 0), Vector3(0.02, 0.08, tam * 0.95))
	_col(tt, Vector3(0, tam / 2.0, 0), Vector3(tam, tam, tam))

func _saco(t: Transform3D, p: Vector3, giro: float) -> void:
	var tt := t * Transform3D(Basis(Vector3.UP, giro), p)
	_esf("pano", tt, Vector3(0, 0.22, 0), Vector3(0.55, 0.45, 0.4), 8)
	_esf("pano", tt, Vector3(0, 0.46, 0), Vector3(0.18, 0.14, 0.16), 6)        # boca amarrada

func _mesa(t: Transform3D, larg: float, prof: float, alt: float, mat: String = "madeira") -> void:
	_caixa(mat, t, Vector3(0, alt - 0.03, 0), Vector3(larg, 0.06, prof))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_caixa(mat, t, Vector3(sx * (larg / 2.0 - 0.06), (alt - 0.06) / 2.0, sz * (prof / 2.0 - 0.06)), Vector3(0.07, alt - 0.06, 0.07))
	_col(t, Vector3(0, alt / 2.0, 0), Vector3(larg, alt, prof))

func _cadeira(t: Transform3D, correias: bool) -> void:
	_caixa("madeira", t, Vector3(0, 0.45, 0), Vector3(0.5, 0.05, 0.5))
	_caixa("madeira", t, Vector3(0, 0.95, -0.23), Vector3(0.5, 1.0, 0.05))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_caixa("madeira", t, Vector3(sx * 0.21, 0.22, sz * 0.21), Vector3(0.05, 0.44, 0.05))
		if correias:
			_caixa("madeira", t, Vector3(sx * 0.25, 0.68, 0.0), Vector3(0.05, 0.05, 0.46))          # braços
			_caixa("couro", t, Vector3(sx * 0.25, 0.7, 0.05), Vector3(0.08, 0.07, 0.07))           # correia do pulso
			_caixa("couro", t, Vector3(sx * 0.12, 0.12, 0.23), Vector3(0.08, 0.06, 0.07))          # tornozelo
	if correias:
		_caixa("couro", t, Vector3(0, 0.95, -0.2), Vector3(0.52, 0.06, 0.03))                     # peito
	_col(t, Vector3(0, 0.5, 0), Vector3(0.55, 1.0, 0.55))

func _vela(t: Transform3D, p: Vector3, alt: float = 0.14) -> void:
	_cil("cera", t, p + Vector3(0, alt / 2.0, 0), 0.035, 0.03, alt, Basis(), 6)
	_esf("chama", t, p + Vector3(0, alt + 0.035, 0), Vector3(0.04, 0.08, 0.04), 5)
	_caixa("cera", t, p + Vector3(0.03, 0.01, 0.02), Vector3(0.09, 0.02, 0.07))             # cera escorrida

func _papeis(t: Transform3D, centro: Vector3, raio: float, n: int) -> void:
	for i in range(n):
		var a := _rng.randf() * TAU
		var r := _rng.randf() * raio
		_caixa("papel", t, centro + Vector3(cos(a) * r, 0.005 + 0.002 * i, sin(a) * r), Vector3(0.21, 0.004, 0.29), Basis(Vector3.UP, _rng.randf() * TAU))

func _corrente(t: Transform3D, topo: Vector3, comp: float, grilhao: bool) -> void:
	var elo := TorusMesh.new()
	elo.inner_radius = 0.025
	elo.outer_radius = 0.045
	elo.rings = 6
	elo.ring_segments = 4
	var n := int(comp / 0.07)
	for i in range(n):
		var b := Basis(Vector3.RIGHT, PI / 2.0) if i % 2 == 0 else Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.FORWARD, PI / 2.0)
		_add("ferro", elo, t * Transform3D(b, topo - Vector3(0, i * 0.07, 0)))
	_caixa("ferro", t, topo + Vector3(0, 0.05, -0.03), Vector3(0.1, 0.06, 0.06))   # argola na parede
	if grilhao:
		var g := TorusMesh.new()
		g.inner_radius = 0.06
		g.outer_radius = 0.085
		g.rings = 8
		g.ring_segments = 4
		_add("ferro", g, t * Transform3D(Basis(Vector3.RIGHT, 0.3), topo - Vector3(0, n * 0.07 + 0.06, -0.02)))

# ------------------------------------------------------------------------------
# Sala A (x 14..36, z -58..-48): casa de força / depósito
# ------------------------------------------------------------------------------
func _sala_a() -> void:
	# gerador velho encostado na parede norte (oeste do painel)
	var g := _T(Vector3(17.2, Y, -57.3), 0.0)
	_caixa("aco", g, Vector3(0, 0.6, 0), Vector3(2.2, 1.2, 1.1))
	_caixa("ferro", g, Vector3(0, 0.05, 0), Vector3(2.4, 0.1, 1.2))
	for i in range(7):
		_caixa("ferro", g, Vector3(-0.9 + i * 0.3, 0.65, 0.56), Vector3(0.04, 0.9, 0.04))       # aletas
	_cil("aco", g, Vector3(0.7, 1.35, 0.0), 0.18, 0.18, 0.35)                                     # escapamento
	_cil("ferro", g, Vector3(-0.6, 1.25, 0.2), 0.12, 0.12, 0.12, Basis(Vector3.RIGHT, PI / 2.0))  # volante
	_col(g, Vector3(0, 0.6, 0), Vector3(2.4, 1.2, 1.2))
	# rolo de cabo do lado
	var r := _T(Vector3(19.4, Y, -57.2), 0.0)
	var rolo := TorusMesh.new()
	rolo.inner_radius = 0.18
	rolo.outer_radius = 0.42
	rolo.rings = 10
	rolo.ring_segments = 6
	_add("borracha", rolo, r * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.42, 0)))
	_cil("madeira", r, Vector3(0, 0.42, 0), 0.16, 0.16, 0.36, Basis(Vector3.RIGHT, PI / 2.0))
	_col(r, Vector3(0, 0.42, 0), Vector3(0.9, 0.84, 0.4))
	# cabos do gerador até o painel, presos na parede
	var w := _T(Vector3(0, Y, -57.93), 0.0)
	# (a passagem para a sala D fica em x 24..26: ali o cabo sobe e corre no teto; um cabo a 2,3 m
	#  na porta entrava na malha de navegação como teto baixo e a sala D ficava sem caminho)
	for y in [2.3, 2.18]:
		_caixa("borracha", w, Vector3(20.9, y, 0), Vector3(5.6, 0.045, 0.04))
		_caixa("borracha", w, Vector3(27.35, y, 0), Vector3(2.5, 0.045, 0.04))
	_caixa("borracha", w, Vector3(18.1, 1.75, 0), Vector3(0.05, 1.1, 0.04))
	_caixa("borracha", w, Vector3(23.7, 2.6, 0), Vector3(0.05, 0.75, 0.04))
	_caixa("borracha", w, Vector3(26.1, 2.6, 0), Vector3(0.05, 0.75, 0.04))
	for x in [18.0, 20.0, 22.0, 27.0, 28.0]:
		_caixa("ferro", w, Vector3(x, 2.24, 0.01), Vector3(0.04, 0.18, 0.05))             # grampos
	# caixotes empilhados e sacos na parede sul (oeste da escada)
	var s := _T(Vector3(0, Y, 0), 0.0)
	_caixote(s, Vector3(18.6, 0, -48.95), 0.9, 0.05)
	_caixote(s, Vector3(19.6, 0, -49.0), 0.8, -0.1)
	_caixote(s, Vector3(18.7, 0.9, -48.98), 0.6, 0.35)
	_saco(s, Vector3(20.9, 0, -49.0), 0.3)
	_saco(s, Vector3(21.6, 0, -49.05), -0.5)
	_saco(s, Vector3(21.2, 0.38, -49.0), 1.2)
	_col(s, Vector3(21.25, 0.35, -49.0), Vector3(1.3, 0.7, 0.7))
	# prateleira com latas e caixas (leste da escada, longe do bilhete s_sub_6)
	var p := _T(Vector3(29.6, Y, -48.75), PI)
	var ys := _estante(p, 2.4, 1.9, 0.45, 4, "ferro")
	for y in ys:
		var x := -1.0
		while x < 1.0:
			if _rng.randf() < 0.55:
				_cil("aco", p, Vector3(x, y + 0.12, 0.02), 0.07, 0.07, 0.24)
			else:
				_caixa("pano", p, Vector3(x, y + 0.1, 0.0), Vector3(0.22, 0.2, 0.3))
			x += _rng.randf_range(0.22, 0.34)

# ------------------------------------------------------------------------------
# Sala B (x 1..13.5, z -64..-48): ossário
# ------------------------------------------------------------------------------
func _sala_b() -> void:
	# nichos na parede oeste (fora do bilhete s_sub_7 em z -60) e na parede norte
	var estantes := [
		_T(Vector3(1.27, Y, -55.4), PI / 2.0), _T(Vector3(1.27, Y, -51.4), PI / 2.0),
		_T(Vector3(6.3, Y, -63.73), 0.0), _T(Vector3(10.1, Y, -63.73), 0.0),
	]
	for e in estantes:
		var ys := _estante(e, 3.6, 2.4, 0.5, 5, "madeira_esc")
		for i in range(ys.size()):
			var y: float = ys[i]
			if i == ys.size() - 1:
				continue    # a de cima é o teto da estante
			# fileira de caveiras na frente, ossos longos atrás
			var x := -1.55
			while x < 1.6:
				if _rng.randf() < 0.85:
					_caveira(e, Vector3(x, y, 0.06), _rng.randf_range(-0.35, 0.35), _rng.randf_range(0.9, 1.05))
				x += _rng.randf_range(0.21, 0.27)
			for k in range(6):
				_osso(e, Vector3(_rng.randf_range(-1.5, 1.5), y + 0.035 + 0.04 * (k % 2), -0.13), _rng.randf_range(-0.15, 0.15), 0.4)
	# pilhas de ossos nos cantos
	_pilha_ossos(_T(Vector3(2.6, Y, -49.3), 0.0), 0.7, 14)
	_pilha_ossos(_T(Vector3(12.5, Y, -62.8), 0.0), 0.6, 10)
	# caveiras em pirâmide em cima do pedestal do meio (y -6), com vela
	var ped := _T(Vector3(7.0, Y + 1.0, -56.0), 0.0)
	for i in range(3):
		_caveira(ped, Vector3(-0.25 + i * 0.25, 0, 0.1), 0.0)
	_caveira(ped, Vector3(-0.12, 0.17, 0.08), 0.2)
	_caveira(ped, Vector3(0.13, 0.17, 0.08), -0.2)
	_caveira(ped, Vector3(0.0, 0.34, 0.06), 0.0)
	_vela(ped, Vector3(0.6, 0, -0.5))
	_vela(ped, Vector3(-0.65, 0, 0.55), 0.1)

# ------------------------------------------------------------------------------
# Sala C (x 36.5..49.5, z -64..-48): tortura
# ------------------------------------------------------------------------------
func _sala_c() -> void:
	# mesa de esticar na parede leste: comprida em z, rolos nas pontas, correias
	var m := _T(Vector3(48.9, Y, -57.5), PI / 2.0)
	_mesa(m, 2.4, 0.95, 0.85, "madeira_esc")
	for s in [-1.0, 1.0]:
		_cil("madeira", m, Vector3(s * 1.1, 0.95, 0), 0.08, 0.08, 1.0, Basis(Vector3.RIGHT, PI / 2.0))
		_caixa("ferro", m, Vector3(s * 1.1, 0.95, 0.52), Vector3(0.05, 0.3, 0.05), Basis(Vector3.FORWARD, 0.6))   # manivela
		_caixa("couro", m, Vector3(s * 0.75, 0.89, 0), Vector3(0.08, 0.03, 0.97))
	_caixa("sangue", m, Vector3(0.2, 0.873, 0.05), Vector3(0.9, 0.004, 0.5))
	_caixa("sangue", m, Vector3(0.3, 0.005, 0.7), Vector3(0.7, 0.004, 0.45), Basis(Vector3.UP, 0.4))     # poça no chão
	# balde ao lado
	var b := _T(Vector3(48.0, Y, -59.4), 0.0)
	_cil("ferro", b, Vector3(0, 0.17, 0), 0.13, 0.16, 0.34)
	_cil("sangue", b, Vector3(0, 0.3, 0), 0.145, 0.145, 0.01)
	_col(b, Vector3(0, 0.17, 0), Vector3(0.32, 0.34, 0.32))
	# mesinha de ferramentas (sul da mesa, longe do bilhete s_sub_8)
	var f := _T(Vector3(49.15, Y, -54.2), -PI / 2.0)
	_mesa(f, 1.1, 0.5, 0.8, "madeira")
	for i in range(5):
		var x := -0.42 + i * 0.2
		_caixa("ferro", f, Vector3(x, 0.81, 0.0), Vector3(0.035, 0.015, 0.3), Basis(Vector3.UP, _rng.randf_range(-0.4, 0.4)))
		_caixa("madeira_esc", f, Vector3(x, 0.82, 0.16), Vector3(0.05, 0.03, 0.1))
	_vela(f, Vector3(0.42, 0.8, -0.12))
	# cadeira com correias (parede sul, virada para a sala)
	_cadeira(_T(Vector3(40.5, Y, -49.15), PI), true)
	_caixa("sangue", _T(Vector3(40.5, Y, -49.8), 0.0), Vector3(0, 0.005, 0), Vector3(0.6, 0.004, 0.5))
	# pelourinho na parede norte
	var pe := _T(Vector3(41.2, Y, -63.4), 0.0)
	for s in [-1.0, 1.0]:
		_caixa("madeira_esc", pe, Vector3(s * 0.85, 0.75, 0), Vector3(0.14, 1.5, 0.14))
	_caixa("madeira", pe, Vector3(0, 1.1, 0), Vector3(1.85, 0.12, 0.1))
	_caixa("madeira", pe, Vector3(0, 0.88, 0), Vector3(1.85, 0.12, 0.1))
	for x in [-0.45, 0.0, 0.45]:
		_esf("escuro", pe, Vector3(x, 0.99, 0.0), Vector3(0.14 if x == 0.0 else 0.09, 0.12 if x == 0.0 else 0.08, 0.12), 6)
	_caixa("ferro", pe, Vector3(0.88, 0.99, 0.06), Vector3(0.06, 0.12, 0.03))
	_col(pe, Vector3(0, 0.75, 0), Vector3(1.9, 1.5, 0.3))
	# grilhões pendurados na parede norte
	var wn := _T(Vector3(0, Y, -63.93), 0.0)
	for x in [44.6, 45.4, 46.6]:
		_corrente(wn, Vector3(x, 2.1, 0.04), _rng.randf_range(0.6, 0.9), true)

# ------------------------------------------------------------------------------
# Sala D (x 16..34, z -78..-58.5): arquivo (a cela fica no fundo, x 22..28, z < -72)
# ------------------------------------------------------------------------------
func _arquivo_aco(t: Transform3D, tombado: bool = false) -> void:
	var tt := t
	if tombado:
		tt = t * Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0.3, 0.75))
	_caixa("aco", tt, Vector3(0, 0.72, 0), Vector3(0.48, 1.44, 0.62))
	for i in range(4):
		var y := 0.2 + i * 0.35
		_caixa("escuro", tt, Vector3(0, y + 0.16, 0.312), Vector3(0.44, 0.01, 0.005))
		_caixa("ferro", tt, Vector3(0, y, 0.33), Vector3(0.12, 0.025, 0.03))
		_caixa("papel", tt, Vector3(0, y + 0.08, 0.316), Vector3(0.09, 0.05, 0.004))         # etiqueta
	if not tombado:
		_col(t, Vector3(0, 0.72, 0), Vector3(0.5, 1.44, 0.64))
	else:
		_col(t, Vector3(0, 0.3, 0.6), Vector3(0.5, 0.62, 1.44))

func _sala_d() -> void:
	# arquivos de aço na parede oeste
	for z in [-60.6, -61.1, -61.6, -66.6, -67.1, -67.6]:
		_arquivo_aco(_T(Vector3(16.33, Y, z), PI / 2.0))
	_arquivo_aco(_T(Vector3(17.0, Y, -69.6), PI / 2.0 + 0.3), true)     # um tombado, gavetas abertas
	_caixa("aco", _T(Vector3(17.9, Y, -69.0), 0.4), Vector3(0, 0.08, 0), Vector3(0.42, 0.16, 0.55))  # gaveta caída
	_papeis(_T(Vector3(0, Y, 0), 0.0), Vector3(18.0, 0, -68.8), 1.1, 14)
	_papeis(_T(Vector3(0, Y, 0), 0.0), Vector3(17.4, 0, -62.5), 0.8, 8)
	# estante de pastas na parede leste
	for e in [_T(Vector3(33.73, Y, -64.0), -PI / 2.0), _T(Vector3(33.73, Y, -68.0), -PI / 2.0)]:
		var ys := _estante(e, 3.4, 2.3, 0.45, 5, "madeira")
		for i in range(ys.size() - 1):
			var y: float = ys[i]
			var x := -1.6
			while x < 1.55:
				var larg := _rng.randf_range(0.05, 0.09)
				var alt := _rng.randf_range(0.28, 0.36)
				var tom := "pano" if _rng.randf() < 0.6 else ("couro" if _rng.randf() < 0.5 else "papel")
				var incl := 0.0 if _rng.randf() < 0.85 else _rng.randf_range(0.2, 0.4)
				_caixa(tom, e, Vector3(x, y + alt / 2.0, 0.0), Vector3(larg, alt, 0.3), Basis(Vector3.FORWARD, incl))
				x += larg + (0.005 if _rng.randf() < 0.9 else 0.25)
	# escrivaninha com papéis e vela (canto sudeste da sala, fora da cela)
	var d := _T(Vector3(33.45, Y, -75.2), -PI / 2.0)
	_mesa(d, 1.6, 0.8, 0.78, "madeira_esc")
	_caixa("madeira_esc", d, Vector3(0.5, 0.45, 0.0), Vector3(0.5, 0.6, 0.7))        # gaveteiro
	_papeis(d, Vector3(-0.2, 0.78, 0.05), 0.35, 7)
	_caixa("couro", d, Vector3(0.35, 0.8, -0.05), Vector3(0.3, 0.04, 0.4))          # livro de registro
	_vela(d, Vector3(0.62, 0.78, -0.25))
	_cadeira(_T(Vector3(32.65, Y, -75.2), PI / 2.0), false)

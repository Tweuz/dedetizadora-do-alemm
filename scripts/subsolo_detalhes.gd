extends Node3D

# ==============================================================================
# DETALHES DO SUBSOLO (só visual + colisão nos barris; criado por mapa_expansao)
# ==============================================================================
# Teto de tábuas com vigas, barris, correntes penduradas e grilhões na parede,
# ossos e caveiras, velas (modelo Kenney) em cima dos caixotes, teias nos cantos,
# manchas (sangue, umidade, mofo) e rachaduras (decals).
# Correntes e ossos viram UMA malha cada (SurfaceTool) para gastar pouco.
# Tudo na camada visual 2 (a lua não ilumina o subsolo).
# Longe dos bilhetes s_sub_*, das passagens e dos objetos dos puzzles.
#
# Salas (face interna): salão x 10.25..19.75 z -27.75..-20.25
#                       sul   x 11.25..18.75 z -19.75..-13.0
#                       leste x 20.25..28.75 z -27.75..-20.25
#                       pent. x 21.0..29.0  z -37.5..-28.25

var mapa = null               # mapa_expansao (helpers _caixa, _mat, _modelo, _colisor...)
var nav: Node3D = null        # nó dentro da NavigationRegion3D (barris entram no navmesh)

const CAMADA := 2
const Y_CHAO := -3.5
const Y_TETO := -1.05         # logo abaixo da laje do chão de cima (face de baixo em y -1,03)

func _ready() -> void:
	if mapa == null or nav == null:
		return
	_teto()
	_barris()
	_correntes()
	_ossos()
	_velas()
	_teias()
	_sujeira()
	_camada(self)
	_goteiras()

func _camada(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).layers = CAMADA
	for c in n.get_children():
		_camada(c)

# ------------------------------------------------------------------------------
# Teto de tábuas velhas e vigas (o salão já tem o "Roof" da cena: só troca o material)
# ------------------------------------------------------------------------------
func _teto() -> void:
	var tabua: Material = mapa._mat("teto_madeira", 2.0, Color(0.62, 0.56, 0.5))
	var viga: Material = mapa._mat("madeira", 1.0, Color(0.85, 0.75, 0.68))
	var roof := mapa._buildings.get_node_or_null("Basement/Roof") as CSGBox3D
	if roof:
		roof.material = tabua
	# [x0, x1, z0, z1]
	# o salão tem o "Roof" da cena, mas outro script repinta: põe o forro por baixo também
	var salas := [[10.0, 20.0, -28.0, -20.0], [11.0, 19.0, -20.0, -12.75], [20.0, 29.0, -28.0, -20.0], [20.75, 29.25, -38.0, -28.0],
		[14.0, 16.0, -20.25, -19.75], [19.75, 20.25, -25.0, -23.0], [24.0, 26.0, -28.25, -27.75]]
	for s in salas:
		var cx: float = (s[0] + s[1]) / 2.0
		var cz: float = (s[2] + s[3]) / 2.0
		mapa._caixa(self, Vector3(cx, Y_TETO + 0.05, cz), Vector3(s[1] - s[0], 0.1, s[3] - s[2]), tabua, false)
	# vigas no sentido x (fora do z dos lampiões)
	var vigas := [[10.25, 19.75, -21.8], [10.25, 19.75, -25.3], [10.25, 19.75, -27.3],
		[11.25, 18.75, -14.5], [11.25, 18.75, -18.5],
		[20.25, 28.75, -21.5], [20.25, 28.75, -26.4],
		[21.0, 29.0, -30.0], [21.0, 29.0, -35.6]]
	for v in vigas:
		mapa._caixa(self, Vector3((v[0] + v[1]) / 2.0, Y_TETO - 0.1, v[2]), Vector3(v[1] - v[0], 0.2, 0.18), viga, false)

# ------------------------------------------------------------------------------
# Barris (madeira + 2 cintas de ferro). Malha dentro da navegação + colisor.
# ------------------------------------------------------------------------------
func _barris() -> void:
	var madeira: Material = mapa._mat("madeira", 0.8, Color(0.95, 0.85, 0.78))
	var ferro: Material = mapa._mat("ferro", 1.0, Color(0.55, 0.5, 0.48))
	var tampa: Material = mapa._mat("madeira", 0.5, Color(0.6, 0.52, 0.46))
	# [x, z, deitado?]
	var lista := [[19.35, -26.55, false],                       # salão, canto nordeste
		[11.75, -13.6, false], [12.45, -13.55, false],          # sala sul, ao lado da caixa
		[27.05, -20.7, false], [26.35, -20.65, false],          # sala leste
		[28.35, -35.55, false], [21.85, -36.85, true]]            # pentagrama
	var raiz := Node3D.new()
	raiz.name = "BarrisSubsolo"
	nav.add_child(raiz)
	for b in lista:
		var p := Vector3(b[0], Y_CHAO, b[1])
		var no := Node3D.new()
		no.position = p
		raiz.add_child(no)
		if b[2]:
			# deitado no sentido x: o eixo vai de p.x+0.425 a p.x-0.425
			no.rotation = Vector3(0, 0, PI / 2.0)
			no.position += Vector3(0.425, 0.3, 0)
		_cilindro(no, Vector3(0, 0.425, 0), 0.27, 0.3, 0.85, madeira)
		_cilindro(no, Vector3(0, 0.15, 0), 0.295, 0.295, 0.05, ferro)
		_cilindro(no, Vector3(0, 0.7, 0), 0.295, 0.295, 0.05, ferro)
		_cilindro(no, Vector3(0, 0.852, 0), 0.25, 0.25, 0.01, tampa)
		if b[2]:
			mapa._colisor(raiz, p + Vector3(0, 0.3, 0), Vector3(0.85, 0.6, 0.6))
		else:
			mapa._colisor(raiz, p + Vector3(0, 0.43, 0), Vector3(0.56, 0.86, 0.56))
	_camada(raiz)

func _cilindro(pai: Node3D, pos: Vector3, r_topo: float, r_meio: float, alt: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_topo
	cm.bottom_radius = r_topo
	if r_meio != r_topo:
		# barril "barrigudo": raio maior no meio (2 cones colados)
		cm.top_radius = r_topo
		cm.bottom_radius = r_meio
		cm.height = alt / 2.0
		cm.radial_segments = 8
		cm.rings = 0
		mi.mesh = cm
		mi.material_override = mat
		mi.position = pos + Vector3(0, -alt / 4.0, 0)
		mi.rotation.x = PI
		pai.add_child(mi)
		var mi2 := MeshInstance3D.new()
		var cm2 := cm.duplicate() as CylinderMesh
		mi2.mesh = cm2
		mi2.material_override = mat
		mi2.position = pos + Vector3(0, alt / 4.0, 0)
		pai.add_child(mi2)
		return
	cm.height = alt
	cm.radial_segments = 8
	cm.rings = 0
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	pai.add_child(mi)

# ------------------------------------------------------------------------------
# Correntes: penduradas do teto e grilhões presos na parede. Uma malha só.
# ------------------------------------------------------------------------------
func _correntes() -> void:
	var elo := TorusMesh.new()
	elo.inner_radius = 0.022
	elo.outer_radius = 0.045
	elo.rings = 6
	elo.ring_segments = 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# penduradas: [x, z, comprimento]
	for c in [[12.0, -23.0, 0.6], [17.8, -25.6, 0.45], [13.0, -17.2, 0.55], [22.5, -22.6, 0.7], [27.3, -31.0, 0.5], [22.6, -33.2, 0.35]]:
		_fio(st, elo, Vector3(c[0], Y_TETO - 0.02, c[1]), Vector3.DOWN, c[2])
	# grilhões na parede: [ponto na parede, direção para fora da parede]
	var grilhoes := [
		[Vector3(11.6, -1.9, -20.25 - 0.04), Vector3(0, 0, -1)],    # salão, parede sul
		[Vector3(12.6, -1.9, -20.25 - 0.04), Vector3(0, 0, -1)],
		[Vector3(18.71, -1.8, -18.4), Vector3(-1, 0, 0)],           # sala sul, parede leste
		[Vector3(18.71, -1.8, -17.6), Vector3(-1, 0, 0)],
		[Vector3(21.2, -1.9, -20.29), Vector3(0, 0, -1)],           # sala leste, parede sul
		[Vector3(21.04, -1.7, -32.3), Vector3(1, 0, 0)],            # pentagrama, parede oeste
		[Vector3(21.04, -1.7, -31.3), Vector3(1, 0, 0)],
	]
	for g in grilhoes:
		var base: Vector3 = g[0]
		var fora: Vector3 = g[1]
		# argola na parede
		_elo(st, elo, Transform3D(Basis(Vector3.UP, atan2(fora.x, fora.z)), base) * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO), 1.3)
		# corrente caindo da argola (um pouco para fora) e a algema no fim
		var fim := _fio(st, elo, base + fora * 0.06, (Vector3.DOWN + fora * 0.15).normalized(), 0.55)
		_elo(st, elo, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), fim + Vector3(0, -0.05, 0)), 1.9)
	var mi := MeshInstance3D.new()
	mi.name = "Correntes"
	mi.mesh = st.commit()
	mi.material_override = mapa._mat("ferro", 0.5, Color(0.4, 0.37, 0.36))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# Corrente reta a partir de `topo`. Retorna o ponto onde acaba.
func _fio(st: SurfaceTool, elo: TorusMesh, topo: Vector3, dir: Vector3, comp: float) -> Vector3:
	var passo: float = 0.075
	var n: int = int(comp / passo)
	var p := topo
	for i in range(n):
		p = topo + dir * (passo * (i + 0.5))
		# elo em pé (o toro é deitado no plano xz): gira 90° em x, alterna 90° em y
		var b := Basis(Vector3.UP, (PI / 2.0) * float(i % 2)) * Basis(Vector3.RIGHT, PI / 2.0)
		_elo(st, elo, Transform3D(b, p), 1.0)
	return p

func _elo(st: SurfaceTool, elo: TorusMesh, t: Transform3D, escala: float) -> void:
	st.append_from(elo, 0, t * Transform3D(Basis().scaled(Vector3(escala, escala, escala * 1.6)), Vector3.ZERO))

# ------------------------------------------------------------------------------
# Ossos e caveiras no chão (uma malha só)
# ------------------------------------------------------------------------------
func _ossos() -> void:
	var osso := CapsuleMesh.new()
	osso.radius = 0.022
	osso.height = 0.36
	osso.radial_segments = 5
	osso.rings = 1
	var ponta := SphereMesh.new()
	ponta.radius = 0.035
	ponta.height = 0.06
	ponta.radial_segments = 5
	ponta.rings = 2
	var cranio := SphereMesh.new()
	cranio.radius = 0.1
	cranio.height = 0.18
	cranio.radial_segments = 7
	cranio.rings = 4
	var olho := SphereMesh.new()
	olho.radius = 0.026
	olho.height = 0.05
	olho.radial_segments = 5
	olho.rings = 2
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_olho := SurfaceTool.new()
	st_olho.begin(Mesh.PRIMITIVE_TRIANGLES)
	# montes: [x, z, nº de ossos, caveira?, giro]
	var montes := [[17.6, -20.75, 5, true, 0.6], [11.0, -22.8, 3, false, 1.9],     # salão
		[18.15, -18.9, 4, true, 2.4], [11.8, -15.6, 2, false, 0.3],                # sala sul
		[22.5, -27.3, 4, true, -0.8], [28.0, -26.0, 2, false, 1.1],                # sala leste
		[28.3, -29.0, 6, true, 2.8], [21.7, -32.8, 3, true, 0.9]]                  # pentagrama
	var k: int = 0
	for m in montes:
		var c := Vector3(m[0], Y_CHAO, m[1])
		for i in range(int(m[2])):
			k += 1
			var a: float = m[4] + i * 1.7 + k * 0.37
			var off := Vector3(cos(a) * 0.18 * float(i % 3), 0.025 + 0.03 * float(i / 3.0 >= 1.0), sin(a) * 0.16 * float((i + 1) % 3))
			var b := Basis(Vector3.UP, a * 1.3) * Basis(Vector3.RIGHT, PI / 2.0)
			var t := Transform3D(b, c + off)
			st.append_from(osso, 0, t)
			st.append_from(ponta, 0, t * Transform3D(Basis(), Vector3(0.015, 0.18, 0)))
			st.append_from(ponta, 0, t * Transform3D(Basis(), Vector3(-0.015, -0.18, 0)))
		if m[3]:
			var ang: float = m[4]
			var tc := Transform3D(Basis(Vector3.UP, ang) * Basis(Vector3.RIGHT, -0.2), c + Vector3(0.2, 0.08, 0.1))
			st.append_from(cranio, 0, tc * Transform3D(Basis().scaled(Vector3(0.9, 1.0, 1.15)), Vector3.ZERO))
			# maxilar
			var mand := BoxMesh.new()
			mand.size = Vector3(0.11, 0.04, 0.08)
			st.append_from(mand, 0, tc * Transform3D(Basis(), Vector3(0, -0.07, -0.06)))
			for ox in [-0.035, 0.035]:
				st_olho.append_from(olho, 0, tc * Transform3D(Basis(), Vector3(ox, 0.0, -0.095)))
	var mi := MeshInstance3D.new()
	mi.name = "Ossos"
	mi.mesh = st.commit()
	mi.material_override = mapa._mat_cor(Color(0.42, 0.38, 0.3))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var mo := MeshInstance3D.new()
	mo.mesh = st_olho.commit()
	mo.material_override = mapa._mat_cor(Color(0.02, 0.015, 0.01))
	mo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mo)

# ------------------------------------------------------------------------------
# Velas (modelo Kenney) em cima de caixotes e barris; chama emissiva, sem luz própria
# ------------------------------------------------------------------------------
func _velas() -> void:
	# [x, y do apoio, z, modelo]
	var lista := [[19.2, -2.7, -20.8, "candle-multiple"], [11.8, -2.7, -18.9, "candle"],
		[21.0, -2.7, -27.1, "candle"], [28.2, -2.7, -36.7, "candle-multiple"],
		[27.05, -2.65, -20.7, "candle"], [12.45, -2.65, -13.55, "candle"]]
	for v in lista:
		var p := Vector3(v[0], v[1], v[2])
		var nome: String = v[3]
		var esc: float = 1.6
		if mapa._modelo(self, nome, p, esc) == null:
			mapa._vela_sem_luz(self, p, 0.0)
			continue
		if nome == "candle-multiple":
			for o in [Vector3(0.0, 0.42, 0.0), Vector3(-0.13, 0.33, 0.08), Vector3(0.12, 0.3, -0.09)]:
				_chama(p + o * (esc / 2.0))
		else:
			_chama(p + Vector3(0, 0.2 * esc + 0.03, 0))   # vela do kit: 0,2 m de altura

func _chama(pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.025
	sm.height = 0.065
	sm.radial_segments = 6
	sm.rings = 3
	mi.mesh = sm
	mi.material_override = mapa._mat_cor(Color(1.0, 0.68, 0.25), 3.0)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ------------------------------------------------------------------------------
# Teias nos cantos (junto do teto) e entre vigas
# ------------------------------------------------------------------------------
func _teias() -> void:
	var t: Texture2D = mapa._tex_capela("teia")
	if t == null:
		return
	var m := StandardMaterial3D.new()
	m.albedo_texture = t
	m.albedo_color = Color(0.5, 0.5, 0.55)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.35
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	# [canto (x, z), giro_y] — o quad fica na diagonal do canto, perto do teto
	var cantos := [[10.25, -27.75, PI * 0.25], [19.75, -20.25, -PI * 0.75], [10.25, -20.25, PI * 0.75],
		[11.25, -13.0, PI * 0.75], [18.75, -19.75, -PI * 0.25],
		[28.75, -20.25, -PI * 0.75], [20.25, -27.75, PI * 0.25],
		[21.0, -37.5, PI * 0.25], [29.0, -37.5, -PI * 0.25], [29.0, -28.25, -PI * 0.75]]
	for c in cantos:
		var giro: float = c[2]
		# anda 0.45 m para dentro do canto na direção do quad
		var p := Vector3(c[0], Y_TETO - 0.35, c[1])
		p.x += 0.45 * (1.0 if c[0] in [10.25, 11.25, 20.25, 21.0] else -1.0)
		p.z += 0.45 * (1.0 if c[1] in [-27.75, -37.5, -19.75] else -1.0)
		_quad_teia(m, p, giro, Vector2(1.2, 1.2), false)
	for v in [[15.0, -22.6], [23.0, -24.0], [25.5, -30.8], [16.5, -17.5]]:
		_quad_teia(m, Vector3(v[0], Y_TETO - 0.02, v[1]), 0.0, Vector2(1.3, 1.3), true)

func _quad_teia(m: Material, pos: Vector3, giro: float, tam: Vector2, deitada: bool) -> void:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = tam
	mi.mesh = qm
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = giro
	if deitada:
		mi.rotation.x = -PI / 2.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ------------------------------------------------------------------------------
# Manchas e rachaduras (decals, projetam na camada do subsolo)
# ------------------------------------------------------------------------------
func _sujeira() -> void:
	var sangue := Color(0.45, 0.05, 0.04, 0.9)
	var umido := Color(0.15, 0.22, 0.12, 0.85)
	var escuro := Color(0.2, 0.18, 0.16, 0.85)
	# chão: [x, z, tamanho, cor]
	var chao := [[15.0, -24.5, 2.4, escuro], [12.5, -26.0, 1.4, sangue], [18.0, -22.2, 1.6, escuro],
		[14.5, -16.6, 2.6, umido], [17.4, -14.2, 1.4, umido], [12.2, -18.2, 1.2, escuro],
		[24.2, -24.8, 2.2, escuro], [27.3, -26.8, 1.3, sangue],
		[25.0, -33.0, 5.2, Color(0.3, 0.04, 0.03, 0.8)], [27.8, -30.0, 1.4, sangue], [22.4, -36.4, 1.6, sangue]]
	for c in chao:
		_decal("mancha", Vector3(c[0], Y_CHAO + 0.05, c[1]), Vector3(c[2], 0.6, c[2] * 0.8), Vector3(0, float(c[1]) * 0.9, 0), c[3])
	# paredes: [pos, normal para fora da parede, tamanho, textura, cor]
	var paredes := [
		[Vector3(19.75, -1.6, -21.6), Vector3(-1, 0, 0), 1.4, "rachadura", Color(1, 1, 1, 0.9)],
		[Vector3(10.25, -2.6, -21.2), Vector3(1, 0, 0), 1.6, "mancha", umido],
		[Vector3(11.25, -2.2, -16.5), Vector3(1, 0, 0), 2.2, "mancha", umido],
		[Vector3(18.75, -1.3, -15.0), Vector3(-1, 0, 0), 1.4, "rachadura", Color(1, 1, 1, 0.9)],
		[Vector3(18.75, -2.4, -18.0), Vector3(-1, 0, 0), 1.3, "mancha", sangue],
		[Vector3(28.75, -1.5, -25.6), Vector3(-1, 0, 0), 1.2, "rachadura", Color(1, 1, 1, 0.9)],
		[Vector3(21.0, -2.3, -31.8), Vector3(1, 0, 0), 1.6, "mancha", sangue],
		[Vector3(29.0, -1.6, -33.5), Vector3(-1, 0, 0), 1.6, "rachadura", Color(1, 1, 1, 0.9)],
	]
	for p in paredes:
		var n: Vector3 = p[1]
		# o decal projeta em -Y local: gira o -Y para apontar contra a parede
		var rot := Vector3(0, 0, PI / 2.0) if n.x < 0 else Vector3(0, 0, -PI / 2.0)
		_decal(p[3], p[0], Vector3(p[2], 0.6, p[2] * 1.1), rot, p[4])

func _decal(tex_nome: String, pos: Vector3, tam: Vector3, rot: Vector3, mod: Color) -> void:
	var t: Texture2D = mapa._tex_capela(tex_nome)
	if t == null:
		return
	var d := Decal.new()
	d.texture_albedo = t
	d.size = tam
	d.position = pos
	d.rotation = rot
	d.modulate = mod
	d.cull_mask = CAMADA | 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = 16.0
	d.distance_fade_length = 4.0
	add_child(d)


# ------------------------------------------------------------------------------
# Goteiras: de tempos em tempos uma gota pinga em algum canto do subsolo
# (audio/efeitos/gota_N.ogg, síntese própria). Só som; cada máquina sorteia a sua.
# ------------------------------------------------------------------------------
const GOTAS := [preload("res://audio/efeitos/gota_1.ogg"), preload("res://audio/efeitos/gota_2.ogg"), preload("res://audio/efeitos/gota_3.ogg")]
const PONTOS_GOTA := [Vector3(12.5, -1.2, -18.0), Vector3(19.0, -1.2, -29.0), Vector3(15.0, -1.2, -33.0),
	Vector3(26.0, -1.2, -20.0), Vector3(25.0, -1.2, -31.0), Vector3(21.0, -1.2, -24.0)]
var _gota: AudioStreamPlayer3D = null

func _goteiras() -> void:
	_gota = AudioStreamPlayer3D.new()
	_gota.unit_size = 5.0
	_gota.max_distance = 25.0
	_gota.volume_db = -6.0
	add_child(_gota)
	_pingar()

func _pingar() -> void:
	if not is_inside_tree():
		return
	get_tree().create_timer(randf_range(2.5, 7.0)).timeout.connect(func() -> void:
		if not is_instance_valid(_gota):
			return
		_gota.stream = GOTAS[randi() % GOTAS.size()]
		_gota.global_position = PONTOS_GOTA[randi() % PONTOS_GOTA.size()]
		_gota.pitch_scale = randf_range(0.85, 1.15)
		_gota.play()
		_pingar())

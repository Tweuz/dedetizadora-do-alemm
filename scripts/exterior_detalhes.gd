extends Node3D
const Casas := preload("res://scripts/casas.gd")
var DCV: Vector3 = Casas.d("coveiro")
var DGV: Vector3 = Casas.d("galpao")
var DRV: Vector3 = Casas.d("cripta")

# ==============================================================================
# DETALHES DO EXTERIOR (criado por mapa_expansao no fim do _ready)
# ==============================================================================
# Casa do coveiro, galpão e cripta com textura, telhado de duas águas, janelas
# tapadas com tábuas, batentes, chaminé; portão de grades com arco; muro com
# pilares e capa; manchas de chão (folhas, lama, grama seca) como decals; casca
# nas árvores secas; pedras, tocos e entulho; monumentos (obelisco, urnas, coluna
# quebrada, cruz em coluna).
# Determinístico (semente fixa, não usa o _rng do mapa: a disposição antiga não muda).
# Peças com colisão ficam dentro da NavigationRegion3D (o navmesh desvia delas);
# o resto fica aqui, fora da navegação.

var mapa = null               # mapa_expansao (_mat, _caixa, _modelo, _colisor, _livre...)

var _rng := RandomNumberGenerator.new()
var _nav: Node3D = null       # nó dentro da região de navegação (monumentos)
var _evitar: Array[Vector3] = []   # postes, pontos de item, bilhetes: não pôr nada em cima

func _ready() -> void:
	if mapa == null:
		return
	_rng.seed = 909090
	_nav = Node3D.new()
	_nav.name = "ExteriorNav"
	mapa._region.add_child(_nav)
	_juntar_lugares_proibidos()
	_casas()
	_portao()
	_muro()
	_arvores()
	_monumentos()
	_entulho()
	_chao()

func _juntar_lugares_proibidos() -> void:
	for p in get_tree().get_nodes_in_group("street_lights"):
		if p is Node3D:
			_evitar.append((p as Node3D).global_position)
	for m in get_tree().get_nodes_in_group("item_spawn"):
		if m is Node3D:
			_evitar.append((m as Node3D).global_position)

func _lugar_ok(x: float, z: float, folga: float, dist_ocupado: float) -> bool:
	if not mapa._livre(x, z, folga):
		return false
	# caminho principal (portão -> capela) e área do portão
	if absf(x) < 4.0 and z > -20.0:
		return false
	if z > 30.0:
		return false
	# casas (com folga para as portas)
	for c in [Vector2(-18, 16) + Vector2(DCV.x, DCV.z), Vector2(18, 16) + Vector2(DGV.x, DGV.z), Vector2(-18, -24) + Vector2(DRV.x, DRV.z)]:
		if absf(x - c.x) < 6.5 + folga and absf(z - c.y) < 4.5 + folga:
			return false
	for e in _evitar:
		if Vector2(e.x, e.z).distance_to(Vector2(x, z)) < 2.5:
			return false
	for o in mapa._ocupados:
		if Vector2(o.x, o.z).distance_to(Vector2(x, z)) < dist_ocupado:
			return false
	return true

# ------------------------------------------------------------------------------
# Ajudantes de malha
# ------------------------------------------------------------------------------
func _box(st: SurfaceTool, centro: Vector3, tam: Vector3, base: Basis = Basis()) -> void:
	var bm := BoxMesh.new()
	bm.size = tam
	st.append_from(bm, 0, Transform3D(base, centro))

func _malha(st: SurfaceTool, mat: Material, nome: String, pai: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nome
	mi.mesh = st.commit()
	mi.material_override = mat
	(pai if pai else self).add_child(mi)
	return mi

func _novo_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

# ------------------------------------------------------------------------------
# CASAS: casa do coveiro, galpão, cripta
# ------------------------------------------------------------------------------
func _casas() -> void:
	var b: Node3D = mapa._buildings
	var parede_casa: Material = mapa._mat("casa_parede", 2.5, Color(0.3, 0.29, 0.28))
	var parede_galpao: Material = mapa._mat("madeira", 1.5, Color(1.0, 0.9, 0.85))
	var parede_cripta: Material = mapa._mat("pedra", 2.0, Color(0.78, 0.78, 0.82))
	var telha: Material = mapa._mat("telha", 2.0, Color(0.32, 0.27, 0.25))
	var ardosia: Material = mapa._mat("ardosia", 2.0, Color(0.42, 0.42, 0.46))
	var madeira: Material = mapa._mat("madeira", 1.0, Color(0.75, 0.66, 0.6))
	_pintar(b.get_node_or_null("Gravedigger"), parede_casa, telha)
	_pintar(b.get_node_or_null("Shed"), parede_galpao, ardosia)
	_pintar(b.get_node_or_null("Crypt"), parede_cripta, parede_cripta)

	# Telhados de duas águas (em cima da laje plana, y 3.75)
	_telhado(Vector3(-18, 3.75, 16) + DCV, 10.5, 6.5, 1.7, 0.0, telha, parede_casa)
	_telhado(Vector3(18, 3.75, 16) + DGV, 10.5, 6.5, 1.3, 0.0, ardosia, parede_galpao)
	_telhado(Vector3(-18, 3.75, -24) + DRV, 6.5, 10.5, 1.4, PI / 2.0, ardosia, parede_cripta)

	# Chaminé da casa do coveiro
	mapa._caixa(self, Vector3(-21.0, 5.0, 17.3) + DCV, Vector3(0.7, 2.5, 0.7), mapa._mat("pedra", 1.5, Color(0.6, 0.5, 0.45)), false)
	mapa._caixa(self, Vector3(-21.0, 6.3, 17.3) + DCV, Vector3(0.85, 0.12, 0.85), mapa._mat("pedra", 1.0, Color(0.5, 0.48, 0.46)), false)

	# Batentes das portas (vão de 2 m)
	_batente(Vector3(-18, 0, 13.0) + DCV, madeira)
	_batente(Vector3(18, 0, 13.0) + DGV, madeira)
	# porta da casa aberta para fora, encostada na parede
	mapa._caixa(self, Vector3(-16.45, 1.05, 12.66) + DCV, Vector3(0.95, 2.1, 0.06), madeira, false)
	# porta do galpão caída, encostada
	var pg: Node3D = mapa._caixa(self, Vector3(20.0, 1.0, 12.55) + DGV, Vector3(0.95, 2.05, 0.06), madeira, false)
	pg.rotation.z = -0.12

	# Janelas tapadas com tábuas
	for j in [[Vector3(-23.27, 1.7, 15.0) + DCV, Vector3(-1, 0, 0)], [Vector3(-12.73, 1.7, 17.0) + DCV, Vector3(1, 0, 0)],
			[Vector3(-20.5, 1.7, 19.27) + DCV, Vector3(0, 0, 1)], [Vector3(-15.5, 1.7, 19.27) + DCV, Vector3(0, 0, 1)],
			[Vector3(23.27, 1.7, 16.0) + DGV, Vector3(1, 0, 0)], [Vector3(18.0, 1.7, 19.27) + DGV, Vector3(0, 0, 1)],
			[Vector3(12.73, 1.7, 16.0) + DGV, Vector3(-1, 0, 0)]]:
		_janela(j[0], j[1], madeira)

	# Piso por dentro (antes o chão de dentro era a grama do cemitério): tábuas, terra batida, laje de pedra
	mapa._caixa(self, Vector3(-18, 0.02, 16) + DCV, Vector3(9.5, 0.04, 6.0), mapa._mat("madeira", 1.2, Color(0.62, 0.55, 0.5)), false)
	mapa._caixa(self, Vector3(18, 0.02, 16) + DGV, Vector3(9.5, 0.04, 6.0), mapa._mat("cascalho", 2.0, Color(0.5, 0.46, 0.42)), false)
	mapa._caixa(self, Vector3(-18, 0.02, -24) + DRV, Vector3(9.5, 0.04, 6.0), mapa._mat("piso_capela", 2.0, Color(0.62, 0.62, 0.66)), false)

	# Cripta: frontão sobre a porta (sul), duas colunas e cruz no alto
	var pedra_clara: Material = mapa._mat("pedra", 1.0, Color(0.9, 0.9, 0.92))
	for dx in [-1.65, 1.65]:
		mapa._modelo(self, "column-large", Vector3(-18.0 + dx, 0, -20.55) + DRV, 2.6)
	mapa._caixa(self, Vector3(-18.0, 3.05, -20.6) + DRV, Vector3(4.3, 0.35, 0.5), pedra_clara, false)
	mapa._modelo(self, "cross", Vector3(-18.0, 5.1, -20.9) + DRV, 1.6)

	# Em volta das casas: pá, feno, banco quebrado, lenha
	mapa._modelo(self, "shovel-dirt", Vector3(-21.2, 0, 12.0) + DCV, 1.6)
	mapa._modelo(self, "bench-damaged", Vector3(-14.6, 0, 12.1) + DCV, 1.8)
	var feno: Node3D = mapa._modelo(self, "hay-bale", Vector3(22.0, 0, 11.9) + DGV, 2.0)
	if feno:
		feno.rotation.y = 0.2
	mapa._modelo(self, "debris-wood", Vector3(14.2, 0, 11.6) + DGV, 2.2)
	mapa._modelo(self, "coffin-old", Vector3(23.9, 0, 18.0) + DGV, 2.2)

func _pintar(casa: Node, parede: Material, teto: Material) -> void:
	if casa == null:
		return
	for c in casa.get_children():
		if c is CSGBox3D:
			(c as CSGBox3D).material = teto if String(c.name) == "Roof" else parede

# Telhado de duas águas: duas placas inclinadas + os dois oitões (triângulos).
# `base` = centro da laje no beiral; comp = ao longo da cumeeira; larg = de um beiral ao outro.
func _telhado(base: Vector3, comp: float, larg: float, alt: float, giro: float, mat_telha: Material, mat_oitao: Material) -> void:
	var no := Node3D.new()
	no.position = base
	no.rotation.y = giro
	add_child(no)
	var beiral: float = 0.4
	var meia: float = larg / 2.0
	var inclin: float = atan2(alt, meia)
	var d: float = meia + beiral                     # da cumeeira até a ponta do beiral (em planta)
	var comp_placa: float = d / cos(inclin)
	var st := _novo_st()
	for lado in [-1.0, 1.0]:
		# centro da placa: meio do caminho entre cumeeira (z 0, y alt) e beiral (z ±d)
		var zc: float = lado * d / 2.0
		var yc: float = alt - (d / 2.0) * tan(inclin) + 0.06
		_box(st, Vector3(0, yc, zc), Vector3(comp + 2.0 * beiral, 0.12, comp_placa), Basis(Vector3.RIGHT, lado * inclin))
	# cumeeira
	_box(st, Vector3(0, alt + 0.08, 0), Vector3(comp + 2.0 * beiral + 0.1, 0.14, 0.26))
	_malha(st, mat_telha, "Telhado", no)
	# oitões (os dois lados de cada triângulo, para não sumir de costas)
	var so := _novo_st()
	for ex in [-comp / 2.0, comp / 2.0]:
		var a := Vector3(ex, 0, -meia)
		var bb := Vector3(ex, 0, meia)
		var c := Vector3(ex, alt, 0)
		for tri in [[a, bb, c], [a, c, bb]]:
			for v in tri:
				so.add_vertex(v)
	so.generate_normals()
	_malha(so, mat_oitao, "Oitoes", no)

func _batente(centro_vao: Vector3, mat: Material) -> void:
	var st := _novo_st()
	for dx in [-1.05, 1.05]:
		_box(st, centro_vao + Vector3(dx, 1.15, 0), Vector3(0.14, 2.3, 0.62))
	_box(st, centro_vao + Vector3(0, 2.35, 0), Vector3(2.3, 0.16, 0.62))
	_malha(st, mat, "Batente")

func _janela(pos: Vector3, normal: Vector3, madeira: Material) -> void:
	var no := Node3D.new()
	no.position = pos
	no.rotation.y = atan2(normal.x, normal.z)   # +z local = para fora da parede
	add_child(no)
	mapa._caixa(no, Vector3(0, 0, 0.0), Vector3(1.0, 1.1, 0.02), mapa._mat_cor(Color(0.02, 0.02, 0.025)), false)
	var st := _novo_st()
	# moldura
	_box(st, Vector3(0, 0.6, 0.04), Vector3(1.2, 0.1, 0.08))
	_box(st, Vector3(0, -0.6, 0.06), Vector3(1.3, 0.1, 0.12))
	_box(st, Vector3(-0.55, 0, 0.04), Vector3(0.1, 1.2, 0.08))
	_box(st, Vector3(0.55, 0, 0.04), Vector3(0.1, 1.2, 0.08))
	# tábuas pregadas (tortas)
	var giros := [0.18, -0.12, 0.05]
	for i in range(3):
		_box(st, Vector3(0, 0.35 - i * 0.35, 0.09), Vector3(1.35, 0.16, 0.03), Basis(Vector3.BACK, giros[i]))
	_malha(st, madeira, "Janela", no)

# ------------------------------------------------------------------------------
# PORTÃO: folhas viram grade de ferro com lanças; pilares com capa e urna; arco
# ------------------------------------------------------------------------------
func _portao() -> void:
	var muros: Node = mapa._region.get_node_or_null("PerimeterWalls")
	if muros == null:
		return
	var ferro: Material = mapa._mat("ferro", 0.6, Color(0.3, 0.28, 0.28))
	var portao := muros.get_node_or_null("Portao")
	if portao:
		var grade := _malha_grade()
		for lado in ["HingeLeft", "HingeRight"]:
			var mi := portao.get_node_or_null("%s/StaticBody3D/MeshInstance3D" % lado) as MeshInstance3D
			if mi:
				mi.mesh = grade
				mi.material_override = ferro
	var pedra: Material = mapa._mat("pedra", 1.5, Color(0.75, 0.75, 0.8))
	var capa: Material = mapa._mat("pedra", 1.0, Color(0.6, 0.6, 0.64))
	for nome in ["GatePillarW", "GatePillarE"]:
		var p := muros.get_node_or_null(nome) as CSGBox3D
		if p == null:
			continue
		p.material = pedra
		var topo: float = p.position.y + p.size.y / 2.0
		mapa._caixa(self, Vector3(p.position.x, topo + 0.08, p.position.z), Vector3(p.size.x + 0.2, 0.16, p.size.z + 0.2), capa, false)
		mapa._caixa(self, Vector3(p.position.x, 0.12, p.position.z), Vector3(p.size.x + 0.16, 0.24, p.size.z + 0.16), capa, false)
		# tocha de ferro com chama (antes: lantern-glass, que de longe parecia um ovo marrom)
		var tocha := Node3D.new()
		tocha.name = "Tocha" + nome.substr(10)
		tocha.set_script(preload("res://scripts/tocha.gd"))
		tocha.position = Vector3(p.position.x, topo + 0.16, p.position.z)
		add_child(tocha)
	# arco de ferro por cima do portão, com uma cruz no meio
	var st := _novo_st()
	var n: int = 14
	var raio: float = 2.2
	for i in range(n):
		var a0: float = PI * float(i) / n
		var a1: float = PI * float(i + 1) / n
		var p0 := Vector3(cos(a0) * raio, 2.4 + sin(a0) * 0.9, 35.0)
		var p1 := Vector3(cos(a1) * raio, 2.4 + sin(a1) * 0.9, 35.0)
		var meio := (p0 + p1) / 2.0
		var dif := p1 - p0
		_box(st, meio, Vector3(dif.length() + 0.02, 0.06, 0.06), Basis(Vector3.BACK, atan2(dif.y, dif.x)))
		# barrinhas verticais entre o arco e a viga
		if i % 2 == 1:
			var alt_b: float = p1.y - 2.4
			_box(st, Vector3(p1.x, 2.4 + alt_b / 2.0, 35.0), Vector3(0.03, alt_b, 0.03))
	_box(st, Vector3(0, 2.42, 35.0), Vector3(4.4, 0.06, 0.06))
	_box(st, Vector3(0, 3.55, 35.0), Vector3(0.07, 0.5, 0.07))
	_box(st, Vector3(0, 3.62, 35.0), Vector3(0.3, 0.07, 0.07))
	_malha(st, ferro, "ArcoPortao")

func _malha_grade() -> Mesh:
	# folha de 2,2 x 2,4 centrada na origem (o colisor continua o da cena)
	var st := _novo_st()
	_box(st, Vector3(0, 1.12, 0), Vector3(2.2, 0.08, 0.06))
	_box(st, Vector3(0, -1.12, 0), Vector3(2.2, 0.1, 0.06))
	_box(st, Vector3(0, -0.35, 0), Vector3(2.2, 0.06, 0.05))
	_box(st, Vector3(-1.07, 0, 0), Vector3(0.07, 2.4, 0.07))
	_box(st, Vector3(1.07, 0, 0), Vector3(0.07, 2.4, 0.07))
	var lanca := CylinderMesh.new()
	lanca.top_radius = 0.0
	lanca.bottom_radius = 0.045
	lanca.height = 0.16
	lanca.radial_segments = 4
	lanca.rings = 0
	for i in range(11):
		var x: float = -0.9 + i * 0.18
		_box(st, Vector3(x, 0.05, 0), Vector3(0.03, 2.4, 0.03))
		st.append_from(lanca, 0, Transform3D(Basis(), Vector3(x, 1.33, 0)))
	# arabesco simples: duas diagonais na parte de baixo
	_box(st, Vector3(-0.5, -0.75, 0.02), Vector3(0.03, 0.85, 0.03), Basis(Vector3.BACK, 0.9))
	_box(st, Vector3(0.5, -0.75, 0.02), Vector3(0.03, 0.85, 0.03), Basis(Vector3.BACK, -0.9))
	return st.commit()

# ------------------------------------------------------------------------------
# MURO: capa de pedra em cima e pilares a cada ~8 m (uma malha só, sem colisão)
# ------------------------------------------------------------------------------
func _muro() -> void:
	var muros: Node = mapa._region.get_node_or_null("PerimeterWalls")
	if muros == null:
		return
	var pedra: Material = mapa._mat("pedra", 2.5, Color(0.8, 0.8, 0.85))
	var st := _novo_st()
	for c in muros.get_children():
		var nome := String(c.name)
		if nome.begins_with("GatePillar") or nome == "Portao":
			continue
		var centro := Vector3.ZERO
		var tam := Vector3.ZERO
		if c is CSGBox3D:
			(c as CSGBox3D).material = pedra
			centro = (c as CSGBox3D).position
			tam = (c as CSGBox3D).size
		elif c is Node3D:
			for f in c.get_children():
				if f is MeshInstance3D and (f as MeshInstance3D).mesh is BoxMesh:
					centro = (c as Node3D).position
					tam = ((f as MeshInstance3D).mesh as BoxMesh).size
		if tam == Vector3.ZERO:
			continue
		var topo: float = centro.y + tam.y / 2.0
		var ao_longo_x: bool = tam.x > tam.z
		var comp: float = tam.x if ao_longo_x else tam.z
		var esp: float = tam.z if ao_longo_x else tam.x
		# capa
		_box(st, Vector3(centro.x, topo + 0.07, centro.z), Vector3(comp + 0.1 if ao_longo_x else esp + 0.22, 0.14, esp + 0.22 if ao_longo_x else comp + 0.1))
		# pilares
		var n: int = maxi(1, int(round(comp / 8.0)))
		for i in range(n + 1):
			var t: float = -comp / 2.0 + comp * float(i) / n
			var p := centro + (Vector3(t, 0, 0) if ao_longo_x else Vector3(0, 0, t))
			if absf(p.x) < 4.0 and p.z > 33.0:
				continue   # perto do portão (já tem pilares)
			_box(st, Vector3(p.x, (topo + 0.3) / 2.0, p.z), Vector3(esp + 0.3, topo + 0.3, esp + 0.3))
			_box(st, Vector3(p.x, topo + 0.36, p.z), Vector3(esp + 0.45, 0.12, esp + 0.45))
	_malha(st, pedra, "MuroPilares")

# ------------------------------------------------------------------------------
# ÁRVORES SECAS: casca de verdade
# ------------------------------------------------------------------------------
func _arvores() -> void:
	var arv: Node = mapa._region.get_node_or_null("ArvoresSecas")
	if arv == null:
		return
	var casca: Material = mapa._mat("casca", 1.0, Color(0.26, 0.23, 0.22))
	for n in arv.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_override = casca
	# Ruínas da igreja queimada: o "carvão" vira madeira queimada (casca bem escura)
	var ruinas: Node = mapa._buildings.get_node_or_null("RuinasIgreja")
	if ruinas:
		var queimado: Material = mapa._mat("casca", 0.8, Color(0.1, 0.09, 0.09))
		var carvao: Material = mapa._mat("carvao", 2.0)
		for n in ruinas.find_children("*", "MeshInstance3D", true, false):
			if (n as MeshInstance3D).material_override == carvao:
				(n as MeshInstance3D).material_override = queimado

# ------------------------------------------------------------------------------
# MONUMENTOS (com colisão): obelisco, coluna quebrada, urna no pedestal, cruz em coluna
# ------------------------------------------------------------------------------
func _monumentos() -> void:
	var pedestal: Material = mapa._mat("pedra", 1.0, Color(0.7, 0.7, 0.74))
	var tipos := ["obelisco", "coluna", "urna", "cruz", "obelisco", "altar", "urna", "coluna", "cruz", "obelisco"]
	var feitos: int = 0
	var tent: int = 0
	while feitos < tipos.size() and tent < 600:
		tent += 1
		var x: float = _rng.randf_range(mapa.oeste_x + 4.0, mapa.leste_x - 4.0)
		var z: float = _rng.randf_range(mapa.norte_z + 4.0, 28.0)
		if not _lugar_ok(x, z, 2.0, 3.2):
			continue
		var tipo: String = tipos[feitos]
		feitos += 1
		mapa._ocupados.append(Vector3(x, 0, z))
		var no := Node3D.new()
		no.position = Vector3(x, 0, z)
		no.rotation.y = _rng.randf_range(0.0, TAU)
		_nav.add_child(no)
		match tipo:
			"obelisco":
				mapa._caixa(no, Vector3(0, 0.3, 0), Vector3(1.2, 0.6, 1.2), pedestal, false)
				mapa._modelo(no, "pillar-obelisk", Vector3(0, 0.6, 0), 2.8)
				mapa._colisor(no, Vector3(0, 1.0, 0), Vector3(1.2, 2.0, 1.2))
			"coluna":
				mapa._caixa(no, Vector3(0, 0.2, 0), Vector3(1.1, 0.4, 1.1), pedestal, false)
				var col: Node3D = mapa._modelo(no, "column-large", Vector3(0, 0.4, 0), 2.2)
				if col:
					col.scale.y = 2.2 * 0.65   # quebrada pela metade
				mapa._modelo(no, "debris", Vector3(0.9, 0, 0.4), 2.0)
				mapa._colisor(no, Vector3(0, 1.0, 0), Vector3(1.1, 2.0, 1.1))
			"urna":
				mapa._caixa(no, Vector3(0, 0.55, 0), Vector3(0.8, 1.1, 0.8), pedestal, false)
				mapa._caixa(no, Vector3(0, 1.15, 0), Vector3(0.95, 0.1, 0.95), pedestal, false)
				mapa._modelo(no, "urn-square" if feitos % 2 == 0 else "urn-round", Vector3(0, 1.2, 0), 2.6)
				mapa._colisor(no, Vector3(0, 0.9, 0), Vector3(0.95, 1.8, 0.95))
			"cruz":
				mapa._modelo(no, "cross-column", Vector3.ZERO, 2.0)
				mapa._colisor(no, Vector3(0, 1.4, 0), Vector3(0.9, 2.8, 0.9))
			"altar":
				mapa._modelo(no, "altar-stone", Vector3.ZERO, 2.0)
				mapa._modelo(no, "candle-multiple", Vector3(0.3, 0.98, 0.0), 1.6)
				mapa._colisor(no, Vector3(0, 0.5, 0), Vector3(2.1, 1.0, 1.3))

# ------------------------------------------------------------------------------
# Pedras, tocos e entulho espalhados (só visual, baixinhos)
# ------------------------------------------------------------------------------
func _entulho() -> void:
	var nomes := ["rocks", "rocks-tall", "trunk", "debris", "gravestone-debris", "trunk", "rocks", "debris-wood"]
	var feitos: int = 0
	var tent: int = 0
	while feitos < 40 and tent < 1500:
		tent += 1
		var x: float = _rng.randf_range(mapa.oeste_x + 2.0, mapa.leste_x - 2.0)
		var z: float = _rng.randf_range(mapa.norte_z + 2.0, 30.0)
		if not _lugar_ok(x, z, 1.0, 1.6):
			continue
		var nome: String = nomes[feitos % nomes.size()]
		feitos += 1
		var m: Node3D = mapa._modelo(self, nome, Vector3(x, 0, z), _rng.randf_range(1.4, 2.2))
		if m:
			m.rotation.y = _rng.randf_range(0.0, TAU)

# ------------------------------------------------------------------------------
# CHÃO: manchas de folhas secas, lama e grama morta (decals com borda irregular)
# ------------------------------------------------------------------------------
func _chao() -> void:
	var texs: Array[Texture2D] = []
	for nome in ["dry_decay_leaves_0", "dry_decay_leaves_1", "brown_mud_02_0", "brown_mud_02_1", "leafy_grass_0", "leafy_grass_1"]:
		var c: String = "res://assets/texturas/chao/%s.png" % nome
		if ResourceLoader.exists(c):
			texs.append(load(c))
	if texs.is_empty():
		return
	var cores := [Color(0.34, 0.29, 0.23), Color(0.34, 0.29, 0.23), Color(0.22, 0.2, 0.18), Color(0.22, 0.2, 0.18),
		Color(0.27, 0.27, 0.17), Color(0.27, 0.27, 0.17)]
	var feitos: int = 0
	var tent: int = 0
	while feitos < 90 and tent < 2000:
		tent += 1
		var x: float = _rng.randf_range(mapa.oeste_x + 1.5, mapa.leste_x - 1.5)
		var z: float = _rng.randf_range(mapa.norte_z + 1.5, 33.0)
		if not mapa._livre(x, z, 0.5):
			continue
		var k: int = feitos % texs.size()
		feitos += 1
		var d := Decal.new()
		d.texture_albedo = texs[k]
		var tam: float = _rng.randf_range(2.0, 5.5)
		d.size = Vector3(tam, 0.8, tam * _rng.randf_range(0.6, 1.0))
		d.position = Vector3(x, 0.0, z)
		d.rotation.y = _rng.randf_range(0.0, TAU)
		d.modulate = cores[k]
		d.cull_mask = 1
		d.upper_fade = 0.3
		d.lower_fade = 0.3
		d.distance_fade_enabled = true
		d.distance_fade_begin = 22.0
		d.distance_fade_length = 8.0
		add_child(d)

extends Node3D
# ==============================================================================
# ESCONDERIJOS (armários): o jogador entra (E), fica invisível e travado olhando pra fora.
# O padre é "absurdamente bom" em achá-los (ghost.gd, State.ESCONDERIJO): vem direto, debocha
# com o nome do jogador, abre a porta e pega. Sair: E de novo (não dá com ele na porta).
# Os lugares são achados por física (mesma geometria = mesmos lugares em todas as máquinas):
# dentro de construção (tem teto), com as costas numa parede e frente livre, longe uns dos outros.
# Visual/placa/som de porta: Claude Code pode trocar o modelo (função _construir).
# ==============================================================================
const Interagivel := preload("res://scripts/interagivel.gd")
var CAMADAS_Y: Array[float] = [0.2, -3.5, -7.0]
var X0 := -70.0
var X1 := 75.0
var Z0 := -115.0
var Z1 := 42.0
var PASSO := 2.5
var MAX_ESC := 10
var DIST_MIN := 6.0
var modo_casa := false   # Vigília: varre só a casa (andares 0,2 / 3,6 / -2,8)
const POR_FRAME := 350

var lugares: Array[Dictionary] = []   # {pos, frente, yaw, id}
var _cand: Array = []                 # por camada: Array de Dictionary
var _i := 0
var _camada := 0
var _fase := 0   # 0 espera, 1 varre, 2 pronto
var _t := 1.5
var _madeira: StandardMaterial3D
var _porta_mat: StandardMaterial3D

func _ready() -> void:
	name = "EsconderijosMundo"
	if modo_casa:
		CAMADAS_Y = [0.2, 3.6, -2.8]
		X0 = -9.5; X1 = 9.5; Z0 = -13.5; Z1 = 9.5
		PASSO = 0.75; MAX_ESC = 9; DIST_MIN = 3.5
	_madeira = StandardMaterial3D.new()
	_madeira.albedo_color = Color(0.42, 0.3, 0.22)
	_madeira.roughness = 0.9
	_porta_mat = StandardMaterial3D.new()
	_porta_mat.albedo_color = Color(0.5, 0.36, 0.26)
	_porta_mat.roughness = 0.9
	# madeira velha do jogo, presa no objeto (a porta gira sem a textura "nadar")
	for m in [_madeira, _porta_mat]:
		if load("res://scripts/texturas.gd").aplicar(m, "madeira", 1.2):
			m.uv1_triplanar = false
			m.uv1_world_triplanar = false
			m.uv1_scale = Vector3(0.8, 0.8, 1.0)
	for c in CAMADAS_Y:
		_cand.append([])

const ALTURA_OLHO := 1.6   # Head do player.tscn

# Vigília: usa os marcadores "esconderijo" da casa (já fora da passagem), sem varrer a casa
func _montar_dos_marcadores() -> void:
	var k := 0
	for m in get_tree().get_nodes_in_group("esconderijo"):
		if not (m is Node3D):
			continue
		var mk := m as Node3D
		var f: Vector3 = -mk.global_transform.basis.z
		f.y = 0.0
		f = f.normalized()
		var lug := {"pos": mk.global_position, "frente": f, "yaw": atan2(-f.x, -f.z), "id": "esc_%d" % k}
		# quem se esconde fica na altura do móvel (o player põe o olho 1,6 m acima da posição dele)
		var olho: Vector2 = mk.get_meta("olho", Vector2(0.0, 1.65))
		lug["dentro"] = mk.global_position + f * olho.x + Vector3(0, olho.y - ALTURA_OLHO, 0)
		lug["saida"] = mk.get_meta("saida", mk.global_position + f * 1.1)
		k += 1
		lugares.append(lug)
		_construir(lug)
	print("[ESCONDERIJOS] %d lugares (marcadores da casa)" % lugares.size())
	_fase = 2

func _process(dt: float) -> void:
	if _fase == 0 and modo_casa:
		_t -= dt
		if _t <= 0.0:
			_montar_dos_marcadores()
		return
	if _fase == 0:
		_t -= dt
		if _t <= 0.0:
			_fase = 1
		return
	if _fase == 2:
		_process_visual(dt)
		return
	if _fase != 1:
		return
	var espaco := get_world_3d().direct_space_state
	var feitos := 0
	var nx: int = int((X1 - X0) / PASSO) + 1
	var nz: int = int((Z1 - Z0) / PASSO) + 1
	while feitos < POR_FRAME and _camada < CAMADAS_Y.size():
		if _i >= nx * nz:
			_camada += 1
			_i = 0
			continue
		var x: float = X0 + (_i % nx) * PASSO
		var z: float = Z0 + (_i / nx) * PASSO
		_i += 1
		feitos += 1
		var c = _testar(espaco, x, z, CAMADAS_Y[_camada])
		if c != null:
			_cand[_camada].append(c)
	if _camada >= CAMADAS_Y.size():
		_escolher()
		_fase = 2

func _raio(espaco: PhysicsDirectSpaceState3D, de: Vector3, para: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(de, para, 1)
	return espaco.intersect_ray(q)

func _livre(espaco: PhysicsDirectSpaceState3D, centro: Vector3, tam: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = tam
	q.shape = b
	q.transform = Transform3D(Basis.IDENTITY, centro)
	q.collision_mask = 1
	return espaco.intersect_shape(q, 1).is_empty()

# Ponto candidato: chão plano na altura da camada, teto baixo, parede atrás, frente livre
func _testar(espaco: PhysicsDirectSpaceState3D, x: float, z: float, y: float):
	var chao := _raio(espaco, Vector3(x, y + 1.6, z), Vector3(x, y - 0.6, z))
	if chao.is_empty() or chao.normal.y < 0.9 or absf(chao.position.y - y) > 0.5:
		return null
	var fy: float = chao.position.y
	# Dentro de construção: teto por cima OU cercado (paredes a menos de 5 m em 3 das 4 direções;
	# os telhados do cemitério não têm colisor)
	var coberto: bool = not _raio(espaco, Vector3(x, fy + 0.2, z), Vector3(x, fy + 3.4, z)).is_empty()
	if not coberto:
		var paredes := 0
		for dd in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var o := Vector3(x, fy + 1.2, z)
			if not _raio(espaco, o, o + dd * 5.0).is_empty():
				paredes += 1
		if paredes < 3:
			return null
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var p0 := Vector3(x, fy + 1.0, z)
		var atras := _raio(espaco, p0, p0 - d * 1.7)
		if atras.is_empty() or absf(atras.normal.y) > 0.3 or atras.normal.dot(d) < 0.8:
			continue
		# d = direção da frente (de costas pra parede): encosta o armário na parede
		var ph: Vector3 = atras.position
		var pos2: Vector3 = Vector3(ph.x, fy, ph.z) + d * 0.5
		var centro: Vector3 = pos2 + Vector3(0, 1.05, 0)
		if not _livre(espaco, centro, Vector3(0.9, 1.9, 0.8)):
			continue
		if not _livre(espaco, centro + d * 1.2, Vector3(1.0, 1.8, 1.0)):
			continue
		if _raio(espaco, pos2 + Vector3(0, 0.3, 0), pos2 + Vector3(0, -0.4, 0)).is_empty():
			continue
		return {"pos": pos2, "frente": d}
	return null

func _escolher() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77031
	for k in _cand.size():
		var l: Array = _cand[k]
		for i in range(l.size() - 1, 0, -1):
			var j: int = rng.randi_range(0, i)
			var tmp = l[i]; l[i] = l[j]; l[j] = tmp
	var cursor := [0, 0, 0]
	var escolhidos: Array[Dictionary] = []
	var vazio := 0
	while escolhidos.size() < MAX_ESC and vazio < _cand.size():
		vazio = 0
		for k in _cand.size():
			if escolhidos.size() >= MAX_ESC:
				break
			var l: Array = _cand[k]
			var achou := false
			while cursor[k] < l.size():
				var c: Dictionary = l[cursor[k]]
				cursor[k] += 1
				var longe := true
				for e in escolhidos:
					if (e.pos as Vector3).distance_to(c.pos) < DIST_MIN:
						longe = false
						break
				if longe:
					for jl in get_tree().get_nodes_in_group("jaulas"):
						if jl is Node3D and (jl as Node3D).global_position.distance_to(c.pos) < 3.0:
							longe = false
				if longe:
					escolhidos.append(c)
					achou = true
					break
			if not achou:
				vazio += 1
	for k in escolhidos.size():
		var c: Dictionary = escolhidos[k]
		var f: Vector3 = c.frente
		var lug := {"pos": c.pos, "frente": f, "yaw": atan2(-f.x, -f.z), "id": "esc_%d" % k}
		lugares.append(lug)
		_construir(lug)
	print("[ESCONDERIJOS] cand=%d/%d/%d" % [_cand[0].size(), _cand[1].size(), _cand[2].size()])
	print("[ESCONDERIJOS] %d lugares: %s" % [lugares.size(), str(lugares.map(func(q): return q.pos))])

func _construir(l: Dictionary) -> void:
	var raiz := Node3D.new()
	raiz.name = "Esconderijo_" + str(l.id)
	raiz.position = l.pos
	# frente do armário aponta pra -Z local: gira pra yaw
	raiz.rotation.y = l.yaw
	add_child(raiz)
	if modo_casa:
		# a casa já tem o móvel (guarda-roupa, caixão, banheira...): só o interagível, sem malha nem colisor novos
		raiz.set_meta("portas", [])
		var som0 := AudioStreamPlayer3D.new()
		som0.name = "SomPorta"
		som0.unit_size = 4.0
		som0.max_distance = 28.0
		som0.position = Vector3(0, 1.0, -0.45)
		raiz.add_child(som0)
		raiz.set_meta("som", som0)
		_raizes.append(raiz)
		var inter0: Node3D = Interagivel.new()
		inter0.set("id", l.id)
		inter0.set("prompt_text", "Esconder-se")
		inter0.set("area_size", Vector3(1.2, 1.8, 0.9))
		inter0.position = Vector3(0, 1.0, -0.3)   # em cima do móvel: de dentro da área a mira não pega
		inter0.set_meta("dentro", l.dentro)
		inter0.set_meta("frente_pos", l.saida)
		inter0.set_meta("yaw", l.yaw)
		raiz.add_child(inter0)
		return
	var corpo := StaticBody3D.new()
	corpo.collision_layer = 1
	raiz.add_child(corpo)
	# colisor: costas (z +), laterais e teto (sem colisor na frente nem no piso)
	for pt in [[Vector3(0, 1.0, 0.42), Vector3(1.0, 2.0, 0.08)], [Vector3(-0.5, 1.0, 0.0), Vector3(0.08, 2.0, 0.9)],
			[Vector3(0.5, 1.0, 0.0), Vector3(0.08, 2.0, 0.9)], [Vector3(0, 2.0, 0.0), Vector3(1.08, 0.08, 0.92)]]:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = pt[1]
		cs.shape = sh
		cs.position = pt[0]
		corpo.add_child(cs)
	# guarda-roupa velho (Claude Code, rodada 11): corpo numa malha só + 2 portas de veneziana
	var mi := MeshInstance3D.new()
	mi.name = "Armario"
	mi.mesh = _malha_corpo()
	mi.material_override = _madeira
	raiz.add_child(mi)
	var portas: Array = []
	for lado in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.name = "PortaE" if lado < 0 else "PortaD"
		piv.position = Vector3(lado * 0.465, 0.0, -0.425)
		raiz.add_child(piv)
		var pm := MeshInstance3D.new()
		pm.mesh = _malha_porta(-lado)
		pm.material_override = _porta_mat
		piv.add_child(pm)
		portas.append(piv)
	raiz.set_meta("portas", portas)
	var som := AudioStreamPlayer3D.new()
	som.name = "SomPorta"
	som.unit_size = 4.0
	som.max_distance = 28.0
	som.position = Vector3(0, 1.0, -0.45)
	raiz.add_child(som)
	raiz.set_meta("som", som)
	_raizes.append(raiz)
	var inter: Node3D = Interagivel.new()
	inter.set("id", l.id)
	inter.set("prompt_text", "Esconder-se")
	inter.set("area_size", Vector3(1.4, 1.8, 1.0))
	inter.position = Vector3(0, 1.0, -0.8)
	inter.set_meta("dentro", (l.pos as Vector3) + Vector3(0, 0.05, 0))
	inter.set_meta("frente_pos", (l.pos as Vector3) + (l.frente as Vector3) * 1.1)
	inter.set_meta("yaw", l.yaw)
	raiz.add_child(inter)

# ------------------------------------------------------------------------------
# MALHAS (uma por armário para o corpo; a porta é igual em todos, feita uma vez)
# ------------------------------------------------------------------------------
static var _corpo_cache: ArrayMesh
static var _porta_cache: Dictionary = {}

static func _caixa(st: SurfaceTool, c: Vector3, t: Vector3, rx: float = 0.0) -> void:
	var b := Basis(Vector3.RIGHT, rx)
	var h := t * 0.5
	# [normal, eixo u, eixo v, meio-tamanho u, meio-tamanho v, meio-tamanho na normal]
	var faces := [[Vector3.RIGHT, Vector3.BACK, Vector3.UP, h.z, h.y, h.x], [Vector3.LEFT, Vector3.FORWARD, Vector3.UP, h.z, h.y, h.x],
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK, h.x, h.z, h.y], [Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD, h.x, h.z, h.y],
		[Vector3.BACK, Vector3.LEFT, Vector3.UP, h.x, h.y, h.z], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP, h.x, h.y, h.z]]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1] * float(f[3])
		var v: Vector3 = f[2] * float(f[4])
		var o: Vector3 = n * float(f[5])
		var p := [o - u - v, o + u - v, o + u + v, o - u + v]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		var esc := Vector2(float(f[3]) * 2.0, float(f[4]) * 2.0)
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal(b * n)
			st.set_uv(uv[k] * esc)
			st.add_vertex(c + b * (p[k] as Vector3))

static func _malha_corpo() -> ArrayMesh:
	if _corpo_cache:
		return _corpo_cache
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_caixa(st, Vector3(0, 1.04, 0.42), Vector3(0.96, 1.9, 0.04))          # costas
	for sx in [-1.0, 1.0]:
		_caixa(st, Vector3(sx * 0.49, 1.04, 0.0), Vector3(0.04, 1.9, 0.88))  # laterais
		_caixa(st, Vector3(sx * 0.46, 0.05, -0.38), Vector3(0.07, 0.1, 0.07))  # pés da frente
		_caixa(st, Vector3(sx * 0.46, 0.05, 0.38), Vector3(0.07, 0.1, 0.07))
	_caixa(st, Vector3(0, 0.1, 0.0), Vector3(1.0, 0.04, 0.88))             # piso
	_caixa(st, Vector3(0, 1.99, 0.0), Vector3(1.0, 0.04, 0.88))            # teto
	_caixa(st, Vector3(0, 2.05, -0.02), Vector3(1.1, 0.08, 0.96))          # cornija
	_caixa(st, Vector3(0, 2.11, -0.02), Vector3(1.04, 0.04, 0.9))
	_caixa(st, Vector3(0, 0.14, -0.43), Vector3(0.98, 0.08, 0.03))         # rodapé da frente
	_caixa(st, Vector3(0, 1.95, -0.43), Vector3(0.98, 0.06, 0.03))         # travessa de cima
	_caixa(st, Vector3(0, 1.05, -0.425), Vector3(0.03, 1.84, 0.03))        # batente do meio
	_caixa(st, Vector3(0, 1.74, 0.2), Vector3(0.9, 0.025, 0.03))           # cabideiro
	st.generate_tangents()
	_corpo_cache = st.commit()
	return _corpo_cache

# Porta de veneziana: moldura, almofada embaixo e ripas inclinadas em cima (frestas na altura dos olhos).
# dir = +1: a folha vai do eixo (dobradiça) para +X; -1: para -X.
static func _malha_porta(dir: float) -> ArrayMesh:
	if _porta_cache.has(dir):
		return _porta_cache[dir]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var L := 0.455
	var cx := dir * L * 0.5
	_caixa(st, Vector3(dir * 0.03, 1.05, 0), Vector3(0.06, 1.8, 0.025))           # montante da dobradiça
	_caixa(st, Vector3(dir * (L - 0.03), 1.05, 0), Vector3(0.06, 1.8, 0.025))     # montante de fora
	_caixa(st, Vector3(cx, 0.2, 0), Vector3(L, 0.08, 0.025))                      # travessa de baixo
	_caixa(st, Vector3(cx, 1.91, 0), Vector3(L, 0.08, 0.025))                     # travessa de cima
	_caixa(st, Vector3(cx, 1.0, 0), Vector3(L, 0.07, 0.025))                      # travessa do meio
	_caixa(st, Vector3(cx, 0.6, 0.003), Vector3(L - 0.1, 0.74, 0.018))            # almofada de baixo (fechada)
	var y := 1.08
	while y < 1.84:                                                               # ripas: 0,045 de tábua, fresta de 0,028
		_caixa(st, Vector3(cx, y + 0.022, 0), Vector3(L - 0.1, 0.045, 0.012), -0.5)
		y += 0.073
	_caixa(st, Vector3(dir * (L - 0.07), 1.0, -0.025), Vector3(0.02, 0.1, 0.025))  # puxador
	st.generate_tangents()
	var m := st.commit()
	_porta_cache[dir] = m
	return m

# ------------------------------------------------------------------------------
# PORTAS, SONS E O QUE QUEM ESTÁ ESCONDIDO OUVE (só visual/som, todas as máquinas)
# ------------------------------------------------------------------------------
const SOM_PORTA := preload("res://audio/esconderijo/porta_armario.ogg")
const SOM_ARRANCADA := preload("res://audio/esconderijo/porta_arrancada.ogg")
const SOM_RESPIRA := preload("res://audio/esconderijo/respira_abafada.ogg")
const SOM_CORACAO := preload("res://audio/esconderijo/coracao.ogg")
var _raizes: Array[Node3D] = []
var _antes: Dictionary = {}          # jogador -> escondido_em do quadro anterior
var _tw: Dictionary = {}             # raiz -> Tween das portas
var _arrancada: Dictionary = {}      # índice -> true (o padre abriu: fica aberta até o jogador sair)
var _respira: AudioStreamPlayer
var _coracao: AudioStreamPlayer
var _coracao_t := 0.0

func _raiz(k: int) -> Node3D:
	return _raizes[k] if k >= 0 and k < _raizes.size() else null

func _portas(k: int, ang: float, dur: float, volta_depois: float = -1.0) -> void:
	var r := _raiz(k)
	if r == null:
		return
	if _tw.has(r) and is_instance_valid(_tw[r]):
		(_tw[r] as Tween).kill()
	var ps: Array = r.get_meta("portas")
	if ps.size() < 2:
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ps[0], "rotation:y", ang, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ps[1], "rotation:y", -ang, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if volta_depois >= 0.0:
		tw.chain().tween_interval(volta_depois)
		tw.chain().set_parallel(true)
		tw.tween_property(ps[0], "rotation:y", 0.0, 0.5).set_trans(Tween.TRANS_SINE)
		tw.tween_property(ps[1], "rotation:y", 0.0, 0.5).set_trans(Tween.TRANS_SINE)
	_tw[r] = tw

func _tocar(k: int, st: AudioStream, vol: float) -> void:
	var r := _raiz(k)
	if r == null:
		return
	var p: AudioStreamPlayer3D = r.get_meta("som")
	p.stream = st
	p.volume_db = vol
	p.pitch_scale = randf_range(0.92, 1.06)
	p.play()

# O padre abre na hora do susto (ghost.gd chama em todas as máquinas um pouco antes de pegar)
func arrancar_porta(k: int) -> void:
	_arrancada[k] = true
	_portas(k, 1.9, 0.18)
	_tocar(k, SOM_ARRANCADA, 4.0)

func _process_visual(dt: float) -> void:
	var local: Node = null
	for p in get_tree().get_nodes_in_group("players"):
		if not is_instance_valid(p):
			continue
		var k: int = int(p.get("escondido_em"))
		var a: int = int(_antes.get(p, -1))
		if k != a:
			if k >= 0:
				_portas(k, 1.1, 0.35, 0.25)           # abre, entra, fecha
				_tocar(k, SOM_PORTA, -2.0)
			elif a >= 0:
				if _arrancada.get(a, false):
					_arrancada.erase(a)
					_portas(a, 1.9, 0.1, 2.5)         # já aberta pelo padre: fecha devagar depois
				else:
					_portas(a, 1.1, 0.3, 0.35)
					_tocar(a, SOM_PORTA, -2.0)
			_antes[p] = k
			if modo_casa and p.is_multiplayer_authority():
				_mostrar_fresta(k)
		if p.is_multiplayer_authority():
			local = p
	_som_de_dentro(local, dt)

# Fresta por onde o próprio jogador espia (a câmera fica parada enquanto ele está escondido)
var _fresta: MeshInstance3D = null

func _mostrar_fresta(k: int) -> void:
	if _fresta == null:
		_fresta = MeshInstance3D.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_caixa(st, Vector3(0, 0.6, -0.2), Vector3(2.4, 1.0, 0.002), 0.0)     # de cima até 0,1 acima do olho
		_caixa(st, Vector3(0, -0.57, -0.2), Vector3(2.4, 1.0, 0.002), 0.0)   # de baixo até 0,07 abaixo
		for s: int in [-1, 1]:
			_caixa(st, Vector3(s * 0.83, 0, -0.2), Vector3(1.1, 0.4, 0.002), 0.0)
		_fresta.mesh = st.commit()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.012, 0.01, 0.009)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_fresta.material_override = mat
		_fresta.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_fresta)
	_fresta.visible = k >= 0 and k < lugares.size()
	if _fresta.visible:
		var l: Dictionary = lugares[k]
		_fresta.global_transform = Transform3D(Basis(Vector3.UP, float(l.yaw)), (l.dentro as Vector3) + Vector3(0, ALTURA_OLHO, 0))

func _som_de_dentro(p: Node, dt: float) -> void:
	var dentro: bool = p != null and int(p.get("escondido_em")) >= 0 and p.get("is_dead") != true
	if _respira == null:
		_respira = AudioStreamPlayer.new()
		_respira.stream = SOM_RESPIRA
		_respira.volume_db = -80.0
		add_child(_respira)
		_coracao = AudioStreamPlayer.new()
		_coracao.stream = SOM_CORACAO
		add_child(_coracao)
	if not dentro:
		if _respira.playing:
			_respira.volume_db = move_toward(_respira.volume_db, -60.0, dt * 40.0)
			if _respira.volume_db <= -59.0:
				_respira.stop()
		return
	# respiração abafada sempre; coração mais forte e rápido com o padre perto
	if not _respira.playing:
		_respira.play()
		(_respira.stream as AudioStreamOggVorbis).loop = true
	var dist := 99.0
	var g := get_tree().get_first_node_in_group("ghost") as Node3D
	if g and g.visible:
		dist = g.global_position.distance_to((p as Node3D).global_position)
	var perto: float = clampf(1.0 - (dist - 2.0) / 18.0, 0.0, 1.0)   # 0 a 20 m, 1 a 2 m
	_respira.volume_db = move_toward(_respira.volume_db, lerpf(-14.0, -8.0, perto), dt * 30.0)
	_respira.pitch_scale = lerpf(0.95, 1.2, perto)
	_coracao_t -= dt
	if perto > 0.05 and _coracao_t <= 0.0:
		_coracao_t = lerpf(1.1, 0.45, perto)
		_coracao.volume_db = lerpf(-16.0, 0.0, perto)
		_coracao.play()

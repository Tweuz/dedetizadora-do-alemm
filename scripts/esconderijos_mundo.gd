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
const CAMADAS_Y: Array[float] = [0.2, -3.5, -7.0]
const X0 := -70.0
const X1 := 75.0
const Z0 := -115.0
const Z1 := 42.0
const PASSO := 2.5
const MAX_ESC := 10
const DIST_MIN := 6.0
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
	_madeira = StandardMaterial3D.new()
	_madeira.albedo_color = Color(0.22, 0.15, 0.1)
	_madeira.roughness = 0.9
	_porta_mat = StandardMaterial3D.new()
	_porta_mat.albedo_color = Color(0.3, 0.2, 0.13)
	_porta_mat.roughness = 0.9
	for c in CAMADAS_Y:
		_cand.append([])

func _process(dt: float) -> void:
	if _fase == 0:
		_t -= dt
		if _t <= 0.0:
			_fase = 1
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
		set_process(false)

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
	var corpo := StaticBody3D.new()
	corpo.collision_layer = 1
	raiz.add_child(corpo)
	# costas (z +), laterais e teto (sem colisor na frente nem no piso)
	var partes: Array = [
		[Vector3(0, 1.0, 0.42), Vector3(1.0, 2.0, 0.08)],
		[Vector3(-0.5, 1.0, 0.0), Vector3(0.08, 2.0, 0.9)],
		[Vector3(0.5, 1.0, 0.0), Vector3(0.08, 2.0, 0.9)],
		[Vector3(0, 2.0, 0.0), Vector3(1.08, 0.08, 0.92)],
	]
	for pt in partes:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = pt[1]
		mi.mesh = bm
		mi.material_override = _madeira
		mi.position = pt[0]
		raiz.add_child(mi)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = pt[1]
		cs.shape = sh
		cs.position = pt[0]
		corpo.add_child(cs)
	# porta (visual de um lado só: de dentro dá pra ver pra fora)
	var porta := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(0.98, 1.92)
	porta.mesh = pq
	porta.material_override = _porta_mat
	porta.position = Vector3(0, 1.0, -0.43)
	porta.rotation.y = PI   # quad olha pra +Z; vira pra -Z (fora)
	raiz.add_child(porta)
	# frestas: duas tábuas finas escuras
	var inter: Node3D = Interagivel.new()
	inter.set("id", l.id)
	inter.set("prompt_text", "Esconder-se")
	inter.set("area_size", Vector3(1.4, 1.8, 1.0))
	inter.position = Vector3(0, 1.0, -0.8)
	inter.set_meta("dentro", (l.pos as Vector3) + Vector3(0, 0.05, 0))
	inter.set_meta("frente_pos", (l.pos as Vector3) + (l.frente as Vector3) * 1.1)
	inter.set_meta("yaw", l.yaw)
	raiz.add_child(inter)

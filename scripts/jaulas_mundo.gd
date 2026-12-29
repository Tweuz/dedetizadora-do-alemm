extends Node3D

# ==============================================================================
# AS 4 JAULAS (onde o padre prende quem ele pega)
# ==============================================================================
# 4 lugares (máximo de 4 jogadores): 2 em cima (cemitério) e 2 no subsolo.
# Primeira captura: ele joga o jogador lá e TRANCA com cadeado. Só abre quebrando
# o cadeado com um PÉ DE CABRA (há 4, um por jaula) ou com a chave da cela.
# Segunda captura: ele deixa o jogador lá, só encosta a porta (o cadeado já era).
# Quem está preso nunca consegue abrir; um amigo precisa vir.
# O estado fica no historia.gd: "jaula_N_porta" (true = aberta) e "jaula_N_cadeado"
# (true = com cadeado; ausente = com cadeado). Aqui só tem o visual.

const Interagivel := preload("res://scripts/interagivel.gd")

const LARG := 1.6
const ALT := 2.2

# pos = centro no chão; frente = direção da porta (de onde se interage)
const LUGARES_CEMITERIO: Array[Dictionary] = [
	{"pos": Vector3(19.3, 0.0, 8.3), "frente": Vector3(-1, 0, 0)},
	{"pos": Vector3(-28.7, 0.0, 8.3), "frente": Vector3(1, 0, 0)},
	{"pos": Vector3(12.5, -3.5, -25.5), "frente": Vector3(1, 0, 0)},
	{"pos": Vector3(23.5, -3.5, -25.5), "frente": Vector3(0, 0, 1)},
]

# Pés de cabra do subsolo (os de cima são sorteados pelo network_manager)
const PES_DE_CABRA_SUBSOLO: Array[Vector3] = [
	Vector3(14.5, -3.3, -16.25),
	Vector3(24.5, -3.3, -22.5),
]

# Vigília: o Noite define os 4 lugares da casa (antes de entrar na árvore)
var lugares_casa: Array[Dictionary] = []
func _lugares() -> Array[Dictionary]:
	return lugares_casa if not lugares_casa.is_empty() else LUGARES_CEMITERIO

const SONS := {
	"abre": preload("res://audio/jaula/grade_abre.ogg"),
	"fecha": preload("res://audio/jaula/grade_fecha.ogg"),
	"quebra": preload("res://audio/jaula/cadeado_quebra.ogg"),
	"destranca": preload("res://audio/jaula/cadeado_abre.ogg"),
	"bate": [preload("res://audio/jaula/pe_de_cabra_1.ogg"), preload("res://audio/jaula/pe_de_cabra_2.ogg"), preload("res://audio/jaula/pe_de_cabra_3.ogg")],
}
const Texturas := preload("res://scripts/texturas.gd")

var _mapa: Node = null
var _h: Node = null
var _jaulas: Array[Dictionary] = []
var _ferro: StandardMaterial3D = null
var _tabua: StandardMaterial3D = null
var _cad_mat: StandardMaterial3D = null
var _preto: StandardMaterial3D = null
var _aco: StandardMaterial3D = null
var _sincronizado := false

func _ready() -> void:
	name = "JaulasMundo"
	_mapa = get_parent()
	var predios: Node = _mapa.get("_buildings")
	if predios == null:
		predios = self
	# ferro enferrujado (textura triplanar no mundo: as barras juntas num mesh só)
	_ferro = StandardMaterial3D.new()
	_ferro.albedo_color = Color(0.32, 0.22, 0.16)
	_ferro.roughness = 0.85
	_ferro.metallic = 0.35
	if Texturas.aplicar(_ferro, "ferro", 0.6):
		_ferro.albedo_color = Color(0.42, 0.31, 0.26)
	# tábuas velhas no piso
	_tabua = StandardMaterial3D.new()
	_tabua.albedo_color = Color(0.3, 0.22, 0.14)
	_tabua.roughness = 0.95
	if Texturas.aplicar(_tabua, "teto_madeira", 1.2):
		_tabua.albedo_color = Color(0.62, 0.52, 0.44)
	# cadeado: latão escurecido e gasto
	_cad_mat = StandardMaterial3D.new()
	_cad_mat.albedo_color = Color(0.42, 0.32, 0.14)
	_cad_mat.metallic = 0.75
	_cad_mat.roughness = 0.45
	_aco = StandardMaterial3D.new()
	_aco.albedo_color = Color(0.45, 0.45, 0.47)
	_aco.metallic = 0.85
	_aco.roughness = 0.35
	_preto = StandardMaterial3D.new()
	_preto.albedo_color = Color(0.02, 0.02, 0.02)
	_preto.roughness = 1.0
	for i in range(_lugares().size()):
		_construir(i, predios)

func _construir(i: int, pai: Node) -> void:
	var lugar: Dictionary = _lugares()[i]
	var frente: Vector3 = lugar["frente"]
	var raiz := Node3D.new()
	raiz.name = "Jaula_%d" % i
	raiz.position = lugar["pos"]
	raiz.rotation.y = atan2(frente.x, frente.z)
	raiz.add_to_group("jaulas")
	raiz.set_meta("indice", i)
	pai.add_child(raiz)
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 4100 + i

	var meio := LARG / 2.0
	# Grade fixa (fundo, laterais, teto e postes dos cantos) num mesh só = 1 draw call
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_parede(raiz, st, Vector3(0, 0, -meio), 0.0, sorte)
	_parede(raiz, st, Vector3(-meio, 0, 0), PI / 2.0, sorte)
	_parede(raiz, st, Vector3(meio, 0, 0), PI / 2.0, sorte)
	for k in range(5):
		_caixa(st, Transform3D(Basis(), Vector3(0, ALT, -meio + 0.2 + k * (LARG - 0.4) / 4.0)), Vector3(LARG, 0.05, 0.05))
	_caixa(st, Transform3D(Basis(), Vector3(0, ALT, 0)), Vector3(0.06, 0.06, LARG))
	for cx in [-meio, meio]:
		for cz in [-meio, meio]:
			_caixa(st, Transform3D(Basis(), Vector3(cx, ALT / 2.0, cz)), Vector3(0.09, ALT + 0.08, 0.09))
	_malha(raiz, st, _ferro, "Grade")

	# Piso de tábuas (com fresta entre elas, alturas um pouco diferentes)
	var sp := SurfaceTool.new()
	sp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_tab := 6
	var larg_t := LARG / n_tab
	for k in range(n_tab):
		var x := -meio + larg_t * (k + 0.5)
		var h := 0.05 + sorte.randf_range(-0.008, 0.008)
		var giro := Basis(Vector3.FORWARD, sorte.randf_range(-0.015, 0.015))
		_caixa(sp, Transform3D(giro, Vector3(x, h / 2.0, 0)), Vector3(larg_t - 0.018, h, LARG - 0.02))
	_malha(raiz, sp, _tabua, "Piso")

	# Porta com dobradiça (gira para fora ao abrir)
	var porta := Node3D.new()
	porta.name = "Porta"
	porta.position = Vector3(-meio, 0, meio)
	raiz.add_child(porta)
	var corpo := StaticBody3D.new()
	corpo.collision_layer = 1
	corpo.collision_mask = 0
	porta.add_child(corpo)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(LARG, ALT, 0.1)
	cs.shape = sh
	cs.position = Vector3(meio, ALT / 2.0, 0)
	corpo.add_child(cs)
	var sd := SurfaceTool.new()
	sd.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(6):
		var giro_b := Basis(Vector3.FORWARD, sorte.randf_range(-0.012, 0.012))
		_caixa(sd, Transform3D(giro_b, Vector3(0.1 + k * (LARG - 0.2) / 5.0, ALT / 2.0, 0)), Vector3(0.045, ALT - 0.06, 0.045))
	for y in [0.15, ALT / 2.0, ALT - 0.1]:
		_caixa(sd, Transform3D(Basis(), Vector3(meio, y, 0)), Vector3(LARG, 0.07, 0.06))
	# dobradiças e o ferrolho (lingueta + argola onde passa o cadeado)
	for y in [0.35, ALT - 0.35]:
		_caixa(sd, Transform3D(Basis(), Vector3(0.0, y, 0.0)), Vector3(0.08, 0.16, 0.08))
	_caixa(sd, Transform3D(Basis(), Vector3(LARG - 0.06, ALT / 2.0, 0.05)), Vector3(0.16, 0.05, 0.02))
	_malha(porta, sd, _ferro, "Grade")

	# Cadeado: corpo de latão, alça em U, buraco da chave e corrente
	var cad := _fazer_cadeado()
	cad.position = Vector3(LARG - 0.08, ALT / 2.0, 0.075)
	porta.add_child(cad)

	# Luz fraca e avermelhada dentro
	var luz := OmniLight3D.new()
	luz.light_color = Color(0.9, 0.3, 0.2)
	luz.light_energy = 0.5
	luz.omni_range = 4.5
	luz.position = Vector3(0, ALT + 0.4, 0)
	raiz.add_child(luz)

	# Quem está do lado de fora usa esta área
	var inter := Node3D.new()
	inter.set_script(Interagivel)
	inter.set("id", "jaula_%d" % i)
	inter.set("prompt_text", "Abrir a jaula")
	inter.set("area_size", Vector3(2.2, 2.2, 1.6))
	inter.position = Vector3(0, 1.1, meio + 0.9)
	raiz.add_child(inter)

	_jaulas.append({"raiz": raiz, "porta": porta, "corpo": corpo, "cadeado": cad, "aberta": false,
		"cad_pos": cad.position, "ultima_batida": -10000})

func _fazer_cadeado() -> Node3D:
	var cad := Node3D.new()
	cad.name = "Cadeado"
	# alça (meio toro em pé, passando pela argola do ferrolho)
	var alca := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.026
	tm.outer_radius = 0.038
	tm.rings = 12
	tm.ring_segments = 6
	alca.mesh = tm
	alca.material_override = _aco
	alca.rotation.x = PI / 2.0
	alca.position = Vector3(0, -0.02, 0)
	cad.add_child(alca)
	# corpo
	var corpo := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.1, 0.085, 0.038)
	corpo.mesh = bm
	corpo.material_override = _cad_mat
	corpo.position = Vector3(0, -0.075, 0)
	cad.add_child(corpo)
	var fundo := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.05
	cm.height = 0.038
	cm.radial_segments = 10
	fundo.mesh = cm
	fundo.material_override = _cad_mat
	fundo.rotation.x = PI / 2.0
	fundo.position = Vector3(0, -0.115, 0)
	cad.add_child(fundo)
	# buraco da chave
	var furo := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.012, 0.03, 0.004)
	furo.mesh = fm
	furo.material_override = _preto
	furo.position = Vector3(0, -0.1, 0.02)
	cad.add_child(furo)
	# corrente (elos alternados) enrolada da porta até a grade do lado
	for k in range(4):
		var elo := MeshInstance3D.new()
		var em := TorusMesh.new()
		em.inner_radius = 0.012
		em.outer_radius = 0.02
		em.rings = 8
		em.ring_segments = 4
		elo.mesh = em
		elo.material_override = _ferro
		elo.position = Vector3(0.03 + k * 0.028, 0.01 - k * 0.004, -0.03 - k * 0.012)
		elo.rotation = Vector3(PI / 2.0 if k % 2 == 0 else 0.0, 0.4, 0.0)
		elo.scale = Vector3(1.0, 1.0, 1.4)
		cad.add_child(elo)
	return cad

func _parede(raiz: Node3D, st: SurfaceTool, pos: Vector3, giro: float, sorte: RandomNumberGenerator) -> void:
	var p := Node3D.new()
	p.position = pos
	p.rotation.y = giro
	raiz.add_child(p)
	var corpo := StaticBody3D.new()
	corpo.collision_layer = 1
	corpo.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(LARG, ALT, 0.1)
	cs.shape = sh
	cs.position = Vector3(0, ALT / 2.0, 0)
	corpo.add_child(cs)
	p.add_child(corpo)
	var base := Transform3D(Basis(Vector3.UP, giro), pos)
	for k in range(6):
		var torto := Basis(Vector3.FORWARD, sorte.randf_range(-0.015, 0.015))
		_caixa(st, base * Transform3D(torto, Vector3(-LARG / 2.0 + 0.1 + k * (LARG - 0.2) / 5.0, ALT / 2.0, 0)), Vector3(0.045, ALT, 0.045))
	for y in [0.15, ALT / 2.0, ALT - 0.1]:
		_caixa(st, base * Transform3D(Basis(), Vector3(0, y, 0)), Vector3(LARG, 0.07, 0.06))

# Junta uma caixa (com UV/normal do BoxMesh) no SurfaceTool
static var _caixa_base: ArrayMesh = null
func _caixa(st: SurfaceTool, tr: Transform3D, tam: Vector3) -> void:
	if _caixa_base == null:
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE
		_caixa_base = ArrayMesh.new()
		_caixa_base.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bm.get_mesh_arrays())
	st.append_from(_caixa_base, 0, tr * Transform3D(Basis.from_scale(tam), Vector3.ZERO))

func _malha(pai: Node3D, st: SurfaceTool, mat: Material, nome: String) -> void:
	var m := MeshInstance3D.new()
	m.name = nome
	m.mesh = st.commit()
	m.material_override = mat
	pai.add_child(m)

# ---------------- API (usada pelo historia.gd e pelo ghost.gd) ----------------

func quantidade() -> int:
	return _jaulas.size()

func centro(i: int) -> Vector3:
	return (_jaulas[i]["raiz"] as Node3D).global_position

# Ponto no chão, em frente à porta (o padre leva o jogador até aqui)
func ponto_frente(i: int) -> Vector3:
	var r := _jaulas[i]["raiz"] as Node3D
	return r.global_position + r.global_transform.basis.z * 1.9

func ponto_dentro(i: int) -> Vector3:
	return centro(i) + Vector3(0, 0.5, 0)

# ---------------- visual ----------------

func _process(_d: float) -> void:
	if _h == null:
		_h = get_tree().root.find_child("Historia", true, false)
		if _h:
			_h.mudou.connect(_on_mudou)
			for i in range(_jaulas.size()):
				for chave in ["porta", "cadeado"]:
					var id := "jaula_%d_%s" % [i, chave]
					if _h.estado.has(id):
						_on_mudou(id, _h.estado[id])
			_sincronizado = true

func _on_mudou(id: String, valor) -> void:
	if not id.begins_with("jaula_"):
		return
	var partes := id.split("_")
	if partes.size() < 3 or not partes[1].is_valid_int():
		return
	var i: int = partes[1].to_int()
	if i < 0 or i >= _jaulas.size():
		return
	if partes[2] == "porta":
		_mover_porta(i, valor == true)
	elif partes[2] == "cadeado":
		_cadeado(i, valor == true)
	elif partes[2] == "batida":
		_batida(i)

# Pé de cabra batendo: tinido de metal e o cadeado chacoalha
func _batida(i: int) -> void:
	var j: Dictionary = _jaulas[i]
	j["ultima_batida"] = Time.get_ticks_msec()
	var lista: Array = SONS["bate"]
	_som(lista[randi() % lista.size()], 9.0, i, randf_range(0.92, 1.08))
	var cad := j["cadeado"] as Node3D
	if cad.visible:
		var tw := create_tween()
		tw.tween_property(cad, "rotation", Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.6, 0.6)), 0.05)
		tw.tween_property(cad, "rotation", Vector3.ZERO, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

# Cadeado: some (quebrado pelo pé de cabra ou aberto com a chave) ou volta
func _cadeado(i: int, tem: bool) -> void:
	var j: Dictionary = _jaulas[i]
	var cad := j["cadeado"] as Node3D
	if j.has("caido") and is_instance_valid(j["caido"]) and tem:
		(j["caido"] as Node).queue_free()
		j.erase("caido")
	if tem:
		cad.position = j["cad_pos"]
		cad.rotation = Vector3.ZERO
		cad.visible = true
		return
	if not cad.visible:
		return
	cad.visible = false
	if not _sincronizado:
		return
	# quebrou (teve batida agora há pouco) ou destrancou com a chave / foi solto
	var quebrou: bool = Time.get_ticks_msec() - int(j["ultima_batida"]) < 2500
	_som(SONS["quebra"] if quebrou else SONS["destranca"], 8.0 if quebrou else 4.0, i)
	# uma cópia cai no chão e fica lá
	var raiz := j["raiz"] as Node3D
	var copia := cad.duplicate() as Node3D
	copia.visible = true
	raiz.add_child(copia)
	copia.global_transform = cad.global_transform
	j["caido"] = copia
	var chao := Vector3(copia.position.x + randf_range(-0.1, 0.15), 0.06, copia.position.z + randf_range(0.05, 0.25))
	var tw := create_tween().set_parallel()
	tw.tween_property(copia, "position:x", chao.x, 0.45)
	tw.tween_property(copia, "position:z", chao.z, 0.45)
	tw.tween_property(copia, "position:y", chao.y, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(copia, "rotation", Vector3(PI / 2.0, randf_range(-1.0, 1.0), randf_range(-0.4, 0.4)), 0.45)

func _mover_porta(i: int, abrir: bool) -> void:
	var j: Dictionary = _jaulas[i]
	if abrir == j["aberta"]:
		return
	j["aberta"] = abrir
	var porta := j["porta"] as Node3D
	var corpo := j["corpo"] as StaticBody3D
	if j.has("tween") and j["tween"] != null and (j["tween"] as Tween).is_valid():
		(j["tween"] as Tween).kill()
	var tw := create_tween()
	j["tween"] = tw
	if abrir:
		corpo.collision_layer = 0
		if _sincronizado:
			_som(SONS["abre"], 6.0, i)
		tw.tween_interval(0.2)
		tw.tween_property(porta, "rotation:y", -PI / 2.0 - 0.1, 1.2).set_trans(Tween.TRANS_SINE)
	else:
		tw.tween_property(porta, "rotation:y", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			corpo.collision_layer = 1
			if _sincronizado:
				_som(SONS["fecha"], 8.0, i))

func _som(s: AudioStream, vol: float, i: int, tom: float = 1.0) -> void:
	if s == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.unit_size = 12.0
	p.volume_db = vol
	p.pitch_scale = tom
	add_child(p)
	p.global_position = centro(i) + Vector3(0, 1.2, 0)
	p.finished.connect(p.queue_free)
	p.play()

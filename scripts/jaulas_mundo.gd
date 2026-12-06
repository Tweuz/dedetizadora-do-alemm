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

const SoundBank := preload("res://scripts/sound_bank.gd")
const Interagivel := preload("res://scripts/interagivel.gd")

const LARG := 1.6
const ALT := 2.2

# pos = centro no chão; frente = direção da porta (de onde se interage)
const LUGARES: Array[Dictionary] = [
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

var _mapa: Node = null
var _h: Node = null
var _jaulas: Array[Dictionary] = []
var _ferro: StandardMaterial3D = null

func _ready() -> void:
	name = "JaulasMundo"
	_mapa = get_parent()
	var predios: Node = _mapa.get("_buildings")
	if predios == null:
		predios = self
	_ferro = StandardMaterial3D.new()
	_ferro.albedo_color = Color(0.1, 0.1, 0.12)
	_ferro.roughness = 0.5
	if preload("res://scripts/texturas.gd").aplicar(_ferro, "ferro", 1.0):
		_ferro.albedo_color = _ferro.albedo_color * 2.2
	for i in range(LUGARES.size()):
		_construir(i, predios)

func _construir(i: int, pai: Node) -> void:
	var lugar: Dictionary = LUGARES[i]
	var frente: Vector3 = lugar["frente"]
	var raiz := Node3D.new()
	raiz.name = "Jaula_%d" % i
	raiz.position = lugar["pos"]
	raiz.rotation.y = atan2(frente.x, frente.z)
	raiz.add_to_group("jaulas")
	raiz.set_meta("indice", i)
	pai.add_child(raiz)

	var meio := LARG / 2.0
	# Paredes de barras: fundo e laterais (colisão fina)
	_parede(raiz, Vector3(0, 0, -meio), 0.0)
	_parede(raiz, Vector3(-meio, 0, 0), PI / 2.0)
	_parede(raiz, Vector3(meio, 0, 0), PI / 2.0)
	# Teto (grade sem colisão) e piso de tábuas
	for k in range(5):
		_barra(raiz, Vector3(0, ALT, -meio + 0.2 + k * (LARG - 0.4) / 4.0), Vector3(LARG, 0.06, 0.06))
	_barra(raiz, Vector3(0, ALT, 0), Vector3(0.06, 0.06, LARG), _ferro)
	var chao := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(LARG, 0.05, LARG)
	chao.mesh = cm
	var palha := StandardMaterial3D.new()
	palha.albedo_color = Color(0.22, 0.17, 0.08)
	chao.material_override = palha
	chao.position = Vector3(0, 0.03, 0)
	raiz.add_child(chao)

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
	for k in range(6):
		_barra(porta, Vector3(0.1 + k * (LARG - 0.2) / 5.0, ALT / 2.0, 0), Vector3(0.05, ALT, 0.05))
	for y in [0.15, ALT / 2.0, ALT - 0.1]:
		_barra(porta, Vector3(meio, y, 0), Vector3(LARG, 0.07, 0.07))
	# Cadeado
	var cad := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.2, 0.14)
	cad.mesh = bm
	var ouro := StandardMaterial3D.new()
	ouro.albedo_color = Color(0.6, 0.45, 0.1)
	ouro.metallic = 0.6
	cad.material_override = ouro
	cad.position = Vector3(LARG - 0.15, ALT / 2.0 - 0.1, 0.1)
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

	_jaulas.append({"raiz": raiz, "porta": porta, "corpo": corpo, "cadeado": cad, "aberta": false})

func _parede(raiz: Node3D, pos: Vector3, giro: float) -> void:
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
	for k in range(6):
		_barra(p, Vector3(-LARG / 2.0 + 0.1 + k * (LARG - 0.2) / 5.0, ALT / 2.0, 0), Vector3(0.05, ALT, 0.05))
	for y in [0.15, ALT / 2.0, ALT - 0.1]:
		_barra(p, Vector3(0, y, 0), Vector3(LARG, 0.07, 0.07))

func _barra(pai: Node3D, pos: Vector3, tam: Vector3, mat: Material = null) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	m.mesh = bm
	m.material_override = mat if mat else _ferro
	m.position = pos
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
		(_jaulas[i]["cadeado"] as Node3D).visible = valor == true
	elif partes[2] == "batida":
		_som("pancada", 12.0, i)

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
		_som("rangido", 4.0, i)
		tw.tween_property(porta, "rotation:y", -PI / 2.0 - 0.1, 0.9).set_trans(Tween.TRANS_SINE)
	else:
		tw.tween_property(porta, "rotation:y", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			corpo.collision_layer = 1
			_som("pancada", 12.0, i))

func _som(nome: String, vol: float, i: int) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = SoundBank.get_sound(nome)
	p.unit_size = 12.0
	p.volume_db = vol
	add_child(p)
	p.global_position = centro(i) + Vector3(0, 1.2, 0)
	p.finished.connect(p.queue_free)
	p.play()

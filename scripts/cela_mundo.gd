extends Node3D

# ==============================================================================
# A CELA (onde o padre prende quem ele pega pela segunda vez)
# ==============================================================================
# Sala de pedra com grade de ferro. A grade só abre com a CHAVE DA CELA ou com
# um PÉ DE CABRA (que faz muito barulho). As regras ficam no historia.gd;
# aqui só tem o visual e a animação da grade (escuta o sinal "mudou").

const SoundBank := preload("res://scripts/sound_bank.gd")
const Interagivel := preload("res://scripts/interagivel.gd")

# Interior: x de 34,25 a 37,75 e z de -27,75 a -24,25. A grade fica na parede oeste (x = 34).
const CENTRO := Vector3(36.0, 0.0, -26.0)
const PRESO := Vector3(36.9, 0.5, -26.0)
const ALTURA := 3.0
const GRADE_DOBRADICA := Vector3(34.0, 0.0, -26.8)
const GRADE_LARGURA := 1.6

var _mapa: Node = null
var _h: Node = null
var _grade: Node3D = null
var _grade_corpo: StaticBody3D = null
var _aberta: bool = false

func _ready() -> void:
	name = "CelaMundo"
	_mapa = get_parent()
	var predios: Node = _mapa.get("_buildings")
	var pedra: Material = _mapa._mat("pedra", 2.0, Color(0.7, 0.7, 0.75))
	var ferro := StandardMaterial3D.new()
	ferro.albedo_color = Color(0.1, 0.1, 0.12)
	ferro.roughness = 0.5
	if preload("res://scripts/texturas.gd").aplicar(ferro, "ferro", 1.0):
		ferro.albedo_color = ferro.albedo_color * 2.2

	# Paredes (a oeste, dois pedaços com o vão da grade de z -26,8 a -25,2)
	_mapa._caixa(predios, Vector3(36.0, ALTURA / 2.0, -28.0), Vector3(4.5, ALTURA, 0.5), pedra)
	_mapa._caixa(predios, Vector3(36.0, ALTURA / 2.0, -24.0), Vector3(4.5, ALTURA, 0.5), pedra)
	_mapa._caixa(predios, Vector3(38.0, ALTURA / 2.0, -26.0), Vector3(0.5, ALTURA, 3.5), pedra)
	_mapa._caixa(predios, Vector3(34.0, ALTURA / 2.0, -27.3), Vector3(0.5, ALTURA, 1.0), pedra)
	_mapa._caixa(predios, Vector3(34.0, ALTURA / 2.0, -24.7), Vector3(0.5, ALTURA, 1.0), pedra)
	# Piso de palha escura e teto (teto fora da navegação, sem colisão)
	_mapa._caixa(self, Vector3(36.0, 0.02, -26.0), Vector3(3.6, 0.04, 3.6), _mapa._mat_cor(Color(0.22, 0.17, 0.08)), false)
	_mapa._caixa(self, Vector3(36.0, ALTURA + 0.15, -26.0), Vector3(4.9, 0.3, 4.9), pedra, false)

	# Grade de ferro com dobradiça (gira ao abrir)
	_grade = Node3D.new()
	_grade.name = "GradeCela"
	_grade.position = GRADE_DOBRADICA
	add_child(_grade)
	_grade_corpo = StaticBody3D.new()
	_grade_corpo.collision_layer = 1
	_grade_corpo.collision_mask = 0
	_grade.add_child(_grade_corpo)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.12, 2.6, GRADE_LARGURA)
	cs.shape = sh
	cs.position = Vector3(0, 1.3, GRADE_LARGURA / 2.0)
	_grade_corpo.add_child(cs)
	for i in range(7):
		_barra(_grade, ferro, Vector3(0, 1.3, 0.05 + i * (GRADE_LARGURA - 0.1) / 6.0), Vector3(0.06, 2.6, 0.06))
	for y in [0.15, 1.3, 2.5]:
		_barra(_grade, ferro, Vector3(0, y, GRADE_LARGURA / 2.0), Vector3(0.08, 0.08, GRADE_LARGURA))
	# Cadeado
	var cad := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.2, 0.14)
	cad.mesh = bm
	var ouro := StandardMaterial3D.new()
	ouro.albedo_color = Color(0.6, 0.45, 0.1)
	ouro.metallic = 0.6
	cad.material_override = ouro
	cad.position = Vector3(-0.1, 1.2, GRADE_LARGURA - 0.1)
	_grade.add_child(cad)

	# Luz fraca e avermelhada lá dentro
	var luz := OmniLight3D.new()
	luz.light_color = Color(0.9, 0.3, 0.2)
	luz.light_energy = 0.9
	luz.omni_range = 7.0
	luz.position = Vector3(36.0, 2.3, -26.0)
	add_child(luz)
	# Corrente na parede do fundo
	for i in range(6):
		_barra(self, ferro, Vector3(37.6, 2.6 - i * 0.18, -26.5 + (i % 2) * 0.05), Vector3(0.06, 0.12, 0.06))

	# Quem está do lado de fora usa esta área pra tentar abrir
	var inter := Node3D.new()
	inter.set_script(Interagivel)
	inter.set("id", "cela_porta")
	inter.set("prompt_text", "Abrir a cela (chave ou pé de cabra)")
	inter.set("area_size", Vector3(2.2, 2.4, 2.6))
	inter.position = Vector3(33.0, 1.1, -26.0)
	add_child(inter)

	# Marcador do preso: fica dentro da cela
	var marc := _mapa.get_parent().get_node_or_null("CellSpot") as Node3D
	if marc:
		marc.global_position = PRESO

func _barra(pai: Node3D, mat: Material, pos: Vector3, tam: Vector3) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	pai.add_child(m)

func _process(_d: float) -> void:
	if _h == null:
		_h = get_tree().root.find_child("Historia", true, false)
		if _h:
			_h.mudou.connect(_on_mudou)
			if _h.estado.has("cela_aberta"):
				_on_mudou("cela_aberta", _h.estado["cela_aberta"])

func _on_mudou(id: String, valor) -> void:
	if id == "cela_aberta":
		_mover_grade(valor == true)
	elif id == "cela_batida":
		_som("pancada", 12.0)

func _mover_grade(abrir: bool) -> void:
	if abrir == _aberta:
		return
	_aberta = abrir
	var tw := create_tween()
	if abrir:
		_grade_corpo.collision_layer = 0
		_som("rangido", 4.0)
		tw.tween_property(_grade, "rotation:y", -PI / 2.0 - 0.1, 0.9).set_trans(Tween.TRANS_SINE)
	else:
		tw.tween_property(_grade, "rotation:y", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			_grade_corpo.collision_layer = 1
			_som("pancada", 12.0))

func _som(nome: String, vol: float) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = SoundBank.get_sound(nome)
	p.unit_size = 12.0
	p.volume_db = vol
	add_child(p)
	p.global_position = Vector3(34.0, 1.2, -26.0)
	p.finished.connect(p.queue_free)
	p.play()

extends Node3D

# ==============================================================================
# OBSERVADOR (visual, local em cada PC). Quem decide tudo é o servidor (noite.gd).
# ==============================================================================
# CONTRATO COM O CLAUDE CODE: pode trocar o corpo (modelo humanoide pálido) à vontade,
# mas mantenha:
#   - signal sumiu                      (emitido quando terminou de desaparecer)
#   - func desvanecer(duracao: float)  (some DEVAGAR: transparência/escuro até sumir)
#   - func encarar(pos_alvo: Vector3)  (define quem ele encara; a cabeça vira devagar)
# O corpo de teste abaixo é uma cápsula pálida; o giro é do corpo todo. No modelo
# final, gire só a cabeça (LookAtModifier3D) e deixe o corpo virar bem mais devagar.

signal sumiu

const VEL_GIRO := 0.55      # rad/s: gira devagar
const COR := Color(0.78, 0.8, 0.76)

var _alvo_pos: Vector3 = Vector3.ZERO
var _tem_alvo: bool = false
var _fade_t: float = -1.0
var _fade_dur: float = 3.5
var _meshes: Array[MeshInstance3D] = []
var _mat: StandardMaterial3D = null

func _ready() -> void:
	add_to_group("observador")
	if get_child_count() == 0:
		_corpo_de_teste()
	_coletar(self)

func _corpo_de_teste() -> void:
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = COR
	_mat.roughness = 0.9
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var cap := MeshInstance3D.new()
	var m := CapsuleMesh.new()
	m.radius = 0.28
	m.height = 1.8
	cap.mesh = m
	cap.material_override = _mat
	cap.position = Vector3(0, 0.9, 0)
	add_child(cap)
	var cab := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.16
	s.height = 0.32
	cab.mesh = s
	cab.material_override = _mat
	cab.position = Vector3(0, 1.72, 0)
	add_child(cab)

func _coletar(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			_meshes.append(c)
		_coletar(c)

func encarar(pos_alvo: Vector3) -> void:
	_alvo_pos = pos_alvo
	_tem_alvo = true

# Some devagar. Se o modelo usa vários materiais, o CC adapta aqui (precisa ficar transparente).
func desvanecer(duracao: float) -> void:
	_fade_dur = maxf(0.1, duracao)
	_fade_t = 0.0

func _process(delta: float) -> void:
	if _tem_alvo:
		var para: Vector3 = _alvo_pos - global_position
		para.y = 0.0
		if para.length() > 0.1:
			var yaw_alvo: float = atan2(-para.x, -para.z) + PI   # frente do corpo = +Z local
			rotation.y = lerp_angle(rotation.y, yaw_alvo, clampf(VEL_GIRO * delta, 0.0, 1.0))
	if _fade_t >= 0.0:
		_fade_t += delta
		var f: float = clampf(_fade_t / _fade_dur, 0.0, 1.0)
		if _mat:
			_mat.albedo_color = Color(COR.r, COR.g, COR.b, 1.0 - f)
		else:
			for m in _meshes:
				m.transparency = f
		if f >= 1.0:
			_fade_t = -1.0
			visible = false
			sumiu.emit()

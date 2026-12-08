extends SkeletonModifier3D
# ==============================================================================
# AJUSTES POR CIMA DA ANIMAÇÃO DO PADRE QUEIMADO (rodada 10)
# ==============================================================================
# Filho do Skeleton3D do .glb: roda DEPOIS do AnimationPlayer e mexe em poucos ossos.
#   boca      0..1  abre a mandíbula (grito, ataque, transformação)
#   giro_cab  rad   vira a cabeça (parado, escutando: estalos de um lado para o outro)
#   incl_cab  rad   cabeça deitada de lado (andar torto)
#   baixa_cab rad   cabeça para cima (-) / para baixo (+)
#   inclinar  rad   tronco para a frente (corrida inclinada)
#   torto     rad   tronco de lado (andar arrastado e torto)
#   estalo    0..1  estalos de osso (transformação): trancos curtos em pescoço, ombros e tronco
# Os eixos são do modelo (frente +Z, cima +Y): a rotação é convertida para o espaço de cada osso.
# Só visual (cada PC calcula o seu a partir do que o padre está fazendo).

const OSSOS := {
	"spine_c": "spine_c_jnt_047", "spine_e": "spine_e_jnt_050", "neck_a": "neck_a_jnt_091",
	"neck_b": "neck_b_jnt_092", "head": "head_jnt_093", "jaw": "jaw_jnt_094",
	"l_ombro": "l_arm_shoulder_jnt_052", "r_ombro": "r_arm_shoulder_jnt_099",
}
const BOCA_MAX := 0.62            # rad: boca escancarada

var boca := 0.0
var giro_cab := 0.0
var incl_cab := 0.0
var baixa_cab := 0.0
var inclinar := 0.0
var torto := 0.0
var estalo := 0.0

var _i := {}
var _trancos: Array = []          # [osso, eixo, ang, dur, t]
var _prox_tranco := 0.0
var _t_ant := 0

func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for k in OSSOS:
		var i := sk.find_bone(OSSOS[k])
		if i >= 0:
			_i[k] = i

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _i.is_empty():
		return
	var agora := Time.get_ticks_msec()
	var dt := clampf((agora - _t_ant) / 1000.0, 0.0, 0.1) if _t_ant > 0 else 0.016
	_t_ant = agora
	# tronco: metade em cada vértebra (curva mais natural)
	_rot(sk, "spine_c", Vector3.RIGHT, inclinar * 0.5)
	_rot(sk, "spine_e", Vector3.RIGHT, inclinar * 0.5)
	_rot(sk, "spine_c", Vector3.BACK, torto * 0.6)
	_rot(sk, "spine_e", Vector3.BACK, torto * 0.4)
	# cabeça: o pescoço leva um pouco do giro
	_rot(sk, "neck_b", Vector3.UP, giro_cab * 0.35)
	_rot(sk, "head", Vector3.UP, giro_cab * 0.65)
	_rot(sk, "head", Vector3.BACK, incl_cab)
	_rot(sk, "head", Vector3.RIGHT, baixa_cab)
	_rot(sk, "jaw", Vector3.RIGHT, clampf(boca, 0.0, 1.0) * BOCA_MAX)
	# estalos: trancos curtos e secos (sobem rápido, voltam devagar)
	if estalo > 0.01:
		_prox_tranco -= dt
		if _prox_tranco <= 0.0:
			_prox_tranco = randf_range(0.12, 0.45) / maxf(estalo, 0.2)
			var ossos := ["neck_a", "head", "l_ombro", "r_ombro", "spine_e"]
			var eixos := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
			_trancos.append([ossos[randi() % ossos.size()], eixos[randi() % 3], randf_range(-0.55, 0.55) * estalo, randf_range(0.25, 0.5), 0.0])
	var vivos: Array = []
	for tr in _trancos:
		tr[4] += dt
		var u: float = tr[4] / tr[3]
		if u >= 1.0:
			continue
		var f := minf(u / 0.12, 1.0) * (1.0 - smoothstep(0.12, 1.0, u))
		_rot(sk, tr[0], tr[1], tr[2] * f)
		vivos.append(tr)
	_trancos = vivos

func _rot(sk: Skeleton3D, osso: String, eixo: Vector3, ang: float) -> void:
	if absf(ang) < 0.0005 or not _i.has(osso):
		return
	var i: int = _i[osso]
	var g := sk.get_bone_global_pose(i).basis.orthonormalized()
	var q := Quaternion((g.inverse() * Basis(eixo, ang) * g).orthonormalized())
	sk.set_bone_pose_rotation(i, (sk.get_bone_pose_rotation(i) * q).normalized())

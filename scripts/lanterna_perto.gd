extends SpotLight3D
# Lanterna (Claude Code, rodada 8): perto de uma parede a luz cheia estourava num
# círculo branco (cofre, paredes do subsolo, caixa). Um raio curto para a frente
# mede a distância e baixa a energia de perto; de longe fica a energia da cena.
# Só visual (roda em todas as máquinas, um raio por lanterna ligada).

const PERTO := 0.4     # m: energia mínima a partir daqui
const LONGE := 3.2     # m: energia cheia a partir daqui
const FRACAO_MIN := 0.35

var _cheia: float = 2.5
var _atual: float = 1.0

func _ready() -> void:
	_cheia = light_energy

func _physics_process(dt: float) -> void:
	if not visible or not is_inside_tree():
		return
	var de := global_position
	var para := de - global_transform.basis.z * LONGE
	var q := PhysicsRayQueryParameters3D.create(de, para, 1)
	var dono := get_parent()
	while dono and not (dono is CollisionObject3D):
		dono = dono.get_parent()
	if dono:
		q.exclude = [(dono as CollisionObject3D).get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var alvo := 1.0
	if not r.is_empty():
		var d: float = de.distance_to(r["position"])
		alvo = lerpf(FRACAO_MIN, 1.0, clampf((d - PERTO) / (LONGE - PERTO), 0.0, 1.0))
	_atual = lerpf(_atual, alvo, clampf(dt * 10.0, 0.0, 1.0))
	light_energy = _cheia * _atual * float(get_meta("bateria_fator", 1.0))

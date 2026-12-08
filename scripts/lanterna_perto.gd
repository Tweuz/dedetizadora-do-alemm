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

# Pilha no fim (rodada 9): a luz pisca e estala; quando apaga de vez, estalo final.
const SOM_FALHA := preload("res://audio/efeitos/lanterna_falha.ogg")
const FATOR_PISCA := 0.65     # bateria_fator abaixo disso (pilha < ~10%) começa a piscar
var _pisca_t: float = 0.0     # > 0: apagada no pisca
var _som_cd: float = 0.0
var _som: AudioStreamPlayer3D

# Feixe forte (meta "forte", player.set_feixe_forte): luz mais estreita, forte e longa
const FORTE_ENERGIA := 5.0
const FORTE_COR := Color(0.92, 0.96, 1.0)   # mais branca/fria que a normal
const FORTE_ANGULO := 20.0
const FORTE_ALCANCE := 32.0
var _ang0: float = 38.0
var _alc0: float = 22.0
var _forte_k: float = 0.0
var _cor0: Color = Color.WHITE

func _ready() -> void:
	_cheia = light_energy
	_ang0 = spot_angle
	_alc0 = spot_range
	_cor0 = light_color
	_som = AudioStreamPlayer3D.new()
	_som.stream = SOM_FALHA
	_som.volume_db = -6.0
	_som.unit_size = 3.0
	_som.max_distance = 18.0
	add_child(_som)
	visibility_changed.connect(_ao_mudar_visivel)

func _ao_mudar_visivel() -> void:
	# apagou sozinha com a pilha no fim: estalo
	if not visible and float(get_meta("bateria_fator", 1.0)) < 0.35 and is_inside_tree():
		_som.play()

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
	var fator: float = float(get_meta("bateria_fator", 1.0))
	_som_cd -= dt
	if _pisca_t > 0.0:
		_pisca_t -= dt
	elif fator < FATOR_PISCA:
		# quanto mais fraca, mais pisca (até ~1,5 vez por segundo)
		var chance: float = lerpf(0.25, 1.5, clampf((FATOR_PISCA - fator) / (FATOR_PISCA - 0.3), 0.0, 1.0))
		if randf() < chance * dt:
			_pisca_t = randf_range(0.06, 0.2)
			if _som_cd <= 0.0:
				_som.pitch_scale = randf_range(0.9, 1.15)
				_som.play()
				_som_cd = 1.2
	var pisca: float = 0.06 if _pisca_t > 0.0 else 1.0
	_forte_k = move_toward(_forte_k, 1.0 if get_meta("forte", false) else 0.0, dt * 6.0)
	spot_angle = lerpf(_ang0, FORTE_ANGULO, _forte_k)
	spot_range = lerpf(_alc0, FORTE_ALCANCE, _forte_k)
	light_color = _cor0.lerp(FORTE_COR, _forte_k)
	light_energy = _cheia * _atual * fator * pisca * lerpf(1.0, FORTE_ENERGIA, _forte_k)

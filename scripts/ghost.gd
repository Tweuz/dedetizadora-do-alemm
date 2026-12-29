extends CharacterBody3D

const SoundBank = preload("res://scripts/sound_bank.gd")
const PadreMonstro = preload("res://scripts/padre_monstro.gd")

# ==============================================================================
# SCRIPT DO FANTASMA (IA COMPLETA DE 3 FASES E ESTADOS - APENAS NO SERVIDOR)
# ==============================================================================

signal player_caught(jogador: CharacterBody3D)

enum Phase {
	CALM = 0,     # Antes do portão bater: invisível, sem colisão
	PRESENCE = 1, # Vigia: parado e visível perto da luz que pisca (da capela). Não ataca.
	ACTIVE = 2    # Caçada: começa quando alguém o provoca (item de puzzle). Patrulha, persegue, busca
}

enum State {
	PATROL = 0, # Patrulha entre pontos
	CHASE = 1,  # Perseguição direta ao jogador avistado ou ouvido
	SEARCH = 2, # Procura no último local visto
	SUSPICIOUS = 3, # Ouviu um barulho: para, vira pra olhar e decide se persegue
	ESCONDERIJO = 4 # Sabe onde o jogador se escondeu: vai até o armário, debocha, abre e pega
}

# --- PROPRIEDADES EXPORTADAS (CONFIGURAÇÃO E BALANCEAMENTO) ---

# Vigia (fantasma parado perto da luz piscando)
@export_group("Vigia")
@export var seat_fallback_position: Vector3 = Vector3(0, 0.2, -26.0) # Onde senta se não achar a cadeira do padre
@export var wake_duration: float = 3.5        # Segundos entre ser provocado e sair atrás de vocês (levantando, fazendo barulho)
@export var vigil_flicker_enabled: bool = false # Pisca o poste perto dele enquanto espera (desligado: ele fica na capela)
@export var vigil_offset: Vector3 = Vector3(1.8, 0.2, 0.0) # Onde fica em relação ao poste (se não houver marcador ghost_vigil)
@export var vigil_flicker_interval: float = 3.5  # De quanto em quanto tempo a luz dele pisca
@export var vigil_look_distance: float = 14.0    # Ele vira a cabeça devagar pra quem chega perto
@export var vigil_look_speed: float = 1.5

# Provocação (o que o faz virar caçador)
@export_group("Provocação")
@export var provoke_item_ids: Array[String] = []
@export var provoke_on_pentagram_pieces: bool = true # Qualquer item_pentagrama* também provoca
@export var auto_provoke_after: float = 0.0      # Segundos após o portão (0 = desligado, só por ação)
@export var rage_duration: float = 25.0          # Tempo furioso logo após ser provocado
@export var rage_speed_multiplier: float = 1.6   # Velocidade extra enquanto furioso

# Caçada (movimentação)
@export_group("Caçada")
@export var hunt_wait_min: float = 0.5           # Pausa curta nos pontos
@export var hunt_wait_max: float = 1.5
@export var hunt_player_bias: float = 0.4        # Chance de ir pra perto de um jogador vivo
@export var hunt_roam_chance: float = 0.4        # Chance de ir pra um ponto qualquer do mapa (onde o jogador pode andar)
@export var hunt_near_player_radius: float = 22.0 # "Perto" do jogador = até esse raio (ele procura, não sabe o ponto exato)
@export var min_roam_distance: float = 18.0      # Destino precisa ser pelo menos tão longe quanto isso
@export var leg_speed_min: float = 0.85          # Cada trecho tem velocidade um pouco diferente
@export var leg_speed_max: float = 1.25
@export var listen_pause_chance: float = 0.08    # Chance por segundo de parar pra escutar enquanto anda (rodada 10: 5% -> 8%, para e vira a cabeça)
@export var listen_pause_min: float = 1.5
@export var listen_pause_max: float = 3.0

# Spawn do Fantasma
@export_group("Spawn da Presença")
@export var min_spawn_dist_from_players: float = 25.0 # Distância mínima de qualquer jogador ao surgir
@export var min_spawn_dist_from_gate: float = 12.0    # Distância mínima do portão sul ao surgir

# Velocidades de Locomoção
@export_group("Velocidades")
@export var patrol_speed: float = 2.6  # Velocidade lenta de patrulha (~2.0 m/s)
@export var chase_speed: float = 4.2   # Velocidade de perseguição (~3.2 m/s)
@export var search_speed: float = 2.9  # Velocidade ao ir pro último local visto (~2.0 m/s)
@export var rotation_speed: float = 4.0 # Velocidade angular de rotação suave

# Detecção e Percepção
@export_group("Percepção")
@export var fov_angle_deg: float = 130.0        # Cone de visão total (graus)
@export var max_view_distance: float = 30.0    # Alcance máximo de visão (metros)
@export var eye_height_offset: float = 1.95    # Altura dos olhos para checagem de Raycast
@export var target_chest_height: float = 1.2   # Altura do peito do jogador (1º raycast)
@export var target_head_height: float = 1.6    # Altura da cabeça do jogador (2º raycast)
@export var suspicion_time: float = 2.5        # Tempo parado olhando na direção do barulho
@export var suspicion_turn_speed: float = 7.0  # Velocidade de giro até o barulho
@export var wait_scan_angle_deg: float = 60.0  # Quanto ele gira pra cada lado nos pontos de espera
@export var wait_scan_speed: float = 1.2       # Velocidade do giro nos pontos de espera
@export var catch_distance: float = 1.2        # Distância para capturar o jogador

# Busca e Cooldown
@export_group("Busca e Cooldown")
@export var lose_sight_time: float = 3.0    # Tempo sem ver antes de mudar de perseguição para busca
@export var search_spin_duration: float = 6.0 # Duração girando e procurando no último ponto visto
@export var chase_cooldown_time: float = 4.0 # Pausa pós-busca sem perseguir ninguém (apenas patrulha)
@export var caught_cooldown_time: float = 12.0 # Pausa após capturar alguém sem perseguir ninguém (~30 s)

# Apagão dos Postes
@export_group("Apagão de Luzes")
@export var light_blackout_radius: float = 8.0 # Raio ao redor para apagar postes (~8m)
@export var light_flicker_time: float = 1.0     # Duração do piscar irregular antes de apagar (~1s)
@export var light_off_time: float = 8.0         # Tempo que a luz permanece apagada (~8s)
@export var patrol_blackout_check_delay: float = 4.0 # Intervalo entre checagens de postes na patrulha

# Detecção de Travamento
@export_group("Detecção de Travamento")
@export var stuck_time_threshold: float = 3.0 # Segundos sem se mover para considerar travado
@export var stuck_dist_threshold: float = 0.3 # Deslocamento mínimo esperado em metros

# --- VARIÁVEIS SINCRONIZADAS ---
@export var current_phase: int = Phase.CALM:
	set(val):
		current_phase = val
		_apply_appearance_visibility()

@export var current_state: int = State.PATROL
@export var _phase_0_timer: float = 0.0
@export var _phase_1_timer: float = 0.0
@export var _chase_cooldown_timer: float = 0.0

# --- NÓS FILHOS ---
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var mesh_instance: MeshInstance3D = $MeshInstance3D
@onready var eyes_node: Node3D = $Eyes
@onready var aura_light: OmniLight3D = $GhostAuraLight
@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var synchronizer: MultiplayerSynchronizer = $MultiplayerSynchronizer

# --- ESTADO INTERNO DA IA (SERVIDOR) ---
var _gate_clock_started: bool = false
var _item_signal_connected: bool = false
var _vigil_lamp: Node3D = null
var _vigil_flicker_timer: float = 0.0
var _vigil_elapsed: float = 0.0
var _wake_timer: float = 0.0       # Servidor: fantasma levantando antes de caçar
var _seat_blend: float = 1.0       # Visual (todos): 1 = sentado, 0 = em pé
var _rage_timer: float = 0.0
var _recent_markers: Array = []

# Visual procedural (provisório, até ter modelo de verdade)
var _visual: Node3D = null
var _head: Node3D = null
var _arm_l: Node3D = null
var _arm_r: Node3D = null
var _inalcancavel_t: float = 0.0
var _ignora_ate: Dictionary = {}
var _script_lock: bool = false      # Servidor: fantasma preso numa cena (ex.: trancando alguém na cela)
var _stand_parts: Array[Node3D] = []   # Peças da forma "em pé" (esconde quando senta ou vira bicho)
var _sit_root: Node3D = null           # Corpo sentado (cabeça baixa, mãos nos joelhos)
var _creature_root: Node3D = null      # Forma de bicho rastejando (depois de acordar)
var _creature_limbs: Array = []        # [{pivo, cotovelo, fase}]
var _creature_head: Node3D = null
var _creature_jaw: Node3D = null
var _creature_blend: float = 0.0
var _grin_t: float = 0.0
var _boca_t: float = 0.0        # visual: boca aberta enquanto grita (padre_monstro._ajustar_magro)
var _head_meshes: Array[Node3D] = []
var _humano: Node3D = null              # padre humano (modelo 3D, rodada 10): sentado e levantando; null = corpo antigo
var _wake_timer_visual: float = 0.0   # todos: conta o tempo da cena de acordar (pra só virar bicho depois)
var _prev_pos: Vector3 = Vector3.ZERO
var _anim_speed: float = 0.0
var _anim_t: float = 0.0
var _leg_speed_factor: float = 1.0
var _wait_picks_next: bool = true
var _listen_check_timer: float = 0.0

var _current_target_player: CharacterBody3D = null
var _last_seen_player_pos: Vector3 = Vector3.ZERO
var _lose_sight_timer: float = 0.0
var _search_spin_timer: float = 0.0
var _blackout_check_timer: float = 0.0

# Variáveis para verificação de travamento
var _stuck_timer: float = 0.0
var _travadas_seguidas: int = 0
var _ultimo_travou: Vector3 = Vector3(1e6, 1e6, 1e6)
var _last_stuck_check_pos: Vector3 = Vector3.ZERO

var _patrol_points: Array[Node] = []
var _current_patrol_marker: Marker3D = null
var _is_waiting_at_point: bool = false
var _lock_t: float = 0.0   # há quanto tempo o _script_lock está ligado (watchdog)
var _wait_timer: float = 0.0
var _scan_time: float = 0.0
var _scan_base_yaw: float = 0.0

# Audição / desconfiança
var _suspicion_timer: float = 0.0
var _hear_mult: float = 1.0
var casa_ouvido: float = 1.0       # Vigília: a casa é pequena, o padre ouve menos (noite.gd)
var _pressao_base: Dictionary = {}

# Casual (0) / Médio (1, valores originais) / Pesadelo (2). Vem do Historia.
func _aplicar_dificuldade() -> void:
	var h: Node = get_tree().root.find_child("Historia", true, false)
	var d: int = 1
	if h and h.has_method("dificuldade"):
		d = h.dificuldade()
	print("[FANTASMA] Dificuldade: ", ["Casual", "Médio", "Pesadelo"][d])
	_stun_dur = [5.0, 4.0, 2.5][clampi(d, 0, 2)]
	if d == 0:
		patrol_speed *= 0.8
		chase_speed *= 0.82
		search_speed *= 0.8
		max_view_distance = 18.0
		fov_angle_deg = 100.0
		suspicion_time = 3.5
		_hear_mult = 0.55
		wake_duration = 5.0
		rage_speed_multiplier = 1.25
		rage_duration = 12.0
		hunt_player_bias = 0.15
		lose_sight_time = 2.0
		chase_cooldown_time = 7.0
	elif d == 2:
		patrol_speed *= 1.3
		chase_speed *= 1.22
		search_speed *= 1.3
		max_view_distance = 45.0
		fov_angle_deg = 170.0
		suspicion_time = 1.2
		suspicion_turn_speed = 11.0
		_hear_mult = 1.8
		wake_duration = 2.0
		rage_speed_multiplier = 1.8
		rage_duration = 45.0
		hunt_player_bias = 0.7
		lose_sight_time = 5.0
		chase_cooldown_time = 1.5
		search_spin_duration = 4.0

var _last_noise_pos: Vector3 = Vector3.ZERO
var _last_noise_msec: int = -1

# Texto de depuração (F3) - preenchido só no servidor
var debug_text: String = ""
var _debug_text_timer: float = 0.0
var _blackout_active_posts: Dictionary = {} # Para evitar acionar o mesmo poste repetidamente

func _enter_tree() -> void:
	# O Host (servidor - ID 1) é sempre a autoridade máxima do fantasma
	set_multiplayer_authority(1)
	if has_node("MultiplayerSynchronizer"):
		$MultiplayerSynchronizer.set_multiplayer_authority(1)

func _ready() -> void:
	# Grupo global para identificação pelo detector e mecânicas
	add_to_group("ghost")

	# Inicialmente na Fase 0 (Calma)
	_apply_appearance_visibility()

	# O visual (padre/bicho) é construído em TODOS: antes só o host via o padre novo
	_build_visual()

	# Apenas o servidor executa lógica, detecção, fases e física da IA
	if not multiplayer.is_server():
		set_physics_process(false)
		return

	# Conecta com o portão do cemitério para iniciar o relógio quando a pancada ocorrer
	_connect_to_gate()

	# Conecta com os eventos de item (para saber quando alguém o provoca)
	_connect_to_item_events()

	_aplicar_dificuldade()

# ------------------------------------------------------------------------------
# VISUAL PROCEDURAL: figura alta e magra de manto, cabeça pálida alongada e braços
# compridos. Só aparência (a colisão continua a mesma). Anima flutuando/balançando.
# ------------------------------------------------------------------------------
func _build_visual() -> void:
	if mesh_instance:
		mesh_instance.visible = false # esconde a cápsula antiga

	_visual = Node3D.new()
	_visual.name = "VisualFantasma"
	add_child(_visual)

	var manto := StandardMaterial3D.new()
	manto.albedo_color = Color(0.05, 0.05, 0.065)
	manto.roughness = 0.95
	manto.rim_enabled = true
	manto.rim = 0.7
	manto.rim_tint = 0.4

	var pele := StandardMaterial3D.new()
	pele.albedo_color = Color(0.5, 0.52, 0.5)
	pele.roughness = 0.85
	pele.emission_enabled = true
	pele.emission = Color(0.2, 0.22, 0.2)
	pele.emission_energy_multiplier = 0.1

	# Manto (cone comprido que quase toca o chão)
	var manto_mesh := CylinderMesh.new()
	manto_mesh.top_radius = 0.13
	manto_mesh.bottom_radius = 0.52
	manto_mesh.height = 1.75
	manto_mesh.radial_segments = 14
	var manto_node := MeshInstance3D.new()
	manto_node.mesh = manto_mesh
	manto_node.material_override = manto
	manto_node.position = Vector3(0, 0.95, 0)
	_visual.add_child(manto_node)
	_stand_parts.append(manto_node)

	# Ombros
	var ombro_mesh := SphereMesh.new()
	ombro_mesh.radius = 0.22
	ombro_mesh.height = 0.3
	var ombros := MeshInstance3D.new()
	ombros.mesh = ombro_mesh
	ombros.material_override = manto
	ombros.position = Vector3(0, 1.75, 0)
	ombros.scale = Vector3(1.25, 0.75, 0.85)
	_visual.add_child(ombros)
	_stand_parts.append(ombros)

	# Cabeça alongada, levemente inclinada
	_head = Node3D.new()
	_head.position = Vector3(0, 1.95, 0)
	_visual.add_child(_head)
	var cabeca_mesh := SphereMesh.new()
	cabeca_mesh.radius = 0.2
	cabeca_mesh.height = 0.4
	var cabeca := MeshInstance3D.new()
	cabeca.mesh = cabeca_mesh
	cabeca.material_override = pele
	cabeca.scale = Vector3(0.78, 1.15, 0.8)
	cabeca.position = Vector3(0, 0, -0.05) # rosto fundo dentro do capuz
	_head.add_child(cabeca)
	_head_meshes.append(cabeca)

	# Capuz escuro em volta do rosto
	var capuz_mesh := SphereMesh.new()
	capuz_mesh.radius = 0.24
	capuz_mesh.height = 0.48
	var capuz := MeshInstance3D.new()
	capuz.mesh = capuz_mesh
	capuz.material_override = manto
	capuz.scale = Vector3(0.95, 1.4, 1.05)
	capuz.position = Vector3(0, 0.03, 0.06)
	_head.add_child(capuz)
	_head_meshes.append(capuz)

	# Braços compridos (pivô no ombro, balançam ao andar)
	_arm_l = _make_arm(manto, pele, -0.34)
	_arm_r = _make_arm(manto, pele, 0.34)
	_stand_parts.append(_arm_l)
	_stand_parts.append(_arm_r)
	PadreMonstro.vestir_em_pe(self, manto, pele)
	_build_seated(manto, pele)
	_humano = PadreMonstro.construir_humano(self)
	_build_creature(manto, pele)

	# Olhos vermelhos agora ficam na "cara" da cabeça (e inclinam junto)
	if eyes_node:
		for c in eyes_node.get_children():
			if c is Node3D:
				c.position.z = -0.15
		eyes_node.reparent(_head, false)
		eyes_node.position = Vector3.ZERO

	_prev_pos = global_position


func _cilindro(pai: Node3D, mat: Material, topo: float, base: float, altura: float, pos: Vector3, rot_x: float = 0.0, rot_z: float = 0.0) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = topo
	m.bottom_radius = base
	m.height = altura
	m.radial_segments = 8
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.position = pos
	n.rotation.x = rot_x
	n.rotation.z = rot_z
	pai.add_child(n)
	return n

func _caixinha(pai: Node3D, mat: Material, tam: Vector3, pos: Vector3, rot_x: float = 0.0) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = tam
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.position = pos
	n.rotation.x = rot_x
	pai.add_child(n)
	return n

# Corpo sentado na cadeira: costas curvadas, mãos nos joelhos, cabeça pendendo.
# (a origem do fantasma fica 0,2 m acima do chão; o assento está em y = +0,34)
func _build_seated(manto: Material, pele: Material) -> void:
	_sit_root = Node3D.new()
	_sit_root.name = "CorpoSentado"
	_sit_root.visible = false
	_visual.add_child(_sit_root)
	_cilindro(_sit_root, manto, 0.15, 0.27, 0.85, Vector3(0, 0.78, 0.08), -0.3)       # tronco curvado pra frente
	_cilindro(_sit_root, manto, 0.17, 0.2, 0.3, Vector3(0, 1.22, -0.12), -0.5)        # ombros caídos
	_caixinha(_sit_root, manto, Vector3(0.46, 0.17, 0.62), Vector3(0, 0.43, -0.22))   # coxas
	for sx in [-1.0, 1.0]:
		_caixinha(_sit_root, manto, Vector3(0.17, 0.62, 0.17), Vector3(sx * 0.14, 0.02, -0.5))  # canelas
		_caixinha(_sit_root, pele, Vector3(0.14, 0.07, 0.3), Vector3(sx * 0.14, -0.22, -0.58))  # pés
		# braço: do ombro até o joelho
		_cilindro(_sit_root, manto, 0.055, 0.045, 0.66, Vector3(sx * 0.3, 0.82, -0.28), 0.55)
		var mao := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		mao.mesh = sm
		mao.material_override = pele
		mao.position = Vector3(sx * 0.22, 0.58, -0.5)
		mao.scale = Vector3(0.9, 0.7, 1.4)
		_sit_root.add_child(mao)

# Forma de bicho: montada em scripts/padre_monstro.gd (3 conceitos, troca por PadreMonstro.FORMA)
func _build_creature(manto: Material, pele: Material) -> void:
	PadreMonstro.construir(self, manto, pele)

func _make_arm(manto: Material, pele: Material, x: float) -> Node3D:
	var pivo := Node3D.new()
	pivo.position = Vector3(x, 1.7, 0)
	_visual.add_child(pivo)

	var braco_mesh := CylinderMesh.new()
	braco_mesh.top_radius = 0.045
	braco_mesh.bottom_radius = 0.03
	braco_mesh.height = 1.25
	var braco := MeshInstance3D.new()
	braco.mesh = braco_mesh
	braco.material_override = manto
	braco.position = Vector3(0, -0.62, 0)
	pivo.add_child(braco)

	var mao_mesh := SphereMesh.new()
	mao_mesh.radius = 0.06
	mao_mesh.height = 0.12
	var mao := MeshInstance3D.new()
	mao.mesh = mao_mesh
	mao.material_override = pele
	mao.position = Vector3(0, -1.28, 0)
	mao.scale = Vector3(0.8, 1.6, 0.8)
	pivo.add_child(mao)

	pivo.rotation.z = -0.12 * signf(x)
	return pivo

# Roda em todos os jogadores (a posição do fantasma chega replicada pela rede)
func _process(delta: float) -> void:
	if not _visual or delta <= 0.0:
		return
	# tremor do atordoamento (Claude Code, rodada 9): tira o deslocamento do quadro anterior,
	# anima normalmente e põe o novo por cima (sem acumular nos lerps da animação)
	_visual.position -= _tremor_pos
	_visual.rotation -= _tremor_rot
	_tremor_pos = Vector3.ZERO
	_tremor_rot = Vector3.ZERO
	_process_visual(delta)
	if _stun_vis > 0.0 and is_instance_valid(_visual):
		_stun_vis -= delta
		_stun_vis_t += delta
		# recua e se encolhe rápido, treme o tempo todo, volta nos últimos 0,5 s
		var k: float = clampf(_stun_vis_t / 0.15, 0.0, 1.0) * clampf(_stun_vis / 0.5, 0.0, 1.0)
		var tt: float = _stun_vis_t
		_tremor_pos = Vector3(sin(tt * 53.0) * 0.045, sin(tt * 41.0) * 0.02, 0.0) * k
		_tremor_pos += _visual.basis.z * 0.18 * k   # recua (a frente do padre é -Z)
		_tremor_rot = Vector3(-0.22 * k + sin(tt * 37.0) * 0.04 * k, 0.0, sin(tt * 47.0) * 0.07 * k)
		_visual.position += _tremor_pos
		_visual.rotation += _tremor_rot

var _tremor_pos := Vector3.ZERO
var _tremor_rot := Vector3.ZERO
var _stun_vis: float = 0.0
var _stun_vis_t: float = 0.0
const SONS_ATORDOADO: Array[AudioStream] = [preload("res://audio/efeitos/padre_atordoado_1.ogg"), preload("res://audio/efeitos/padre_atordoado_2.ogg")]

# Todos veem e ouvem o atordoamento (o tempo de verdade, _stun_t, é só do servidor)
@rpc("call_local", "reliable")
func _rpc_atordoado(dur: float) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	_stun_vis = clampf(dur, 0.0, 10.0)
	_stun_vis_t = 0.0
	var p := AudioStreamPlayer3D.new()
	p.stream = SONS_ATORDOADO[randi() % SONS_ATORDOADO.size()]
	p.volume_db = 1.0
	p.unit_size = 12.0
	p.max_distance = 70.0
	p.pitch_scale = randf_range(0.95, 1.08)
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

func _process_visual(delta: float) -> void:
	if _wake_timer_visual > 0.0:
		_wake_timer_visual -= delta
	if _boca_t > 0.0:
		_boca_t -= delta
	var vel: float = (global_position - _prev_pos).length() / delta
	_prev_pos = global_position
	_anim_speed = lerpf(_anim_speed, minf(vel, 6.0), 5.0 * delta)

	_anim_t += delta * (1.0 + _anim_speed * 0.9)
	var anda: float = clampf(_anim_speed / 3.0, 0.0, 1.0)

	# Fases do visual: sentado (vigia) -> bicho (depois que acorda)
	var sentado: bool = (current_phase == Phase.PRESENCE)
	var bicho: bool = (current_phase == Phase.ACTIVE) and _wake_timer_visual <= 0.0
	_seat_blend = lerpf(_seat_blend, 1.0 if sentado else 0.0, 4.0 * delta)
	_creature_blend = PadreMonstro.blend(_creature_blend, bicho, delta)
	var sb: float = _seat_blend
	var cb: float = _creature_blend
	var em_pe: bool = sb < 0.5 and cb < 0.5
	for parte in _stand_parts:
		parte.visible = em_pe and _humano == null
	for hm in _head_meshes:
		hm.visible = cb < 0.5 and _humano == null
	if _sit_root:
		_sit_root.visible = sb >= 0.5 and _humano == null
	if _creature_root:
		_creature_root.visible = cb >= 0.5
	if _humano:
		_humano.visible = cb < 0.5
		if cb < 0.5:
			PadreMonstro.animar_humano(self, _humano, delta, sb, cb)

	if sb >= 0.5:
		# Sentado: quase imóvel, só respira e a cabeça balança de leve
		_visual.position.y = 0.0
		_visual.scale = Vector3.ONE
		_visual.rotation = Vector3.ZERO
		if _head and _humano == null:
			_head.position = _head.position.lerp(Vector3(0, 1.42, -0.34), 6.0 * delta)
			_head.rotation.x = lerpf(_head.rotation.x, -0.85 + sin(_anim_t * 0.6) * 0.03, 4.0 * delta)
			_head.rotation.z = lerpf(_head.rotation.z, 0.12, 3.0 * delta)
		return

	if cb >= 0.5 and _creature_root:
		# Bicho: animação em scripts/padre_monstro.gd (depende da forma escolhida)
		if _grin_t > 0.0:
			_grin_t -= delta
		PadreMonstro.animar(self, delta, anda, cb)
		return

	# Em pé (transição ou antes de virar bicho)
	if _humano:
		# modelo 3D: pé no chão (a animação "levantar" faz o resto); estica e treme na troca
		_visual.position.y = 0.0
		_visual.rotation = Vector3.ZERO
		_visual.scale = Vector3.ONE
		PadreMonstro.esticar(self, cb)
		return
	_visual.position.y = 0.05 + sin(_anim_t * 2.0) * 0.035
	_visual.rotation.x = lerpf(_visual.rotation.x, -0.12 * anda, 5.0 * delta)
	_visual.rotation.z = sin(_anim_t * 1.3) * 0.035 * (1.0 + anda)
	PadreMonstro.esticar(self, cb)   # na troca para bicho: estica, afina e treme (sem "pop")
	if _head:
		_head.position = _head.position.lerp(Vector3(0, 1.95, 0), 6.0 * delta)
		_head.rotation.z = lerpf(_head.rotation.z, 0.18 + sin(_anim_t * 0.7) * 0.08, 3.0 * delta)
		_head.rotation.x = lerpf(_head.rotation.x, 0.08 * anda, 3.0 * delta)
	if _arm_l and _arm_r:
		var balanco: float = sin(_anim_t * 2.2) * (0.12 + 0.35 * anda)
		_arm_l.rotation.x = balanco
		_arm_r.rotation.x = -balanco

func _apply_appearance_visibility() -> void:
	# Na Fase 0, o fantasma é invisível e sem colisão física
	var is_visible_in_game = (current_phase != Phase.CALM)
	visible = is_visible_in_game
	if collision_shape:
		collision_shape.disabled = not is_visible_in_game
	if aura_light:
		aura_light.visible = is_visible_in_game
	if eyes_node:
		eyes_node.visible = is_visible_in_game

# ==============================================================================
# CONEXÃO COM EVENTOS DO MAPA (PORTÃO E CAPELA)
# ==============================================================================

func _connect_to_gate() -> void:
	# Procura o nó do portão no cemitério
	var gate = get_tree().get_first_node_in_group("portao")
	if not gate:
		gate = get_node_or_null("/root/Main/Cemiterio/Portao")
	if not gate:
		gate = get_tree().current_scene.find_child("Portao", true, false)

	if gate:
		if gate.has_signal("gate_slammed") and not gate.gate_slammed.is_connected(_on_gate_slammed):
			gate.gate_slammed.connect(_on_gate_slammed)
			print("[FANTASMA] Conectado com sucesso ao sinal gate_slammed do Portão.")
	else:
		print("[FANTASMA] Portão não encontrado de imediato; aguardando detecção posterior...")

func _connect_to_item_events() -> bool:
	if _item_signal_connected:
		return true
	var nm = get_tree().current_scene
	if nm and nm.has_signal("item_picked_up"):
		if not nm.item_picked_up.is_connected(_on_item_picked_up):
			nm.item_picked_up.connect(_on_item_picked_up)
		_item_signal_connected = true
		print("[FANTASMA] Conectado aos eventos de item.")
		return true
	return false

func _on_item_picked_up(jogador: Node, item_id: String) -> void:
	if not multiplayer.is_server():
		return
	var provoca: bool = provoke_item_ids.has(item_id)
	if provoke_on_pentagram_pieces and item_id.begins_with("item_pentagrama"):
		provoca = true
	if provoca:
		provoke(jogador, "pegou " + item_id)

func _on_gate_slammed() -> void:
	if not multiplayer.is_server():
		return
	if _gate_clock_started:
		return
	_gate_clock_started = true
	print("[FANTASMA] Portão fechou! O fantasma está sentado na capela.")
	_start_vigil()


# ==============================================================================
# TRANSIÇÕES DE FASE
# ==============================================================================

func _start_vigil() -> void:
	current_phase = Phase.PRESENCE
	current_state = State.PATROL
	_vigil_elapsed = 0.0
	_apply_appearance_visibility()

	global_position = _vigil_position()
	rotation.y = PI # Olhando pro sul (lado do portão)
	velocity = Vector3.ZERO
	_vigil_flicker_timer = 1.0
	print("[FANTASMA] VIGIA: sentado em %v, esperando o primeiro puzzle." % global_position)

func _vigil_position() -> Vector3:
	# 1) Marcador manual: coloque um Marker3D no grupo "ghost_vigil" onde quiser
	var marker = get_tree().get_first_node_in_group("ghost_vigil")
	if marker is Node3D:
		_vigil_lamp = _nearest_street_light(marker.global_position)
		return marker.global_position + Vector3(0, 0.2, 0)

	# 2) Padrão: sentado na cadeira do padre, dentro da capela
	var cadeira = get_tree().get_first_node_in_group("padre_assento")
	if cadeira is Node3D:
		_vigil_lamp = null
		return cadeira.global_position + Vector3(0, 0.2, 0)

	# 3) Sem cadeira na cena: usa a posição padrão da capela
	_vigil_lamp = null
	return seat_fallback_position

func _nearest_street_light(pos: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d: float = INF
	for n in get_tree().get_nodes_in_group("street_lights"):
		if n is Node3D:
			var d = pos.distance_to(n.global_position)
			if d < best_d:
				best_d = d
				best = n
	return best

# Sentado na capela, imóvel, de cabeça baixa, esperando alguém provocá-lo
func _process_vigil(delta: float) -> void:
	velocity = Vector3.ZERO

	if vigil_flicker_enabled and _vigil_lamp and is_instance_valid(_vigil_lamp):
		_vigil_flicker_timer -= delta
		if _vigil_flicker_timer <= 0.0:
			_vigil_flicker_timer = vigil_flicker_interval + randf_range(-1.0, 1.5)
			_flicker_post_briefly.rpc(_vigil_lamp.get_path())

	if auto_provoke_after > 0.0:
		_vigil_elapsed += delta
		if _vigil_elapsed >= auto_provoke_after:
			provoke(null, "tempo")

# Chamado quando alguém faz algo que o irrita (pegar item de puzzle, abrir a 1ª porta, etc.)
# Pode ser chamado de qualquer script: ghost.provoke(jogador, "abriu a porta")
func provoke(player: Node, reason: String = "") -> void:
	if not multiplayer.is_server():
		return
	if current_phase != Phase.PRESENCE:
		return # Só provoca quem ainda está de vigia

	current_phase = Phase.ACTIVE
	_rage_timer = rage_duration
	_chase_cooldown_timer = 0.0
	_is_waiting_at_point = false
	_recent_markers.clear()
	print("[FANTASMA] PROVOCADO (%s)! Vai atrás de vocês." % reason)

	# Vai direto até onde o culpado está
	if player is Node3D and is_instance_valid(player):
		_last_seen_player_pos = player.global_position
	else:
		var alvo = _random_alive_player()
		_last_seen_player_pos = alvo.global_position if alvo else global_position
	# Primeiro ele levanta e faz barulho; só depois sai atrás de vocês (_physics_process)
	_wake_timer = wake_duration
	velocity = Vector3.ZERO
	_wake_effects.rpc()

# Barulhão (ex.: errou a senha do cofre): se ele ainda está sentado, acorda; senão vem até o local
func alertar(pos: Vector3, jogador: Node = null) -> void:
	if not multiplayer.is_server():
		return
	if current_phase == Phase.PRESENCE:
		provoke(jogador, "barulhão")
		_last_seen_player_pos = pos
		return
	if current_phase != Phase.ACTIVE or _script_lock or _wake_timer > 0.0:
		return
	if current_state == State.CHASE:
		return
	_last_seen_player_pos = pos
	_chase_cooldown_timer = 0.0
	_enter_search()

func _random_alive_player() -> CharacterBody3D:
	var vivos: Array = []
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and p is CharacterBody3D and p.get("is_dead") != true:
			vivos.append(p)
	if vivos.is_empty():
		return null
	return vivos.pick_random()

func _rage_mult() -> float:
	return rage_speed_multiplier if _rage_timer > 0.0 else 1.0


# ==============================================================================
# LOOP PRINCIPAL DA FÍSICA E IA (APENAS SERVIDOR)
# ==============================================================================

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return

	# Fallback de conexão se o portão não estava pronto no _ready
	if not _gate_clock_started:
		_check_gate_status_fallback()
	if not _item_signal_connected:
		_connect_to_item_events()

	# Antes do portão bater o fantasma não faz nada
	if current_phase == Phase.CALM:
		return

	if _script_lock:
		velocity = Vector3.ZERO
		# Segurança: se algo travou o padre (jogador capturado desconectou no meio, corrotina morta), solta depois de 60 s
		_lock_t += delta
		if _lock_t > 60.0:
			liberar_trava()
		return
	_lock_t = 0.0

	# Atordoado pela lanterna: fica parado
	if _stun_t > 0.0:
		_stun_t -= delta
		velocity = Vector3.ZERO
		if _stun_t <= 0.0 and current_state == State.CHASE:
			_enter_search()
		return
	_vigiar_lanterna(delta)
	_vigiar_grito_ambiente(delta)

	_vigiar_olhares(delta)
	_vigiar_voz(delta)

	if _rage_timer > 0.0:
		_rage_timer -= delta

	# Vigia: parado perto da luz piscando, esperando alguém provocá-lo
	if current_phase == Phase.PRESENCE:
		_process_vigil(delta)
		_update_debug_text(delta)
		return

	# Acordando: levanta devagar, olha pro culpado e faz barulho; depois começa a busca
	if _wake_timer > 0.0:
		_wake_timer -= delta
		velocity = Vector3.ZERO
		var dir_w: Vector3 = _last_seen_player_pos - global_position
		dir_w.y = 0.0
		if dir_w.length_squared() > 0.01:
			rotation.y = lerp_angle(rotation.y, atan2(-dir_w.x, -dir_w.z), 3.0 * delta)
		if _wake_timer <= 0.0:
			print("[FANTASMA] Levantou! Indo atrás de vocês.")
			_enter_search()
		_update_debug_text(delta)
		return

	# Reduz cooldown de perseguição (após perder o jogador na busca)
	if _chase_cooldown_timer > 0.0:
		_chase_cooldown_timer -= delta

	# Checagem de travamento (se mudou menos de 0,3m em 3s durante deslocamento)
	_check_stuck(delta)

	# Checagem contínua de apagão de postes próximos por onde passa
	_process_light_blackout(delta)

	# Máquina de estados
	match current_state:
		State.PATROL:
			_state_patrol_process(delta)
		State.CHASE:
			_state_chase_process(delta)
		State.SEARCH:
			_state_search_process(delta)
		State.SUSPICIOUS:
			_state_suspicious_process(delta)
		State.ESCONDERIJO:
			_state_esconderijo_process(delta)
	_vigiar_escondidos(delta)

	_update_debug_text(delta)

func _check_gate_status_fallback() -> void:
	var gate = get_tree().get_first_node_in_group("portao")
	if not gate:
		gate = get_node_or_null("/root/Main/Cemiterio/Portao")
	if not gate:
		gate = get_tree().current_scene.find_child("Portao", true, false)

	if gate:
		if gate.has_signal("gate_slammed") and not gate.gate_slammed.is_connected(_on_gate_slammed):
			gate.gate_slammed.connect(_on_gate_slammed)
		# Se o portão já foi trancado antes da conexão
		if gate.get("is_locked") == true:
			_on_gate_slammed()


# --- FASE 0: COMPORTAMENTO SUTIL ---


# Barulho de quando ele acorda (roda em todos): pancada, rangido e um grito abafado
@rpc("call_local", "reliable")
func _wake_effects() -> void:
	_wake_timer_visual = wake_duration
	_play_wake_sound("pancada", 4.0, 0.0)
	_play_wake_sound("rangido", 2.0, 0.9)
	_play_wake_sound("grito", -4.0, 2.2)

const VozesPadre = preload("res://scripts/vozes_padre.gd")

# Voz do padre (CC0/CC-BY em audio/voz_padre); se o tipo não existir, cai no som antigo
func _tocar_voz(tipo: String, volume_db: float, fallback: String) -> void:
	var st: AudioStream = VozesPadre.sortear(tipo)
	if st == null:
		_play_wake_sound(fallback, volume_db, 0.0)
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = st
	p.volume_db = volume_db
	p.unit_size = 14.0
	p.max_distance = 90.0
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

@rpc("call_local", "reliable")
func _grito_captura() -> void:
	_boca_t = 1.8
	_tocar_voz("grito_captura", 2.0, "grito")

func _play_wake_sound(nome: String, volume_db: float, atraso: float) -> void:
	if atraso > 0.0:
		await get_tree().create_timer(atraso).timeout
	if not is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = SoundBank.get_sound(nome)
	p.volume_db = volume_db
	p.unit_size = 14.0
	p.max_distance = 90.0
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

@rpc("call_local", "reliable")
func _flicker_post_briefly(post_path: NodePath) -> void:
	var node = get_node_or_null(post_path)
	if not node:
		return
	for delay in [0.1, 0.08, 0.15, 0.06, 0.12]:
		if node.has_method("set_light_enabled"):
			node.set_light_enabled(false)
		await get_tree().create_timer(delay).timeout
		if not is_instance_valid(node):
			return
		if node.has_method("set_light_enabled"):
			node.set_light_enabled(true)
		await get_tree().create_timer(delay).timeout

# ==============================================================================
# ESTADO 1: PATRULHA
# ==============================================================================

func _state_patrol_process(delta: float) -> void:
	# Na Fase 2 (Ativa), verifica continuamente se VÊ algum jogador
	if current_phase == Phase.ACTIVE and _chase_cooldown_timer <= 0.0:
		var target = _detect_target_player()
		if target:
			_enter_chase(target)
			return

	if _is_waiting_at_point:
		# Parado no ponto: gira devagar de um lado pro outro olhando ao redor
		velocity = Vector3.ZERO
		_scan_time += delta
		rotation.y = _scan_base_yaw + sin(_scan_time * wait_scan_speed) * deg_to_rad(wait_scan_angle_deg)
		_wait_timer -= delta
		if _wait_timer <= 0.0:
			_is_waiting_at_point = false
			if _wait_picks_next:
				_pick_next_patrol_point()
		return

	# Chegou ao ponto de patrulha atual?
	var dist = global_position.distance_to(nav_agent.target_position)
	if nav_agent.is_navigation_finished() or dist <= 0.8:
		velocity = Vector3.ZERO
		_is_waiting_at_point = true
		_wait_picks_next = true
		_wait_timer = randf_range(hunt_wait_min, hunt_wait_max)
		_scan_time = 0.0
		_scan_base_yaw = rotation.y
		return

	# De vez em quando para no meio do caminho pra escutar (fica imprevisível)
	_listen_check_timer -= delta
	if _listen_check_timer <= 0.0:
		_listen_check_timer = 1.0
		if current_phase == Phase.ACTIVE and _rage_timer <= 0.0 and randf() < listen_pause_chance:
			_is_waiting_at_point = true
			_wait_picks_next = false
			_wait_timer = randf_range(listen_pause_min, listen_pause_max)
			_scan_time = 0.0
			_scan_base_yaw = rotation.y
			velocity = Vector3.ZERO
			return

	_move_along_path(patrol_speed * _leg_speed_factor * _rage_mult(), delta)

func _pick_next_patrol_point() -> void:
	_leg_speed_factor = randf_range(leg_speed_min, leg_speed_max)

	# Caçada: o destino vem de várias fontes, pra ele andar pelo mapa todo
	if current_phase == Phase.ACTIVE:
		var sorteio: float = randf()
		var alvo: Vector3 = Vector3.ZERO
		var achou: bool = false
		# Tem jogador nos subsolos: o padre desce atrás dele com mais frequência
		# (antes quase nunca descia: os subsolos são pouca área da malha e o sorteio de pontos nunca os escolhia)
		var no_fundo: CharacterBody3D = _jogador_no_fundo()
		var vies: float = hunt_player_bias
		if no_fundo != null:
			vies = maxf(vies, 0.55)
		if sorteio < vies:
			achou = _try_point_near_player(no_fundo)
			if achou:
				alvo = _hunt_target
		elif sorteio < vies + hunt_roam_chance:
			achou = _try_random_nav_point()
			if achou:
				alvo = _hunt_target
		if achou:
			_current_patrol_marker = null
			nav_agent.target_position = alvo
			_is_waiting_at_point = false
			return

	_pick_marker_point()

# Destino calculado (guardado aqui pelas funções abaixo)
var _hunt_target: Vector3 = Vector3.ZERO

func _nav_map() -> RID:
	return nav_agent.get_navigation_map()

# Algum jogador vivo nos subsolos (abaixo de y -2)?
func _jogador_no_fundo() -> CharacterBody3D:
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and p is CharacterBody3D and p.get("is_dead") != true and (p as Node3D).global_position.y < -2.0:
			return p
	return null

# Ponto qualquer do mapa de navegação (qualquer lugar onde os jogadores também andam)
func _try_random_nav_point() -> bool:
	var map: RID = _nav_map()
	if not map.is_valid():
		return false
	for i in range(8):
		var p: Vector3 = NavigationServer3D.map_get_random_point(map, 1, true)
		if p == Vector3.ZERO:
			continue
		if p.distance_to(global_position) < min_roam_distance:
			continue
		if _is_target_reachable(p):
			_hunt_target = p
			return true
	return false

# Vai pra perto de um jogador vivo (não no ponto exato: ele procura pela região)
func _try_point_near_player(preferido: CharacterBody3D = null) -> bool:
	var vitima = preferido if preferido != null else _random_alive_player()
	if not vitima:
		return false
	var map: RID = _nav_map()
	if not map.is_valid():
		return false
	for i in range(6):
		var ang: float = randf() * TAU
		var raio: float = randf_range(5.0, hunt_near_player_radius)
		var desejado: Vector3 = vitima.global_position + Vector3(cos(ang) * raio, 0.0, sin(ang) * raio)
		var p: Vector3 = NavigationServer3D.map_get_closest_point(map, desejado)
		if p.distance_to(global_position) < 6.0:
			continue
		if _is_target_reachable(p):
			_hunt_target = p
			return true
	return false

# Pontos marcados no mapa (salas, cripta, capela, etc.)
func _pick_marker_point() -> void:
	_ensure_patrol_points()
	if _patrol_points.is_empty():
		return

	var candidates: Array = _patrol_points.duplicate()
	for r in _recent_markers:
		if candidates.size() > 1:
			candidates.erase(r)
	if _current_patrol_marker and candidates.size() > 1:
		candidates.erase(_current_patrol_marker)
	candidates.shuffle()

	for c in candidates:
		if c is Marker3D and _is_target_reachable(c.global_position):
			_set_patrol_marker(c)
			return

	var fallback = candidates.pick_random() as Marker3D
	if fallback:
		_set_patrol_marker(fallback)

func _set_patrol_marker(m: Marker3D) -> void:
	_current_patrol_marker = m
	nav_agent.target_position = m.global_position
	_is_waiting_at_point = false
	_recent_markers.append(m)
	if _recent_markers.size() > 3:
		_recent_markers.pop_front()

func _pick_distant_patrol_point() -> void:
	_ensure_patrol_points()
	if _patrol_points.is_empty():
		return

	# Ordena os pontos por distância decrescente e escolhe o mais distante alcançável
	var sorted_points = _patrol_points.duplicate()
	sorted_points.sort_custom(func(a: Node, b: Node) -> bool:
		if not (a is Node3D) or not (b is Node3D):
			return false
		return global_position.distance_to(a.global_position) > global_position.distance_to(b.global_position)
	)

	for pt in sorted_points:
		if pt is Marker3D and _is_target_reachable(pt.global_position):
			_current_patrol_marker = pt
			nav_agent.target_position = pt.global_position
			_is_waiting_at_point = false
			return

	_pick_next_patrol_point()

func _ensure_patrol_points() -> void:
	if _patrol_points.is_empty():
		_patrol_points = get_tree().get_nodes_in_group("patrol_points")
		if _patrol_points.is_empty():
			_patrol_points = get_tree().get_nodes_in_group("ghost_rooms")
		if _patrol_points.is_empty():
			_patrol_points = get_tree().get_nodes_in_group("item_spawn")

func _is_target_reachable(target_pos: Vector3) -> bool:
	if not nav_agent:
		return true
	var map = nav_agent.get_navigation_map()
	if not map.is_valid():
		return true
	var path = NavigationServer3D.map_get_path(map, global_position, target_pos, true)
	if path.is_empty():
		return false
	# Se o caminho calculado termina razoavelmente próximo do alvo (< 2.5m)
	var end_point = path[path.size() - 1]
	return end_point.distance_to(target_pos) <= 2.5

func _check_stuck(delta: float) -> void:
	# Só verifica se estiver se deslocando ativamente
	var parado_de_proposito: bool = (current_state == State.SUSPICIOUS) \
		or (current_state == State.SEARCH and _search_spin_timer > 0.0)
	if _is_waiting_at_point or parado_de_proposito:
		_stuck_timer = 0.0
		_last_stuck_check_pos = global_position
		return

	_stuck_timer += delta
	var limite_trava: float = 2.0 if Engine.get_meta("modo_noite", false) else stuck_time_threshold
	if _stuck_timer >= limite_trava:
		var moved_dist = global_position.distance_to(_last_stuck_check_pos)
		if moved_dist < stuck_dist_threshold:
			print("[FANTASMA] travado, trocando de ponto")
			_stuck_timer = 0.0
			# travou de novo quase no mesmo lugar: recoloca no ponto navegável mais próximo e
			# manda para um destino no mesmo andar (não o ponto que o fez bater na quina)
			if _ultimo_travou.distance_to(global_position) < 1.5:
				_travadas_seguidas += 1
			else:
				_travadas_seguidas = 1
			_ultimo_travou = global_position
			if Engine.get_meta("modo_noite", false) and _travadas_seguidas == 1 and current_state != State.CHASE:
				# 1ª trava: empurra 0,7 m para o próximo ponto do caminho (sai da quina)
				var np: Vector3 = nav_agent.get_next_path_position()
				if np.distance_to(global_position) < 3.0 and absf(np.y - global_position.y) < 1.2:
					var nm1: RID = nav_agent.get_navigation_map()
					var alvo_p: Vector3 = NavigationServer3D.map_get_closest_point(nm1, global_position.move_toward(np, 0.7))
					if alvo_p.distance_to(global_position) < 1.5:
						global_position = alvo_p + Vector3(0, 0.05, 0)
						velocity = Vector3.ZERO
						_last_stuck_check_pos = global_position
						return
			if _travadas_seguidas >= 2 and Engine.get_meta("modo_noite", false):
				_travadas_seguidas = 0
				var nm: RID = nav_agent.get_navigation_map()
				var perto: Vector3 = NavigationServer3D.map_get_closest_point(nm, global_position)
				if perto.distance_to(global_position) < 2.0:
					global_position = perto + Vector3(0, 0.05, 0)
				var mesmo_andar: Array = []
				for pp in get_tree().get_nodes_in_group("patrol_points"):
					var n3 := pp as Node3D
					if n3 and absf(n3.global_position.y - global_position.y) < 1.5 and n3.global_position.distance_to(global_position) > 3.0:
						mesmo_andar.append(n3)
				if not mesmo_andar.is_empty():
					var alvo_n: Node3D = mesmo_andar.pick_random()
					current_state = State.PATROL
					_current_patrol_marker = alvo_n
					nav_agent.target_position = alvo_n.global_position
					_is_waiting_at_point = false
					_last_stuck_check_pos = global_position
					return
			_last_stuck_check_pos = global_position
			if current_state == State.CHASE:
				_enter_search()
			else:
				current_state = State.PATROL
				_pick_next_patrol_point()
		else:
			_stuck_timer = 0.0
			_last_stuck_check_pos = global_position

func _is_player_in_safe_spot(player: CharacterBody3D) -> bool:
	# A jaula é sempre protegida (o jogador preso lá fica seguro)
	for jaula in get_tree().get_nodes_in_group("jaulas"):
		if jaula is Node3D:
			var d: Vector3 = player.global_position - (jaula as Node3D).global_position
			if Vector2(d.x, d.z).length() < 1.2 and absf(d.y) < 2.5:
				return true

	# O local de jogador caído só protege enquanto o fantasma está em pausa
	# pós-captura. Depois disso ele pode pegar o jogador de novo.
	if _chase_cooldown_timer > 0.0:
		var cap_spots = get_tree().get_nodes_in_group("captured_spots")
		for sp in cap_spots:
			if sp is Node3D and player.global_position.distance_to(sp.global_position) < 3.5:
				return true

	return false

# ==============================================================================
# ESTADO 2: PERSEGUIÇÃO
# ==============================================================================

# ------------------------------------------------------------------------------
# STAMINA DO PADRE: perseguir gasta (acaba em ~22 s seguidos); cansado ele fica mais lento que
# o jogador andando e só volta ao normal depois de descansar. Fora da perseguição recupera.
# Jogador (12 s correndo, 9 s para encher) tem fôlego "um pouco maior" por ritmo.
# ------------------------------------------------------------------------------
const STAMINA_DUR := 22.0
const STAMINA_DESCANSO := 5.0
var stamina: float = 100.0
var cansado: bool = false
var _vou_pegar_t: float = 0.0

func _fator_cansaco(delta: float) -> float:
	if cansado:
		stamina = minf(100.0, stamina + (100.0 / STAMINA_DESCANSO) * 0.5 * delta)
		if stamina >= 50.0:
			cansado = false
		return 0.68
	stamina = maxf(0.0, stamina - (100.0 / STAMINA_DUR) * delta)
	if stamina <= 0.0:
		cansado = true
	return 1.0

func _enter_chase(player: CharacterBody3D) -> void:
	if is_instance_valid(player) and _is_player_in_safe_spot(player):
		return
	if current_state != State.CHASE and current_phase == Phase.ACTIVE and _grito_cd <= 0.0:
		_grito_cd = 14.0
		_grito_chase.rpc()
		_falar_para(player, FalasPadre.VOU_PEGAR, 0.6)
		_vou_pegar_t = randf_range(9.0, 14.0)
	current_state = State.CHASE
	_current_target_player = player
	_last_seen_player_pos = player.global_position
	_lose_sight_timer = 0.0
	print("[FANTASMA] PERSEGUIÇÃO INICIADA contra o jogador %s!" % player.name)

func _state_chase_process(delta: float) -> void:
	if not is_instance_valid(_current_target_player):
		_enter_search()
		return

	if int(_current_target_player.get("escondido_em")) >= 0:
		_iniciar_esconderijo(_current_target_player)
		return

	var dist_to_player = global_position.distance_to(_current_target_player.global_position)

	# Capturou o jogador?
	if dist_to_player <= catch_distance:
		velocity = Vector3.ZERO
		# Jogador já está numa captura (ou morto): não captura de novo e NÃO trava o padre
		if _current_target_player.get("_em_captura") == true or _current_target_player.get("is_dead") == true:
			_enter_search()
			return
		player_caught.emit(_current_target_player)
		print("[FANTASMA] PEGOU O JOGADOR %s!" % _current_target_player.name)
		
		# Trata vidas, jumpscare e teleporte no jogador
		if _current_target_player.has_method("server_handle_caught"):
			_current_target_player.server_handle_caught()

		# Após pegar, o fantasma entra em pausa de 30 s e se afasta para um ponto longe
		_chase_cooldown_timer = caught_cooldown_time
		current_state = State.PATROL
		_pick_distant_patrol_point()
		# Em toda captura ele fica parado ao lado do jogador até começar a carregá-lo (cena)
		_script_lock = true
		return

	# Checa se ainda tem linha de visão direta
	var can_see = _has_line_of_sight(_current_target_player)
	if can_see:
		_last_seen_player_pos = _current_target_player.global_position
		_lose_sight_timer = 0.0
	else:
		_lose_sight_timer += delta
		if _lose_sight_timer >= lose_sight_time:
			print("[FANTASMA] Perdeu o jogador de vista por %.1f s. Mudando para Busca!" % lose_sight_time)
			_enter_search()
			return

	# Move-se na direção do jogador em velocidade de perseguição
	# Recalcula o caminho só a cada 0,2 s (a cada frame era caro e não muda o resultado)
	_repath_t -= delta
	if _repath_t <= 0.0 or nav_agent.is_navigation_finished():
		_repath_t = 0.2
		nav_agent.target_position = _current_target_player.global_position
	_move_along_path(chase_speed * _rage_mult() * _fator_cansaco(delta), delta)
	_vou_pegar_t -= delta
	if _vou_pegar_t <= 0.0:
		_vou_pegar_t = randf_range(9.0, 14.0)
		_falar_para(_current_target_player, FalasPadre.VOU_PEGAR, 0.0)

	# Rede de segurança: se o caminho acabou e ele continua longe (jogador num lugar que a
	# navegação não alcança), não fica colado na parede: desiste e ignora esse jogador um tempo.
	var dh: float = Vector2(global_position.x - _current_target_player.global_position.x,
		global_position.z - _current_target_player.global_position.z).length()
	if nav_agent.is_navigation_finished() and dh > catch_distance + 1.0:
		_inalcancavel_t += delta
		if _inalcancavel_t >= 3.0:
			_inalcancavel_t = 0.0
			_ignora_ate[_current_target_player] = Time.get_ticks_msec() / 1000.0 + 10.0
			print("[FANTASMA] Não alcança o jogador. Desiste por 10 s.")
			_enter_search()
	else:
		_inalcancavel_t = 0.0

# ==============================================================================
# CENA DA CELA (segunda captura)
# ==============================================================================

func _yaw_para(de: Vector3, para: Vector3) -> float:
	var d: Vector3 = para - de
	return atan2(-d.x, -d.z)

@rpc("call_local", "reliable")
func _sorrir() -> void:
	_grin_t = 2.8
	_tocar_voz("risada", 0.0, "sussurro")

# Quem fica encarando o padre por muito tempo é percebido: ele vira o rosto de uma vez,
# sorri e fala o nome do jogador. Acordado, em seguida ele parte pra cima.
var _olhado_t: Dictionary = {}
var _fala_cd: float = 8.0

# ------------------------------------------------------------------------------
# LANTERNA NA CARA: luz firme no padre por ~1 s o atordoa (gasta pilha de quem acendeu).
# Depois há um tempo em que ele não pode ser atordoado de novo.
# ------------------------------------------------------------------------------
const LUZ_TEMPO := 0.9
const LUZ_ALCANCE := 16.0
const LUZ_COS := 0.93
var _stun_t: float = 0.0
var _stun_cd: float = 0.0
var _stun_dur: float = 4.0
var _luz_t: Dictionary = {}
const LUZ_CUSTO := 25.0   # rodada 9: era 20 (cada atordoamento já dá uma fuga inteira; 4 por pilha cheia, não 5)

func atordoado() -> bool:
	return _stun_t > 0.0

func _luz_no_padre(p: CharacterBody3D) -> bool:
	var luz = p.get("flashlight")
	if luz == null or not luz.visible or float(p.get("bateria")) <= 0.0:
		return false
	var cam := p.get_node_or_null("Head/Camera3D") as Camera3D
	if cam == null:
		return false
	var ate_ele: Vector3 = (global_position + Vector3(0, 1.2, 0)) - cam.global_position
	var forte: bool = p.get("feixe_forte") == true
	if ate_ele.length() > (FEIXE_ALCANCE if forte else LUZ_ALCANCE):
		return false
	if (-cam.global_transform.basis.z).dot(ate_ele.normalized()) < (FEIXE_COS if forte else LUZ_COS):
		return false
	return _line_of_sight_reason(p) == "enxerga"

func _vigiar_lanterna(delta: float) -> void:
	if _stun_cd > 0.0:
		_stun_cd -= delta
		_luz_t.clear()
		return
	for p in get_tree().get_nodes_in_group("players"):
		if not is_instance_valid(p) or not (p is CharacterBody3D) or p.get("is_dead") == true:
			continue
		if _luz_no_padre(p):
			_luz_t[p] = float(_luz_t.get(p, 0.0)) + delta
			if float(_luz_t[p]) >= (FEIXE_TEMPO if p.get("feixe_forte") == true else LUZ_TEMPO):
				_atordoar_com_luz(p)
				return
		else:
			_luz_t[p] = maxf(0.0, float(_luz_t.get(p, 0.0)) - delta * 2.0)

# Grito de vez em quando, do nada (longe ou perto), para os jogadores nunca saberem onde ele está.
# Não grita durante a perseguição (já tem o grito dela) nem logo depois de gritar.
var _grito_amb_t: float = -1.0
func _vigiar_grito_ambiente(delta: float) -> void:
	if current_phase != Phase.ACTIVE or current_state == State.CHASE:
		return
	if _grito_amb_t < 0.0:
		_grito_amb_t = _sortear_grito_amb()
	_grito_amb_t -= delta
	if _grito_amb_t <= 0.0:
		_grito_amb_t = _sortear_grito_amb()
		_grito_ambiente.rpc()

func _sortear_grito_amb() -> float:
	var d: int = 1
	var h: Node = get_tree().root.find_child("Historia", true, false)
	if h and h.has_method("dificuldade"):
		d = h.dificuldade()
	var faixa: Array = [[70.0, 140.0], [45.0, 100.0], [30.0, 70.0]][clampi(d, 0, 2)]
	return randf_range(faixa[0], faixa[1])

# Grito ambiente (rodada 10): não é o grito da perseguição em 3D (que só se ouvia a até 90 m
# e, perto, parecia que a caçada tinha começado). Aqui é o mesmo grito, mais grave, abafado e
# com eco (bus "GritoLonge"), tocado para todos sem posição; o volume cai e o som atrasa com a
# distância até o padre (velocidade do som), então de perto é alto e de longe é um eco fraco.
const BUS_GRITO_LONGE := "GritoLonge"
@rpc("call_local", "reliable")
func _grito_ambiente() -> void:
	_boca_t = 1.8
	var st: AudioStream = VozesPadre.sortear("grito_perseguicao")
	if st == null:
		return
	var cam := get_viewport().get_camera_3d()
	var dist: float = cam.global_position.distance_to(global_position) if cam else 60.0
	var p := AudioStreamPlayer.new()
	p.name = "GritoAmbiente"
	p.stream = st
	p.bus = _bus_grito_longe()
	p.pitch_scale = randf_range(0.66, 0.74)
	p.volume_db = lerpf(-2.0, -15.0, clampf(dist / 140.0, 0.0, 1.0))
	add_child(p)
	p.finished.connect(p.queue_free)
	var atraso: float = minf(dist / 343.0, 0.45)
	if atraso > 0.02:
		get_tree().create_timer(atraso).timeout.connect(func() -> void:
			if is_instance_valid(p): p.play())
	else:
		p.play()

static func _bus_grito_longe() -> String:
	if AudioServer.get_bus_index(BUS_GRITO_LONGE) != -1:
		return BUS_GRITO_LONGE
	AudioServer.add_bus()
	var i: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, BUS_GRITO_LONGE)
	AudioServer.set_bus_send(i, "Master")
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 1400.0          # abafado: atravessou árvores e paredes
	AudioServer.add_bus_effect(i, lp)
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.95
	rv.damping = 0.35
	rv.spread = 1.0
	rv.dry = 0.55
	rv.wet = 0.6
	rv.predelay_msec = 120.0       # eco que volta das paredes do cemitério
	AudioServer.add_bus_effect(i, rv)
	return BUS_GRITO_LONGE

# Feixe forte (botão direito, rodada 11): atordoa mais rápido, de mais longe e por mais tempo; custa mais pilha.
const FEIXE_TEMPO := 0.4
const FEIXE_ALCANCE := 24.0
const FEIXE_COS := 0.96       # cone mais estreito: precisa mirar melhor
const FEIXE_DUR := 1.6        # x a duração normal da dificuldade
const FEIXE_CUSTO := 35.0

func _atordoar_com_luz(p: CharacterBody3D) -> void:
	var forte: bool = p.get("feixe_forte") == true
	var dur: float = _stun_dur * (FEIXE_DUR if forte else 1.0)
	_luz_t.clear()
	_stun_t = dur
	_stun_cd = dur + 10.0
	velocity = Vector3.ZERO
	if p.has_method("server_gastar_bateria"):
		p.server_gastar_bateria(FEIXE_CUSTO if forte else LUZ_CUSTO)
	print("[FANTASMA] Atordoado pela lanterna por %.1f s%s" % [dur, " (feixe forte)" if forte else ""])
	_rpc_atordoado.rpc(dur)

func _vigiar_olhares(delta: float) -> void:
	if _fala_cd > 0.0:
		_fala_cd -= delta
	if current_state == State.CHASE or _wake_timer > 0.0:
		_olhado_t.clear()
		return
	for p in get_tree().get_nodes_in_group("players"):
		if not is_instance_valid(p) or not (p is CharacterBody3D) or p.get("is_dead") == true or _is_player_in_safe_spot(p):
			continue
		if _jogador_encara_padre(p):
			_olhado_t[p] = float(_olhado_t.get(p, 0.0)) + delta
		else:
			_olhado_t[p] = maxf(0.0, float(_olhado_t.get(p, 0.0)) - delta * 2.0)
		if _olhado_t[p] >= 4.0 and _fala_cd <= 0.0:
			_olhado_t[p] = 0.0
			_cumprimentar(p)
			return

func _jogador_encara_padre(p: CharacterBody3D) -> bool:
	var cam := p.get_node_or_null("Head/Camera3D") as Camera3D
	if cam == null:
		return false
	var ate_ele: Vector3 = (global_position + Vector3(0, 1.0, 0)) - cam.global_position
	if ate_ele.length() > 28.0:
		return false
	if (-cam.global_transform.basis.z).dot(ate_ele.normalized()) < 0.85:
		return false
	return _line_of_sight_reason(p) == "enxerga"

func _cumprimentar(p: CharacterBody3D) -> void:
	_fala_cd = 30.0
	var d: Vector3 = p.global_position - global_position
	rotation.y = atan2(-d.x, -d.z)
	_sorrir.rpc()
	var nome: String = str(p.get("player_name"))
	var frases: Array = ["Olá, %s.", "Eu vi você, %s.", "Gostou de me olhar, %s?", "Não desvie o olhar, %s."]
	var frase: String = (frases[randi() % frases.size()] as String) % nome
	var peer: int = str(p.name).to_int()
	p.rpc_falar.rpc_id(peer, frase)
	var hist: Node = get_tree().root.find_child("Historia", true, false)
	if hist and hist.has_method("_avisar_peer"):
		hist._avisar_peer(peer, "Padre: \"%s\"" % frase)
	print("[FANTASMA] Percebeu %s olhando e cumprimentou." % nome)
	if current_phase == Phase.ACTIVE:
		get_tree().create_timer(1.4).timeout.connect(func():
			if is_instance_valid(p) and not _script_lock and p.get("is_dead") != true:
				_enter_chase(p))

# ------------------------------------------------------------------------------
# VOZ: frases prontas (legenda + voz do sistema, se houver) só quando está PERTO de alguém.
# Quem está por perto também ouve (call de voz) e vê a legenda com o nome de quem ele fala.
# ------------------------------------------------------------------------------
const FalasPadre = preload("res://scripts/falas_padre.gd")
const VOZ_ALCANCE_PERTO: float = 9.0
const VOZ_ALCANCE_BUSCA: float = 16.0
var _voz_cd: float = 12.0
var _repath_t: float = 0.0
var _grito_cd: float = 0.0

func _vigiar_voz(delta: float) -> void:
	_conectar_vigia()
	if _obs_cd > 0.0:
		_obs_cd -= delta
	if _grito_cd > 0.0:
		_grito_cd -= delta
	if _voz_cd > 0.0:
		_voz_cd -= delta
		return
	if current_phase != Phase.ACTIVE or _wake_timer > 0.0 or current_state == State.CHASE:
		return
	var alvo: CharacterBody3D = null
	var menor: float = 1e9
	for p in get_tree().get_nodes_in_group("players"):
		if not is_instance_valid(p) or not (p is CharacterBody3D) or p.get("is_dead") == true:
			continue
		var d: float = global_position.distance_to(p.global_position)
		if d < menor:
			menor = d
			alvo = p
	if alvo == null:
		return
	if current_state == State.SEARCH and menor <= VOZ_ALCANCE_BUSCA:
		_falar_para(alvo, FalasPadre.PROCURANDO, 0.0)
		_voz_cd = randf_range(14.0, 22.0)
	elif menor <= VOZ_ALCANCE_PERTO:
		_falar_para(alvo, FalasPadre.PERTO, 0.0)
		_voz_cd = randf_range(18.0, 30.0)

func _falar_para(p: CharacterBody3D, lista: Array[String], _atraso: float, todos: bool = false) -> void:
	var nome: String = str(p.get("player_name"))
	var idx: int = randi() % lista.size()
	var frase: String = lista[idx] % nome if lista[idx].contains("%s") else lista[idx]
	var clipe: String = FalasPadre.caminho_audio(lista, idx)
	if clipe != "" and ResourceLoader.exists(clipe):
		_voz_fala.rpc(clipe)
	else:
		_voz_sussurro.rpc()
	var hist: Node = get_tree().root.find_child("Historia", true, false)
	# Quem está a até 16 m escuta (e vê a legenda); o alvo sempre
	for q in get_tree().get_nodes_in_group("players"):
		if not is_instance_valid(q) or not (q is CharacterBody3D):
			continue
		if q != p and not todos and global_position.distance_to(q.global_position) > 16.0:
			continue
		var peer: int = str(q.name).to_int()
		if q.has_method("rpc_falar"):
			q.rpc_falar.rpc_id(peer, frase)
		if hist and hist.has_method("_avisar_peer"):
			hist._avisar_peer(peer, "Padre: \"%s\"" % frase)
	print("[FANTASMA] Falou com %s: %s" % [nome, frase])

# Fala do padre em português (arquivo gerado por IA, sem o nome; legenda leva o nome)
@rpc("call_local", "reliable")
func _voz_fala(caminho: String) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1] or not caminho.begins_with("res://audio/voz_padre/fala/"):
		return
	var st = load(caminho) as AudioStream
	if st == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = st
	# Rodada 11/12 (medido gravando o jogo): com 8 dB a fala ficava só 3-5 dB acima do vento/ambiente.
	# O 3D corta em max_db (3 dB por padrão): sobe o teto e o volume; cai mais devagar com a distância.
	p.volume_db = 14.0
	p.max_db = 12.0
	p.unit_size = 14.0
	p.max_distance = 45.0
	p.attenuation_filter_db = -8.0   # o padrão (-24) abafava a fala de longe: perdia as consoantes
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

@rpc("call_local", "reliable")
func _voz_sussurro() -> void:
	_tocar_voz("sussurro", 4.0, "sussurro")

@rpc("call_local", "reliable")
func _grito_chase() -> void:
	_boca_t = 1.6
	_tocar_voz("grito_perseguicao", -2.0, "grito")

# Carrega o jogador pelo caminho de navegação até o destino (todos veem). Termina com o jogador solto.
func levar_ate(player: CharacterBody3D, destino: Vector3, velocidade: float = 4.5) -> void:
	if not multiplayer.is_server() or not is_instance_valid(player):
		return
	_script_lock = true
	current_state = State.PATROL
	_current_target_player = null
	# O destino (dentro da jaula) pode estar fora da malha: o caminho vai até o ponto mais próximo e o último trecho é reto
	var mapa_nav: RID = _nav_map()
	var destino_nav: Vector3 = NavigationServer3D.map_get_closest_point(mapa_nav, destino)
	var path: PackedVector3Array = NavigationServer3D.map_get_path(mapa_nav, NavigationServer3D.map_get_closest_point(mapa_nav, global_position), destino_nav, true)
	if path.size() < 2:
		path = PackedVector3Array([global_position, destino])
	elif Vector2(destino_nav.x - destino.x, destino_nav.z - destino.z).length() > 0.3:
		path.append(destino)
	player.rpc_carregar.rpc(get_path())
	var total: float = 0.0
	for i in range(1, path.size()):
		var alvo: Vector3 = path[i]
		alvo.y = global_position.y
		while Vector2(global_position.x - alvo.x, global_position.z - alvo.z).length() > 0.15 and total < 25.0:
			await get_tree().physics_frame
			if not is_inside_tree() or not is_instance_valid(player):
				_script_lock = false
				return
			var delta: float = get_physics_process_delta_time()
			total += delta
			var dir: Vector3 = alvo - global_position
			dir.y = 0.0
			global_position += dir.normalized() * minf(velocidade * delta, dir.length())
			_acompanhar_chao()
			rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 0.2)
	if is_instance_valid(player):
		player.rpc_carregar.rpc(NodePath())

# Destrava o padre à força (jogador capturado saiu da partida, watchdog)
func liberar_trava() -> void:
	_lock_t = 0.0
	_script_lock = false
	_current_target_player = null
	if current_state == State.CHASE or current_state == State.SEARCH:
		current_state = State.PATROL
	_pick_distant_patrol_point()

func terminar_levada() -> void:
	_script_lock = false
	current_state = State.PATROL
	_pick_distant_patrol_point()

# ------------------------------------------------------------------------------
# VIGIA OS PUZZLES: quando alguém mexe num puzzle, ele aparece de longe, fica parado
# olhando e sussurrando. Se o jogador chega perto (< 5 m), vira perseguição.
# ------------------------------------------------------------------------------
const OBS_DIST: float = 10.0
var _hist_obs: Node = null
var _obs_cd: float = 25.0

func _conectar_vigia() -> void:
	if _hist_obs != null:
		return
	_hist_obs = get_tree().root.find_child("Historia", true, false)
	if _hist_obs and _hist_obs.has_signal("mudou"):
		_hist_obs.mudou.connect(_on_puzzle_mexido)

func _on_puzzle_mexido(id: String, _valor) -> void:
	if not multiplayer.is_server() or _obs_cd > 0.0:
		return
	if not (id.begins_with("vela_") or id.begins_with("retrato_") or id.begins_with("alavanca_") \
			or id.begins_with("cofre_d") or id.begins_with("caixa_d") or id.begins_with("pentagrama_p")):
		return
	if current_phase != Phase.ACTIVE or _script_lock or _wake_timer > 0.0 or current_state != State.PATROL:
		return
	# Quem mexeu: o jogador mais perto do objeto
	var obj: Node3D = null
	for n in get_tree().get_nodes_in_group("interactables"):
		if n is Node3D and str(n.get("id")) == id:
			obj = n
			break
	var alvo: CharacterBody3D = null
	var menor: float = 1e9
	for p in get_tree().get_nodes_in_group("players"):
		if not is_instance_valid(p) or not (p is CharacterBody3D) or p.get("is_dead") == true:
			continue
		var d: float = (p.global_position - obj.global_position).length() if obj else global_position.distance_to(p.global_position)
		if d < menor:
			menor = d
			alvo = p
	if alvo == null or (obj != null and menor > 6.0):
		return
	var dist: float = global_position.distance_to(alvo.global_position)
	if dist < 12.0 or dist > 70.0 or _is_player_in_safe_spot(alvo):
		return
	_obs_cd = randf_range(50.0, 80.0)
	_observar(alvo)

func _observar(alvo: CharacterBody3D) -> void:
	_script_lock = true
	current_state = State.PATROL
	_current_target_player = null
	# Ponto a ~10 m do jogador, no lado de onde ele vem
	var dir: Vector3 = global_position - alvo.global_position
	dir.y = 0.0
	if dir.length() < 0.1:
		dir = Vector3.FORWARD
	var ponto: Vector3 = alvo.global_position + dir.normalized() * OBS_DIST
	ponto = NavigationServer3D.map_get_closest_point(_nav_map(), ponto)
	var path: PackedVector3Array = NavigationServer3D.map_get_path(_nav_map(), global_position, ponto, true)
	var total: float = 0.0
	for i in range(1, path.size()):
		var passo: Vector3 = path[i]
		passo.y = global_position.y
		while Vector2(global_position.x - passo.x, global_position.z - passo.z).length() > 0.15 and total < 30.0:
			await get_tree().physics_frame
			if not is_inside_tree() or not is_instance_valid(alvo):
				_script_lock = false
				return
			var delta: float = get_physics_process_delta_time()
			total += delta
			var d2: Vector3 = passo - global_position
			d2.y = 0.0
			global_position += d2.normalized() * minf(3.8 * delta, d2.length())
			_acompanhar_chao()
			rotation.y = lerp_angle(rotation.y, atan2(-d2.x, -d2.z), 0.2)
			if global_position.distance_to(alvo.global_position) < 5.0:
				_obs_terminar(alvo, true)
				return
	# Fica parado olhando e sussurrando
	var restante: float = randf_range(6.0, 9.0)
	var prox_fala: float = 1.2
	while restante > 0.0:
		await get_tree().physics_frame
		if not is_inside_tree() or not is_instance_valid(alvo) or alvo.get("is_dead") == true:
			_obs_terminar(null, false)
			return
		var dt: float = get_physics_process_delta_time()
		restante -= dt
		prox_fala -= dt
		rotation.y = lerp_angle(rotation.y, _yaw_para(global_position, alvo.global_position), 0.1)
		if prox_fala <= 0.0:
			prox_fala = randf_range(2.8, 4.0)
			_falar_para(alvo, FalasPadre.OBSERVANDO, 0.0, true)
		if global_position.distance_to(alvo.global_position) < 5.0:
			_obs_terminar(alvo, true)
			return
	_obs_terminar(null, false)

func _obs_terminar(perseguir: Node, atacar: bool) -> void:
	_script_lock = false
	if atacar and perseguir is CharacterBody3D and not _is_player_in_safe_spot(perseguir):
		_chase_cooldown_timer = 0.0
		_enter_chase(perseguir)
	else:
		current_state = State.PATROL
		_pick_distant_patrol_point()

# O padre leva o jogador até uma jaula, joga lá dentro e fecha a porta.
# trancar = true (1ª captura): tranca com cadeado e fala a frase de "peguei".
# trancar = false (2ª captura): só encosta a porta (o cadeado já foi quebrado) e diz algo
# pra ele nem tentar fugir. Quem estiver olhando enquanto ele sai é visto: ele vira o rosto e vai atrás.
func prender_na_jaula(player: CharacterBody3D, indice: int, trancar: bool) -> void:
	if not multiplayer.is_server() or not is_instance_valid(player):
		return
	var hist: Node = get_tree().root.find_child("Historia", true, false)
	var jm: Node = get_tree().root.find_child("JaulasMundo", true, false)
	if hist == null or jm == null or indice < 0 or indice >= jm.quantidade():
		_script_lock = false
		return
	var dentro: Vector3 = jm.ponto_dentro(indice)
	var frente: Vector3 = jm.ponto_frente(indice)
	var chave := "jaula_%d_" % indice
	# 0) Grita e carrega o jogador até a porta da jaula (todos veem a cena)
	_grito_captura.rpc()
	await levar_ate(player, frente)
	if not is_instance_valid(player):
		_script_lock = false
		return
	_script_lock = true
	current_state = State.PATROL
	_current_target_player = null

	# 1) Tira quem estiver parado dentro/na frente da jaula (amigo), abre a porta e joga o jogador lá dentro
	var lado: Vector3 = (jm.ponto_frente(indice) - jm.centro(indice)).cross(Vector3.UP).normalized()
	for q in get_tree().get_nodes_in_group("players"):
		if q == player or not is_instance_valid(q) or not (q is CharacterBody3D) or q.get("is_dead") == true:
			continue
		var dq: Vector3 = q.global_position - jm.centro(indice)
		if Vector2(dq.x, dq.z).length() < 2.6 and absf(dq.y) < 2.5 and q.has_method("rpc_teleport"):
			q.rpc_teleport.rpc(frente + lado * 2.2 + Vector3(0, 0.3, 0))
	hist._definir(chave + "porta", true)
	await get_tree().create_timer(0.6).timeout
	if not is_instance_valid(player):
		_script_lock = false
		return
	player.rpc_teleport.rpc(dentro)
	if hist.has_method("registrar_preso"):
		hist.registrar_preso(indice, player)
	await get_tree().create_timer(0.15).timeout
	if not is_instance_valid(player):
		_script_lock = false
		return
	var nome: String = str(player.get("player_name"))
	var fala: String = FalasPadre.escolher(FalasPadre.CAPTURA_PEGOU if trancar else FalasPadre.CAPTURA_DEIXAR, nome)
	player.rpc_cutscene.rpc(7.0, frente + Vector3(0, 1.5, 0), fala)
	var peer: int = str(player.name).to_int()
	if hist.has_method("_avisar_peer"):
		hist._avisar_peer(peer, "Padre: \"%s\"" % fala)
	_voz_sussurro.rpc()
	rotation.y = _yaw_para(global_position, dentro)
	await get_tree().create_timer(2.2).timeout

	# 2) Sai andando devagar de costas pra porta
	var saida: Vector3 = frente + (frente - jm.centro(indice)).normalized() * 1.6
	saida.y = global_position.y
	rotation.y = _yaw_para(global_position, saida)
	var tw := create_tween()
	tw.tween_property(self, "global_position", saida, 2.0).set_trans(Tween.TRANS_SINE)
	await tw.finished

	# 3) Vira pra jaula e fecha a porta (com cadeado na primeira captura)
	var giro := create_tween()
	giro.tween_property(self, "rotation:y", _yaw_para(global_position, dentro), 0.5)
	await giro.finished
	hist._definir(chave + "cadeado", trancar)
	hist._definir(chave + "porta", false)
	await get_tree().create_timer(0.7).timeout
	_sorrir.rpc()
	if not is_instance_valid(player):
		_script_lock = false
		current_state = State.PATROL
		return

	# 4) Se alguém estiver olhando pra ele nesse momento, ele vira o rosto de uma vez e vai atrás
	var testemunha: CharacterBody3D = null
	var restante: float = 2.8
	while restante > 0.0 and testemunha == null:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		restante -= get_process_delta_time()
		testemunha = _quem_esta_olhando(player)

	if testemunha:
		rotation.y = _yaw_para(global_position, testemunha.global_position)
		_sorrir.rpc()
		await get_tree().create_timer(0.7).timeout
		_script_lock = false
		_chase_cooldown_timer = 0.0
		_enter_chase(testemunha)
	else:
		_script_lock = false
		current_state = State.PATROL
		_pick_distant_patrol_point()

# Algum jogador vivo (menos o preso) está vendo o padre agora?
func _quem_esta_olhando(preso: Node) -> CharacterBody3D:
	for p in get_tree().get_nodes_in_group("players"):
		if p == preso or not is_instance_valid(p) or not (p is CharacterBody3D):
			continue
		if p.get("is_dead") == true:
			continue
		var cam := p.get_node_or_null("Head/Camera3D") as Camera3D
		if cam == null:
			continue
		var ate_ele: Vector3 = (global_position + Vector3(0, 1.0, 0)) - cam.global_position
		if ate_ele.length() > 45.0:
			continue
		var frente: Vector3 = -cam.global_transform.basis.z
		if frente.dot(ate_ele.normalized()) < 0.55:
			continue
		if _line_of_sight_reason(p) == "enxerga":
			return p
	return null

# ==============================================================================
# ESTADO 4: DESCONFIANÇA (OUVIU UM BARULHO)
# ==============================================================================

# Chamado no servidor por quem faz barulho (corrida, item, etc.)
# Vigília: cada chamado que falha deixa o padre mais rápido e de ouvido mais fino
func aplicar_pressao(nivel: int) -> void:
	if _pressao_base.is_empty():
		_pressao_base = {"p": patrol_speed, "c": chase_speed, "s": search_speed, "o": casa_ouvido}
	var f: float = 1.0 + 0.05 * nivel
	patrol_speed = _pressao_base["p"] * f
	chase_speed = _pressao_base["c"] * f
	search_speed = _pressao_base["s"] * f
	casa_ouvido = _pressao_base["o"] * (1.0 + 0.2 * nivel)

func hear_noise(pos: Vector3, radius: float) -> void:
	if not multiplayer.is_server():
		return
	radius *= _hear_mult * casa_ouvido
	if current_phase != Phase.ACTIVE:
		return
	if _wake_timer > 0.0 or _script_lock:
		return
	# Já perseguindo: ignora (já está atento)
	if current_state == State.CHASE:
		return
	if global_position.distance_to(pos) > radius:
		return

	_last_noise_pos = pos
	_last_noise_msec = Time.get_ticks_msec()
	_suspicion_timer = suspicion_time # barulho repetido reinicia o tempo
	if current_state != State.SUSPICIOUS:
		current_state = State.SUSPICIOUS
		_is_waiting_at_point = false
		velocity = Vector3.ZERO
		print("[FANTASMA] Ouviu um barulho em %v. Desconfiado!" % pos)

func _state_suspicious_process(delta: float) -> void:
	velocity = Vector3.ZERO

	# Vira devagar na direção do barulho
	var dir = _last_noise_pos - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.01:
		var target_yaw = atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, suspicion_turn_speed * delta)

	# Enquanto olha, a visão normal continua valendo
	var target = _detect_target_player()
	if target:
		_enter_chase(target)
		return

	_suspicion_timer -= delta
	if _suspicion_timer <= 0.0:
		print("[FANTASMA] Não achou ninguém. Voltando à patrulha.")
		current_state = State.PATROL
		# Retoma o caminho atual (não escolhe ponto novo)
		if _is_waiting_at_point:
			_scan_base_yaw = rotation.y
			_scan_time = 0.0

# ==============================================================================
# ESTADO 3: BUSCA
# ==============================================================================

# ------------------------------------------------------------------------------
# ESCONDERIJO: ele é "absurdamente bom". Viu/ouviu entrar (ou estava perseguindo): vai direto.
# Senão, perto (16 m patrulhando, 35 m buscando) ele sente quem está no armário e vai.
# Fase 0 anda até a porta; fase 1 debocha com o nome (2 falas) e abre; aí é captura normal.
# ------------------------------------------------------------------------------
var _esc_player: CharacterBody3D = null
var _esc_fase: int = 0
var _esc_t: float = 0.0
var _esc_frente_pos: Vector3 = Vector3.ZERO
var _esc_fala2: bool = false
var _esc_vigia_t: float = 0.0
var _esc_abriu: bool = false

# Todos veem a porta do armário abrir (só visual/som; quem manda continua o servidor)
@rpc("authority", "call_local", "reliable")
func _rpc_arrancar_porta(k: int) -> void:
	var em := get_tree().current_scene.find_child("EsconderijosMundo", true, false) if get_tree().current_scene else null
	if em and em.has_method("arrancar_porta"):
		em.arrancar_porta(k)

func jogador_escondeu(p: CharacterBody3D, visto: bool) -> void:
	if not multiplayer.is_server() or current_phase != Phase.ACTIVE:
		return
	if visto:
		_iniciar_esconderijo(p)

func _iniciar_esconderijo(p: CharacterBody3D) -> void:
	if _script_lock or not is_instance_valid(p) or int(p.get("escondido_em")) < 0:
		return
	current_state = State.ESCONDERIJO
	_esc_player = p
	_esc_fase = 0
	_esc_t = 0.0
	_esc_fala2 = false
	_esc_abriu = false
	_esc_frente_pos = p.get("esc_frente")
	_current_target_player = null
	nav_agent.target_position = _esc_frente_pos

func _vigiar_escondidos(delta: float) -> void:
	if current_phase != Phase.ACTIVE or _script_lock or _chase_cooldown_timer > 0.0:
		return
	if current_state != State.PATROL and current_state != State.SEARCH and current_state != State.SUSPICIOUS:
		return
	_esc_vigia_t -= delta
	if _esc_vigia_t > 0.0:
		return
	_esc_vigia_t = 0.5
	var raio: float = 35.0 if current_state == State.SEARCH else 16.0
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and p is CharacterBody3D and p.get("is_dead") != true and int(p.get("escondido_em")) >= 0:
			if global_position.distance_to(p.global_position) <= raio:
				_iniciar_esconderijo(p)
				return

func _state_esconderijo_process(delta: float) -> void:
	var p := _esc_player
	if not is_instance_valid(p) or int(p.get("escondido_em")) < 0 or p.get("is_dead") == true:
		_esc_player = null
		_enter_search()
		return
	_esc_t += delta
	if _esc_fase == 0:
		_repath_t -= delta
		if _repath_t <= 0.0:
			_repath_t = 0.3
			nav_agent.target_position = _esc_frente_pos
		_move_along_path(chase_speed * 0.9 * _rage_mult(), delta)
		if global_position.distance_to(_esc_frente_pos) < 1.4 or _esc_t > 25.0:
			_esc_fase = 1
			_esc_t = 0.0
			velocity = Vector3.ZERO
			rotation.y = _yaw_para(global_position, p.global_position)
			_falar_para(p, FalasPadre.ESCONDERIJO, 0.0)
		return
	velocity = Vector3.ZERO
	# (visual, Claude Code rodada 11) a porta abre de verdade um pouco antes de pegar
	if _esc_t >= 4.3 and not _esc_abriu:
		_esc_abriu = true
		_rpc_arrancar_porta.rpc(int(p.get("escondido_em")))
	if _esc_t >= 2.4 and not _esc_fala2:
		_esc_fala2 = true
		_falar_para(p, FalasPadre.ESCONDERIJO, 0.0)
	if _esc_t >= 4.8:
		_esc_player = null
		p.rpc_esconder.rpc(-1, p.get("esc_dentro"), p.get("esc_frente"), 0.0)
		player_caught.emit(p)
		if p.has_method("server_handle_caught"):
			p.server_handle_caught()
		_chase_cooldown_timer = caught_cooldown_time
		current_state = State.PATROL
		_pick_distant_patrol_point()
		_script_lock = true

func _enter_search() -> void:
	current_state = State.SEARCH
	_current_target_player = null
	_search_spin_timer = 0.0
	nav_agent.target_position = _last_seen_player_pos
	print("[FANTASMA] Indo até a última posição avistada: %v" % _last_seen_player_pos)

func _state_search_process(delta: float) -> void:
	# Durante a busca, se avistar novamente algum jogador, retoma perseguição imediatamente!
	var new_target = _detect_target_player()
	if new_target:
		_enter_chase(new_target)
		return

	var dist = global_position.distance_to(_last_seen_player_pos)
	# Ainda indo em direção ao último local
	if dist > 1.0 and not nav_agent.is_navigation_finished() and _search_spin_timer <= 0.0:
		_move_along_path(search_speed * _rage_mult(), delta)
		return

	# Chegou ao último local: fica girando e procurando por ~6 segundos
	velocity = Vector3.ZERO
	_search_spin_timer += delta
	rotation.y += 2.5 * delta # Gira procurando ao redor

	if _search_spin_timer >= search_spin_duration:
		print("[FANTASMA] Busca encerrada sem sucesso. Entrando em pausa de perseguição (%.1f s)." % chase_cooldown_time)
		_chase_cooldown_timer = chase_cooldown_time
		current_state = State.PATROL
		_pick_next_patrol_point()

# ==============================================================================
# SISTEMA DE PERCEPÇÃO (VISÃO POR CONE + RAYCAST; AUDIÇÃO VIA hear_noise)
# ==============================================================================

func _detect_target_player() -> CharacterBody3D:
	var players = get_tree().get_nodes_in_group("players")
	var closest_player: CharacterBody3D = null
	var min_distance: float = INF

	for p in players:
		if not is_instance_valid(p) or not (p is CharacterBody3D):
			continue
		if p.get("is_dead") == true or p.get("_em_captura") == true:
			continue
		if _ignora_ate.get(p, 0.0) > Time.get_ticks_msec() / 1000.0:
			continue
		# Não persegue se o jogador estiver protegido (cela, ou caído em pausa)
		if _is_player_in_safe_spot(p):
			continue

		if _vision_reason(p) == "enxerga":
			var dist = global_position.distance_to(p.global_position)
			if dist < min_distance:
				min_distance = dist
				closest_player = p

	return closest_player

# Devolve o motivo de ver ou não ver o jogador (usado na visão e no painel F3)
func _vision_reason(p: CharacterBody3D) -> String:
	var dist = global_position.distance_to(p.global_position)
	if dist > max_view_distance:
		return "longe demais"

	var to_player = p.global_position - global_position
	to_player.y = 0.0
	# Muito perto ele sente a presença, mesmo de costas
	if dist < 4.5:
		return _line_of_sight_reason(p)
	var forward = -transform.basis.z
	forward.y = 0.0
	if to_player.length_squared() > 0.0001 and forward.length_squared() > 0.0001:
		var angle_deg = rad_to_deg(forward.normalized().angle_to(to_player.normalized()))
		if angle_deg > (fov_angle_deg * 0.5):
			return "fora do cone"

	return _line_of_sight_reason(p)

func _has_line_of_sight(player: CharacterBody3D) -> bool:
	return _line_of_sight_reason(player) == "enxerga"

# Dois raycasts (peito e cabeça): basta um chegar até o jogador
func _line_of_sight_reason(player: CharacterBody3D) -> String:
	var space_state = get_world_3d().direct_space_state
	var origin = global_position + Vector3(0, eye_height_offset, 0)
	var blocker: String = ""

	for h in [target_chest_height, target_head_height]:
		var target = player.global_position + Vector3(0, h, 0)
		var query = PhysicsRayQueryParameters3D.create(origin, target)
		query.collision_mask = 1 # Só cenário: muros, construções, lápides, árvores
		query.exclude = [self.get_rid()]

		var result = space_state.intersect_ray(query)
		if result.is_empty() or result.collider == player:
			return "enxerga"
		if blocker == "" and result.collider is Node:
			blocker = str(result.collider.name)

	return "bloqueado por %s" % blocker

# ==============================================================================
# TEXTO DE DEPURAÇÃO (F3) - LIDO PELO player.gd NO HOST
# ==============================================================================

func _state_name() -> String:
	match current_state:
		State.PATROL: return "Patrulha"
		State.CHASE: return "Perseguição"
		State.SEARCH: return "Busca"
		State.SUSPICIOUS: return "Desconfiado"
		State.ESCONDERIJO: return "Esconderijo"
	return "?"

func _update_debug_text(delta: float) -> void:
	_debug_text_timer -= delta
	if _debug_text_timer > 0.0:
		return
	_debug_text_timer = 0.25

	var fase_nome = ["Calma (antes do portão)", "Vigia (parado, esperando provocação)", "Caçada"][clampi(current_phase, 0, 2)]
	var txt = "Fase: %s\n" % fase_nome
	if _rage_timer > 0.0:
		txt += "FURIOSO por mais %.0f s\n" % _rage_timer
	txt += "Estado: %s\n" % _state_name()
	if _last_noise_msec >= 0:
		txt += "Ouviu barulho há %.1f s\n" % ((Time.get_ticks_msec() - _last_noise_msec) / 1000.0)
	else:
		txt += "Ainda não ouviu barulho\n"

	var closest: CharacterBody3D = null
	var min_d: float = INF
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and p is CharacterBody3D and p.get("is_dead") != true:
			var d = global_position.distance_to(p.global_position)
			if d < min_d:
				min_d = d
				closest = p
	if closest:
		var motivo = "protegido (safe spot)" if _is_player_in_safe_spot(closest) else _vision_reason(closest)
		txt += "Jogador mais próximo (%.1f m): %s" % [min_d, motivo]
	else:
		txt += "Sem jogadores vivos"
	debug_text = txt

# ==============================================================================
# MOVIMENTAÇÃO E NAVEGAÇÃO
# ==============================================================================

# O padre não tem gravidade: acompanha a altura do chão (escadaria do subsolo)
var _chao_off: float = NAN

func _chao_y() -> float:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.2, 0), global_position + Vector3(0, -6.0, 0), 1)
	q.exclude = [get_rid()]
	var r: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	return r.position.y if r else NAN

func _acompanhar_chao(forca: float = 0.35) -> void:
	var gy: float = _chao_y()
	if is_nan(gy):
		return
	if is_nan(_chao_off):
		_chao_off = clampf(global_position.y - gy, 0.0, 1.0)
	global_position.y = lerpf(global_position.y, gy + _chao_off, forca)

func _move_along_path(speed: float, delta: float) -> void:
	var next_pos: Vector3 = nav_agent.get_next_path_position()

	# Fallback se o agente já estiver muito próximo da próxima amostra
	if next_pos.distance_to(global_position) < 0.1:
		next_pos = nav_agent.target_position

	var dir = (next_pos - global_position)
	dir.y = 0.0

	if dir.length_squared() > 0.01:
		var dir_norm = dir.normalized()
		var target_yaw = atan2(-dir_norm.x, -dir_norm.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, rotation_speed * delta)
		velocity.x = dir_norm.x * speed
		velocity.z = dir_norm.z * speed
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	move_and_slide()
	_acompanhar_chao()

# ==============================================================================
# APAGÃO DINÂMICO DE POSTES POR ONDE PASSA
# ==============================================================================

func _process_light_blackout(delta: float) -> void:
	_blackout_check_timer -= delta
	if _blackout_check_timer > 0.0:
		return
	_blackout_check_timer = 0.5 # Checa a cada meio segundo

	var posts = get_tree().get_nodes_in_group("street_lights")
	for node in posts:
		if not (node is Node3D):
			continue
		# Apenas postes dentro do cemitério
		if node.global_position.z > 35.0:
			continue

		var dist = global_position.distance_to(node.global_position)
		if dist <= light_blackout_radius:
			var node_id = node.get_instance_id()
			if not _blackout_active_posts.has(node_id):
				_blackout_active_posts[node_id] = true
				_trigger_single_blackout.rpc(node.get_path())

@rpc("call_local", "reliable")
func _trigger_single_blackout(post_path: NodePath) -> void:
	var post = get_node_or_null(post_path)
	if not post:
		return

	# 1. Pisca irregular por ~1 s
	var flicker_delays: Array[float] = [0.1, 0.08, 0.14, 0.06, 0.12, 0.1, 0.12]
	var cur_state: bool = false
	for d in flicker_delays:
		cur_state = not cur_state
		_set_post_light(post, cur_state)
		if not is_inside_tree():
			return
		await get_tree().create_timer(d).timeout
		if not is_instance_valid(post):
			return

	# 2. Apaga por ~8 s
	_set_post_light(post, false)
	if not is_inside_tree():
		return
	await get_tree().create_timer(light_off_time).timeout
	if not is_instance_valid(post):
		return

	# 3. Volta a acender
	_set_post_light(post, true)

	# Libera para futuros apagões após mais alguns segundos
	await get_tree().create_timer(5.0).timeout
	# depois do await o padre pode ter saído da árvore (fim de partida/host fechou): multiplayer vira null
	if is_inside_tree() and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_blackout_active_posts.erase(post.get_instance_id())

func _set_post_light(post: Node, enabled: bool) -> void:
	if not is_instance_valid(post):
		return
	if post.has_method("set_light_enabled"):
		post.set_light_enabled(enabled)
	elif post.has_node("OmniLight3D"):
		post.get_node("OmniLight3D").visible = enabled

# ==============================================================================
# SPAWN SEGURO DO FANTASMA
# ==============================================================================

func _spawn_at_safe_patrol_point() -> void:
	_ensure_patrol_points()
	var players = get_tree().get_nodes_in_group("players")
	var best_point: Vector3 = Vector3(0, 0.5, -20.0) # Fallback perto da capela
	var max_min_player_dist: float = -1.0

	for pt in _patrol_points:
		if not (pt is Node3D):
			continue
		var pos = pt.global_position

		# Longe do portão sul (Z = 35)
		if abs(pos.z - 35.0) < min_spawn_dist_from_gate:
			continue

		# Calcula distância pro jogador mais próximo
		var min_p_dist: float = INF
		for pl in players:
			if is_instance_valid(pl):
				var d = pos.distance_to(pl.global_position)
				if d < min_p_dist:
					min_p_dist = d

		if min_p_dist >= min_spawn_dist_from_players:
			best_point = pos
			break
		elif min_p_dist > max_min_player_dist:
			max_min_player_dist = min_p_dist
			best_point = pos

	global_position = best_point + Vector3(0, 0.2, 0)

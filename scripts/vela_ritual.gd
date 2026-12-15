extends Node3D
# ==============================================================================
# VELA DO RITUAL (rodada 12, Claude Code; só visual, a lógica é do historia.gd)
# ==============================================================================
# - Castiçal de latão no altar da capela. A vela fica nele apagada até `pentagrama_cheio`;
#   depois fica acesa esperando alguém pegar.
# - `ritual_vela` = peer de quem leva: a vela acesa vai para a mão dele. Todos veem: o dono a
#   vê no canto da tela (presa na câmera); os outros, na frente do corpo dele. Chama tremula e
#   tem uma luz pequena (só existe enquanto alguém leva, sem sombra).
# - `ritual_vela` volta a 0: se `pentagrama_completo` chegou junto, a vela fica acesa no centro
#   do pentagrama; senão ela apaga na mão (fumaça + sopro) e volta ao castiçal.
# puzzles_mundo cria este nó e chama `portador()` / `atualizar()` no `_on_mudou`.

const ALTAR := Vector3(4.0, 0.2, -41.4)
const PENT := Vector3(25.0, -3.5, -33.0)
const SOM_APAGA := preload("res://audio/efeitos/vela_apaga.ogg")
const SOM_ACENDE := preload("res://audio/efeitos/vela_acende.ogg")
const MAO_LOCAL := Vector3(-0.13, -0.36, -0.5)   # presa na câmera de quem leva (embaixo, um pouco à esquerda; o detector fica mais à esquerda)
const MAO_CORPO := Vector3(-0.24, 1.13, -0.34)    # na mão esquerda do corpo, para os outros (frente = -Z; a direita leva a lanterna)

var h: Node = null
var mundo: Node = null               # puzzles_mundo: `_pronto` false na sincronização inicial (sem som nem fumaça)

var _vela_altar: Node3D = null
var _chama_altar: Node3D = null
var _mao: Node3D = null              # a vela que está sendo levada (ou a que ficou no pentagrama)
var _chama: Node3D = null
var _luz: OmniLight3D = null
var _portador := 0
var _gen := 0
var _t := 0.0
var _mat_cera: StandardMaterial3D
var _mat_chama: StandardMaterial3D
var _mat_miolo: StandardMaterial3D

func _ready() -> void:
	name = "VelaRitual"
	_mat_cera = StandardMaterial3D.new()
	_mat_cera.albedo_color = Color(0.86, 0.8, 0.68)
	_mat_cera.roughness = 0.55
	_mat_chama = StandardMaterial3D.new()
	_mat_chama.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_chama.albedo_color = Color(1.0, 0.55, 0.15)
	_mat_chama.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_chama.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_miolo = StandardMaterial3D.new()
	_mat_miolo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_miolo.albedo_color = Color(1.0, 0.92, 0.7)
	_castical()
	set_process(false)

# ------------------------------------------------------------------------------
# Modelos
# ------------------------------------------------------------------------------
func _cil(pai: Node3D, r0: float, r1: float, alt: float, pos: Vector3, mat: Material, lados: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = r0
	cm.top_radius = r1
	cm.height = alt
	cm.radial_segments = lados
	cm.rings = 0
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	pai.add_child(mi)
	return mi

func _castical() -> void:
	var latao := StandardMaterial3D.new()
	latao.albedo_color = Color(0.5, 0.38, 0.15)
	latao.metallic = 0.85
	latao.roughness = 0.35
	var raiz := Node3D.new()
	raiz.name = "Castical"
	raiz.position = ALTAR
	add_child(raiz)
	_cil(raiz, 0.17, 0.14, 0.05, Vector3(0, 0.025, 0), latao, 16)          # pé
	_cil(raiz, 0.1, 0.05, 0.12, Vector3(0, 0.11, 0), latao)
	_cil(raiz, 0.025, 0.025, 0.78, Vector3(0, 0.56, 0), latao, 8)           # haste
	for y in [0.3, 0.62]:
		_cil(raiz, 0.045, 0.045, 0.04, Vector3(0, y, 0), latao, 10)          # anéis
	_cil(raiz, 0.04, 0.11, 0.05, Vector3(0, 0.97, 0), latao, 14)            # prato de pingos
	_cil(raiz, 0.11, 0.1, 0.02, Vector3(0, 1.0, 0), latao, 14)
	_vela_altar = _vela(raiz, Vector3(0, 1.01, 0))
	_chama_altar = _vela_altar.get_node("Chama")
	_chama_altar.visible = false

# Vela de cera com pingos, pavio e a chama (nó "Chama": casca laranja aditiva + miolo claro).
func _vela(pai: Node3D, base: Vector3) -> Node3D:
	var v := Node3D.new()
	v.position = base
	pai.add_child(v)
	_cil(v, 0.032, 0.03, 0.26, Vector3(0, 0.13, 0), _mat_cera, 10)
	for k in range(3):
		var a: float = k * 2.1
		_cil(v, 0.009, 0.006, 0.06 + k * 0.025, Vector3(cos(a) * 0.03, 0.22 - k * 0.02, sin(a) * 0.03), _mat_cera, 5)
	_cil(v, 0.003, 0.003, 0.025, Vector3(0, 0.272, 0), StandardMaterial3D.new(), 4)   # pavio
	var chama := Node3D.new()
	chama.name = "Chama"
	chama.position = Vector3(0, 0.3, 0)
	v.add_child(chama)
	var casca := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.018
	sm.height = 0.07
	sm.radial_segments = 8
	sm.rings = 4
	casca.mesh = sm
	casca.material_override = _mat_chama
	casca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chama.add_child(casca)
	var miolo := MeshInstance3D.new()
	var sm2 := SphereMesh.new()
	sm2.radius = 0.008
	sm2.height = 0.03
	sm2.radial_segments = 6
	sm2.rings = 3
	miolo.mesh = sm2
	miolo.material_override = _mat_miolo
	miolo.position = Vector3(0, -0.01, 0)
	miolo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chama.add_child(miolo)
	return v

func _com_luz(pai: Node3D) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.68, 0.35)
	l.light_energy = 0.9
	l.omni_range = 3.5
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	l.position = Vector3(0, 0.06, 0)
	pai.add_child(l)
	return l

# ------------------------------------------------------------------------------
# Estado
# ------------------------------------------------------------------------------
func _pronto() -> bool:
	return mundo != null and mundo.get("_pronto") == true

func _tem(id: String) -> bool:
	if h == null and mundo != null:
		h = mundo.get("_h")   # o Historia chega depois que o mundo monta os puzzles
	return h != null and h.has_method("tem") and h.tem(id)

# Vela no castiçal: some enquanto alguém leva e depois que o pentagrama completou; acesa
# só quando as cinco pontas estão cheias (é a hora da procissão).
func atualizar() -> void:
	var levando: bool = _portador > 0
	_vela_altar.visible = not levando and not _tem("pentagrama_completo")
	_chama_altar.visible = _tem("pentagrama_cheio")

func portador(peer: int) -> void:
	_gen += 1
	if peer > 0:
		_soltar_vela()
		_portador = peer
		_pegar(peer)
	elif _portador > 0:
		_portador = 0
		_terminou(_gen)
	atualizar()

func _jogador(peer: int) -> Node3D:
	for p in get_tree().get_nodes_in_group("players"):
		if str(p.name) == str(peer):
			return p as Node3D
	return null

func _pegar(peer: int) -> void:
	var p := _jogador(peer)
	if p == null:
		return
	var local: bool = multiplayer.has_multiplayer_peer() and peer == multiplayer.get_unique_id()
	var pai: Node3D = p
	var pos := MAO_CORPO
	if local:
		var cam = p.get("camera")
		if cam is Node3D:
			pai = cam
			pos = MAO_LOCAL
	_mao = Node3D.new()
	_mao.name = "VelaNaMao"
	_mao.position = pos
	pai.add_child(_mao)
	_mao_do_corpo(p, true)
	var v := _vela(_mao, Vector3(0, -0.12, 0))
	v.scale = Vector3.ONE * (0.8 if local else 1.0)
	if local:
		# colada na câmera a cera ficava azulada (luz da lua/lanterna): brilho quente próprio
		var cera := _mat_cera.duplicate() as StandardMaterial3D
		cera.emission_enabled = true
		cera.emission = Color(1.0, 0.6, 0.3)
		cera.emission_energy_multiplier = 0.35
		for c in v.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).material_override == _mat_cera:
				(c as MeshInstance3D).material_override = cera
	_chama = v.get_node("Chama")
	_luz = _com_luz(_chama)
	if local:
		# perto da câmera: a luz em volta da mão bastaria; menos forte para não estourar a tela
		_luz.light_energy = 0.6
	set_process(true)
	if _pronto():
		_som(SOM_ACENDE, (_mao as Node3D).global_position, -6.0)

# A vela saiu da mão: espera o `pentagrama_completo` que vem logo atrás (mesmo quadro do servidor).
func _terminou(gen: int) -> void:
	await get_tree().create_timer(0.35).timeout
	if not is_inside_tree() or gen != _gen:
		return
	if _tem("pentagrama_completo"):
		_deixar_no_pentagrama()
	else:
		_apagar_na_mao()
	atualizar()

func _apagar_na_mao() -> void:
	if is_instance_valid(_chama) and _pronto():
		var pos: Vector3 = _chama.global_position
		_fumaca(pos)
		_som(SOM_APAGA, pos, 0.0)
	_soltar_vela()

func _deixar_no_pentagrama() -> void:
	_soltar_vela()
	_mao = Node3D.new()
	_mao.name = "VelaNoPentagrama"
	_mao.position = PENT
	add_child(_mao)
	var latao := StandardMaterial3D.new()
	latao.albedo_color = Color(0.5, 0.38, 0.15)
	latao.metallic = 0.85
	latao.roughness = 0.35
	_cil(_mao, 0.09, 0.07, 0.03, Vector3(0, 0.015, 0), latao, 12)
	var v := _vela(_mao, Vector3(0, 0.03, 0))
	_chama = v.get_node("Chama")
	_luz = _com_luz(_chama)
	_luz.light_energy = 1.4
	set_process(true)

# a mão esquerda do boneco segura a vela (corpo_jogador.gd)
func _mao_do_corpo(p: Node, segura: bool) -> void:
	var c := p.get_node_or_null("Corpo") if p else null
	if c:
		c.set("com_vela", segura)

func _soltar_vela() -> void:
	for p in get_tree().get_nodes_in_group("players"):
		_mao_do_corpo(p, false)
	if is_instance_valid(_mao):
		_mao.queue_free()
	_mao = null
	_chama = null
	_luz = null
	set_process(false)

# Chama tremendo (e a luz junto). Se o jogador saiu da partida, a vela some com ele.
func _process(dt: float) -> void:
	if not is_instance_valid(_mao) or not is_instance_valid(_chama):
		_mao = null
		set_process(false)
		return
	_t += dt
	var f: float = 0.85 + 0.1 * sin(_t * 17.0) + 0.07 * sin(_t * 31.0 + 1.3) + randf_range(-0.04, 0.04)
	_chama.scale = Vector3(1.0 / sqrt(f), f, 1.0 / sqrt(f))
	if _luz:
		_luz.light_energy = (1.4 if _portador == 0 else 0.9) * f

func _fumaca(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 22
	p.lifetime = 2.4
	p.explosiveness = 0.75
	p.direction = Vector3.UP
	p.spread = 18.0
	p.initial_velocity_min = 0.12
	p.initial_velocity_max = 0.3
	p.gravity = Vector3(0, 0.22, 0)
	p.damping_min = 0.1
	p.damping_max = 0.3
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var curva := Curve.new()
	curva.add_point(Vector2(0.0, 0.3))
	curva.add_point(Vector2(1.0, 1.6))
	p.scale_amount_curve = curva
	var grad := Gradient.new()
	grad.set_color(0, Color(0.85, 0.83, 0.8, 0.45))
	grad.set_color(1, Color(0.7, 0.7, 0.7, 0.0))
	p.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tex := GradientTexture2D.new()   # bolinha macia (sem ela a fumaça eram quadrados)
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 32
	tex.height = 32
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	tex.gradient = gr
	m.albedo_texture = tex
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	p.mesh = q
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(3.2).timeout.connect(p.queue_free)

func _som(st: AudioStream, pos: Vector3, vol: float) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = st
	a.volume_db = vol
	a.unit_size = 4.0
	add_child(a)
	a.global_position = pos
	a.finished.connect(a.queue_free)
	a.play()

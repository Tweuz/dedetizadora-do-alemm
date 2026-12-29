extends Node3D
## O Observador (Vigília): figura humana pálida, parada, que só olha. SÓ VISUAL: quem decide onde ele
## aparece e o que acontece depois (luzes piscarem etc.) é a lógica (ponto_observador, outro Claude).
##   - Corpo: o mesmo modelo do padre (Père Matthieu), com pele/roupa de defunto (shader próprio:
##     sem cor, puxado para o cinza-azulado, um pouco translúcido nas bordas).
##   - Não anda. Fica em pé, quase imóvel (clipe em_pe bem lento).
##   - A cabeça vira DEVAGAR até o jogador local (câmera) quando ele está a menos de 25 m
##     (LookAtModifier3D no osso "cabeca", limite de 65 graus).
##   - desvanecer(duracao): some devagar (some com tremidas no fim) e emite "sumiu".
##   - aparecer(): volta (para reaproveitar o nó).
##   - encarar(pos_alvo): contrato com a lógica (noite.gd): vira o CORPO de frente para o ponto (o jogador
##     alvo, na hora em que aparece). A cabeça segue o jogador local se ele estiver a < 25 m; senão olha o ponto.

signal sumiu

const CENA := "res://assets/padre/padre.glb"
const ESCALA := 0.95
const ALCANCE_OLHAR := 25.0
const VEL_VIRAR := 0.45          # rad/s de giro do alvo da cabeça (devagar)

var olhando := false            # true quando o jogador local está a menos de 25 m
var alvo: Node3D = null         # opcional: quem ele encara (sem isso, a câmera local = jogador local)
var _pos_encarar := Vector3.INF
var _modelo: Node3D
var _alvo: Node3D
var _olhar: LookAtModifier3D
var _mats: Array[ShaderMaterial] = []
var _alpha := 1.0
var _sumindo := false
var _tw: Tween
var _dir_atual := Vector3.FORWARD


func _ready() -> void:
	add_to_group("observador")
	var cena = load(CENA) if ResourceLoader.exists(CENA) else null
	if not (cena is PackedScene):
		push_warning("observador: modelo do padre não encontrado")
		return
	_modelo = (cena as PackedScene).instantiate() as Node3D
	_modelo.name = "Corpo"
	_modelo.rotation.y = PI          # o modelo olha para +Z; a frente aqui é -Z (igual ao resto do jogo)
	_modelo.scale = Vector3.ONE * ESCALA
	add_child(_modelo)
	_pele_de_defunto()
	var ap := _modelo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap and ap.has_animation("em_pe"):
		ap.get_animation("em_pe").loop_mode = Animation.LOOP_LINEAR
		ap.play("em_pe")
		ap.speed_scale = 0.25          # quase parado: só um balanço
	_alvo = Node3D.new()
	_alvo.name = "AlvoOlhar"
	add_child(_alvo)
	_alvo.position = Vector3(0, 1.75, -3.0)
	var esqs := _modelo.find_children("*", "Skeleton3D", true, false)
	if not esqs.is_empty():
		var sk := esqs[0] as Skeleton3D
		_olhar = LookAtModifier3D.new()
		_olhar.name = "OlharCabeca"
		_olhar.bone_name = "cabeca"
		_olhar.forward_axis = SkeletonModifier3D.BONE_AXIS_PLUS_Z
		_olhar.primary_rotation_axis = Vector3.AXIS_Y
		_olhar.use_angle_limitation = true
		_olhar.symmetry_limitation = true
		_olhar.primary_limit_angle = deg_to_rad(130.0)   # +-65 graus (mais que isso o pescoço torce)
		_olhar.primary_damp_threshold = 0.8
		_olhar.secondary_limit_angle = deg_to_rad(70.0)
		_olhar.duration = 0.0               # o giro lento é feito no alvo (VEL_VIRAR)
		_olhar.influence = 0.0
		sk.add_child(_olhar)
		_olhar.target_node = _olhar.get_path_to(_alvo)
	_dir_atual = -global_basis.z


func _process(delta: float) -> void:
	if _olhar == null:
		return
	var quem: Node3D = alvo if is_instance_valid(alvo) else get_viewport().get_camera_3d()
	var cabeca := global_position + Vector3(0, 1.75, 0)
	var quer_influencia := 0.0
	var dir_alvo := -global_basis.z
	if quem and not _sumindo:
		var d := quem.global_position - cabeca
		if d.length() < ALCANCE_OLHAR:
			quer_influencia = 1.0
			dir_alvo = d.normalized()
	olhando = quer_influencia > 0.5     # só o jogador local a < 25 m conta
	if quer_influencia == 0.0 and _pos_encarar != Vector3.INF and not _sumindo:
		var d2 := _pos_encarar + Vector3(0, 1.6, 0) - cabeca
		if d2.length() > 0.2:
			quer_influencia = 1.0
			dir_alvo = d2.normalized()
	# gira a direção do olhar devagar (sem estalo), e liga a influência devagar também
	var ang := _dir_atual.angle_to(dir_alvo)
	if ang > 0.0001:
		var passo := minf(1.0, VEL_VIRAR * delta / ang)
		_dir_atual = _dir_atual.slerp(dir_alvo, passo).normalized()
	_alvo.global_position = cabeca + _dir_atual * 3.0
	_olhar.influence = move_toward(_olhar.influence, quer_influencia, delta * 0.4)


## Contrato com noite.gd: vira o corpo de frente para o ponto (frente = -Z) e guarda o ponto para a cabeça.
func encarar(pos_alvo: Vector3) -> void:
	_pos_encarar = pos_alvo
	var d := pos_alvo - global_position if is_inside_tree() else pos_alvo - position
	d.y = 0.0
	if d.length() > 0.1:
		rotation.y = atan2(-d.x, -d.z)
		_dir_atual = -Basis(Vector3.UP, rotation.y).z


## Some devagar em `duracao` segundos (no fim tremula, como imagem falhando) e emite "sumiu".
func desvanecer(duracao: float = 2.5) -> void:
	if _sumindo:
		return
	_sumindo = true
	_translucido(true)
	if _tw and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	_tw.tween_method(_definir_alpha, _alpha, 0.0, maxf(duracao, 0.05)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tw.tween_callback(_terminou)


func aparecer() -> void:
	if _tw and _tw.is_valid():
		_tw.kill()
	_sumindo = false
	visible = true
	_definir_alpha(1.0)
	_translucido(false)


func _terminou() -> void:
	if not is_instance_valid(self):
		return
	visible = false
	sumiu.emit()


func _definir_alpha(a: float) -> void:
	_alpha = a
	# tremida: no último terço some e volta em pulsos curtos
	var t := Time.get_ticks_msec() * 0.001
	var tremida := 1.0
	if a < 0.4:
		tremida = 0.55 + 0.45 * signf(sin(t * 37.0) + sin(t * 23.0) * 0.6)
	for m in _mats:
		m.set_shader_parameter("alpha", clampf(a * tremida, 0.0, 1.0))


func _translucido(sim: bool) -> void:
	# só usa o passe transparente enquanto some (opaco é mais barato e não tem problema de ordem)
	for m in _mats:
		m.shader = _shader(sim)


## Troca os materiais do modelo por um de defunto: sem cor, cinza-azulado, um pouco brilhante nas bordas.
func _pele_de_defunto() -> void:
	for mi in _modelo.find_children("*", "MeshInstance3D", true, false):
		var malha := (mi as MeshInstance3D).mesh
		if malha == null:
			continue
		for s in malha.get_surface_count():
			var orig := malha.surface_get_material(s)
			var tex: Texture2D = null
			if orig is BaseMaterial3D:
				tex = (orig as BaseMaterial3D).albedo_texture
			var sm := ShaderMaterial.new()
			sm.shader = _shader(false)
			if tex:
				sm.set_shader_parameter("tex", tex)
				sm.set_shader_parameter("usa_tex", true)
			_mats.append(sm)
			(mi as MeshInstance3D).set_surface_override_material(s, sm)


static var _sh_opaco: Shader
static var _sh_transp: Shader

static func _shader(transp: bool) -> Shader:
	if transp and _sh_transp:
		return _sh_transp
	if not transp and _sh_opaco:
		return _sh_opaco
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode %s;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform bool usa_tex = false;
uniform float alpha = 1.0;
uniform vec3 palido = vec3(0.42, 0.44, 0.47);
void fragment() {
	vec3 c = usa_tex ? texture(tex, UV).rgb : vec3(0.5);
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	// sem cor, puxado para o cinza-azulado de defunto; o escuro (batina) fica cinza-chumbo
	vec3 cor = palido * (0.28 + 0.8 * l);
	float borda = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = cor;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	EMISSION = vec3(0.05, 0.06, 0.08) * borda;   // contorno fraco, aparece no escuro
	%s
}
""" % ["depth_draw_always, cull_back" if transp else "cull_back", "ALPHA = alpha;" if transp else ""]
	if transp:
		_sh_transp = sh
	else:
		_sh_opaco = sh
	return sh

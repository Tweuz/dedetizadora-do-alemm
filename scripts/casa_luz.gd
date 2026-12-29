extends Node3D
## Luz da casa de velório: quase tudo escuro, poucas luzes pequenas e quentes (velas, lampiões, uma
## lâmpada no porão, a fornalha). Criado pela casa (filho "Luzes").
##
## - Grupo "luz_piscar": a luz principal de cada cômodo (meta "comodo"). A lógica pisca/apaga essas.
## - Sombras: meta "sombra_base" (configuracoes.aplicar_ao_vivo liga/desliga com a opção Sombras).
##   Baixo: nenhuma; Médio: só as 3 que mais importam; Alto: as 7 principais. Lua com sombra do Médio pra cima.
## - Sem LightmapGI: a casa é montada por código na hora, e o LightmapGI só assa no editor.
## - Ambiente (fundo, luz ambiente baixíssima, névoa leve) só se a cena ainda não tiver WorldEnvironment.

const Config := preload("res://scripts/configuracoes.gd")

const QUENTE := Color(1.0, 0.62, 0.32)
const VELA := Color(1.0, 0.55, 0.25)
const LAMPADA := Color(1.0, 0.82, 0.55)
const FORNALHA := Color(1.0, 0.32, 0.08)

# [nome, cômodo, posição, cor, energia, alcance, sombra (0 nunca, 1 Médio+, 2 só Alto), tipo, principal?]
const LUZES := [
	["hall_vela", "hall", Vector3(1.6, 1.32, 0.6), VELA, 1.1, 6.5, 1, "chama", true],
	["sala_lampiao", "sala", Vector3(-4.7, 0.78, 3.95), QUENTE, 1.0, 6.5, 2, "chama", true],
	["capela_altar", "capela", Vector3(5.0, 1.9, -5.25), VELA, 1.5, 9.0, 1, "chama", true],
	["capela_castical_o", "capela", Vector3(3.55, 1.68, -1.8), VELA, 0.55, 4.5, 0, "chama", false],
	["capela_castical_l", "capela", Vector3(6.45, 1.68, -1.8), VELA, 0.55, 4.5, 0, "chama", false],
	["cozinha_vela", "cozinha", Vector3(-5.0, 0.98, -2.45), VELA, 0.7, 5.0, 2, "chama", true],
	["q_casal_lampiao", "q_casal", Vector3(-6.38, 4.56, 0.32), QUENTE, 0.8, 5.5, 2, "chama", true],
	["q_falecido_lampiao", "q_falecido", Vector3(2.42, 5.05, 1.62), QUENTE, 0.65, 5.0, 0, "chama", true],
	["corredor_cima_lampiao", "corredor_cima", Vector3(1.68, 4.33, 4.8), QUENTE, 0.6, 5.0, 0, "chama", true],
	["porao_lampada", "porao", Vector3(0.0, -0.62, 2.0), LAMPADA, 0.9, 7.5, 1, "lampada", true],
	["cripta_velas", "cripta", Vector3(-5.0, -1.72, -5.3), VELA, 0.6, 5.0, 2, "chama", true],
	["cripta_chao", "cripta", Vector3(-5.6, -2.72, -1.5), VELA, 0.4, 3.5, 0, "chama", false],
	["caldeira_fornalha", "caldeira", Vector3(4.9, -2.45, -2.4), FORNALHA, 1.1, 6.0, 2, "fornalha", true],
	["varanda_lanterna", "varanda", Vector3(-0.5, 0.36, 6.6), QUENTE, 0.45, 4.0, 0, "chama", true],
]

var luzes: Array[OmniLight3D] = []
var _base: Array[float] = []
var _tipo: Array[String] = []
var _fase: Array[float] = []
var _rng := RandomNumberGenerator.new()
var _chamas: Array[MeshInstance3D] = []
var _bulbo: StandardMaterial3D
var _queda: Array[float] = []    # lâmpada: tempo restante de uma falha


func _ready() -> void:
	_rng.seed = 2905
	add_to_group("qualidade_ao_vivo")
	var casa := get_parent()
	for d in LUZES:
		_criar(d)
	_chamas_visuais(casa.get("velas") if casa else [])
	_lampada_fio()
	_neblina_quintal()
	if not (casa and casa.has_meta("sem_ambiente")) and _sem_ambiente():
		_ambiente()
	aplicar_qualidade()


func _criar(d: Array) -> void:
	var l := OmniLight3D.new()
	l.name = d[0]
	l.position = d[2]
	l.light_color = d[3]
	l.light_energy = d[4] * 0.8
	l.omni_range = d[5]
	l.omni_attenuation = 1.4
	l.light_specular = 0.35
	l.shadow_bias = 0.06
	l.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID   # 2 passes em vez de 6 (cubo)
	l.shadow_normal_bias = 1.5
	l.distance_fade_enabled = true
	l.distance_fade_begin = 22.0
	l.distance_fade_length = 6.0
	l.distance_fade_shadow = 14.0
	l.set_meta("sombra_nivel", d[6])
	l.set_meta("comodo", d[1])
	add_child(l)
	if d[8]:
		l.add_to_group("luz_piscar")
	luzes.append(l)
	_base.append(d[4] * 0.8)
	_tipo.append(d[7])
	_fase.append(_rng.randf() * 100.0)
	_queda.append(0.0)


## Sombras por qualidade (chamado ao montar e quando a opção muda: grupo "qualidade_ao_vivo").
func aplicar_qualidade() -> void:
	Config.carregar()
	for l in luzes:
		var nivel: int = l.get_meta("sombra_nivel")
		var quer := nivel == 1 and Config.qualidade >= 1 or nivel == 2 and Config.qualidade >= 2
		l.set_meta("sombra_base", quer)
		l.shadow_enabled = quer and Config.sombras
	var lua := get_node_or_null("Lua") as DirectionalLight3D
	if lua:
		# dentro da casa a sombra da lua quase não aparece: só no Alto
		lua.set_meta("sombra_base", Config.qualidade >= 2)
		lua.shadow_enabled = Config.qualidade >= 2 and Config.sombras
	var we := get_node_or_null("AmbienteCasa") as WorldEnvironment
	if we:
		we.environment.ssao_enabled = Config.efeitos and Config.qualidade >= 2


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for i in luzes.size():
		var l := luzes[i]
		if not l.visible:
			continue
		# a lógica (noite.gd) pisca/apaga com um Tween em light_energy: não brigar com ele
		if l.has_meta("noite_tw"):
			var tw = l.get_meta("noite_tw")
			if tw is Tween and (tw as Tween).is_running():
				continue
		var b := _base[i] * (l.get_meta("fator", 1.0) as float)
		match _tipo[i]:
			"chama":
				var f := _fase[i]
				var n := sin(t * 7.3 + f) * 0.05 + sin(t * 13.1 + f * 1.7) * 0.04 + sin(t * 2.1 + f) * 0.04
				l.light_energy = b * (1.0 + n)
			"fornalha":
				var f2 := _fase[i]
				l.light_energy = b * (0.85 + 0.15 * sin(t * 1.3 + f2) + 0.06 * sin(t * 5.7 + f2))
			"lampada":
				# fica firme e de vez em quando falha (zumbido do fio velho)
				if _queda[i] > 0.0:
					_queda[i] -= delta
					l.light_energy = b * (0.15 if fmod(t * 23.0, 1.0) < 0.5 else 0.7)
				else:
					l.light_energy = b
					if _rng.randf() < delta * 0.06:
						_queda[i] = _rng.randf_range(0.08, 0.5)
	for c in _chamas:
		if c.visible:
			var s := 1.0 + sin(t * 11.0 + c.position.x * 7.0) * 0.08
			c.scale = Vector3(s, s * (1.0 + sin(t * 17.0 + c.position.z * 5.0) * 0.1), s)


## Chamas pequenas (só visuais) em cada vela e em cada luz de chama.
func _chamas_visuais(velas: Array) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _textura_chama()
	mat.albedo_color = Color(1.6, 1.05, 0.55)
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.07)
	q.material = mat
	var pontos: Array = velas.duplicate()
	for d in LUZES:
		if d[7] == "chama" and d[0].ends_with("lampiao") or d[0] == "varanda_lanterna":
			pontos.append(d[2] - Vector3(0, 0.12, 0))
	for p in pontos:
		var m := MeshInstance3D.new()
		m.mesh = q
		m.position = p + Vector3(0, 0.025, 0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_chamas.append(m)


## Apaga ou acende as velas de um cômodo (o chamado das velas apaga a capela, noite.gd). `area` = planta do cômodo.
func velas_do_comodo(comodo: String, area: Rect2, acesas: bool) -> void:
	for l in luzes:
		if l.get_meta("comodo") == comodo:
			l.visible = acesas
	for c in _chamas:
		if c.position.y > 0.0 and c.position.y < 3.3 and area.has_point(Vector2(c.position.x, c.position.z)):
			c.visible = acesas


## Lâmpada do porão (o chamado dos fusíveis apaga, chamados_visual.gd).
func lampada(acesa: bool) -> void:
	for l in luzes:
		if l.name == "porao_lampada":
			l.visible = acesa
	_bulbo.emission_enabled = acesa
	_bulbo.albedo_color = Color(1.0, 0.9, 0.7) if acesa else Color(0.12, 0.11, 0.1)


## Uma chama igual às da casa, para pôr em outro nó.
func nova_chama() -> MeshInstance3D:
	return _chamas[0].duplicate() as MeshInstance3D


func _textura_chama() -> Texture2D:
	var w := 32
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var u := (x + 0.5) / w * 2.0 - 1.0
			var v := (y + 0.5) / h          # 0 = topo
			var larg := 0.15 + 0.85 * pow(v, 0.6) * (1.0 - smoothstep(0.75, 1.0, v))
			var a := clampf(1.0 - absf(u) / maxf(larg, 0.01), 0.0, 1.0)
			a = pow(a, 1.5) * smoothstep(0.0, 0.25, v) * (1.0 - smoothstep(0.88, 1.0, v))
			var nucleo := clampf(1.0 - absf(u) / maxf(larg * 0.4, 0.01), 0.0, 1.0) * smoothstep(0.45, 0.85, v)
			img.set_pixel(x, y, Color(1.0, 0.7 + 0.3 * nucleo, 0.35 + 0.6 * nucleo, a))
	return ImageTexture.create_from_image(img)


## Lâmpada pelada do porão: fio, bocal e bulbo que brilha.
func _lampada_fio() -> void:
	var p: Vector3 = LUZES[9][2]
	var fio := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.006
	cm.bottom_radius = 0.006
	cm.height = 0.5
	cm.radial_segments = 4
	fio.mesh = cm
	var preto := StandardMaterial3D.new()
	preto.albedo_color = Color(0.03, 0.03, 0.03)
	fio.material_override = preto
	fio.position = p + Vector3(0, 0.33, 0)
	add_child(fio)
	var bulbo := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.045
	sm.height = 0.1
	sm.radial_segments = 10
	sm.rings = 6
	bulbo.mesh = sm
	var em := StandardMaterial3D.new()
	em.albedo_color = Color(1.0, 0.9, 0.7)
	em.emission_enabled = true
	em.emission = LAMPADA
	em.emission_energy_multiplier = 3.0
	bulbo.material_override = em
	_bulbo = em
	bulbo.position = p
	bulbo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bulbo)


## Neblina baixa barata no quintal e na frente: placas transparentes rente ao chão (sem volumétrica).
func _neblina_quintal() -> void:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var ruido := FastNoiseLite.new()
	ruido.seed = 77
	ruido.frequency = 0.035
	ruido.fractal_octaves = 3
	for y in 128:
		for x in 128:
			var n := ruido.get_noise_2d(x, y) * 0.5 + 0.5
			var borda := minf(minf(x, 127 - x), minf(y, 127 - y)) / 30.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(n * 1.4 - 0.35, 0.0, 1.0) * clampf(borda, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.55, 0.6, 0.7, 0.22)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	mat.disable_receive_shadows = true
	var placas := [
		[Vector3(-4.5, 0.25, -10.0), Vector2(9, 8)], [Vector3(4.5, 0.35, -10.5), Vector2(9, 7)],
		[Vector3(0, 0.3, 8.2), Vector2(18, 4)], [Vector3(-8.8, 0.3, 0), Vector2(1.6, 12)],
		[Vector3(8.8, 0.3, 0), Vector2(1.6, 12)], [Vector3(-2, 0.55, -11.5), Vector2(10, 5)],
	]
	for p in placas:
		var m := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = p[1]
		pm.material = mat
		m.mesh = pm
		m.position = p[0]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.name = "Neblina"
		add_child(m)


func _sem_ambiente() -> bool:
	var raiz := get_tree().root if is_inside_tree() else null
	return raiz != null and raiz.find_children("*", "WorldEnvironment", true, false).is_empty()


func _ambiente() -> void:
	var we := WorldEnvironment.new()
	we.name = "AmbienteCasa"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.006, 0.007, 0.012)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.45, 0.6)
	env.ambient_light_energy = 0.025
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.025, 0.03, 0.04)
	env.fog_density = 0.018
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.9
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 0.85
	env.adjustment_enabled = true
	env.adjustment_brightness = Config.brilho
	env.ssao_enabled = Config.efeitos and Config.qualidade >= 2
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	we.environment = env
	we.set_meta("ssao_so_alto", true)
	add_child(we)
	var lua := DirectionalLight3D.new()
	lua.name = "Lua"
	lua.light_color = Color(0.55, 0.65, 1.0)
	lua.light_energy = 0.09
	lua.rotation_degrees = Vector3(-38, 35, 0)
	lua.shadow_enabled = true
	lua.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	lua.directional_shadow_max_distance = 30.0
	lua.light_specular = 0.2
	add_child(lua)

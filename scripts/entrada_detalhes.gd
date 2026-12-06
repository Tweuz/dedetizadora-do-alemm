extends Node3D
# ==============================================================================
# ENTRADA DO CEMITÉRIO (só visual, igual em todos os PCs: semente fixa)
# Árvores mortas de galho torto, neblina baixa, corvos (pousados e voando),
# nome no arco do portão, duas estátuas de anjo chorando, caminho de lajes.
# Criado pelo abertura.gd. Portão em z 35, pilares em x ±2,6; a estrada vai de
# z 35 a 93 e o jogador anda entre x -5,8 e 5,8.
# ==============================================================================

const Texturas := preload("res://scripts/texturas.gd")

const NOME_CEMITERIO := "CEMITÉRIO SÃO LÁZARO"

var _rng := RandomNumberGenerator.new()
var _mat_casca: StandardMaterial3D
var _mat_pedra: StandardMaterial3D
var _mat_corvo: StandardMaterial3D
var _pontas: Array[Vector3] = []   # pontas de galho onde corvo pode pousar
var _corvos_voando: Array = []      # [no, centro, raio, altura, vel, fase, asa_e, asa_d]
var _corvos_pousados: Array = []    # [cabeca, proximo_giro]
var _t := 0.0
# grasnado (audio/corvo_N.ogg): de tempos em tempos um corvo pousado grasna
const SONS_CORVO := ["res://audio/corvo_1.ogg", "res://audio/corvo_2.ogg", "res://audio/corvo_3.ogg"]
const VOLUME_CORVO_DB := -5.0
var _vozes_corvo: Array[AudioStreamPlayer3D] = []
var _prox_grasnado := 4.0

func _ready() -> void:
	_rng.seed = 353535
	_mat_casca = StandardMaterial3D.new()
	_mat_casca.albedo_color = Color(0.1, 0.085, 0.075)
	_mat_casca.roughness = 1.0
	if Texturas.aplicar(_mat_casca, "casca", 1.0):
		_mat_casca.albedo_color = Color(0.26, 0.23, 0.22)
	_mat_pedra = StandardMaterial3D.new()
	_mat_pedra.albedo_color = Color(0.5, 0.5, 0.52)
	_mat_pedra.roughness = 1.0
	if Texturas.aplicar(_mat_pedra, "pedra", 1.2):
		_mat_pedra.albedo_color = Color(0.62, 0.63, 0.66)
	_mat_corvo = StandardMaterial3D.new()
	_mat_corvo.albedo_color = Color(0.035, 0.035, 0.045)
	_mat_corvo.roughness = 0.45
	_mat_corvo.metallic_specular = 0.7

	_arvores_mortas()
	_nome_no_arco()
	_estatuas()
	_lajes()
	_neblina()
	_corvos()
	_vultos()

# ------------------------------------------------------------------------------
# ÁRVORES MORTAS: tronco torto + galhos que se dividem, sem folha (~400 tri)
# ------------------------------------------------------------------------------
# Duas fileiras, uma de cada lado da estrada, em cima da parede invisível do corredor
# (x ±6,2): ficam fora do caminho do jogador e do padre, longe dos postes (x ±3,8) e
# com espaço livre na floresta em volta (abertura.gd lê esta lista). Os bilhetes
# "pregados na árvore" de abertura.gd ficam nas árvores de z 51 (esquerda) e 69 (direita).
const X_FILEIRA := 6.2
const ARVORES := [
	# x, z, altura, colisão (não precisa: já estão dentro da parede invisível)
	[-X_FILEIRA, 39.5, 6.8, false], [X_FILEIRA, 45.0, 7.2, false],
	[-X_FILEIRA, 51.0, 6.4, false], [X_FILEIRA, 57.0, 7.0, false],
	[-X_FILEIRA, 62.5, 7.4, false], [X_FILEIRA, 69.0, 6.6, false],
	[-X_FILEIRA, 75.0, 6.9, false], [X_FILEIRA, 81.0, 7.3, false],
	[-X_FILEIRA, 87.0, 6.5, false], [X_FILEIRA, 88.5, 6.8, false],
]

func _arvores_mortas() -> void:
	var malhas: Array[Mesh] = []
	var pontas_tipo: Array = []
	for i in range(4):
		_pontas.clear()
		malhas.append(_malha_arvore(1.0, i))
		pontas_tipo.append(_pontas.duplicate())
	var todas_pontas: Array[Vector3] = []
	for k in range(ARVORES.size()):
		var a = ARVORES[k]
		var alt: float = a[2]
		var esc: float = alt / 6.5
		var giro: float = _rng.randf() * TAU
		var tipo: int = k % 4
		var mi := MeshInstance3D.new()
		mi.name = "ArvoreMorta%d" % k
		mi.mesh = malhas[tipo]
		mi.position = Vector3(a[0], -0.05, a[1])
		mi.rotation.y = giro
		mi.scale = Vector3.ONE * esc
		add_child(mi)
		if a[3]:
			var corpo := StaticBody3D.new()
			corpo.position = mi.position + Vector3(0, 1.2, 0)
			var col := CollisionShape3D.new()
			var cil := CylinderShape3D.new()
			cil.radius = 0.28 * esc
			cil.height = 2.4
			col.shape = cil
			corpo.add_child(col)
			add_child(corpo)
		# pontas de galho (lugar de corvo pousar)
		for p in pontas_tipo[tipo]:
			todas_pontas.append(mi.transform * p)
	_pontas = todas_pontas

# Vultos (scripts/olhos_espiando.gd) nas últimas árvores de cada lado (as mais longe
# da van, perto do portão): o único lugar da floresta com olhos, e sempre com corpo.
func _vultos() -> void:
	var ultimas := {}
	for k in range(ARVORES.size()):
		var a = ARVORES[k]
		var lado: float = signf(a[0])
		if not ultimas.has(lado) or a[1] < ARVORES[ultimas[lado]][1]:
			ultimas[lado] = k
	var lista: Array = []
	for lado in ultimas:
		lista.append(get_node("ArvoreMorta%d" % ultimas[lado]))
	var esp := Node3D.new()
	esp.set_script(preload("res://scripts/olhos_espiando.gd"))
	esp.set("arvores", lista)
	add_child(esp)

func _malha_arvore(_esc: float, variante: int) -> Mesh:
	var r := RandomNumberGenerator.new()
	r.seed = 4400 + variante * 17
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# tronco: 5 pedaços que afinam e entortam
	var pos := Vector3.ZERO
	var dir := Vector3.UP
	var raio := 0.3
	var alt_tronco := 3.4 + r.randf() * 0.8
	var seg := alt_tronco / 5.0
	for i in range(5):
		dir = (dir + Vector3(r.randf_range(-0.05, 0.05), 0, r.randf_range(-0.05, 0.05))).normalized()   # em pé (antes ±0,25: tortas demais)
		var fim := pos + dir * seg
		var r_fim := raio * 0.82
		_tubo(st, pos, fim, raio * (1.35 if i == 0 else 1.0), r_fim)
		pos = fim
		raio = r_fim
		# galhos principais a partir do 3º pedaço
		if i >= 2:
			var n_galhos := 1 if i < 4 else 3
			for g in range(n_galhos):
				var ang := r.randf() * TAU
				var gd := (Vector3(cos(ang), 0, sin(ang)) * 0.9 + Vector3.UP * r.randf_range(0.35, 0.9)).normalized()
				_galho(st, r, pos, gd, raio * 0.75, 1.3 + r.randf() * 0.6, 2)
	# raízes saindo do chão
	for k in range(4):
		var ang := TAU * k / 4.0 + r.randf() * 0.6
		var rd := Vector3(cos(ang), -0.35, sin(ang)).normalized()
		_tubo(st, Vector3(0, 0.3, 0), Vector3(0, 0.3, 0) + rd * 0.9, 0.16, 0.03)
	st.generate_normals()
	var m := st.commit()
	m.surface_set_material(0, _mat_casca)
	return m

func _galho(st: SurfaceTool, r: RandomNumberGenerator, ini: Vector3, dir: Vector3, raio: float, comp: float, nivel: int) -> void:
	var pos := ini
	var d := dir
	var partes := 3
	for i in range(partes):
		# galho torto: muda de direção a cada pedaço, cai um pouco no fim
		d = (d + Vector3(r.randf_range(-0.45, 0.45), r.randf_range(-0.25, 0.3), r.randf_range(-0.45, 0.45))).normalized()
		var fim := pos + d * (comp / partes)
		var r_fim := raio * 0.62
		_tubo(st, pos, fim, raio, r_fim)
		pos = fim
		raio = r_fim
		if nivel > 0 and i == 1:
			for k in range(2):
				var lado := d.cross(Vector3.UP).normalized() * (1.0 if k == 0 else -1.0)
				_galho(st, r, pos, (d + lado * 0.9 + Vector3.UP * 0.2).normalized(), raio * 0.8, comp * 0.55, nivel - 1)
	if nivel == 2:
		_pontas.append(pos)

func _tubo(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float) -> void:
	var eixo := (b - a).normalized()
	var ref := Vector3.UP if absf(eixo.y) < 0.95 else Vector3.RIGHT
	var u := eixo.cross(ref).normalized()
	var v := eixo.cross(u).normalized()
	var lados := 5
	for i in range(lados):
		var a0 := TAU * i / lados
		var a1 := TAU * (i + 1) / lados
		var o0 := u * cos(a0) + v * sin(a0)
		var o1 := u * cos(a1) + v * sin(a1)
		var p0 := a + o0 * ra
		var p1 := a + o1 * ra
		var q0 := b + o0 * rb
		var q1 := b + o1 * rb
		st.add_vertex(p0); st.add_vertex(q0); st.add_vertex(q1)
		st.add_vertex(p0); st.add_vertex(q1); st.add_vertex(p1)

# ------------------------------------------------------------------------------
# NOME NO ARCO DO PORTÃO (letras de ferro, dos dois lados)
# ------------------------------------------------------------------------------
func _nome_no_arco() -> void:
	var fonte := SystemFont.new()
	fonte.font_names = PackedStringArray(["Georgia", "Times New Roman", "Liberation Serif", "DejaVu Serif", "serif"])
	fonte.font_weight = 700
	for lado in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = NOME_CEMITERIO
		l.font = fonte
		l.font_size = 64
		l.pixel_size = 0.0042
		l.outline_size = 10
		l.outline_modulate = Color(0.02, 0.015, 0.01)
		l.modulate = Color(0.42, 0.33, 0.26)   # ferro enferrujado
		l.shaded = true
		l.double_sided = false
		l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		l.position = Vector3(0, 2.82, 35.0 + 0.05 * lado)
		l.rotation.y = 0.0 if lado > 0 else PI
		l.name = "NomeArco"
		add_child(l)
	# chapa de ferro atrás das letras
	var ferro := StandardMaterial3D.new()
	ferro.albedo_color = Color(0.2, 0.17, 0.15)
	ferro.roughness = 0.8
	Texturas.aplicar(ferro, "ferro", 0.6)
	var b := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(3.6, 0.34, 0.03)
	b.mesh = bm
	b.material_override = ferro
	b.position = Vector3(0, 2.82, 35.0)
	add_child(b)

# ------------------------------------------------------------------------------
# ESTÁTUAS: anjo de pedra chorando (mãos no rosto, asas fechadas), um de cada
# lado do portão, por dentro da estrada.
# ------------------------------------------------------------------------------
func _estatuas() -> void:
	for lado in [-1.0, 1.0]:
		var raiz := Node3D.new()
		raiz.name = "Anjo"
		raiz.position = Vector3(4.35 * lado, 0, 36.4)
		raiz.rotation.y = 0.45 * lado   # vira um pouco para a estrada
		add_child(raiz)
		_anjo(raiz)
		var corpo := StaticBody3D.new()
		corpo.position = raiz.position + Vector3(0, 1.1, 0)
		var col := CollisionShape3D.new()
		var cx := BoxShape3D.new()
		cx.size = Vector3(1.1, 2.2, 1.1)
		col.shape = cx
		corpo.add_child(col)
		add_child(corpo)

func _anjo(raiz: Node3D) -> void:
	# duas listas: primitivas prontas (append_from) e triângulos feitos à mão
	# (misturar as duas na mesma SurfaceTool estraga o formato dos vértices)
	var sp := SurfaceTool.new()
	sp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# pedestal em degraus
	_caixa_st(sp, Vector3(0, 0.15, 0), Vector3(1.0, 0.3, 1.0))
	_caixa_st(sp, Vector3(0, 0.5, 0), Vector3(0.78, 0.4, 0.78))
	_caixa_st(sp, Vector3(0, 0.75, 0), Vector3(0.9, 0.1, 0.9))
	# túnica: tronco de cone (8 lados)
	_cone_st(st, Vector3(0, 0.8, 0), Vector3(0, 1.95, 0), 0.34, 0.17, 8)
	# ombros e cabeça baixa (inclinada para frente: chorando)
	_cone_st(st, Vector3(0, 1.88, 0.0), Vector3(0, 2.02, 0.02), 0.22, 0.12, 8)
	_esfera_st(sp, Vector3(0, 2.13, 0.09), Vector3(0.11, 0.13, 0.11))
	# braços dobrados com as mãos no rosto
	for s in [-1.0, 1.0]:
		var ombro := Vector3(0.19 * s, 1.88, 0.0)
		var cotovelo := Vector3(0.2 * s, 1.68, 0.2)
		var mao := Vector3(0.06 * s, 2.08, 0.19)
		_cone_st(st, ombro, cotovelo, 0.055, 0.045, 5)
		_cone_st(st, cotovelo, mao, 0.045, 0.035, 5)
		_esfera_st(sp, mao, Vector3(0.045, 0.06, 0.035))
		# asa fechada: folha curva atrás das costas, ponta perto do chão
		var base := Vector3(0.1 * s, 1.95, -0.12)
		var pontos := [
			base, base + Vector3(0.28 * s, 0.32, -0.1), base + Vector3(0.36 * s, -0.2, -0.16),
			base + Vector3(0.26 * s, -0.85, -0.12), base + Vector3(0.1 * s, -1.05, -0.08),
		]
		for k in range(1, pontos.size() - 1):
			_tri_grosso(st, pontos[0], pontos[k], pontos[k + 1], Vector3(0, 0, -0.03))
	# auréola quebrada? não: cabeça coberta por um véu (mais triste)
	_cone_st(st, Vector3(0, 2.07, 0.06), Vector3(0, 2.27, 0.1), 0.15, 0.05, 8)
	st.generate_normals()
	var m := st.commit()
	sp.commit(m)
	var mat := _mat_pedra.duplicate() as StandardMaterial3D
	mat.albedo_color = mat.albedo_color * Color(0.85, 0.9, 0.85)  # pedra com limo
	m.surface_set_material(0, mat)
	m.surface_set_material(1, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	raiz.add_child(mi)

func _caixa_st(st: SurfaceTool, c: Vector3, t: Vector3) -> void:
	var b := BoxMesh.new()
	b.size = t
	st.append_from(b, 0, Transform3D(Basis(), c))

func _esfera_st(st: SurfaceTool, c: Vector3, esc: Vector3) -> void:
	var e := SphereMesh.new()
	e.radius = 1.0
	e.height = 2.0
	e.radial_segments = 8
	e.rings = 4
	st.append_from(e, 0, Transform3D(Basis().scaled(esc), c))

func _cone_st(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, lados: int) -> void:
	var eixo := (b - a).normalized()
	var ref := Vector3.FORWARD if absf(eixo.z) < 0.95 else Vector3.RIGHT
	var u := eixo.cross(ref).normalized()
	var v := eixo.cross(u).normalized()
	for i in range(lados):
		var a0 := TAU * i / lados
		var a1 := TAU * (i + 1) / lados
		var o0 := u * cos(a0) + v * sin(a0)
		var o1 := u * cos(a1) + v * sin(a1)
		st.add_vertex(a + o0 * ra); st.add_vertex(b + o0 * rb); st.add_vertex(b + o1 * rb)
		st.add_vertex(a + o0 * ra); st.add_vertex(b + o1 * rb); st.add_vertex(a + o1 * ra)
		# tampa de cima
		st.add_vertex(b); st.add_vertex(b + o1 * rb); st.add_vertex(b + o0 * rb)

func _tri_grosso(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, esp: Vector3) -> void:
	# dois lados (frente e verso) para a asa não sumir de costas
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	st.add_vertex(a + esp); st.add_vertex(c + esp); st.add_vertex(b + esp)

# ------------------------------------------------------------------------------
# LAJES DE PEDRA GASTAS no fim da estrada, até o portão (sem colisão: 3 cm)
# ------------------------------------------------------------------------------
func _lajes() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := 35.5
	while z < 47.0:
		var x := -1.6 - fmod(z * 1.37, 0.41)  # fileiras desencontradas
		while x < 1.7:
			# mais falhas quanto mais longe do portão (a estrada "engole" as lajes)
			var chance := remap(z, 35.5, 47.0, 0.95, 0.15)
			if _rng.randf() < chance:
				var tam := Vector3(_rng.randf_range(0.55, 0.85), 0.05, _rng.randf_range(0.45, 0.7))
				var giro := _rng.randf_range(-0.2, 0.2)
				var c := Vector3(x + _rng.randf_range(-0.08, 0.08), 0.02 + _rng.randf() * 0.012, z)
				var b := BoxMesh.new()
				b.size = tam
				st.append_from(b, 0, Transform3D(Basis(Vector3.UP, giro).rotated(Vector3.RIGHT, _rng.randf_range(-0.03, 0.03)), c))
			x += _rng.randf_range(0.72, 0.95)
		z += 0.72
	st.generate_normals()
	var m := st.commit()
	var mat := _mat_pedra.duplicate() as StandardMaterial3D
	mat.albedo_color = Color(0.3, 0.29, 0.28)
	m.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "LajesEntrada"
	mi.mesh = m
	add_child(mi)

# ------------------------------------------------------------------------------
# NEBLINA BAIXA: placas verticais com ruído que se move devagar. Somem perto
# da câmera e onde encostam no chão/objetos (sem borda reta). Barato: 1 shader.
# ------------------------------------------------------------------------------
const SHADER_NEBLINA := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;
uniform sampler2D ruido : repeat_enable, filter_linear;
uniform sampler2D tex_prof : hint_depth_texture, filter_linear;
uniform vec4 cor : source_color = vec4(0.44, 0.47, 0.43, 0.26);
uniform float desloc = 0.0;
void fragment() {
	vec2 uv = UV;
	float n1 = texture(ruido, uv * vec2(1.6, 0.8) + vec2(TIME * 0.015 + desloc, 0.0)).r;
	float n2 = texture(ruido, uv * vec2(0.9, 0.6) - vec2(TIME * 0.009, desloc)).r;
	float n = smoothstep(0.25, 0.85, n1 * n2 * 1.9);
	float borda = smoothstep(0.0, 0.25, uv.x) * smoothstep(1.0, 0.75, uv.x);
	float vert = smoothstep(0.0, 0.85, uv.y);          // mais densa embaixo
	float prof = texture(tex_prof, SCREEN_UV).r;
	vec4 vista = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, prof, 1.0);
	vista.xyz /= vista.w;
	float encosta = clamp((VERTEX.z - vista.z) / 1.2, 0.0, 1.0);
	float perto = smoothstep(1.5, 6.0, -VERTEX.z);
	ALBEDO = cor.rgb;
	ALPHA = cor.a * n * borda * vert * encosta * perto;
}
"""

func _neblina() -> void:
	var sh := Shader.new()
	sh.code = SHADER_NEBLINA
	var ruido := NoiseTexture2D.new()
	ruido.width = 128
	ruido.height = 128
	ruido.seamless = true
	var fn := FastNoiseLite.new()
	fn.seed = 77
	fn.frequency = 0.02
	fn.fractal_octaves = 3
	ruido.noise = fn
	var quad := QuadMesh.new()
	quad.size = Vector2(9.0, 2.2)
	# placas ao longo da estrada perto do portão e na beira da floresta
	var lugares := [
		[0.0, 39.0, 0.0], [-2.5, 43.5, 0.3], [2.8, 48.0, -0.2], [0.0, 53.0, 0.1],
		[-4.0, 37.5, 1.3], [4.2, 38.5, -1.4], [-5.0, 46.0, 1.5], [5.0, 50.0, -1.5],
		[-1.5, 58.0, 0.0], [2.0, 64.0, 0.2], [-9.0, 40.0, 0.4], [9.0, 41.0, -0.4],
	]
	for i in range(lugares.size()):
		var l = lugares[i]
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("ruido", ruido)
		mat.set_shader_parameter("desloc", float(i) * 0.37)
		var mi := MeshInstance3D.new()
		mi.name = "Neblina%d" % i
		mi.mesh = quad
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(l[0], 0.9, l[1])
		mi.rotation.y = l[2]
		add_child(mi)

# ------------------------------------------------------------------------------
# CORVOS: pousados no arco, nos pilares, no muro e nos galhos; alguns voando em
# círculo alto. Só visual (cada PC anima o seu).
# ------------------------------------------------------------------------------
func _corvos() -> void:
	var poleiros: Array = [
		[Vector3(-1.1, 3.2, 35.0), 0.3], [Vector3(0.55, 3.3, 35.0), -0.4],
		[Vector3(-2.25, 2.57, 35.35), 0.9], [Vector3(-6.5, 2.2, 35.0), 2.1],
		[Vector3(9.5, 2.2, 35.0), -1.2],
	]
	# 4 pontas de galho altas
	var altas := _pontas.duplicate()
	altas.sort_custom(func(a, b): return a.y > b.y)
	for i in range(mini(4, altas.size())):
		poleiros.append([altas[i * 3 % altas.size()], _rng.randf() * TAU])
	for p in poleiros:
		var c := _corvo(false)
		c.position = p[0]
		c.rotation.y = p[1]
		add_child(c)
		_corvos_pousados.append([c.get_node("Cabeca"), _rng.randf_range(1.0, 4.0)])
		if _vozes_corvo.size() < 4:
			var voz := AudioStreamPlayer3D.new()
			voz.name = "Grasnado"
			voz.position = Vector3(0, 0.25, 0)
			voz.unit_size = 7.0
			voz.max_distance = 55.0
			voz.volume_db = VOLUME_CORVO_DB
			preload("res://scripts/configuracoes.gd").garantir_barramentos()
			voz.bus = &"Musica"   # slider "Música e ambiente"
			voz.attenuation_filter_cutoff_hz = 6000.0
			c.add_child(voz)
			_vozes_corvo.append(voz)
	for i in range(4):
		var c := _corvo(true)
		add_child(c)
		_corvos_voando.append([c, Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(25, 45)),
			_rng.randf_range(5.0, 9.0), _rng.randf_range(13.0, 19.0), _rng.randf_range(0.25, 0.4) * (1 if i % 2 == 0 else -1),
			_rng.randf() * TAU, c.get_node("AsaE"), c.get_node("AsaD")])

func _corvo(voando: bool) -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "Corvo"
	var corpo := _parte(raiz, SphereMesh.new(), Vector3(0, 0.12, 0), Vector3(0.11, 0.1, 0.2))
	corpo.rotation.x = -0.35 if not voando else 0.0
	# cauda em leque
	var cauda := BoxMesh.new()
	cauda.size = Vector3(1, 1, 1)
	_parte(raiz, cauda, Vector3(0, 0.08 if not voando else 0.12, 0.2), Vector3(0.09, 0.015, 0.16)).rotation.x = 0.45 if not voando else 0.0
	# cabeça com bico
	var cab := Node3D.new()
	cab.name = "Cabeca"
	cab.position = Vector3(0, 0.23 if not voando else 0.14, -0.13 if not voando else -0.19)
	raiz.add_child(cab)
	_parte(cab, SphereMesh.new(), Vector3.ZERO, Vector3(0.065, 0.06, 0.07))
	var bico := CylinderMesh.new()
	bico.top_radius = 0.0
	bico.bottom_radius = 1.0
	bico.height = 1.0
	bico.radial_segments = 4
	bico.rings = 0
	var b := _parte(cab, bico, Vector3(0, -0.01, -0.08), Vector3(0.022, 0.07, 0.018))
	b.rotation.x = -PI / 2.0 - 0.15
	if voando:
		for s in [-1.0, 1.0]:
			var piv := Node3D.new()
			piv.name = "AsaE" if s < 0 else "AsaD"
			piv.position = Vector3(0.08 * s, 0.14, -0.02)
			raiz.add_child(piv)
			var asa := BoxMesh.new()
			asa.size = Vector3(1, 1, 1)
			_parte(piv, asa, Vector3(0.22 * s, 0, 0.02), Vector3(0.44, 0.012, 0.17))
			_parte(piv, asa, Vector3(0.5 * s, 0, 0.06), Vector3(0.16, 0.01, 0.11))
		raiz.scale = Vector3.ONE * 1.1
	else:
		# perninhas
		for s in [-1.0, 1.0]:
			var pe := BoxMesh.new()
			pe.size = Vector3(1, 1, 1)
			_parte(raiz, pe, Vector3(0.03 * s, 0.02, 0.0), Vector3(0.012, 0.05, 0.012))
	# junta as peças de cada grupo numa malha só (corvo pousado: 2 draws; voando: 4)
	var tipo := "v" if voando else "p"
	_fundir(raiz, tipo + "_corpo")
	_fundir(cab, tipo + "_cabeca")
	if voando:
		_fundir(raiz.get_node("AsaE"), "asa_e")
		_fundir(raiz.get_node("AsaD"), "asa_d")
	return raiz

var _malhas_corvo := {}
func _fundir(no: Node3D, chave: String) -> void:
	var pecas: Array[MeshInstance3D] = []
	for c in no.get_children():
		if c is MeshInstance3D:
			pecas.append(c)
	if not _malhas_corvo.has(chave):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for mi in pecas:
			st.append_from(mi.mesh, 0, mi.transform)
		var m := st.commit()
		m.surface_set_material(0, _mat_corvo)
		_malhas_corvo[chave] = m
	for mi in pecas:
		no.remove_child(mi)
		mi.free()
	var unica := MeshInstance3D.new()
	unica.mesh = _malhas_corvo[chave]
	unica.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.add_child(unica)

func _parte(pai: Node3D, malha: PrimitiveMesh, pos: Vector3, esc: Vector3) -> MeshInstance3D:
	if malha is SphereMesh:
		(malha as SphereMesh).radius = 1.0
		(malha as SphereMesh).height = 2.0
		(malha as SphereMesh).radial_segments = 8
		(malha as SphereMesh).rings = 4
	var mi := MeshInstance3D.new()
	mi.mesh = malha
	mi.position = pos
	mi.scale = esc
	mi.material_override = _mat_corvo
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(mi)
	return mi

func _process(delta: float) -> void:
	_t += delta
	for v in _corvos_voando:
		var no: Node3D = v[0]
		if not is_instance_valid(no):
			continue
		var ang: float = v[5] + _t * v[4]
		var centro: Vector3 = v[1]
		var raio: float = v[2]
		var p := centro + Vector3(cos(ang) * raio, v[3] + sin(_t * 0.7 + v[5]) * 0.8, sin(ang) * raio)
		# frente (-Z) na direção do movimento
		var tang: Vector3 = Vector3(-sin(ang), 0, cos(ang)) * signf(v[4])
		no.position = p
		no.rotation = Vector3(0, atan2(-tang.x, -tang.z), -0.25 * signf(v[4]))
		# bate asa às vezes, plana no resto
		var bate := sin(_t * 9.0 + v[5]) * (0.6 if fmod(_t + v[5], 4.0) < 1.6 else 0.08)
		(v[6] as Node3D).rotation.z = bate
		(v[7] as Node3D).rotation.z = -bate
	_prox_grasnado -= delta
	if _prox_grasnado <= 0.0:
		_prox_grasnado = _rng.randf_range(9.0, 22.0)
		_grasnar()
	for c in _corvos_pousados:
		var cab: Node3D = c[0]
		if not is_instance_valid(cab):
			continue
		c[1] -= delta
		if c[1] <= 0.0:
			c[1] = _rng.randf_range(1.5, 5.0)
			# vira a cabeça de repente (como corvo de verdade)
			cab.rotation.y = _rng.randf_range(-1.1, 1.1)
			cab.rotation.x = _rng.randf_range(-0.2, 0.3)

func _grasnar() -> void:
	if _vozes_corvo.is_empty():
		return
	var voz: AudioStreamPlayer3D = _vozes_corvo[_rng.randi() % _vozes_corvo.size()]
	if not is_instance_valid(voz) or voz.playing:
		return
	var caminho: String = SONS_CORVO[_rng.randi() % SONS_CORVO.size()]
	if not ResourceLoader.exists(caminho):
		return
	voz.stream = load(caminho)
	voz.pitch_scale = _rng.randf_range(0.92, 1.08)
	voz.play()
	# o corvo que grasna estica a cabeça para cima
	var cab := voz.get_parent().get_node_or_null("Cabeca") as Node3D
	if cab:
		cab.rotation.x = -0.35

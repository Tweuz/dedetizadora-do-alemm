extends Node3D
# ==============================================================================
# VAN DA ABERTURA (a van da dedetizadora que trouxe os jogadores)
# ==============================================================================
# Fica no nó "VanDetalhes", filho da Van (StaticBody3D) em scenes/abertura.tscn.
# Esconde as caixas antigas e monta uma van de verdade por código: lataria com
# perfil de van (capô curto, para-brisa inclinado), vidros, pneus com banda e
# calota, faróis e lanternas, grade, para-choques, retrovisores, maçanetas,
# frisos de porta, placa, letreiro da empresa, ferrugem em manchas e sujeira
# subindo da roda. A colisão continua a da Van (caixa).
# Texturas: rusty_painted_metal (lataria) e rust_coarse_01 (ferrugem), Poly Haven, CC0.
# Barato: ~40 peças pequenas, nenhuma luz de verdade (faróis só emissivos), sem sombra própria.
# Frente da van = -Z.

const TEX_LATARIA := preload("res://assets/texturas/rusty_painted_metal.png")
const TEX_FERRUGEM := preload("res://assets/texturas/rust_coarse_01.png")

const COR_LATARIA := Color(0.24, 0.3, 0.38)     # azul-petróleo desbotado
const COR_FAIXA := Color(0.95, 0.75, 0.2)
const LARG := 2.06          # largura da lataria
const MEIO := LARG / 2.0
const CHAO := 0.42          # altura da parte de baixo da lataria
# Perfil lateral (z, y), da frente para trás, sentido horário visto da esquerda
const PERFIL := [
	Vector2(-2.42, 0.42), Vector2(-2.45, 1.08), Vector2(-2.3, 1.26), Vector2(-1.78, 1.34),
	Vector2(-1.16, 2.12), Vector2(-0.95, 2.2), Vector2(2.36, 2.2), Vector2(2.42, 2.12),
	Vector2(2.42, 0.42),
]
const RODAS := [Vector3(-1.04, 0.38, -1.5), Vector3(1.04, 0.38, -1.5), Vector3(-1.04, 0.38, 1.55), Vector3(1.04, 0.38, 1.55)]

var _mats := {}

func _ready() -> void:
	var van := get_parent()
	for n in ["BodyMesh", "StripeMesh", "CabinGlass", "WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		var velho := van.get_node_or_null(n) as Node3D
		if velho:
			velho.visible = false
	_lataria()
	_vidros()
	_rodas()
	_frente()
	_traseira()
	_detalhes_laterais()
	_letreiro()
	_motor()
	for c in find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

# ------------------------------------------------------------------------------
# Materiais
# ------------------------------------------------------------------------------
func _mat_lataria() -> StandardMaterial3D:
	if _mats.has("lataria"):
		return _mats["lataria"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = TEX_LATARIA
	m.albedo_color = COR_LATARIA * 1.6
	m.vertex_color_use_as_albedo = true       # sujeira (cor dos vértices de baixo)
	m.metallic = 0.35
	m.roughness = 0.6
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.42
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	# ferrugem em manchas: textura de ferrugem misturada por uma máscara de ruído
	m.detail_enabled = true
	m.detail_albedo = TEX_FERRUGEM
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
	m.detail_mask = _mascara_ferrugem()
	_mats["lataria"] = m
	return m

func _mascara_ferrugem() -> Texture2D:
	var r := FastNoiseLite.new()
	r.seed = 666
	r.frequency = 0.035
	r.fractal_octaves = 4
	var img := Image.create(256, 256, false, Image.FORMAT_L8)
	for y in range(256):
		for x in range(256):
			var v := r.get_noise_2d(x, y) * 0.5 + 0.5
			# só os picos do ruído viram ferrugem (manchas, não a lataria toda)
			v = clampf((v - 0.6) * 4.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v))
	return ImageTexture.create_from_image(img)

func _cor(nome: String, c: Color, rug: float = 0.7, metal: float = 0.0, emissao: float = 0.0) -> StandardMaterial3D:
	if _mats.has(nome):
		return _mats[nome]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rug
	m.metallic = metal
	if emissao > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emissao
	_mats[nome] = m
	return m

func _vidro() -> StandardMaterial3D:
	if _mats.has("vidro"):
		return _mats["vidro"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.07, 0.08)
	m.metallic = 0.6
	m.roughness = 0.08
	m.rim_enabled = true
	m.rim = 0.4
	_mats["vidro"] = m
	return m

func _pneu() -> StandardMaterial3D:
	if _mats.has("pneu"):
		return _mats["pneu"]
	# banda de rodagem: listras em zigue-zague numa textura pequena feita aqui
	var img := Image.create(64, 16, false, Image.FORMAT_RGB8)
	for y in range(16):
		for x in range(64):
			var sulco := (x + (y % 8 if y < 8 else 8 - y % 8)) % 8 < 2
			var v := 0.05 if sulco else 0.13
			img.set_pixel(x, y, Color(v, v, v * 1.05))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 0.95
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.uv1_scale = Vector3(3, 1, 1)
	_mats["pneu"] = m
	return m

# ------------------------------------------------------------------------------
# Peças
# ------------------------------------------------------------------------------
func _caixa(pos: Vector3, tam: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = tam
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
	return mi

func _cil(pos: Vector3, r: float, alt: float, mat: Material, rot: Vector3, lados: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = alt
	c.radial_segments = lados
	c.rings = 0
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
	return mi

# Lataria inteira numa malha só: o perfil lateral esticado na largura.
# Cor dos vértices: escurece e puxa para marrom perto do chão (barro), mais forte atrás das rodas.
func _sujeira(y: float, z: float) -> Color:
	var s := clampf((1.05 - y) / 0.65, 0.0, 1.0)
	var perto_roda := 0.0
	for rz in [-1.5, 1.55]:
		perto_roda = maxf(perto_roda, clampf(1.0 - absf(z - rz) / 0.9, 0.0, 1.0))
	s = clampf(s + perto_roda * 0.35 * clampf((1.4 - y), 0.0, 1.0), 0.0, 1.0)
	return Color(1, 1, 1).lerp(Color(0.42, 0.33, 0.24), s * 0.85)

func _lataria() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := PERFIL.size()
	# laterais (tampas do perfil): leque a partir do centro do perfil
	var centro := Vector2.ZERO
	for p in PERFIL:
		centro += p
	centro /= n
	for lado in [-1.0, 1.0]:
		for i in range(n):
			var a: Vector2 = PERFIL[i]
			var b: Vector2 = PERFIL[(i + 1) % n]
			var tri := [centro, b, a] if lado > 0 else [centro, a, b]
			for q in tri:
				st.set_normal(Vector3(lado, 0, 0))
				st.set_color(_sujeira(q.y, q.x))
				st.add_vertex(Vector3(lado * MEIO, q.y, q.x))
	# volta do perfil (capô, para-brisa, teto, traseira, fundo)
	for i in range(n):
		var a: Vector2 = PERFIL[i]
		var b: Vector2 = PERFIL[(i + 1) % n]
		var d := (b - a).normalized()
		var nor := Vector3(0, d.x, -d.y)   # perpendicular para fora (perfil em sentido horário)
		var v := [Vector3(-MEIO, a.y, a.x), Vector3(MEIO, a.y, a.x), Vector3(MEIO, b.y, b.x), Vector3(-MEIO, b.y, b.x)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(nor)
			st.set_color(_sujeira(v[k].y, v[k].z))
			st.add_vertex(v[k])
	var mi := MeshInstance3D.new()
	mi.name = "Lataria"
	mi.mesh = st.commit()
	mi.material_override = _mat_lataria()
	add_child(mi)
	# faixa amarela da empresa e friso escuro embaixo dela
	_caixa(Vector3(0, 1.18, 0.62), Vector3(LARG + 0.012, 0.16, 3.4), _cor("faixa", COR_FAIXA * 0.9, 0.55))
	_caixa(Vector3(0, 1.08, 0.62), Vector3(LARG + 0.012, 0.025, 3.4), _cor("friso", Color(0.05, 0.05, 0.05), 0.5))
	# saia preta de plástico em volta
	_caixa(Vector3(0, CHAO + 0.06, 0.0), Vector3(LARG + 0.03, 0.14, 4.7), _cor("plastico", Color(0.06, 0.06, 0.065), 0.85))
	# caixas de roda (arcos escuros) dos dois lados
	for r in RODAS:
		_caixa(Vector3(signf(r.x) * (MEIO + 0.004), 0.62, r.z), Vector3(0.012, 0.5, 0.98), _cor("arco", Color(0.03, 0.03, 0.03), 0.9))
	# rack no teto
	for x in [-0.75, 0.75]:
		_caixa(Vector3(x, 2.26, 0.7), Vector3(0.05, 0.06, 3.0), _cor("rack", Color(0.15, 0.15, 0.16), 0.5, 0.6))
	for z in [-0.6, 0.7, 2.0]:
		_caixa(Vector3(0, 2.3, z), Vector3(1.6, 0.04, 0.05), _cor("rack", Color(0.15, 0.15, 0.16), 0.5, 0.6))

func _vidros() -> void:
	var v := _vidro()
	# para-brisa no segmento inclinado do perfil
	var a: Vector2 = PERFIL[3]
	var b: Vector2 = PERFIL[4]
	var meio := (a + b) / 2.0
	var ang := atan2(b.y - a.y, b.x - a.x)
	var comp := a.distance_to(b)
	var pb := _caixa(Vector3(0, meio.y, meio.x), Vector3(LARG - 0.22, 0.02, comp - 0.12), v)
	pb.rotation.x = -ang
	var d := (b - a).normalized()
	pb.position += Vector3(0, d.x, -d.y) * 0.012   # um pouco para fora da lataria
	# limpadores
	for x in [-0.45, 0.35]:
		_caixa(Vector3(x, 1.4, -1.68), Vector3(0.55, 0.02, 0.02), _cor("plastico", Color(0.06, 0.06, 0.065), 0.85), Vector3(0, 0, 0.12))
	# vidros das portas da cabine (trapézio aproximado: caixa inclinada atrás do para-brisa)
	for lado in [-1.0, 1.0]:
		_caixa(Vector3(lado * (MEIO + 0.006), 1.74, -1.02), Vector3(0.012, 0.6, 0.62), v)
	# vidros traseiros (duas portas)
	for x in [-0.48, 0.48]:
		_caixa(Vector3(x, 1.8, 2.425), Vector3(0.78, 0.48, 0.012), v)

func _rodas() -> void:
	var pneu := _pneu()
	var calota := _cor("calota", Color(0.55, 0.56, 0.58), 0.35, 0.8)
	var porca := _cor("porca", Color(0.2, 0.2, 0.2), 0.4, 0.7)
	for r in RODAS:
		var lado := signf(r.x)
		_cil(r, 0.38, 0.27, pneu, Vector3(0, 0, PI / 2.0), 14)
		_cil(r + Vector3(lado * 0.138, 0, 0), 0.22, 0.012, calota, Vector3(0, 0, PI / 2.0), 10)
		_cil(r + Vector3(lado * 0.146, 0, 0), 0.07, 0.016, porca, Vector3(0, 0, PI / 2.0), 6)

func _frente() -> void:
	var cromo := _cor("cromo", Color(0.5, 0.5, 0.52), 0.3, 0.85)
	# para-choque
	_caixa(Vector3(0, 0.55, -2.5), Vector3(LARG + 0.06, 0.24, 0.14), _cor("plastico", Color(0.06, 0.06, 0.065), 0.85))
	# grade com barras
	_caixa(Vector3(0, 0.92, -2.455), Vector3(1.0, 0.3, 0.03), _cor("grade", Color(0.02, 0.02, 0.02), 0.9))
	for i in range(4):
		_caixa(Vector3(0, 0.82 + i * 0.07, -2.475), Vector3(0.98, 0.02, 0.02), cromo)
	# faróis (fracos, amarelados: a van está parada há horas) e piscas
	for x in [-0.78, 0.78]:
		_caixa(Vector3(x, 0.95, -2.46), Vector3(0.36, 0.2, 0.04), _cor("farol", Color(1.0, 0.92, 0.7), 0.2, 0.0, 0.6))
		_caixa(Vector3(x, 0.95, -2.448), Vector3(0.4, 0.24, 0.03), cromo)
		_caixa(Vector3(signf(x) * 0.98, 0.95, -2.43), Vector3(0.08, 0.14, 0.05), _cor("pisca", Color(0.9, 0.5, 0.05), 0.4, 0.0, 0.15))
	# Faróis acesos de verdade (rodada 9, Claude Code): os 2 primeiros minutos na estrada eram escuros
	# demais. Luz amarelada e fraca, sem sombra (barata), iluminando a estrada até o portão.
	for x in [-0.78, 0.78]:
		var sp := SpotLight3D.new()
		sp.name = "Farol"
		sp.position = Vector3(x, 0.95, -2.52)
		sp.rotation.x = -0.035
		sp.light_color = Color(1.0, 0.86, 0.6)
		sp.light_energy = 5.0
		sp.spot_range = 34.0
		sp.spot_angle = 30.0
		sp.spot_attenuation = 0.6
		sp.shadow_enabled = false
		sp.light_specular = 0.3
		add_child(sp)
	# retrovisores
	for lado in [-1.0, 1.0]:
		_caixa(Vector3(lado * (MEIO + 0.12), 1.62, -1.55), Vector3(0.05, 0.22, 0.14), _cor("plastico", Color(0.06, 0.06, 0.065), 0.85))
		_caixa(Vector3(lado * (MEIO + 0.05), 1.6, -1.55), Vector3(0.12, 0.03, 0.03), _cor("plastico", Color(0.06, 0.06, 0.065), 0.85))
	_placa(Vector3(0, 0.55, -2.575), PI)

func _traseira() -> void:
	_caixa(Vector3(0, 0.55, 2.5), Vector3(LARG + 0.06, 0.22, 0.14), _cor("plastico", Color(0.06, 0.06, 0.065), 0.85))
	# lanternas
	for x in [-0.92, 0.92]:
		_caixa(Vector3(x, 1.0, 2.43), Vector3(0.14, 0.42, 0.04), _cor("lanterna", Color(0.55, 0.03, 0.02), 0.3, 0.0, 0.35))
	# divisão das portas traseiras, dobradiças e maçaneta
	var friso := _cor("friso", Color(0.05, 0.05, 0.05), 0.5)
	_caixa(Vector3(0, 1.3, 2.43), Vector3(0.02, 1.7, 0.01), friso)
	for x in [-0.98, 0.98]:
		for y in [0.8, 1.9]:
			_caixa(Vector3(x, y, 2.435), Vector3(0.05, 0.1, 0.03), friso)
	_caixa(Vector3(0.12, 1.3, 2.44), Vector3(0.14, 0.04, 0.03), _cor("cromo", Color(0.5, 0.5, 0.52), 0.3, 0.85))
	_placa(Vector3(0, 0.84, 2.435), 0.0)

func _detalhes_laterais() -> void:
	var friso := _cor("friso", Color(0.05, 0.05, 0.05), 0.5)
	var cromo := _cor("cromo", Color(0.5, 0.5, 0.52), 0.3, 0.85)
	for lado in [-1.0, 1.0]:
		var x: float = lado * (MEIO + 0.003)
		# porta da cabine (frisos) e maçaneta
		_caixa(Vector3(x, 1.25, -0.68), Vector3(0.006, 1.6, 0.02), friso)
		_caixa(Vector3(x, 1.25, -1.72), Vector3(0.006, 0.8, 0.02), friso)
		_caixa(Vector3(lado * (MEIO + 0.015), 1.32, -0.85), Vector3(0.02, 0.04, 0.14), cromo)
		# porta corrediça do baú
		_caixa(Vector3(x, 1.3, 0.55), Vector3(0.006, 1.7, 0.02), friso)
		_caixa(Vector3(x, 2.0, -0.05), Vector3(0.006, 0.02, 1.22), friso)
		_caixa(Vector3(lado * (MEIO + 0.015), 1.3, 0.45), Vector3(0.02, 0.04, 0.14), cromo)
		# tanque de combustível (tampa) só do lado esquerdo
		if lado < 0:
			_caixa(Vector3(x, 1.38, 1.9), Vector3(0.008, 0.16, 0.16), _cor("tampa", Color(0.18, 0.2, 0.24), 0.6, 0.3))

# Placa no modelo Mercosul: branca, faixa azul em cima, letras pretas
func _placa(pos: Vector3, giro: float) -> void:
	var p := Node3D.new()
	p.position = pos
	p.rotation.y = giro
	add_child(p)
	var fundo := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.52, 0.17, 0.012)
	fundo.mesh = b
	fundo.material_override = _cor("placa", Color(0.72, 0.72, 0.68), 0.6)
	p.add_child(fundo)
	var faixa := MeshInstance3D.new()
	var bf := BoxMesh.new()
	bf.size = Vector3(0.52, 0.035, 0.014)
	faixa.mesh = bf
	faixa.position = Vector3(0, 0.068, 0)
	faixa.material_override = _cor("placa_azul", Color(0.05, 0.15, 0.45), 0.6)
	p.add_child(faixa)
	var t := Label3D.new()
	t.text = "DDA6E66"
	t.font_size = 64
	t.pixel_size = 0.0016
	t.modulate = Color(0.05, 0.05, 0.05)
	t.outline_size = 0
	t.position = Vector3(0, -0.012, 0.009)
	t.shaded = true
	t.double_sided = false
	p.add_child(t)

# Letreiro da empresa nos dois lados do baú
func _letreiro() -> void:
	for lado in [-1.0, 1.0]:
		var raiz := Node3D.new()
		raiz.position = Vector3(lado * (MEIO + 0.01), 1.62, 1.05)
		raiz.rotation.y = lado * PI / 2.0
		add_child(raiz)
		var t := Label3D.new()
		t.text = "DEDETIZADORA\nDO ALÉM"
		t.font_size = 96
		t.pixel_size = 0.0026
		t.line_spacing = -18
		t.modulate = Color(0.92, 0.86, 0.72)
		t.outline_modulate = Color(0.05, 0.02, 0.02)
		t.outline_size = 10
		t.shaded = true
		t.double_sided = false
		raiz.add_child(t)
		var sub := Label3D.new()
		sub.text = "Controle de pragas  •  Atendemos 24h  •  0800 666 0666"
		sub.font_size = 40
		sub.pixel_size = 0.0022
		sub.modulate = Color(0.85, 0.82, 0.75)
		sub.position = Vector3(0, -0.36, 0)
		sub.shaded = true
		sub.double_sided = false
		raiz.add_child(sub)
		# barata estilizada (logo): corpo, cabeça e patas
		var logo := Node3D.new()
		logo.position = Vector3(-1.05, 0.02, 0.006)
		raiz.add_child(logo)
		var preto := _cor("logo", Color(0.08, 0.04, 0.03), 0.7)
		var corpo := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.24
		sm.radial_segments = 10
		sm.rings = 5
		corpo.mesh = sm
		corpo.scale = Vector3(0.7, 1.2, 0.08)
		corpo.material_override = preto
		logo.add_child(corpo)
		for i in range(3):
			for s in [-1.0, 1.0]:
				var pata := MeshInstance3D.new()
				var pb := BoxMesh.new()
				pb.size = Vector3(0.16, 0.014, 0.01)
				pata.mesh = pb
				pata.material_override = preto
				pata.position = Vector3(s * 0.1, 0.06 - i * 0.07, 0)
				pata.rotation.z = s * (0.5 - i * 0.45)
				logo.add_child(pata)
		# risco vermelho de "proibido" por cima
		var risco := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.36, 0.035, 0.012)
		risco.mesh = rb
		risco.rotation.z = 0.8
		risco.material_override = _cor("risco", Color(0.75, 0.08, 0.05), 0.6)
		logo.add_child(risco)


# Motor em marcha lenta (os faróis estão acesos): ronco grave em loop, baixo,
# só se ouve perto da van (audio/efeitos/van_motor.ogg, síntese própria)
func _motor() -> void:
	var st := preload("res://audio/efeitos/van_motor.ogg").duplicate() as AudioStreamOggVorbis
	st.loop = true
	var p := AudioStreamPlayer3D.new()
	p.name = "Motor"
	p.stream = st
	p.volume_db = -8.0
	p.unit_size = 3.0
	p.max_distance = 22.0
	p.position = Vector3(0, 0.7, -1.8)
	add_child(p)
	p.play()

extends RefCounted
# Olhos brilhantes (padre e criaturas da floresta). Tudo sem luz de verdade (barato).
# O olho "olha" para -Z. Usado por olhos_padre.gd (padre) e abertura.gd (floresta).

# Estilo dos olhos. Para trocar, mude só este valor:
#   "vazio"  = buraco preto com a borda acesa (cor do olho); o halo fraco aparece de longe
#   "palido" = dois pontinhos brancos e pálidos que piscam devagar (juntos)
#   "frio"   = pontos de luz frios e fracos, sem forma (só brilho azulado)
#   "coruja" = olhos grandes e redondos, pupila redonda e um reflexo
#   "fenda"  = o antigo: amêndoa acesa com pupila em fenda
const ESTILO := "vazio"
static var estilo: String = ESTILO   # (os prints de comparação trocam isto antes de criar)

static var _halo_tex: Texture2D
static var _mats := {}

# Troca o visual de um MeshInstance3D que já é um olho (mantém o nó e a posição)
static func enfeitar(olho: MeshInstance3D, cor: Color, raio: float, frente: float = 0.0) -> void:
	olho.mesh = null
	for c in olho.get_children():
		if c.has_meta("olho_parte"):
			c.queue_free()
	_montar(olho, cor, raio, frente)

# Cria um olho novo (Node3D) para colocar onde quiser
static func criar(cor: Color, raio: float) -> Node3D:
	var n := Node3D.new()
	_montar(n, cor, raio)
	return n

static func _montar(pai: Node3D, cor: Color, raio: float, frente: float = 0.0) -> void:
	match estilo:
		"vazio": _vazio(pai, cor, raio, frente)
		"palido": _palido(pai, raio, frente)
		"frio": _frio(pai, raio, frente)
		"coruja": _coruja(pai, cor, raio, frente)
		_: _fenda(pai, cor, raio, frente)

static func _parte(pai: Node3D, mesh: Mesh, mat: Material, pos: Vector3, escala: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = escala
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("olho_parte", true)
	pai.add_child(mi)
	return mi

static func _esfera(raio: float, seg: int = 12) -> SphereMesh:
	var e := SphereMesh.new()
	e.radius = raio
	e.height = raio * 2.0
	e.radial_segments = seg
	e.rings = maxi(4, seg / 2)
	return e

static func _quad_halo(pai: Node3D, cor: Color, alfa: float, largura: float, altura: float, pos: Vector3) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(largura, altura)
	_parte(pai, q, _mat_halo_alfa(cor, alfa), pos)

# Buraco preto com borda acesa: um disco aceso atrás e um disco preto um pouco menor na frente
static func _vazio(pai: Node3D, cor: Color, raio: float, frente: float) -> void:
	var e := _esfera(raio, 14)
	_parte(pai, e, _mat_aceso(cor, 3.0), Vector3(0, 0, -frente + raio * 0.05), Vector3(1.3, 1.0, 0.25))
	_parte(pai, e, _mat_preto(), Vector3(0, 0, -frente - raio * 0.12), Vector3(1.05, 0.78, 0.25))
	_quad_halo(pai, cor, 0.3, raio * 7.0, raio * 5.5, Vector3(0, 0, -frente + raio * 0.1))

# Pontinho branco pálido que pisca devagar (as duas pálpebras usam o mesmo tempo)
static func _palido(pai: Node3D, raio: float, frente: float) -> void:
	var palpebra := Node3D.new()
	palpebra.set_meta("olho_parte", true)
	palpebra.position = Vector3(0, 0, -frente)
	pai.add_child(palpebra)
	var branco := Color(0.88, 0.9, 0.84)
	_parte(palpebra, _esfera(raio * 0.42, 10), _mat_aceso(branco, 1.4), Vector3.ZERO, Vector3(1.0, 0.85, 0.5))
	_quad_halo(palpebra, branco, 0.22, raio * 4.0, raio * 4.0, Vector3(0, 0, raio * 0.1))
	if palpebra.is_inside_tree():
		_piscar(palpebra)
	else:
		palpebra.tree_entered.connect(_piscar.bind(palpebra), CONNECT_ONE_SHOT)

static func _piscar(palpebra: Node3D) -> void:
	var t := palpebra.create_tween().set_loops()
	t.tween_interval(3.2)
	t.tween_property(palpebra, "scale:y", 0.05, 0.28).set_trans(Tween.TRANS_SINE)
	t.tween_interval(0.12)
	t.tween_property(palpebra, "scale:y", 1.0, 0.38).set_trans(Tween.TRANS_SINE)

# Ponto de luz frio e fraco, sem forma: um miolo pequeno e um brilho azulado em volta
static func _frio(pai: Node3D, raio: float, frente: float) -> void:
	var frio := Color(0.62, 0.82, 1.0)
	_parte(pai, _esfera(raio * 0.3, 8), _mat_aceso(frio, 1.2), Vector3(0, 0, -frente))
	_quad_halo(pai, frio, 0.38, raio * 6.0, raio * 6.0, Vector3(0, 0, -frente + raio * 0.1))

# Olho de coruja: disco grande e redondo, pupila redonda e um reflexo branco
static func _coruja(pai: Node3D, cor: Color, raio: float, frente: float) -> void:
	var r := raio * 1.5
	var iris_cor := cor.lerp(Color(1.0, 0.7, 0.1), 0.35)
	_parte(pai, _esfera(r, 16), _mat_aceso(iris_cor, 2.2), Vector3(0, 0, -frente), Vector3(1.0, 1.0, 0.3))
	_parte(pai, _esfera(r * 0.5, 12), _mat_preto(), Vector3(0, 0, -frente - r * 0.2), Vector3(1.0, 1.0, 0.3))
	_parte(pai, _esfera(r * 0.13, 6), _mat_aceso(Color(1, 1, 1), 2.0), Vector3(r * 0.22, r * 0.25, -frente - r * 0.32))
	_quad_halo(pai, iris_cor, 0.4, r * 6.0, r * 6.0, Vector3(0, 0, -frente + r * 0.1))

static func _fenda(pai: Node3D, cor: Color, raio: float, frente: float = 0.0) -> void:
	# íris: esfera achatada em amêndoa
	var esf := SphereMesh.new()
	esf.radius = raio
	esf.height = raio * 2.0
	esf.radial_segments = 10
	esf.rings = 5
	var iris := MeshInstance3D.new()
	iris.mesh = esf
	iris.scale = Vector3(1.35, 0.55, 0.45)
	iris.material_override = _mat_iris(cor)
	iris.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	iris.position = Vector3(0, 0, -frente)
	iris.set_meta("olho_parte", true)
	pai.add_child(iris)
	# pupila em fenda vertical, um pouco à frente
	var caixa := BoxMesh.new()
	caixa.size = Vector3(raio * 0.28, raio * 0.95, raio * 0.1)
	var pupila := MeshInstance3D.new()
	pupila.mesh = caixa
	pupila.position = Vector3(0, 0, -raio * 0.44 - frente)
	pupila.material_override = _mat_pupila()
	pupila.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pupila.set_meta("olho_parte", true)
	pai.add_child(pupila)
	# halo (sempre virado para a câmera, soma luz)
	var halo := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(raio * 9.0, raio * 6.0)
	halo.mesh = q
	halo.position = Vector3(0, 0, -raio * 0.2 - frente)
	halo.material_override = _mat_halo(cor)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.set_meta("olho_parte", true)
	pai.add_child(halo)

static func _mat_iris(cor: Color) -> StandardMaterial3D:
	var k := "iris" + cor.to_html()
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = cor.lightened(0.25)
	m.emission_enabled = true
	m.emission = cor
	m.emission_energy_multiplier = 4.0
	_mats[k] = m
	return m

static func _mat_pupila() -> StandardMaterial3D:
	if _mats.has("pupila"):
		return _mats["pupila"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.02, 0.0, 0.0)
	_mats["pupila"] = m
	return m

static func _mat_halo(cor: Color) -> StandardMaterial3D:
	var k := "halo" + cor.to_html()
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.no_depth_test = false
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_texture = _halo()
	m.albedo_color = Color(cor.r, cor.g * 0.6, cor.b * 0.6, 0.55)
	_mats[k] = m
	return m

static func _halo() -> Texture2D:
	if _halo_tex:
		return _halo_tex
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.25, Color(1, 1, 1, 0.45))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	_halo_tex = t
	return t

static func _mat_aceso(cor: Color, energia: float) -> StandardMaterial3D:
	var k := "aceso" + cor.to_html() + str(energia)
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = cor
	m.emission_enabled = true
	m.emission = cor
	m.emission_energy_multiplier = energia
	_mats[k] = m
	return m

static func _mat_preto() -> StandardMaterial3D:
	if _mats.has("preto"):
		return _mats["preto"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0, 0, 0)
	_mats["preto"] = m
	return m

static func _mat_halo_alfa(cor: Color, alfa: float) -> StandardMaterial3D:
	var k := "haloa" + cor.to_html() + str(alfa)
	if _mats.has(k):
		return _mats[k]
	var m: StandardMaterial3D = _mat_halo(cor).duplicate()
	m.albedo_color = Color(cor.r, cor.g, cor.b, alfa)
	_mats[k] = m
	return m

# ------------------------------------------------------------------------------
# PADRE: olho de gente (antes de virar bicho) e brasa apagada (forma de bicho).
# Tudo com luz normal (sem unshaded, sem halo): no escuro total quase não aparecem.
# ------------------------------------------------------------------------------

# Olho humano, um pouco fundo e cansado: olheira escura em volta, branco do olho meio
# amarelado, íris escura, pupila pequena e a pálpebra de cima pesada (mesma pele do rosto).
# Devolve os materiais/nós que o olhos_padre.gd anima na hora de acordar.
static func humano(pai: Node3D, raio: float, frente: float, pele: Material) -> Dictionary:
	# -frente = superfície do rosto: o olho fica metade afundado nela
	var olheira := _mat_fosco(Color(0.16, 0.13, 0.12), 1.0)
	_parte(pai, _esfera(raio * 1.45, 12), olheira, Vector3(0, -raio * 0.1, -frente + raio * 0.1), Vector3(1.3, 0.95, 0.25))
	var esclera := _mat_fosco(Color(0.66, 0.62, 0.54), 0.35)
	esclera.resource_local_to_scene = true
	_parte(pai, _esfera(raio, 12), esclera, Vector3(0, 0, -frente), Vector3(1.2, 0.62, 0.55))
	var iris := _mat_fosco(Color(0.13, 0.085, 0.05), 0.3)
	var iris_no := _parte(pai, _esfera(raio * 0.47, 12), iris, Vector3(0, -raio * 0.04, -frente - raio * 0.47), Vector3(1.0, 1.0, 0.3))
	var pupila_no := _parte(pai, _esfera(raio * 0.19, 8), _mat_fosco(Color(0.01, 0.008, 0.008), 0.2), Vector3(0, -raio * 0.04, -frente - raio * 0.6), Vector3(1.0, 1.0, 0.3))
	if pele:
		# pálpebra de cima caída (cobre o terço de cima: olhar cansado)
		_parte(pai, _esfera(raio * 1.08, 10), pele, Vector3(0, raio * 0.42, -frente - raio * 0.05), Vector3(1.28, 0.45, 0.62))
	return {"esclera": esclera, "iris": iris, "iris_no": iris_no, "pupila_no": pupila_no}

# Brasa apagada no fundo da órbita: órbita preta afundada, sombra em volta e um
# pontinho vermelho fosco quase todo escondido. `brilho` = emissão (0 = nenhuma).
static func brasa(pai: Node3D, raio: float, brilho: float) -> StandardMaterial3D:
	_parte(pai, _esfera(raio * 2.6, 12), _mat_fosco(Color(0.15, 0.11, 0.09), 1.0), Vector3(0, 0, -raio * 0.1), Vector3(1.05, 1.15, 0.25))
	_parte(pai, _esfera(raio * 2.0, 12), _mat_fosco(Color(0.022, 0.012, 0.01), 1.0), Vector3(0, -raio * 0.1, -raio * 0.35), Vector3(1.0, 1.15, 0.3))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.035, 0.02)
	m.roughness = 0.85
	m.emission_enabled = brilho > 0.0
	m.emission = Color(0.55, 0.04, 0.01)
	m.emission_energy_multiplier = brilho
	_parte(pai, _esfera(raio, 10), m, Vector3(0, -raio * 0.25, -raio * 0.75))
	return m

static func _mat_fosco(cor: Color, aspereza: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = aspereza
	return m

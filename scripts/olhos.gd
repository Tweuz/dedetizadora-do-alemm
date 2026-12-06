extends RefCounted
# Olhos brilhantes (padre e criaturas): amêndoa emissiva, pupila em fenda e um halo
# suave em volta. Tudo sem luz de verdade (barato). O olho "olha" para -Z.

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

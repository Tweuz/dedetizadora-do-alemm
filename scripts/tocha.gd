extends Node3D
# Tocha de ferro (rodada 10): braseiro de ferro com chama e brasa, no topo dos pilares do portão.
# Antes era a "lantern-glass" do Kenney, que de longe parecia um ovo/balão marrom.
# Uma malha de ferro, duas folhas cruzadas de chama (textura feita por código), um brilho de brasa
# e uma luz pequena sem sombra que some com a distância. A chama tremula só no visual (cada máquina a sua).

var _chama: MeshInstance3D
var _mat_chama: StandardMaterial3D
var _luz: OmniLight3D
var _t := 0.0
var _fase := 0.0

static var _tex_chama: ImageTexture

func _ready() -> void:
	_fase = absf(global_position.x * 1.7 + global_position.z * 0.3)
	var ferro := StandardMaterial3D.new()
	if not preload("res://scripts/texturas.gd").aplicar(ferro, "ferro", 0.6):
		ferro.albedo_color = Color(0.1, 0.1, 0.11)
	else:
		ferro.albedo_color = Color(0.25, 0.23, 0.22)
	ferro.roughness = 0.75
	ferro.metallic = 0.4
	# braseiro: pé, haste, cuia aberta e 4 garras
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cil := func(r0: float, r1: float, alt: float, y: float, lados: int = 8) -> void:
		var c := CylinderMesh.new()
		c.bottom_radius = r0
		c.top_radius = r1
		c.height = alt
		c.radial_segments = lados
		c.rings = 0
		st.append_from(c, 0, Transform3D(Basis(), Vector3(0, y, 0)))
	cil.call(0.16, 0.12, 0.06, 0.03)
	cil.call(0.035, 0.035, 0.42, 0.27)
	cil.call(0.06, 0.06, 0.05, 0.36)
	cil.call(0.07, 0.2, 0.16, 0.56)
	for k in range(4):
		var a := k * TAU / 4.0 + PI / 4.0
		var garra := BoxMesh.new()
		garra.size = Vector3(0.025, 0.2, 0.025)
		var b := Basis(Vector3(-sin(a), 0, cos(a)), -0.35)
		st.append_from(garra, 0, Transform3D(b, Vector3(cos(a) * 0.2, 0.7, sin(a) * 0.2)))
	st.generate_normals()
	var base := MeshInstance3D.new()
	base.name = "Braseiro"
	base.mesh = st.commit()
	base.material_override = ferro
	add_child(base)
	# brasa: disco laranja dentro da cuia
	var brasa := MeshInstance3D.new()
	var disco := CylinderMesh.new()
	disco.top_radius = 0.17
	disco.bottom_radius = 0.12
	disco.height = 0.05
	disco.radial_segments = 8
	brasa.mesh = disco
	var mb := StandardMaterial3D.new()
	mb.albedo_color = Color(0.08, 0.03, 0.02)
	mb.emission_enabled = true
	mb.emission = Color(1.0, 0.3, 0.05)
	mb.emission_energy_multiplier = 1.6
	brasa.material_override = mb
	brasa.position = Vector3(0, 0.62, 0)
	brasa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(brasa)
	# chama: duas folhas cruzadas, sem sombra, sem luz própria no material
	_mat_chama = StandardMaterial3D.new()
	_mat_chama.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_chama.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_chama.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_chama.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_chama.albedo_texture = _textura_chama()
	_mat_chama.albedo_color = Color(1.0, 0.75, 0.45)
	_mat_chama.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var stc := SurfaceTool.new()
	stc.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(2):
		var q := QuadMesh.new()
		q.size = Vector2(0.36, 0.55)
		stc.append_from(q, 0, Transform3D(Basis(Vector3.UP, k * PI / 2.0), Vector3(0, 0.27, 0)))
	_chama = MeshInstance3D.new()
	_chama.name = "Chama"
	_chama.mesh = stc.commit()
	_chama.material_override = _mat_chama
	_chama.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chama.position = Vector3(0, 0.62, 0)
	add_child(_chama)
	_luz = OmniLight3D.new()
	_luz.light_color = Color(1.0, 0.55, 0.25)
	_luz.light_energy = 0.9
	_luz.omni_range = 4.5
	_luz.shadow_enabled = false
	_luz.distance_fade_enabled = true
	_luz.distance_fade_begin = 25.0
	_luz.distance_fade_length = 8.0
	_luz.position = Vector3(0, 0.95, 0)
	add_child(_luz)

func _process(delta: float) -> void:
	_t += delta
	var f := 0.82 + 0.1 * sin(_t * 9.0 + _fase) + 0.08 * sin(_t * 23.0 + _fase * 2.0)
	_chama.scale = Vector3(1.0 + 0.06 * sin(_t * 13.0 + _fase), f, 1.0)
	_chama.rotation.y = 0.15 * sin(_t * 2.3 + _fase)
	_luz.light_energy = 0.75 + 0.25 * f

# Língua de fogo: amarelo no pé, laranja e vermelho em cima, borda recortada (pixelada, PS1)
static func _textura_chama() -> ImageTexture:
	if _tex_chama:
		return _tex_chama
	var w := 16
	var h := 24
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7341
	for y in h:
		var v := 1.0 - float(y) / (h - 1)   # 0 = pé, 1 = ponta
		var larg := (1.0 - v) * 0.5 * (0.6 + 0.4 * sin(v * PI))
		for x in w:
			var u := absf((x + 0.5) / w - 0.5)
			var borda := larg + rng.randf_range(-0.06, 0.04)
			if u > borda:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var miolo := 1.0 - u / maxf(borda, 0.01)
			var c := Color(1.0, 0.25, 0.03).lerp(Color(1.0, 0.65, 0.15), miolo).lerp(Color(1.0, 0.95, 0.6), clampf(miolo * (1.0 - v) * 1.3 - 0.3, 0.0, 1.0))
			c.a = clampf(miolo * 1.6, 0.0, 1.0) * (1.0 - v * 0.6)
			img.set_pixel(x, y, c)
	_tex_chama = ImageTexture.create_from_image(img)
	return _tex_chama

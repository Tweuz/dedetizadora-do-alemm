extends Node
# Fica no ghost.tscn: depois que o ghost.gd monta o padre (_build_visual), dá textura
# às duas formas. Só o visual; o ghost.gd não muda.
#  - Batina: lã grossa (Poly Haven poly_wool_herringbone, CC0).
#  - Pele do padre (rosto e mãos) e pele do bicho (crânio): pele doente com poros e veias.
#  - Membros do bicho: pele acinzentada com veias escuras (antes eram de batina).
#  - Boca do bicho (céu da boca, mandíbula, língua): carne escura e molhada.
#  - Dentes: amarelados, sujos na base.
# Cada parte tem 2 opções; para trocar, mude só o valor da constante.

const TEX := preload("res://assets/texturas/poly_wool_herringbone.png")
const LADRILHO := 3.2   # repetições por metro (no espaço do próprio pedaço)
const COURO := preload("res://assets/texturas/leather_red_02.png")   # cinza, só poros

# "couro"  = poros de couro (Poly Haven leather_red_02, CC0) + veias pintadas por código
# "codigo" = tudo pintado por código: manchas + veias (sem arquivo de textura)
const OPCAO_PELE := "couro"
# "couro"  = couro tingido de vermelho escuro, brilho de molhado
# "codigo" = manchas vermelhas e roxas por código
const OPCAO_CARNE := "codigo"
# "sujo" = amarelado com a base escura (código)
# "osso" = branco-acinzentado, mais seco e rachado (código)
const OPCAO_DENTE := "sujo"
static var opcao_pele: String = OPCAO_PELE     # (os prints de comparação trocam antes de criar)
static var opcao_carne: String = OPCAO_CARNE
static var opcao_dente: String = OPCAO_DENTE

const POROS_POR_M := 6.0
const VEIAS_POR_M := 3.0

static var _veias: Texture2D
static var _manchas: Texture2D

func _ready() -> void:
	_aplicar.call_deferred()

func _aplicar() -> void:
	var g := get_parent()
	var feitos := {}
	_corpo(g, feitos)
	_varrer(g, feitos)

func _varrer(n: Node, feitos: Dictionary) -> void:
	if n is GeometryInstance3D:
		var m = (n as GeometryInstance3D).material_override
		if m is StandardMaterial3D and not feitos.has(m):
			feitos[m] = true
			_batina(m)
	for c in n.get_children():
		_varrer(c, feitos)

# A batina é o material quase preto e sem textura (ghost.gd: "manto")
func _batina(m: StandardMaterial3D) -> void:
	var c := m.albedo_color
	if m.albedo_texture != null or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return
	if c.r > 0.08 or c.g > 0.08 or c.b > 0.09 or c.r < 0.03:
		return
	m.albedo_texture = TEX
	m.albedo_color = Color(c.r * 1.7, c.g * 1.7, c.b * 1.7)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * LADRILHO
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS

# ------------------------------------------------------------------------------
# Pele, carne, dentes e membros
# ------------------------------------------------------------------------------
func _corpo(g: Node, feitos: Dictionary) -> void:
	# pele do padre: o material da cabeça (o mesmo das mãos, pés e garras)
	var cabecas = g.get("_head_meshes")
	if cabecas is Array and cabecas.size() > 0:
		var pele := (cabecas[0] as GeometryInstance3D).material_override as StandardMaterial3D
		if pele:
			_pele(pele, Color(0.44, 0.43, 0.39), Color(0.4, 0.16, 0.26), 0.7)
			pele.emission_energy_multiplier = 0.05
			feitos[pele] = true
	var cab_bicho = g.get("_creature_head")
	var mand = g.get("_creature_jaw")
	if not (cab_bicho is Node3D):
		return
	var carne := _carne()
	var dente_feito := false
	for mi in (cab_bicho as Node3D).find_children("*", "MeshInstance3D", true, false):
		var gi := mi as MeshInstance3D
		var m := gi.material_override as StandardMaterial3D
		if m == null or gi.has_meta("olho_parte") or gi.has_meta("porcelana") or gi.has_meta("manter"):
			continue
		# crânio do bicho
		if gi.mesh is SphereMesh and (gi.mesh as SphereMesh).radius > 0.15 and not feitos.has(m):
			_pele(m, Color(0.46, 0.43, 0.34), Color(0.33, 0.07, 0.1), 0.85)
			feitos[m] = true
		# dentes (o único material claro e amarelado)
		elif m.albedo_color.is_equal_approx(Color(0.82, 0.78, 0.6)) and not dente_feito:
			_dente(m)
			feitos[m] = true
			dente_feito = true
		# céu da boca, mandíbula e língua: caixas dentro da boca
		elif gi.mesh is BoxMesh:
			var t: Vector3 = (gi.mesh as BoxMesh).size
			var dentro_mand: bool = mand is Node3D and (mand as Node3D).is_ancestor_of(gi)
			if dentro_mand or (t.z > 0.25 and t.y < 0.025):
				gi.material_override = carne
	feitos[carne] = true
	# membros: os cilindros dos pivôs (eram de batina) viram pele; a garra continua pele
	var membro := _membro()
	feitos[membro] = true
	var membros = g.get("_creature_limbs")
	if membros is Array:
		for l in membros:
			for chave in ["pivo", "cot"]:
				var no: Node3D = l.get(chave)
				if no == null:
					continue
				for c in no.get_children():
					if c is MeshInstance3D and (c as MeshInstance3D).mesh is CylinderMesh and not c.has_meta("manter"):
						# manga/batina (pano escuro) continua pano; o resto vira pele
						var mm := (c as MeshInstance3D).material_override as StandardMaterial3D
						if mm and mm.albedo_texture == null and mm.albedo_color.r < 0.1:
							continue
						if mm and mm.albedo_texture != null and mm != membro and mm.albedo_color.r >= 0.99:
							continue
						(c as MeshInstance3D).material_override = membro

func _pele(m: StandardMaterial3D, cor: Color, cor_veia: Color, forca_veia: float) -> void:
	m.albedo_color = cor
	m.roughness = 0.7
	m.uv1_triplanar = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	if opcao_pele == "codigo":
		m.albedo_texture = _manchas_tex()
		m.uv1_scale = Vector3.ONE * 2.0
	else:
		m.albedo_texture = COURO
		m.uv1_scale = Vector3.ONE * POROS_POR_M
	# veias por cima (multiplica): rede fina e escura
	m.detail_enabled = true
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_albedo = _veias_tex(cor_veia, forca_veia)
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	m.uv2_triplanar = true
	m.uv2_scale = Vector3.ONE * VEIAS_POR_M

func _membro() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	_pele(m, Color(0.36, 0.32, 0.31), Color(0.25, 0.02, 0.05), 1.0)
	m.roughness = 0.6
	return m

func _carne() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.roughness = 0.5
	m.metallic_specular = 0.35
	m.uv1_triplanar = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	if opcao_carne == "couro":
		m.albedo_texture = COURO
		m.albedo_color = Color(0.24, 0.035, 0.03)
		m.uv1_scale = Vector3.ONE * 9.0
	else:
		m.albedo_texture = _ruido(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.05, [
			[0.0, Color(0.06, 0.01, 0.015)], [0.45, Color(0.18, 0.025, 0.03)], [0.75, Color(0.26, 0.06, 0.06)], [1.0, Color(0.16, 0.03, 0.07)]])
		m.uv1_scale = Vector3.ONE * 6.0
	return m

func _dente(m: StandardMaterial3D) -> void:
	m.uv1_triplanar = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.45 if opcao_dente == "sujo" else 0.85
	m.albedo_color = Color.WHITE
	if opcao_dente == "osso":
		m.albedo_texture = _ruido(FastNoiseLite.TYPE_CELLULAR, 0.09, [
			[0.0, Color(0.45, 0.43, 0.38)], [0.12, Color(0.72, 0.7, 0.64)], [1.0, Color(0.8, 0.78, 0.72)]])
		m.uv1_scale = Vector3.ONE * 14.0
	else:
		m.albedo_texture = _ruido(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.06, [
			[0.0, Color(0.35, 0.27, 0.15)], [0.4, Color(0.66, 0.58, 0.38)], [1.0, Color(0.82, 0.75, 0.52)]])
		m.uv1_scale = Vector3.ONE * 10.0

# --- texturas feitas por código (geradas uma vez só, 256 px, emendam sem costura) ---
static func _veias_tex(cor: Color, forca: float) -> Texture2D:
	var r := NoiseTexture2D.new()
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	n.frequency = 0.035
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 2
	n.seed = 31
	r.noise = n
	r.width = 256
	r.height = 256
	r.seamless = true
	var veia := Color.WHITE.lerp(cor, forca)
	var g := Gradient.new()
	g.set_color(0, veia)
	g.set_color(1, Color.WHITE)
	g.set_offset(1, 0.09)
	g.add_point(0.04, Color.WHITE.lerp(veia, 0.5))
	r.color_ramp = g
	return r

static func _manchas_tex() -> Texture2D:
	if _manchas == null:
		_manchas = _ruido(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.02, [
			[0.0, Color(0.62, 0.6, 0.55)], [0.5, Color(0.86, 0.84, 0.78)], [0.8, Color(0.92, 0.88, 0.8)], [1.0, Color(0.7, 0.66, 0.72)]])
	return _manchas

static func _ruido(tipo: int, freq: float, pontos: Array) -> Texture2D:
	var r := NoiseTexture2D.new()
	var n := FastNoiseLite.new()
	n.noise_type = tipo
	n.frequency = freq
	n.fractal_octaves = 4
	n.seed = 7
	r.noise = n
	r.width = 256
	r.height = 256
	r.seamless = true
	var g := Gradient.new()
	g.set_color(0, pontos[0][1])
	g.set_color(1, pontos[pontos.size() - 1][1])
	for i in range(1, pontos.size() - 1):
		g.add_point(pontos[i][0], pontos[i][1])
	r.color_ramp = g
	return r

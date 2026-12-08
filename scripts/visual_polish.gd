extends Node

# ==============================================================================
# POLIMENTO VISUAL (PROVISÓRIO ATÉ TER ARTE DE VERDADE)
# ==============================================================================
# Faz o cemitério parecer menos "caixas lisas no escuro", sem precisar de arquivos
# externos: luz da lua, névoa colorida, brilho nos postes, vinheta + granulado,
# e texturas geradas por código (terra, pedra, cascalho, madeira).
# Tudo é ajustável pelos @export abaixo. Para desligar: polish_enabled = false.

const Texturas := preload("res://scripts/texturas.gd")

@export var polish_enabled: bool = true

@export_group("Luz e Ambiente")
@export var moon_color: Color = Color(0.45, 0.55, 0.85)
@export var moon_energy: float = 1.05   # era 0,8: cemitério legível sem lanterna (só o exterior; subsolo não recebe lua)
@export var ambient_color: Color = Color(0.16, 0.20, 0.30)
@export var ambient_energy: float = 0.45
@export var fog_color: Color = Color(0.016, 0.018, 0.022)   # quase preto: o longe some no escuro (antes cinza 0.085 = véu cinza em tudo)
@export var fog_density: float = 0.03
@export var glow_intensity: float = 0.6
@export var contrast: float = 1.0      # o do Godot gira em 0,5 e apaga o escuro: o contraste vem da curva (ps1_preto/ps1_gama)
@export var saturation: float = 1.15

@export_group("Estilo retrô (PS1)")
@export var ps1_enabled: bool = true               # Pixelado + poucas cores + dither, como jogo de PS1
@export var ps1_resolution: Vector2 = Vector2(427, 240) # Quanto menor, mais pixelado (ex.: 320x180)
@export var ps1_color_levels: float = 24.0         # Níveis por canal (menos = mais "paleta limitada")
@export var ps1_dither: float = 0.05
@export var ps1_preto: float = 0.012      # tudo abaixo disto vira preto de verdade (tira o véu)
@export var ps1_gama: float = 1.0         # > 1 = mais contraste nos tons escuros/médios
@export var ps1_ganho: float = 1.25       # clareia o que tem luz (o preto continua preto): mais contraste

@export_group("Tela")
@export var vignette_strength: float = 0.7
@export var grain_strength: float = 0.035

@export_group("Texturas")
@export var textures_enabled: bool = true
@export var ground_tile_meters: float = 8.0   # De quantos em quantos metros o chão repete
@export var other_tile_meters: float = 3.0

# Cores originais (do cemiterio.tscn) -> tipo de textura
const KNOWN_MATERIALS := [
	{"cor": Color(0.12, 0.15, 0.11), "tipo": "terra"},
	{"cor": Color(0.24, 0.22, 0.19), "tipo": "cascalho"},
	{"cor": Color(0.28, 0.28, 0.30), "tipo": "pedra"},
	{"cor": Color(0.25, 0.23, 0.24), "tipo": "pedra"},
	{"cor": Color(0.20, 0.22, 0.20), "tipo": "pedra"},
	{"cor": Color(0.32, 0.32, 0.34), "tipo": "pedra"},
	{"cor": Color(0.18, 0.12, 0.08), "tipo": "madeira"},
]

var _vignette_material: ShaderMaterial = null

func _ready() -> void:
	if not polish_enabled:
		return
	var t0: int = Time.get_ticks_msec()
	_setup_environment()
	_setup_moonlight()
	_setup_screen_overlay()
	if textures_enabled:
		_apply_textures()
	print("[VISUAL] Polimento aplicado em %d ms." % (Time.get_ticks_msec() - t0))
	# bloom/oclusão/sombra suave/FSR conforme retrô e qualidade (configuracoes.gd), depois que o mapa montou
	Callable(preload("res://scripts/configuracoes.gd"), "aplicar_ao_vivo").call_deferred(get_tree())

# ------------------------------------------------------------------------------
# AMBIENTE (névoa, brilho, cor)
# ------------------------------------------------------------------------------
func _setup_environment() -> void:
	var we := get_parent().find_child("WorldEnvironment", true, false) as WorldEnvironment
	if not we or not we.environment:
		return
	var env: Environment = we.environment

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient_color
	env.ambient_light_energy = ambient_energy

	env.fog_enabled = true
	env.fog_light_color = fog_color
	env.fog_density = fog_density

	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	env.glow_enabled = true
	env.glow_intensity = glow_intensity
	env.glow_bloom = 0.0   # bloom > 0 espalha brilho na tela toda (névoa cinza); só as luzes brilham

	env.adjustment_enabled = true
	env.adjustment_contrast = contrast
	env.adjustment_saturation = saturation

	# Só têm efeito no renderizador Forward+ (ignorados nos outros)
	var cfg = preload("res://scripts/configuracoes.gd")
	cfg.carregar()
	env.adjustment_brightness = cfg.brilho
	env.ssao_enabled = cfg.efeitos
	# Névoa volumétrica tirada: era o véu cinza-azulado por cima de tudo no Alto
	env.volumetric_fog_enabled = false

func _setup_moonlight() -> void:
	var moon := get_parent().find_child("DirectionalLight3D", true, false) as DirectionalLight3D
	if not moon:
		return
	moon.light_color = moon_color
	moon.light_energy = moon_energy
	moon.set_meta("sombra_base", true)
	moon.shadow_enabled = preload("res://scripts/configuracoes.gd").sombras
	# 2 cascatas até 40 m (o padrão era 4 até 100 m): metade dos draw calls de sombra.
	# Com a névoa, sombra de lua além de 40 m nem aparece.
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 40.0
	# Não ilumina a camada 2 (subsolo; ver mapa_expansao._subsolo_sem_lua)
	moon.light_cull_mask = moon.light_cull_mask & ~2
	# Sem sombra (preset Baixo) a lua atravessa o telhado da capela. A lua subiu para
	# clarear o exterior; a capela continua recebendo a lua antiga por uma luz só dela.
	if not moon.shadow_enabled:
		_capela_com_lua_antiga.call_deferred(moon)

const LUA_CAPELA := 0.8          # energia da lua antes do ajuste do exterior
const CAMADA_CAPELA := 4         # camada visual 3: chão, paredes e coisas dentro da capela
func _capela_com_lua_antiga(moon: DirectionalLight3D) -> void:
	# espera o mapa e os detalhes da capela terminarem de montar
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(moon):
		return
	moon.light_cull_mask = moon.light_cull_mask & ~CAMADA_CAPELA
	var lua := DirectionalLight3D.new()
	lua.name = "LuaCapela"
	lua.light_color = moon.light_color
	lua.light_energy = LUA_CAPELA
	lua.shadow_enabled = false
	lua.light_cull_mask = CAMADA_CAPELA
	moon.add_sibling(lua)
	lua.global_transform = moon.global_transform
	_marcar_capela(get_parent())

func _marcar_capela(n: Node) -> void:
	# padre, jogadores e itens se mexem: ficam com a lua normal
	if n.is_in_group("ghost") or n.is_in_group("players") or n.is_in_group("items"):
		return
	if n is GeometryInstance3D or n is Decal:
		var p: Vector3 = (n as Node3D).global_position
		if absf(p.x) < 7.4 and p.z > -46.4 and p.z < -19.6 and p.y > -0.9:
			if n is Decal:
				(n as Decal).cull_mask |= CAMADA_CAPELA
			elif (n as GeometryInstance3D).layers & 1:
				var g := n as GeometryInstance3D
				g.layers = (g.layers & ~1) | CAMADA_CAPELA
	for c in n.get_children():
		_marcar_capela(c)

# ------------------------------------------------------------------------------
# VINHETA + GRANULADO (cobre a tela toda, por cima do jogo e abaixo do HUD)
# ------------------------------------------------------------------------------
func _setup_screen_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.name = "TelaTerror"
	layer.layer = 0
	add_child(layer)

	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float vignette_strength = 0.7;
uniform float grain_strength = 0.06;
uniform bool ps1 = false;
uniform vec2 pixel_res = vec2(427.0, 240.0);
uniform float color_levels = 24.0;
uniform float dither_strength = 0.05;
uniform float preto = 0.018;
uniform float gama = 1.0;
uniform float ganho = 1.25;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Matriz de Bayer 4x4 (dither ordenado, o "xadrez" típico de PS1)
float bayer4(ivec2 p) {
	int x = p.x % 4;
	int y = p.y % 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[y * 4 + x] / 16.0;
}

void fragment() {
	vec2 centered = SCREEN_UV - vec2(0.5);
	float v = smoothstep(0.30, 0.85, length(centered * vec2(1.0, 0.85)) * 1.25);
	float g = (hash(SCREEN_UV * 1000.0 + vec2(TIME * 37.0, TIME * 11.0)) - 0.5) * grain_strength;

	if (ps1) {
		vec2 cell = floor(SCREEN_UV * pixel_res);
		vec2 uv = (cell + 0.5) / pixel_res;
		vec3 c = texture(screen_tex, uv).rgb;
		// curva: ponto de preto + gama (preto de verdade, contraste sem apagar o escuro)
		c = pow(max(c - preto, vec3(0.0)) / (1.0 - preto), vec3(gama)) * ganho;
		// dither proporcional ao degrau de cor e sumindo no preto (preto fica preto)
		float lum = max(c.r, max(c.g, c.b));
		c += (bayer4(ivec2(cell)) - 0.5) * dither_strength * smoothstep(0.0, 0.1, lum);
		c = floor(c * color_levels + 0.5) / color_levels;
		c = mix(c, vec3(0.0), v * vignette_strength);
		c += g * (0.25 + lum);   // granulado mais forte no claro, quase nada no preto
		c = max(c, vec3(0.0));
		COLOR = vec4(c, 1.0);
	} else {
		// Visual normal (opção nas configurações): mesma curva de contraste, sem pixelar,
		// sem paleta e sem dither (resolução cheia)
		vec3 c = texture(screen_tex, SCREEN_UV).rgb;
		c = pow(max(c - preto, vec3(0.0)) / (1.0 - preto), vec3(gama)) * ganho;
		float lum = max(c.r, max(c.g, c.b));
		c = mix(c, vec3(0.0), v * vignette_strength);
		c += g * (0.25 + lum) * 0.6;
		COLOR = vec4(max(c, vec3(0.0)), 1.0);
	}
}
"""
	_vignette_material = ShaderMaterial.new()
	_vignette_material.shader = shader
	_vignette_material.set_shader_parameter("vignette_strength", vignette_strength)
	_vignette_material.set_shader_parameter("grain_strength", grain_strength)
	_vignette_material.set_shader_parameter("ps1", ps1_enabled and preload("res://scripts/configuracoes.gd").retro)
	_vignette_material.set_shader_parameter("pixel_res", ps1_resolution)
	_vignette_material.set_shader_parameter("color_levels", ps1_color_levels)
	_vignette_material.set_shader_parameter("dither_strength", ps1_dither)
	_vignette_material.set_shader_parameter("preto", ps1_preto)
	_vignette_material.set_shader_parameter("gama", ps1_gama)
	_vignette_material.set_shader_parameter("ganho", ps1_ganho)
	rect.material = _vignette_material
	rect.add_to_group("tela_ps1")
	layer.add_child(rect)

# ------------------------------------------------------------------------------
# TEXTURAS PROCEDURAIS
# ------------------------------------------------------------------------------
func _apply_textures() -> void:
	var cemiterio := get_parent().find_child("Cemiterio", true, false)
	if not cemiterio:
		return

	# Descobre os materiais usados e agrupa por tipo
	var por_tipo: Dictionary = {}
	_collect_materials(cemiterio, por_tipo)

	for tipo in por_tipo.keys():
		var mats: Array = por_tipo[tipo]
		var tam: int = 512 if tipo == "terra" else 256
		var tile_m: float = ground_tile_meters if tipo == "terra" else other_tile_meters
		# Textura de arquivo (CC0, assets/texturas) quando existe
		if Texturas.textura(tipo) != null:
			for m in mats:
				var mat_a: StandardMaterial3D = m
				Texturas.aplicar(mat_a, tipo, tile_m)
				# A textura gerada era clara (~0,8); a de arquivo tem brilho ~0,59
				mat_a.albedo_color = mat_a.albedo_color * (0.8 / Texturas.BRILHO_MEDIO)
			continue
		var tex := _make_textures(tipo, tam)
		for m in mats:
			var mat: StandardMaterial3D = m
			mat.albedo_texture = tex[0]
			mat.normal_enabled = true
			mat.normal_texture = tex[1]
			mat.normal_scale = 0.8
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3.ONE / tile_m
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

func _collect_materials(node: Node, por_tipo: Dictionary) -> void:
	var mat: Material = null
	if node is GeometryInstance3D and node.material_override:
		mat = node.material_override
	elif node is MeshInstance3D and node.mesh:
		mat = node.mesh.surface_get_material(0) if node.mesh.get_surface_count() > 0 else null
	elif node is CSGPrimitive3D:
		mat = node.get("material")

	if mat is StandardMaterial3D and mat.albedo_texture == null:
		var tipo := _tipo_do_material(mat)
		if tipo != "":
			if not por_tipo.has(tipo):
				por_tipo[tipo] = []
			if not (mat in por_tipo[tipo]):
				por_tipo[tipo].append(mat)

	for c in node.get_children():
		_collect_materials(c, por_tipo)

func _tipo_do_material(mat: StandardMaterial3D) -> String:
	for k in KNOWN_MATERIALS:
		var c: Color = k["cor"]
		if absf(mat.albedo_color.r - c.r) < 0.015 and absf(mat.albedo_color.g - c.g) < 0.015 \
				and absf(mat.albedo_color.b - c.b) < 0.015:
			return k["tipo"]
	return ""

# Devolve [textura_de_cor, textura_normal]. A cor fica em tons de cinza claros
# (o albedo_color original do material continua tingindo).
func _make_textures(tipo: String, tam: int) -> Array:
	var base := FastNoiseLite.new()
	base.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	base.fractal_octaves = 4
	var detalhe := FastNoiseLite.new()
	detalhe.noise_type = FastNoiseLite.TYPE_SIMPLEX
	detalhe.fractal_octaves = 2

	var rachadura: FastNoiseLite = null
	match tipo:
		"terra":
			base.frequency = 0.012
			detalhe.frequency = 0.12
		"cascalho":
			base.frequency = 0.02
			detalhe.frequency = 0.35
			detalhe.noise_type = FastNoiseLite.TYPE_CELLULAR
		"pedra":
			base.frequency = 0.015
			detalhe.frequency = 0.08
			rachadura = FastNoiseLite.new()
			rachadura.noise_type = FastNoiseLite.TYPE_CELLULAR
			rachadura.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
			rachadura.frequency = 0.03
		"madeira":
			base.frequency = 0.01
			detalhe.frequency = 0.05

	var img_base: Image = base.get_seamless_image(tam, tam)
	var img_det: Image = detalhe.get_seamless_image(tam, tam)
	var img_rach: Image = rachadura.get_seamless_image(tam, tam) if rachadura else null

	var altura := PackedFloat32Array()
	altura.resize(tam * tam)
	var cor_img := Image.create(tam, tam, false, Image.FORMAT_RGB8)

	for y in range(tam):
		for x in range(tam):
			var b: float = img_base.get_pixel(x, y).r
			var d: float = img_det.get_pixel(x, y).r
			var h: float = b * 0.65 + d * 0.35
			var tom: float = 0.0
			match tipo:
				"terra":
					tom = 0.55 + h * 0.5
				"cascalho":
					tom = 0.45 + h * 0.6
				"pedra":
					tom = 0.55 + h * 0.45
					var r: float = img_rach.get_pixel(x, y).r
					# linhas escuras onde as "células" se encontram (rachaduras)
					tom *= 0.55 + 0.45 * smoothstep(0.02, 0.18, r)
					h = h * 0.6 + r * 0.4
				"madeira":
					# veios: ruído esticado em uma direção
					var veio: float = 0.5 + 0.5 * sin((float(x) * 0.35 + b * 18.0))
					tom = 0.5 + h * 0.3 + veio * 0.25
					h = veio
			altura[y * tam + x] = h
			cor_img.set_pixel(x, y, Color(tom, tom, tom * 0.97))

	# Mapa normal a partir da altura (diferenças com os vizinhos)
	var normal_img := Image.create(tam, tam, false, Image.FORMAT_RGB8)
	var forca: float = 2.5
	for y in range(tam):
		for x in range(tam):
			var hl: float = altura[y * tam + (x - 1 + tam) % tam]
			var hr: float = altura[y * tam + (x + 1) % tam]
			var hu: float = altura[((y - 1 + tam) % tam) * tam + x]
			var hd: float = altura[((y + 1) % tam) * tam + x]
			var n := Vector3((hl - hr) * forca, (hu - hd) * forca, 1.0).normalized()
			normal_img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))

	cor_img.generate_mipmaps()
	normal_img.generate_mipmaps()
	return [ImageTexture.create_from_image(cor_img), ImageTexture.create_from_image(normal_img)]

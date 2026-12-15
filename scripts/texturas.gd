extends RefCounted

# ==============================================================================
# TEXTURAS DE ARQUIVO (Poly Haven, CC0) — ver assets/LICENCAS.md
# ==============================================================================
# Uso: const Texturas := preload("res://scripts/texturas.gd")
#      Texturas.aplicar(material, "pedra", 3.0)
# As imagens foram reduzidas (256/512 px), com 64 cores e brilho médio
# normalizado (~0,59), então o albedo_color do material escurece/tinge.
# Se o arquivo não existir, devolve null e quem chamou usa a textura gerada.
# Para trocar a textura de um tipo, troque o nome em ARQUIVO.

const PASTA := "res://assets/texturas/"
const ARQUIVO := {
	"terra": "brown_mud_leaves_01",
	"cascalho": "rocks_ground_02",
	"pedra": "stone_wall_02",
	"reboco": "rustic_stone_wall",
	"madeira": "weathered_brown_planks",
	"ferro": "rusty_metal_02",
	"piso_capela": "monastery_stone_floor",
	"reboco_interno": "damaged_plaster",
	"lambri": "medieval_wood",
	# subsolo: cada sala com parede e piso próprios
	"sub_salao_parede": "medieval_blocks_02",
	"sub_salao_piso": "cobblestone_floor_04",
	"sub_sul_parede": "mossy_stone_wall",
	"sub_sul_piso": "mossy_cobblestone",
	"sub_leste_parede": "castle_brick_07",
	"sub_leste_piso": "brick_floor_02",
	"sub_pent_parede": "castle_brick_02_red",
	"sub_pent_piso": "dirty_tiles",
	"teto_madeira": "old_planks_02",
	# 2º subsolo (y -7): casa de força + escada, sala oeste, sala leste, sala da cela; chão de terra cavada
	"sub_fundo_parede": "rustic_stone_wall",
	"sub_fundo_parede_b": "medieval_blocks_02",
	"sub_fundo_parede_c": "damaged_plaster",
	"sub_fundo_parede_d": "mossy_stone_wall",
	"sub_fundo_piso": "rocks_ground_02",
	"sub_fundo_teto": "old_planks_02",
	# exterior
	"casca": "bark_brown_02",
	"telha": "clay_roof_tiles_02",
	"ardosia": "grey_roof_tiles",
	"casa_parede": "plaster_stone_wall_01",
	"folhagem": "forest_leaves_04",
	"chao_floresta": "leaves_forest_ground",
}
const BRILHO_MEDIO := 0.59
# Normal map (gerado do próprio difuso, 256 px, em assets/texturas/normal/<nome>_n.png).
# Só liga na qualidade Média/Alta: no Baixo o material fica sem (PC fraco).
const PASTA_NORMAL := "res://assets/texturas/normal/"
const FORCA_NORMAL := 0.8
# Chão de terra/pedrinha: o relevo gerado inclina ~30 graus em todo lugar e de perto virava gosma ondulada
const FORCA_POR_TIPO := {"terra": 0.28, "cascalho": 0.3, "chao_floresta": 0.35, "sub_fundo_piso": 0.45}
const Config := preload("res://scripts/configuracoes.gd")

static var _cache: Dictionary = {}
static var _cache_n: Dictionary = {}
# Materiais que têm normal map (para ligar/desligar quando a qualidade muda)
static var _com_normal: Array[WeakRef] = []

static func textura(tipo: String) -> Texture2D:
	if _cache.has(tipo):
		return _cache[tipo]
	var t: Texture2D = null
	if ARQUIVO.has(tipo):
		var caminho: String = PASTA + ARQUIVO[tipo] + ".png"
		if ResourceLoader.exists(caminho):
			t = load(caminho) as Texture2D
	_cache[tipo] = t
	return t

static func normal(tipo: String) -> Texture2D:
	if _cache_n.has(tipo):
		return _cache_n[tipo]
	var t: Texture2D = null
	if ARQUIVO.has(tipo):
		var caminho: String = PASTA_NORMAL + ARQUIVO[tipo] + "_n.png"
		if ResourceLoader.exists(caminho):
			t = load(caminho) as Texture2D
	_cache_n[tipo] = t
	return t

static func normal_ligado() -> bool:
	return Config.qualidade >= 1

# tipos que ganham rugosidade variável (pedra/piso/ferro); madeira, reboco, terra e cascalho ficam foscos
const BRILHAM := ["pedra", "piso_capela", "sub_salao_piso", "sub_sul_piso", "sub_leste_piso",
	"sub_pent_piso", "sub_fundo_piso", "ferro"]
# Visual normal (não retrô): filtro suave e rugosidade que varia com a própria textura
# (as partes escuras ficam um pouco mais lisas, como pedra úmida). No Baixo fica sem a rugosidade.
static func _ajustar_visual(m: StandardMaterial3D) -> void:
	if Config.retro:
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
		m.roughness_texture = null
	else:
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if Config.qualidade >= 1 and m.albedo_texture and str(m.get_meta("tipo_tex", "")) in BRILHAM:
			if m.roughness_texture == null or m.roughness_texture == m.albedo_texture:
				m.roughness_texture = m.albedo_texture
				m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
				m.roughness = 1.0   # rugosidade = cinza da textura (~0,6 de média; o escuro fica mais liso)
		elif m.roughness_texture == m.albedo_texture:
			m.roughness_texture = null

# Liga/desliga o normal map em todos os materiais (chamado quando a qualidade muda)
static func atualizar_qualidade() -> void:
	var ligado := normal_ligado()
	var vivos: Array[WeakRef] = []
	for w in _com_normal:
		var m := w.get_ref() as StandardMaterial3D
		if m:
			if m.normal_texture:
				m.normal_enabled = ligado
			_ajustar_visual(m)
			vivos.append(w)
	_com_normal = vivos

# Põe a textura no material (triplanar no mundo, filtro "nearest" estilo PS1).
# Retorna false se não tem arquivo para esse tipo.
static func aplicar(m: StandardMaterial3D, tipo: String, ladrilho_m: float) -> bool:
	var t := textura(tipo)
	if t == null:
		return false
	m.albedo_texture = t
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / ladrilho_m
	# anisotrópico: chão e paredes de longe/de lado ficam nítidos (antes borrava)
	m.set_meta("tipo_tex", tipo)
	_ajustar_visual(m)
	var n := normal(tipo)
	if n:
		m.normal_texture = n
		m.normal_scale = FORCA_POR_TIPO.get(tipo, FORCA_NORMAL)
		m.normal_enabled = normal_ligado()
	_com_normal.append(weakref(m))   # todos: o filtro/rugosidade mudam com retrô e qualidade
	return true

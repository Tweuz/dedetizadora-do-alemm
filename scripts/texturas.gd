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

# Liga/desliga o normal map em todos os materiais (chamado quando a qualidade muda)
static func atualizar_qualidade() -> void:
	var ligado := normal_ligado()
	var vivos: Array[WeakRef] = []
	for w in _com_normal:
		var m := w.get_ref() as StandardMaterial3D
		if m:
			m.normal_enabled = ligado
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
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	var n := normal(tipo)
	if n:
		m.normal_texture = n
		m.normal_scale = FORCA_NORMAL
		m.normal_enabled = normal_ligado()
		_com_normal.append(weakref(m))
	return true

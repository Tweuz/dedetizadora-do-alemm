extends Node3D
## Casa de velório (Vigília, fase 1: visual). Montada toda por código, igual em todas as máquinas.
##
## Planta (metros; frente da casa ao sul, em z = 6; -Z = norte):
##   Térreo (piso y 0, teto 3,2): hall (x -2..2, z 0..6), corredor (x -0,8..0,8, z -6..0),
##     sala (x -8..-2, z 0..6), cozinha (x -8..-2, z -6..0), capela com o caixão (x 2..8, z -6..6).
##     Escada para cima: x -2..-0,8, sobe de z 0 até z -5 (patamar em z -6..-5).
##     Escada do porão: x 0,8..2, desce de z -5 (patamar em z -6..-5) até z -0,4 (y -3).
##   Andar de cima (piso y 3,4, teto 6,4): corredor (x -2..2), quarto do casal (x -8..-2, z 0..6),
##     rouparia (x -8..-2, z -6..0), quarto do falecido (x 2..8, z 0..6), banheiro (x 2..8, z -6..0).
##   Porão (piso y -3, teto -0,2): corredor (x -2..2), cripta (x -8..-2, z -6..0),
##     depósito (x -8..-2, z 0..6), caldeira (x 2..8, z -6..6).
##   Quintal: z -6..-14 (muro, poço, árvore morta, cova). Frente: varanda e jardim até z 10.
##   Corredores laterais (x ±8..±9,5) ligam a frente ao quintal: dá a volta na casa.
##
## Paredes, pisos e peças simples viram UMA malha por material (poucas chamadas de desenho);
## a colisão fica num StaticBody3D só (camada 1). Móveis: modelos CC0 do Poly Haven em
## assets/casa/modelos (caixa de colisão pelo tamanho do modelo).

const PortaCasa := preload("res://scripts/porta_casa.gd")
const Texturas := preload("res://scripts/texturas.gd")
const Config := preload("res://scripts/configuracoes.gd")
const MODELOS := "res://assets/casa/modelos/"
const PBR := "res://assets/casa/texturas/"

const Y_TERREO := 0.0
const Y_CIMA := 3.4
const Y_PORAO := -3.0
const ALT_TERREO := 3.2
const ALT_CIMA := 3.0
const ALT_PORAO := 2.8
const ESP := 0.2
const ALT_PORTA := 2.15

# cômodos (Rect2: x, z, largura, fundo), pelas linhas de centro das paredes
const HALL := Rect2(-2, 0, 4, 6)
const CORREDOR := Rect2(-0.8, -6, 1.6, 6)
const SALA := Rect2(-8, 0, 6, 6)
const COZINHA := Rect2(-8, -6, 6, 6)
const CAPELA := Rect2(2, -6, 6, 12)
const Q_CASAL := Rect2(-8, 0, 6, 6)
const ROUPARIA := Rect2(-8, -6, 6, 6)
const Q_FALECIDO := Rect2(2, 0, 6, 6)
const BANHEIRO := Rect2(2, -6, 6, 6)
const CORREDOR_CIMA := Rect2(-2, -6, 4, 12)
const DEPOSITO := Rect2(-8, 0, 6, 6)
const CRIPTA := Rect2(-8, -6, 6, 6)
const CALDEIRA := Rect2(2, -6, 6, 12)
const CORREDOR_PORAO := Rect2(-2, -6, 4, 12)
const QUINTAL := Rect2(-9.5, -14, 19, 8)
const POCO := Vector3(3.5, 0, -10.5)
const SINO := Vector3(6.6, 0, -7.6)      # sineta do quintal (chamado do sino)
const ESPELHOS := [Vector3(3.2, Y_CIMA + 1.45, 0.13), Vector3(4.8, Y_CIMA + 1.45, 0.13)]   # quarto do falecido (1,6 m entre eles, como no noite.gd)
const QUADRO := Vector3(2.1, Y_PORAO + 1.3, -3.96)   # chaves dos fusíveis na caldeira
const RADIO := Vector3(7.22, Y_CIMA + 0.66, 5.66)

# material: [textura PBR em assets/casa/texturas (vazio = nenhuma), tipo de texturas.gd (reserva),
#            ladrilho em metros, tom, aspereza]
const MATS := {
	"fachada": ["weathered_plank_siding", "casa_parede", 2.4, Color(0.62, 0.6, 0.56), 0.95],
	"papel_sala": ["decrepit_wallpaper", "reboco_interno", 2.0, Color(0.66, 0.58, 0.5), 0.9],
	"papel_hall": ["peeling_painted_wall", "reboco_interno", 2.2, Color(0.55, 0.6, 0.56), 0.9],
	"papel_quarto": ["decrepit_wallpaper", "reboco_interno", 2.0, Color(0.62, 0.52, 0.52), 0.9],
	"reboco": ["worn_cracked_plaster", "reboco_interno", 2.5, Color(0.62, 0.62, 0.6), 0.95],
	"lambri": ["dark_paneled_wood", "lambri", 1.4, Color(0.85, 0.75, 0.66), 0.7],
	"azulejo": ["worn_tile_floor", "sub_pent_piso", 1.4, Color(0.95, 0.95, 0.9), 0.5],
	"pedra_porao": ["old_stone_wall", "sub_salao_parede", 2.2, Color(0.75, 0.73, 0.7), 0.95],
	"tijolo": ["mossy_brick", "sub_leste_parede", 2.0, Color(0.8, 0.72, 0.68), 0.95],
	"piso_madeira": ["old_wood_floor", "teto_madeira", 2.0, Color(0.8, 0.72, 0.66), 0.8],
	"piso_capela": ["herringbone_parquet", "piso_capela", 1.8, Color(0.62, 0.52, 0.46), 0.85],
	"piso_cozinha": ["stone_tiles", "sub_pent_piso", 1.6, Color(0.8, 0.76, 0.7), 0.7],
	"piso_porao": ["damaged_concrete_floor", "sub_salao_piso", 2.5, Color(0.7, 0.68, 0.65), 0.95],
	"teto": ["roof_planks", "teto_madeira", 2.0, Color(0.42, 0.37, 0.34), 0.9],
	"madeira": ["dark_wooden_planks", "madeira", 1.5, Color(0.9, 0.8, 0.7), 0.85],
	"madeira_escura": ["dark_wooden_planks", "madeira", 1.5, Color(0.5, 0.42, 0.36), 0.7],
	"porta": ["rough_pine_door", "madeira", 1.2, Color(0.55, 0.45, 0.38), 0.75],
	"telhado": ["roof_tiles_14", "ardosia", 2.0, Color(0.6, 0.6, 0.62), 0.9],
	"terra": ["forest_floor", "terra", 3.0, Color(0.7, 0.66, 0.6), 1.0],
	"muro": ["medieval_blocks_03", "sub_leste_parede", 2.2, Color(0.7, 0.66, 0.62), 0.95],
	"pedra": ["plastered_stone_wall", "pedra", 1.5, Color(0.75, 0.74, 0.72), 0.95],
	"ferro": ["", "ferro", 1.0, Color(0.35, 0.3, 0.28), 0.6],
	"casca": ["", "casca", 1.5, Color(0.45, 0.4, 0.36), 1.0],
	"tapete": ["dirty_carpet", "", 1.2, Color(0.6, 0.22, 0.2), 1.0],
	"tapete_azul": ["dirty_carpet", "", 1.2, Color(0.25, 0.3, 0.42), 1.0],
	"cortina": ["velour_velvet", "", 0.8, Color(0.5, 0.1, 0.12), 0.9],
	"veludo_preto": ["velour_velvet", "", 0.6, Color(0.08, 0.08, 0.09), 0.85],
	"lencol": ["", "", 1.0, Color(0.62, 0.6, 0.55), 0.95],
	"colchao": ["", "", 1.0, Color(0.5, 0.44, 0.34), 0.95],
	"esmalte": ["", "", 1.0, Color(0.78, 0.77, 0.72), 0.25],
	"vidro": ["", "", 1.0, Color(0.05, 0.06, 0.07), 0.08],
	"cera": ["", "", 1.0, Color(0.85, 0.8, 0.68), 0.6],
	"flor_seca": ["", "", 1.0, Color(0.2, 0.16, 0.08), 1.0],
	"petala_seca": ["", "", 1.0, Color(0.3, 0.1, 0.08), 1.0],
	"folha_seca": ["", "", 1.0, Color(0.14, 0.15, 0.08), 1.0],
	"latao": ["", "", 1.0, Color(0.45, 0.35, 0.16), 0.4],
	"caixao": ["", "madeira", 1.0, Color(0.2, 0.11, 0.07), 0.35],
	"cetim": ["", "", 1.0, Color(0.75, 0.72, 0.66), 0.5],
	"carvao": ["", "", 1.0, Color(0.04, 0.04, 0.04), 1.0],
	"preto": ["", "", 1.0, Color(0.0, 0.0, 0.0), 1.0],
	"agua_suja": ["", "", 1.0, Color(0.06, 0.05, 0.03), 0.05],
	"teia": ["", "", 1.0, Color(0.75, 0.75, 0.72), 1.0],
}

class Acc:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var tg := PackedFloat32Array()

var _acc: Dictionary = {}          # material -> Acc
var _mats: Dictionary = {}
var _corpo: StaticBody3D           # colisão da estrutura
var _moveis_corpo: StaticBody3D    # colisão dos móveis
var _moveis: Node3D
var _portas: Node3D
var _aabb_cache: Dictionary = {}
var _cena_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _tex_teia: Texture2D

## Pontos de vela (posição da chama), lidos pela iluminação.
var velas: Array[Vector3] = []


func _ready() -> void:
	_rng.seed = 1607
	_corpo = StaticBody3D.new()
	_corpo.name = "Estrutura"
	_corpo.collision_layer = 1
	_corpo.collision_mask = 0
	add_child(_corpo)
	_moveis = Node3D.new()
	_moveis.name = "Moveis"
	add_child(_moveis)
	_moveis_corpo = StaticBody3D.new()
	_moveis_corpo.name = "MoveisColisao"
	_moveis_corpo.collision_layer = 1
	_moveis_corpo.collision_mask = 0
	add_child(_moveis_corpo)
	_portas = Node3D.new()
	_portas.name = "Portas"
	_construir()


func _construir() -> void:
	var t := Time.get_ticks_msec()
	for f in [_terreo, _andar_cima, _porao, _telhado, _exterior, _mobiliar_terreo, _mobiliar_cima,
			_mobiliar_porao, _mobiliar_exterior, _detalhes_gerais, _fechar_malhas]:
		f.call()
		if OS.has_environment("CASA_TEMPO"):
			print("[CASA] ", f.get_method(), " ", Time.get_ticks_msec() - t, " ms")
	_marcadores()
	# a navegação é assada antes das portas entrarem (porta fechada não corta a malha; a lógica abre)
	if not multiplayer.has_multiplayer_peer() or multiplayer.is_server():
		_assar_navegacao()
	if OS.has_environment("CASA_TEMPO"):
		print("[CASA] navegação ", Time.get_ticks_msec() - t, " ms")
	add_child(_portas)
	_criar_portas()
	var luz := preload("res://scripts/casa_luz.gd").new()
	luz.name = "Luzes"
	add_child(luz)
	var som := preload("res://scripts/casa_som.gd").new()
	som.name = "Som"
	add_child(som)
	var ch := preload("res://scripts/chamados_visual.gd").new()
	ch.name = "Chamados"
	add_child(ch)
	# pós-processamento final (um shader só), se a cena ainda não tiver um filtro de tela
	if not has_meta("sem_ambiente") and get_tree().get_nodes_in_group("tela_ps1").is_empty():
		var pos := preload("res://scripts/pos_processo.gd").new()
		pos.name = "PosProcesso"
		add_child(pos)


# ==============================================================================
# ESTRUTURA
# ==============================================================================

func _terreo() -> void:
	var y0 := Y_TERREO
	var y1 := y0 + ALT_TERREO
	var lam := 1.05   # altura do lambri
	# --- lajes (piso em cima, teto do porão embaixo)
	_laje(SALA, y0, "piso_madeira", "teto")
	_laje(COZINHA, y0, "piso_cozinha", "teto")
	_laje(CAPELA, y0, "piso_capela", "teto")
	_laje(HALL, y0, "piso_madeira", "teto")
	_laje(Rect2(-0.8, -6, 1.6, 6), y0, "piso_madeira", "teto")
	_laje(Rect2(-2, -6, 1.2, 6), y0, "piso_madeira", "teto")
	_laje(Rect2(0.8, -1, 1.2, 1), y0, "piso_madeira", "teto")
	_laje(Rect2(0.8, -6, 1.2, 1), y0, "piso_madeira", "teto")   # patamar no alto da escada do porão
	# --- paredes externas (lado de fora = fachada)
	# sul (frente): sala | hall | capela
	_parede_dupla("x", 6, -8, -2, y0, y1, lam, "papel_sala", "lambri", "fachada", [[-6, -4, 0.9, 2.3]])
	_parede_dupla("x", 6, -2, 2, y0, y1, lam, "papel_hall", "lambri", "fachada", [[-0.55, 0.55, y0, ALT_PORTA]])
	_parede_dupla("x", 6, 2, 8, y0, y1, lam, "reboco", "lambri", "fachada", [[3.6, 4.4, 1.0, 2.7], [5.6, 6.4, 1.0, 2.7]])
	# norte (fundos): cozinha | corredor+escada | capela
	_parede_dupla("x", -6, -8, -2, y0, y1, 1.4, "reboco", "azulejo", "fachada", [[-6.65, -5.55, y0, ALT_PORTA], [-4.2, -2.8, 1.0, 2.2]], -1)
	_parede_dupla("x", -6, -2, 2, y0, y1, 0.0, "papel_hall", "papel_hall", "fachada", [[-0.55, 0.55, y0, ALT_PORTA]], -1)
	_parede_dupla("x", -6, 2, 8, y0, y1, lam, "reboco", "lambri", "fachada", [], -1)
	# oeste: cozinha | sala
	_parede_dupla("z", -8, -6, 0, y0, y1, 1.4, "reboco", "azulejo", "fachada", [[-4, -2.4, 1.0, 2.2]], -1)
	_parede_dupla("z", -8, 0, 6, y0, y1, lam, "papel_sala", "lambri", "fachada", [[2, 4, 0.9, 2.3]], -1)
	# leste: capela (porta lateral para o corredor de fora)
	_parede_dupla("z", 8, -6, 6, y0, y1, lam, "reboco", "lambri", "fachada", [[-5.35, -4.25, y0, ALT_PORTA], [-1.4, -0.6, 1.0, 2.7], [2.6, 3.4, 1.0, 2.7]])
	# --- paredes internas
	_parede_int("z", -2, 0, 6, y0, y1, lam, ["papel_sala", "lambri"], ["papel_hall", "lambri"], [[3.2, 4.3, y0, ALT_PORTA]])
	_parede_int("z", -2, -6, 0, y0, y1, 1.4, ["reboco", "azulejo"], ["papel_hall", "papel_hall"], [])
	_parede_int("x", 0, -8, -2, y0, y1, 1.4, ["reboco", "azulejo"], ["papel_sala", "lambri"], [[-5.6, -4.5, y0, ALT_PORTA]])
	_parede_int("z", -0.8, -6, 0, y0, y1, 0.0, ["papel_hall", "papel_hall"], ["papel_hall", "papel_hall"], [])
	_parede_int("z", 2, -6, 6, y0, y1, lam, ["papel_hall", "lambri"], ["reboco", "lambri"], [[2.8, 4.5, y0, ALT_PORTA]])
	# --- escadas
	_escada(-2, -0.8, 0.0, -5.0, Y_TERREO, Y_CIMA, "madeira_escura")
	_escada(0.8, 2.0, -0.4, -5.0, Y_PORAO, Y_TERREO, "madeira_escura")
	# guarda-corpo do buraco da escada do porão (entrada pelo lado norte, z -6..-4,8)
	_guarda_corpo("z", 0.8, -4.8, -1.0, y0)
	_guarda_corpo("x", -1.0, 0.8, 2.0, y0)
	# --- batentes, rodapés e sancas
	for b in [["x", 6, -0.55, 0.55], ["x", -6, -6.65, -5.55], ["x", -6, -0.55, 0.55], ["z", 8, -5.35, -4.25],
			["z", -2, 3.2, 4.3], ["x", 0, -5.6, -4.5], ["z", 2, 2.8, 4.5]]:
		_batente(b[0], b[1], b[2], b[3], y0, y0 + ALT_PORTA)
	for r in [SALA, HALL, COZINHA, CAPELA]:
		_rodape(r, y0, y1)
	_janelas([
		["x", 6, -6, -4, 0.9, 2.3, 1, true], ["x", 6, 3.6, 4.4, 1.0, 2.7, 1, false], ["x", 6, 5.6, 6.4, 1.0, 2.7, 1, false],
		["x", -6, -4.2, -2.8, 1.0, 2.2, -1, true], ["z", -8, -4, -2.4, 1.0, 2.2, -1, true], ["z", -8, 2, 4, 0.9, 2.3, -1, true],
		["z", 8, -1.4, -0.6, 1.0, 2.7, 1, false], ["z", 8, 2.6, 3.4, 1.0, 2.7, 1, false],
	], y0)


func _andar_cima() -> void:
	var y0 := Y_CIMA
	var y1 := y0 + ALT_CIMA
	# lajes (piso em cima e o teto do térreo embaixo); buraco da escada x -2..-0,8, z -5..-1,6
	for r in [Q_CASAL, ROUPARIA, Q_FALECIDO, BANHEIRO]:
		_laje(r, y0, "piso_madeira", "teto")
	_laje(Rect2(-0.8, -6, 2.8, 12), y0, "piso_madeira", "teto")
	_laje(Rect2(-2, -6, 1.2, 1), y0, "piso_madeira", "teto")
	_laje(Rect2(-2, -1.6, 1.2, 7.6), y0, "piso_madeira", "teto")
	# externas
	_parede_dupla("x", 6, -8, -2, y0, y1, 0.0, "papel_quarto", "papel_quarto", "fachada", [[-6, -4, y0 + 0.9, y0 + 2.2]])
	_parede_dupla("x", 6, -2, 2, y0, y1, 0.0, "papel_hall", "papel_hall", "fachada", [[-0.5, 0.5, y0 + 0.9, y0 + 2.2]])
	_parede_dupla("x", 6, 2, 8, y0, y1, 0.0, "papel_sala", "papel_sala", "fachada", [[4, 6, y0 + 0.9, y0 + 2.2]])
	_parede_dupla("x", -6, -8, -2, y0, y1, 0.0, "reboco", "reboco", "fachada", [[-6, -4.6, y0 + 1.0, y0 + 2.1]], -1)
	_parede_dupla("x", -6, -2, 2, y0, y1, 0.0, "papel_hall", "papel_hall", "fachada", [[0.4, 1.2, y0 + 1.0, y0 + 2.2]], -1)
	_parede_dupla("x", -6, 2, 8, y0, y1, 1.4, "reboco", "azulejo", "fachada", [[4.4, 5.6, y0 + 1.2, y0 + 2.1]], -1)
	_parede_dupla("z", -8, -6, 0, y0, y1, 0.0, "reboco", "reboco", "fachada", [[-4, -2.6, y0 + 1.0, y0 + 2.1]], -1)
	_parede_dupla("z", -8, 0, 6, y0, y1, 0.0, "papel_quarto", "papel_quarto", "fachada", [[2, 4, y0 + 0.9, y0 + 2.2]], -1)
	_parede_dupla("z", 8, -6, 0, y0, y1, 1.4, "reboco", "azulejo", "fachada", [[-4, -3, y0 + 1.2, y0 + 2.1]])
	_parede_dupla("z", 8, 0, 6, y0, y1, 0.0, "papel_sala", "papel_sala", "fachada", [[2, 4, y0 + 0.9, y0 + 2.2]])
	# internas
	_parede_int("z", -2, 0, 6, y0, y1, 0.0, ["papel_quarto", "papel_quarto"], ["papel_hall", "papel_hall"], [[3.0, 4.1, y0, y0 + ALT_PORTA]])
	_parede_int("z", -2, -6, 0, y0, y1, 0.0, ["reboco", "reboco"], ["papel_hall", "papel_hall"], [[-1.45, -0.35, y0, y0 + ALT_PORTA]])
	_parede_int("x", 0, -8, -2, y0, y1, 0.0, ["reboco", "reboco"], ["papel_quarto", "papel_quarto"], [])
	_parede_int("z", 2, 0, 6, y0, y1, 0.0, ["papel_hall", "papel_hall"], ["papel_sala", "papel_sala"], [[3.0, 4.1, y0, y0 + ALT_PORTA]])
	_parede_int("z", 2, -6, 0, y0, y1, 1.4, ["papel_hall", "papel_hall"], ["reboco", "azulejo"], [[-3.2, -2.1, y0, y0 + ALT_PORTA]])
	_parede_int("x", 0, 2, 8, y0, y1, 1.4, ["reboco", "azulejo"], ["papel_sala", "papel_sala"], [])
	# guarda-corpo do buraco da escada (saída pelo patamar, z -6..-5)
	_guarda_corpo("z", -0.8, -4.55, -1.6, y0)
	_guarda_corpo("x", -1.6, -2.0, -0.8, y0)
	for b in [["z", -2, 3.0, 4.1], ["z", -2, -1.45, -0.35], ["z", 2, 3.0, 4.1], ["z", 2, -3.2, -2.1]]:
		_batente(b[0], b[1], b[2], b[3], y0, y0 + ALT_PORTA)
	for r in [Q_CASAL, ROUPARIA, Q_FALECIDO, BANHEIRO, CORREDOR_CIMA]:
		_rodape(r, y0, y1)
	_janelas([
		["x", 6, -6, -4, y0 + 0.9, y0 + 2.2, 1, true], ["x", 6, -0.5, 0.5, y0 + 0.9, y0 + 2.2, 1, false],
		["x", 6, 4, 6, y0 + 0.9, y0 + 2.2, 1, false], ["x", -6, -6, -4.6, y0 + 1.0, y0 + 2.1, -1, true],
		["x", -6, 0.4, 1.2, y0 + 1.0, y0 + 2.2, -1, false], ["x", -6, 4.4, 5.6, y0 + 1.2, y0 + 2.1, -1, false],
		["z", -8, -4, -2.6, y0 + 1.0, y0 + 2.1, -1, true], ["z", -8, 2, 4, y0 + 0.9, y0 + 2.2, -1, false],
		["z", 8, -4, -3, y0 + 1.2, y0 + 2.1, 1, false], ["z", 8, 2, 4, y0 + 0.9, y0 + 2.2, 1, true],
	], y0)
	# teto do andar de cima (sem colisão: ninguém sobe ali e a navegação não cria ilha em cima dele)
	_caixa("teto", Vector3(0, y1 + 0.1, 0), Vector3(16.2, 0.2, 12.2), false)


func _porao() -> void:
	var y0 := Y_PORAO
	var y1 := y0 + ALT_PORAO
	_caixa("piso_porao", Vector3(0, y0 - 0.15, 0), Vector3(16.2, 0.3, 12.2))
	# externas (encostadas na terra)
	_parede_int("x", 6, -8, 8, y0, y1, 0.0, ["pedra_porao", "pedra_porao"], ["preto", "preto"], [])
	_parede_int("x", -6, -8, 8, y0, y1, 0.0, ["preto", "preto"], ["pedra_porao", "pedra_porao"], [])
	_parede_int("z", -8, -6, 6, y0, y1, 0.0, ["preto", "preto"], ["pedra_porao", "pedra_porao"], [])
	_parede_int("z", 8, -6, 6, y0, y1, 0.0, ["pedra_porao", "pedra_porao"], ["preto", "preto"], [])
	# internas
	_parede_int("z", -2, 0, 6, y0, y1, 0.0, ["tijolo", "tijolo"], ["pedra_porao", "pedra_porao"], [[3.0, 4.1, y0, y0 + ALT_PORTA]])
	_parede_int("z", -2, -6, 0, y0, y1, 0.0, ["pedra_porao", "pedra_porao"], ["pedra_porao", "pedra_porao"], [[-3.0, -1.9, y0, y0 + ALT_PORTA]])
	_parede_int("x", 0, -8, -2, y0, y1, 0.0, ["pedra_porao", "pedra_porao"], ["tijolo", "tijolo"], [[-5.5, -4.4, y0, y0 + ALT_PORTA]])
	_parede_int("z", 2, -6, 6, y0, y1, 0.0, ["pedra_porao", "pedra_porao"], ["tijolo", "tijolo"], [[2.0, 3.1, y0, y0 + ALT_PORTA]])
	# lateral da escada (embaixo dela)
	_parede_int("z", 0.8, -6, -0.4, y0, y1, 0.0, ["pedra_porao", "pedra_porao"], ["madeira_escura", "madeira_escura"], [])
	for b in [["z", -2, 3.0, 4.1], ["z", -2, -3.0, -1.9], ["x", 0, -5.5, -4.4], ["z", 2, 2.0, 3.1]]:
		_batente(b[0], b[1], b[2], b[3], y0, y0 + ALT_PORTA)
	# vigas do teto
	for x: float in [-6.5, -4.5, -2.6, 3.0, 5.0, 7.0]:
		_caixa("madeira_escura", Vector3(x, y1 - 0.1, 0), Vector3(0.18, 0.22, 11.8), false)


func _telhado() -> void:
	var ye := Y_CIMA + ALT_CIMA + 0.2     # beiral
	var yr := ye + 2.3                    # cumeeira
	for s: int in [-1, 1]:
		var a := Vector3(0, ye - 0.15, 6.6 * s)
		var b := Vector3(0, yr, 0)
		_placa("telhado", a, b, 17.0, 0.16, false)
	for sx: int in [-1, 1]:
		var x := 8.0 * sx
		_poligono("fachada", [Vector3(x, ye, -6.1), Vector3(x, ye, 6.1), Vector3(x, yr - 0.1, 0)], Vector3(sx, 0, 0))
	_caixa("tijolo", Vector3(-5, yr - 0.3, -2.4), Vector3(0.9, 2.6, 0.9), false)
	_caixa("pedra", Vector3(-5, yr + 1.05, -2.4), Vector3(1.05, 0.12, 1.05), false)
	# varanda: piso, colunas, cobertura, guarda-corpo
	_caixa("madeira", Vector3(0, -0.04, 7.2), Vector3(6.4, 0.16, 2.4))
	for x: float in [-3.0, 3.0]:
		_caixa("madeira_escura", Vector3(x, 1.4, 8.25), Vector3(0.18, 2.8, 0.18))
	_placa("telhado", Vector3(0, 2.75, 8.6), Vector3(0, 3.35, 6.0), 6.8, 0.1, false)
	for lado: int in [-1, 1]:
		var x0 := 1.0 * lado
		var x1 := 3.0 * lado
		_caixa("madeira_escura", Vector3((x0 + x1) * 0.5, 0.95, 8.25), Vector3(2.0, 0.08, 0.08))
		for k in 7:
			var x := lerpf(x0, x1, k / 6.0)
			_caixa("madeira_escura", Vector3(x, 0.47, 8.25), Vector3(0.05, 0.9, 0.05), false)
		_col_caixa(Vector3((x0 + x1) * 0.5, 0.5, 8.25), Vector3(2.0, 1.0, 0.1))


func _exterior() -> void:
	var yc := -0.15
	# chão de fora (em volta da casa)
	_caixa("terra", Vector3(0, yc, 8.05), Vector3(19.4, 0.3, 4.1))
	_caixa("terra", Vector3(0, yc, -10.05), Vector3(19.4, 0.3, 8.1))
	_caixa("terra", Vector3(-8.75, yc, 0), Vector3(1.5, 0.3, 12.0))
	_caixa("terra", Vector3(8.75, yc, 0), Vector3(1.5, 0.3, 12.0))
	# muro do terreno
	var h := 2.4
	_caixa("muro", Vector3(-9.6, h * 0.5, -2), Vector3(0.25, h, 24.2))
	_caixa("muro", Vector3(9.6, h * 0.5, -2), Vector3(0.25, h, 24.2))
	_caixa("muro", Vector3(-5.25, h * 0.5, -14.1), Vector3(8.7, h, 0.25))
	_caixa("muro", Vector3(5.25, h * 0.5, -14.1), Vector3(8.7, h, 0.25))
	_col_caixa(Vector3(0, h * 0.5, -14.1), Vector3(1.8, h, 0.25))
	for x: float in [-0.95, 0.95]:
		_caixa("pedra", Vector3(x, 1.35, -14.1), Vector3(0.4, 2.7, 0.4))
	# cerca da frente: mureta + grades
	for lado: int in [-1, 1]:
		var cx := 5.2 * lado
		_caixa("muro", Vector3(cx, 0.3, 10.1), Vector3(8.6, 0.6, 0.3))
		_caixa("pedra", Vector3(cx, 0.63, 10.1), Vector3(8.7, 0.06, 0.4), false)
		for k in 29:
			var x := cx - 4.2 + k * 0.3
			_caixa("ferro", Vector3(x, 1.25, 10.1), Vector3(0.035, 1.25, 0.035), false)
		_caixa("ferro", Vector3(cx, 1.75, 10.1), Vector3(8.6, 0.04, 0.04), false)
		_col_caixa(Vector3(cx, 1.2, 10.1), Vector3(8.6, 2.4, 0.3))
		_caixa("pedra", Vector3(0.95 * lado, 1.2, 10.1), Vector3(0.45, 2.4, 0.45))
	_col_caixa(Vector3(0, 1.2, 10.1), Vector3(1.6, 2.4, 0.2))


func _laje(r: Rect2, y_topo: float, mat_piso: String, mat_teto: String) -> void:
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	var t := Vector3(r.size.x + ESP, 0, r.size.y + ESP)
	_caixa(mat_piso, Vector3(c.x, y_topo - 0.02, c.z), Vector3(t.x, 0.04, t.z), false)
	_caixa(mat_teto, Vector3(c.x, y_topo - 0.18, c.z), Vector3(t.x, 0.04, t.z), false)
	_col_caixa(Vector3(c.x, y_topo - 0.1, c.z), Vector3(t.x, 0.2, t.z))


## Parede externa: lado de dentro com lambri até `lam` (0 = sem) e fachada do lado de fora.
## `fora` = +1 se a rua fica do lado + do eixo fixo (paredes sul e leste), -1 se do lado - (norte, oeste).
func _parede_dupla(eixo: String, fixo: float, a0: float, a1: float, y0: float, y1: float, lam: float,
		mat_cima: String, mat_baixo: String, mat_fora: String, vaos: Array, fora: int = 1) -> void:
	var lado_dentro := [mat_cima, mat_baixo]
	var lado_fora := [mat_fora, mat_fora]
	if fora > 0:
		_parede_int(eixo, fixo, a0, a1, y0, y1, lam, lado_dentro, lado_fora, vaos)
	else:
		_parede_int(eixo, fixo, a0, a1, y0, y1, lam, lado_fora, lado_dentro, vaos)


## Parede com dois lados de material próprio. lado_neg/lado_pos = [material de cima, material de baixo
## (até `lam`)]. Vãos: [s0, s1, y_baixo, y_alto] em coordenadas absolutas.
func _parede_int(eixo: String, fixo: float, a0: float, a1: float, y0: float, y1: float, lam: float,
		lado_neg: Array, lado_pos: Array, vaos: Array) -> void:
	var pedacos: Array = []   # [s0, s1, yb, yt]
	var cortes: Array = vaos.duplicate()
	cortes.sort_custom(func(p, q): return p[0] < q[0])
	var s := a0
	for v in cortes:
		if v[0] > s:
			pedacos.append([s, v[0], y0, y1])
		if v[2] > y0:
			pedacos.append([v[0], v[1], y0, v[2]])
		if v[3] < y1:
			pedacos.append([v[0], v[1], v[3], y1])
		s = v[1]
	if s < a1:
		pedacos.append([s, a1, y0, y1])
	var meio := ESP * 0.5
	for p in pedacos:
		var len_s: float = p[1] - p[0]
		var cs: float = (p[0] + p[1]) * 0.5
		var alt: float = p[3] - p[2]
		var cy: float = (p[2] + p[3]) * 0.5
		var centro: Vector3
		var tam: Vector3
		if eixo == "x":
			centro = Vector3(cs, cy, fixo)
			tam = Vector3(len_s, alt, ESP)
		else:
			centro = Vector3(fixo, cy, cs)
			tam = Vector3(ESP, alt, len_s)
		_col_caixa(centro, tam)
		# as duas faces (meia espessura cada), cada uma com lambri embaixo
		for lado: int in [-1, 1]:
			var mats: Array = lado_neg if lado < 0 else lado_pos
			var off := Vector3(0, 0, lado * meio * 0.5) if eixo == "x" else Vector3(lado * meio * 0.5, 0, 0)
			var tam_l := tam
			if eixo == "x":
				tam_l.z = meio
			else:
				tam_l.x = meio
			var yl: float = y0 + lam
			if lam > 0.0 and p[2] < yl and p[3] > yl:
				var t_baixo := tam_l
				t_baixo.y = yl - p[2]
				var t_cima := tam_l
				t_cima.y = p[3] - yl
				_caixa(mats[1], Vector3(centro.x, (p[2] + yl) * 0.5, centro.z) + off, t_baixo, false)
				_caixa(mats[0], Vector3(centro.x, (yl + p[3]) * 0.5, centro.z) + off, t_cima, false)
				# moldura do lambri
				var tm := tam_l
				tm.y = 0.05
				if eixo == "x":
					tm.z = 0.03
				else:
					tm.x = 0.03
				_caixa("madeira_escura", Vector3(centro.x, yl, centro.z) + off * 2.0 + off.normalized() * 0.015, tm, false)
			elif lam > 0.0 and p[3] <= yl:
				_caixa(mats[1], centro + off, tam_l, false)
			else:
				_caixa(mats[0], centro + off, tam_l, false)
	# pontas das paredes (tampa as quinas)
	for a in [a0, a1]:
		var c := Vector3(a, (y0 + y1) * 0.5, fixo) if eixo == "x" else Vector3(fixo, (y0 + y1) * 0.5, a)
		_caixa(lado_neg[0], c, Vector3(ESP * 0.99, (y1 - y0) * 0.999, ESP * 0.99), false)


func _batente(eixo: String, fixo: float, s0: float, s1: float, y0: float, yt: float) -> void:
	var larg := 0.09
	var prof := ESP + 0.05
	for s in [s0 - larg * 0.5 + 0.02, s1 + larg * 0.5 - 0.02]:
		var c := Vector3(s, (y0 + yt) * 0.5, fixo) if eixo == "x" else Vector3(fixo, (y0 + yt) * 0.5, s)
		var t := Vector3(larg, yt - y0, prof) if eixo == "x" else Vector3(prof, yt - y0, larg)
		_caixa("madeira_escura", c, t, false)
	var ch := Vector3((s0 + s1) * 0.5, yt + 0.06, fixo) if eixo == "x" else Vector3(fixo, yt + 0.06, (s0 + s1) * 0.5)
	var th := Vector3(s1 - s0 + larg * 2.0, 0.12, prof) if eixo == "x" else Vector3(prof, 0.12, s1 - s0 + larg * 2.0)
	_caixa("madeira_escura", ch, th, false)
	# soleira (tampa a emenda dos pisos no vão)
	var cl := Vector3((s0 + s1) * 0.5, y0 + 0.006, fixo) if eixo == "x" else Vector3(fixo, y0 + 0.006, (s0 + s1) * 0.5)
	var tl := Vector3(s1 - s0, 0.012, ESP + 0.06) if eixo == "x" else Vector3(ESP + 0.06, 0.012, s1 - s0)
	_caixa("madeira_escura", cl, tl, false)


func _rodape(r: Rect2, y0: float, y1: float) -> void:
	var x0 := r.position.x + 0.1
	var x1 := r.end.x - 0.1
	var z0 := r.position.y + 0.1
	var z1 := r.end.y - 0.1
	for z in [z0 + 0.01, z1 - 0.01]:
		_caixa("madeira_escura", Vector3((x0 + x1) * 0.5, y0 + 0.07, z), Vector3(x1 - x0, 0.14, 0.03), false)
		_caixa("madeira_escura", Vector3((x0 + x1) * 0.5, y1 - 0.05, z), Vector3(x1 - x0, 0.1, 0.05), false)
	for x in [x0 + 0.01, x1 - 0.01]:
		_caixa("madeira_escura", Vector3(x, y0 + 0.07, (z0 + z1) * 0.5), Vector3(0.03, 0.14, z1 - z0), false)
		_caixa("madeira_escura", Vector3(x, y1 - 0.05, (z0 + z1) * 0.5), Vector3(0.05, 0.1, z1 - z0), false)


## Janelas: [eixo, fixo, s0, s1, yb, yt, fora (+1/-1, lado da rua), tábuas pregadas?]
func _janelas(lista: Array, _y0: float) -> void:
	for j in lista:
		_janela(j[0], j[1], j[2], j[3], j[4], j[5], j[6], j[7])


func _janela(eixo: String, fixo: float, s0: float, s1: float, yb: float, yt: float, fora: int, tabuas: bool) -> void:
	var dentro := -fora
	var cs := (s0 + s1) * 0.5
	var cy := (yb + yt) * 0.5
	var larg := s1 - s0
	var alt := yt - yb
	var p := func(s: float, y: float, d: float) -> Vector3:
		return Vector3(s, y, fixo + d) if eixo == "x" else Vector3(fixo + d, y, s)
	var tam := func(ls: float, ly: float, ld: float) -> Vector3:
		return Vector3(ls, ly, ld) if eixo == "x" else Vector3(ld, ly, ls)
	# vidro (com colisão) e caixilhos
	_caixa("vidro", p.call(cs, cy, 0.0), tam.call(larg, alt, 0.03))
	_caixa("madeira_escura", p.call(cs, cy, 0.0), tam.call(0.05, alt, 0.07), false)
	_caixa("madeira_escura", p.call(cs, yb + alt * 0.62, 0.0), tam.call(larg, 0.05, 0.07), false)
	for s in [s0 + 0.03, s1 - 0.03]:
		_caixa("madeira_escura", p.call(s, cy, 0.0), tam.call(0.07, alt, 0.12), false)
	_caixa("madeira_escura", p.call(cs, yt - 0.03, 0.0), tam.call(larg, 0.07, 0.12), false)
	# peitoril
	_caixa("madeira_escura", p.call(cs, yb - 0.03, dentro * 0.1), tam.call(larg + 0.2, 0.06, 0.2), false)
	if tabuas:
		# tábuas pregadas por fora, tortas
		for k in 3:
			var ang := _rng.randf_range(-0.35, 0.35)
			var y := yb + alt * (0.22 + 0.3 * k)
			var base := Basis(Vector3(0, 0, 1) if eixo == "x" else Vector3(1, 0, 0), ang)
			_caixa("madeira", p.call(cs, y, -dentro * 0.14), tam.call(larg + 0.35, 0.16, 0.03), false, base)
	# cortina (dentro), pregas alternadas
	var yc0 := _piso_de(yb) + 0.04
	var yc1 := yt + 0.28
	var hc := yc1 - yc0
	var mat := "cortina" if _rng.randf() < 0.7 else "veludo_preto"
	for lado: int in [-1, 1]:
		var borda := s0 if lado < 0 else s1
		for k in 5:
			var s := borda + lado * (-0.1 + k * 0.11) * -1.0
			var d := dentro * (0.16 + (0.03 if k % 2 == 0 else 0.0))
			_caixa(mat, p.call(s, yc0 + hc * 0.5, d), tam.call(0.12, hc, 0.03), false)
	_caixa(mat, p.call(cs, yc1 - 0.12, dentro * 0.2), tam.call(larg + 0.7, 0.26, 0.05), false)
	_caixa("latao", p.call(cs, yc1 + 0.02, dentro * 0.17), tam.call(larg + 0.8, 0.03, 0.03), false)


func _piso_de(y: float) -> float:
	if y >= Y_CIMA:
		return Y_CIMA
	if y >= Y_TERREO:
		return Y_TERREO
	return Y_PORAO


## Escada reta de x0..x1 entre (z_baixo, y_baixo) e (z_alto, y_alto). Degraus só visuais;
## rampa invisível de colisão passando no meio dos degraus.
func _escada(x0: float, x1: float, z_baixo: float, z_alto: float, y_baixo: float, y_alto: float, mat: String) -> void:
	var sobe := y_alto - y_baixo
	var n := int(round(sobe / 0.19))
	var h := sobe / n
	var d := (z_alto - z_baixo) / n
	var w := x1 - x0
	var cx := (x0 + x1) * 0.5
	for k in range(1, n):
		var zc := z_baixo + d * k
		var topo := y_baixo + h * k
		var base := y_baixo if y_baixo < Y_TERREO - 0.5 else y_baixo
		_caixa(mat, Vector3(cx, (topo + base) * 0.5, zc), Vector3(w, topo - base, absf(d)), false)
		# bocel
		_caixa("madeira", Vector3(cx, topo - 0.015, zc - d * 0.5), Vector3(w, 0.03, 0.04), false)
	var a := Vector3(cx, y_baixo, z_baixo)
	var b := Vector3(cx, y_alto, z_alto)
	# a laje do patamar passa ESP/2 da borda: a rampa termina ali (senão sobra um degrau que prende o jogador)
	_placa("", a, b - Vector3(0, 0, signf(d) * ESP * 0.5), w, 0.1, true)
	# corrimão na parede
	var off := 0.92
	_placa("madeira_escura", a + Vector3(x0 - cx + 0.12, off, 0), b + Vector3(x0 - cx + 0.12, off, 0), 0.06, 0.06, false)


## Placa inclinada entre a e b (mesma x), largura em x; mat vazio = só colisão.
func _placa(mat: String, a: Vector3, b: Vector3, largura: float, esp: float, colide: bool) -> void:
	var dir := b - a
	var L := dir.length()
	var z := dir / L
	var y := z.cross(Vector3.RIGHT)
	if y.y < 0:
		y = -y
	var x := y.cross(z)
	var base := Basis(x, y, z)
	var centro := (a + b) * 0.5 - y * esp * 0.5
	var tam := Vector3(largura, esp, L)
	if mat != "":
		_caixa(mat, centro, tam, false, base)
	if colide:
		_col_caixa(centro, tam, base)


func _guarda_corpo(eixo: String, fixo: float, a0: float, a1: float, y0: float) -> void:
	var len_s := absf(a1 - a0)
	var cs := (a0 + a1) * 0.5
	var c := Vector3(cs, y0 + 0.95, fixo) if eixo == "x" else Vector3(fixo, y0 + 0.95, cs)
	var t := Vector3(len_s, 0.07, 0.09) if eixo == "x" else Vector3(0.09, 0.07, len_s)
	_caixa("madeira_escura", c, t, false)
	var n := int(len_s / 0.14)
	for k in n + 1:
		var s := minf(a0, a1) + len_s * k / maxf(n, 1)
		var cb := Vector3(s, y0 + 0.47, fixo) if eixo == "x" else Vector3(fixo, y0 + 0.47, s)
		_caixa("madeira_escura", cb, Vector3(0.04, 0.94, 0.04), false)
	var cc := Vector3(cs, y0 + 0.6, fixo) if eixo == "x" else Vector3(fixo, y0 + 0.6, cs)
	var tc := Vector3(len_s, 1.2, 0.1) if eixo == "x" else Vector3(0.1, 1.2, len_s)
	_col_caixa(cc, tc)


## Sujeira: manchas de umidade/fuligem (Decal) nas paredes e no chão. Poucas (custo baixo), só do Médio pra cima.
func _manchas() -> void:
	if Config.qualidade < 1:
		return
	var tex := _textura_mancha()
	var lista := [
		# [posição, tamanho, normal da superfície]
		[Vector3(-7.95, 0.5, 2.5), Vector3(1.6, 1.0, 0.3), Vector3.RIGHT],
		[Vector3(7.95, 2.6, -1.0), Vector3(2.2, 1.2, 0.3), Vector3.LEFT],
		[Vector3(-4.0, 3.1, -3.0), Vector3(2.5, 0.3, 2.0), Vector3.DOWN],
		[Vector3(4.0, 6.3, 2.5), Vector3(3.0, 0.3, 2.2), Vector3.DOWN],
		[Vector3(-7.95, 3.9, 4.0), Vector3(1.8, 1.0, 0.3), Vector3.RIGHT],
		[Vector3(5.0, 3.42, -1.5), Vector3(1.5, 0.3, 1.2), Vector3.UP],
		[Vector3(0.0, -2.98, 3.0), Vector3(2.0, 0.3, 1.6), Vector3.UP],
		[Vector3(-6.0, -2.98, -2.0), Vector3(2.4, 0.3, 2.0), Vector3.UP],
		[Vector3(7.95, -2.4, 3.0), Vector3(2.5, 1.4, 0.3), Vector3.LEFT],
		[Vector3(-1.95, -2.5, 4.0), Vector3(2.0, 1.0, 0.3), Vector3.LEFT],
		[Vector3(-5.0, 0.02, -3.5), Vector3(1.4, 0.3, 1.2), Vector3.UP],
		[Vector3(0.0, 0.02, -2.0), Vector3(0.8, 0.3, 1.8), Vector3.UP],
	]
	for i in lista.size():
		var d: Array = lista[i]
		var dc := Decal.new()
		dc.texture_albedo = tex
		dc.modulate = Color(0.16, 0.14, 0.1, 0.75)
		dc.size = d[1]
		dc.upper_fade = 0.3
		dc.lower_fade = 0.3
		dc.distance_fade_enabled = true
		dc.distance_fade_begin = 18.0
		dc.position = d[0]
		var n: Vector3 = d[2]
		if n == Vector3.RIGHT or n == Vector3.LEFT:
			dc.rotation = Vector3(0, 0, -PI / 2.0 * n.x)
		elif n == Vector3.DOWN:
			dc.rotation = Vector3(PI, 0, 0)
		dc.rotate_object_local(Vector3.UP, float(i) * 1.3)
		add_child(dc)


func _textura_mancha() -> Texture2D:
	var w := 128
	var img := Image.create(w, w, false, Image.FORMAT_RGBA8)
	var r := FastNoiseLite.new()
	r.seed = 404
	r.frequency = 0.03
	r.fractal_octaves = 4
	for y in w:
		for x in w:
			var c := Vector2(x - w * 0.5, y - w * 0.5).length() / (w * 0.5)
			var n := r.get_noise_2d(x, y) * 0.5 + 0.5
			var a := clampf((n * 1.3 - 0.25) * (1.0 - c * c) * 1.6, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ==============================================================================
# MARCADORES (contrato da seção 20 do plano: a lógica acha tudo por grupo)
# ==============================================================================

## Navegação do caçador (só no servidor). Agente fino (0,25 m) para passar nas portas de 1,1 m.
var regiao: NavigationRegion3D

func _assar_navegacao() -> void:
	regiao = NavigationRegion3D.new()
	regiao.name = "Navegacao"
	var nm := NavigationMesh.new()
	nm.cell_size = 0.1          # fino: o raio de 0,3 cabe nas portas de 1,07 m (raio 0,4 fecha o vão da escada do porão; 0,3 liga a casa toda: tests/noite_casa.gd)
	nm.cell_height = 0.1
	nm.agent_height = 1.75
	nm.agent_radius = 0.3
	nm.agent_max_climb = 0.1    # ele não sobe degrau: com 0,3 o caminho passava por cima de móvel baixo (as escadas são rampas)
	nm.agent_max_slope = 40.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.filter_baking_aabb = AABB(Vector3(-9.6, -3.4, -14.2), Vector3(19.2, 9.5, 24.4))
	var fonte := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, fonte, self)
	NavigationServer3D.bake_from_source_geometry_data(nm, fonte)
	regiao.navigation_mesh = nm
	add_child(regiao)


func _marcadores() -> void:
	var raiz := Node3D.new()
	raiz.name = "Marcadores"
	add_child(raiz)
	var yt := Y_TERREO
	var yc := Y_CIMA
	var yp := Y_PORAO
	# --- nascimento (hall, de frente para dentro da casa)
	for p: Vector3 in [Vector3(-0.8, yt, 4.8), Vector3(0.8, yt, 4.8), Vector3(-0.8, yt, 3.6), Vector3(0.8, yt, 3.6)]:
		_marcador(raiz, "spawn_jogador", p, p + Vector3(0, 0, -1))
	# --- chamados (o marcador fica JUNTO do objeto: noite.gd põe a área em volta dele, e de dentro da área a mira não pega)
	_marcador(raiz, "chamado_velas", Vector3(5.0, yt, -1.2), Vector3(5.0, yt, -1.8))
	_marcador(raiz, "chamado_sino", SINO + Vector3(0.45, 0, 0.1), SINO)
	_marcador(raiz, "chamado_espelhos", Vector3(4.0, yc, 0.4), Vector3(4.0, yc, 0))
	_marcador(raiz, "chamado_fusiveis", Vector3(1.9, yp, -3.96), Vector3(1.8, yp, -3.96))   # rente à parede: mais para fora, uma chave tapa a mira da outra
	_marcador(raiz, "chamado_radio", Vector3(7.22, yc, 5.35), Vector3(7.22, yc, 5.7))
	_marcador(raiz, "chamado_altar", Vector3(-5.0, yp, -4.75), Vector3(-5.0, yp, -5.6))
	_marcador(raiz, "chamado_pocos", POCO + Vector3(0, 0, 1.25), POCO).add_to_group("chamado_poco")   # noite.gd usa o singular
	# --- Observador: fim de corredor, janela, atrás de porta, alto da escada
	var obs := [
		[Vector3(0.0, yt, -5.5), Vector3(0, yt, 4)],            # fim do corredor (porta dos fundos)
		[Vector3(-1.5, yt, 2.5), Vector3(0.5, yt, 5)],          # hall, ao lado da porta da sala
		[Vector3(-5.05, yt, -0.6), Vector3(-5, yt, 4)],         # vão da cozinha, olhando a sala
		[Vector3(7.3, yt, -4.6), Vector3(4, yt, -2)],           # capela, atrás da coroa
		[Vector3(7.4, yt, 3.6), Vector3(4, yt, 0)],             # capela, fundo das cadeiras
		[Vector3(-1.4, yc, -5.5), Vector3(-1.4, yt, 1)],        # alto da escada, olhando para baixo
		[Vector3(0.0, yc, 5.4), Vector3(0, yc, -4)],            # corredor de cima, janela do fim
		[Vector3(-7.4, yc, 0.6), Vector3(-4, yc, 4)],           # quarto do casal, canto
		[Vector3(7.4, yc, 2.6), Vector3(3, yc, 3)],             # quarto do falecido, junto da janela
		[Vector3(3.0, yc, -4.2), Vector3(7, yc, -2)],           # banheiro, canto
		[Vector3(-5.5, yc, -3.8), Vector3(-2, yc, -1)],         # rouparia, entre os lençóis
		[Vector3(0.0, yp, 5.4), Vector3(0, yp, -3)],            # fim do corredor do porão
		[Vector3(-6.6, yp, -3.6), Vector3(-2, yp, -2.4)],       # cripta, atrás do sarcófago
		[Vector3(7.4, yp, 1.0), Vector3(3, yp, 2.5)],           # caldeira, canto escuro
		[Vector3(-5.0, yt, 6.9), Vector3(-5, yt, 3)],           # do lado de fora da janela da sala
		[Vector3(-6.2, yt, -8.0), Vector3(-5, yt, -5)],         # quintal, atrás do lençol do varal
	]
	for o: Array in obs:
		_marcador(raiz, "ponto_observador", o[0], o[1])
	# --- esconderijos: [centro do móvel, para onde olha, olho, saída]. O olho de quem está escondido fica a `x` m do
	# centro (para a frente) e a `y` m do chão; a saída é onde a pessoa reaparece e onde o padre para (chão livre).
	var esc := [
		[Vector3(-2.67, yc, 1.2), Vector3(-5, yc, 1.2), Vector2(0.5, 1.5), Vector3(-3.77, yc, 1.2)],       # guarda-roupa do casal
		[Vector3(-2.45, yt, -4.4), Vector3(-5, yt, -4.4), Vector2(0.35, 1.5), Vector3(-3.55, yt, -4.4)],   # cristaleira da cozinha
		[Vector3(-4.0, yc, -5.25), Vector3(-4, yc, -3), Vector2(0.2, 1.45), Vector3(-4.5, yc, -4.45)],     # móvel coberto na rouparia
		[Vector3(5.0, yt, -2.6), Vector3(5, yt, -5), Vector2(0.48, 0.4), Vector3(5.0, yt, -3.7)],          # debaixo da essa do caixão (pelos fundos, longe das velas)
		[Vector3(7.45, yc, -1.75), Vector3(5, yc, -1.75), Vector2(0.05, 0.85), Vector3(6.45, yc, -1.75)],  # deitado na banheira, olhando por cima da borda
		[Vector3(-7.4, yp, 2.2), Vector3(-5, yp, 2.2), Vector2(0.45, 0.35), Vector3(-6.4, yp, 2.2)],       # caixote militar do depósito
		[Vector3(7.1, yp, -2.4), Vector3(7.1, yp, 0), Vector2(0.0, 1.4), Vector3(7.1, yp, -1.4)],          # atrás da caldeira (o vão entre ela e a parede)
		[Vector3(6.5, yc, 1.1), Vector3(5, yc, 1.1), Vector2(0.5, 0.25), Vector3(5.5, yc, 1.1)],           # debaixo da cama do falecido (pela lateral)
		[Vector3(-7.0, yp, 5.0), Vector3(-5, yp, 3), Vector2(0.3, 0.95), Vector3(-6.4, yp, 4.2)],          # entre os barris
	]
	for e: Array in esc:
		var me := _marcador(raiz, "esconderijo", e[0], e[1])
		me.set_meta("olho", e[2])
		me.set_meta("saida", e[3])
	# --- pontos de item (em cima de móveis ou no chão)
	var itens := [
		Vector3(1.62, yt + 0.95, 0.9), Vector3(-2.42, yt + 1.21, 1.15), Vector3(-5.3, yt + 0.41, 3.6),
		Vector3(-5.5, yt + 0.79, -3.0), Vector3(-4.1, yt + 0.91, -5.55), Vector3(5.8, yt + 1.02, -5.55),
		Vector3(3.4, yt, -4.3), Vector3(-3.62, yc + 0.7, 0.35), Vector3(-3.02, yc + 1.09, 5.45),
		Vector3(2.42, yc + 1.21, 1.5), Vector3(6.5, yc + 0.55, 1.5), Vector3(4.86, yc + 0.93, -0.4),
		Vector3(-3.68, yc + 1.18, -0.42), Vector3(1.62, yc + 0.55, 4.8), Vector3(-1.62, yp + 0.95, 5.16),
		Vector3(-4.4, yp + 1.02, -5.55), Vector3(7.2, yp + 0.46, 2.4), Vector3(-4.8, yp + 0.44, 2.8),
		Vector3(2.0, yt + 0.04, 7.6), Vector3(-6.3, yt, -9.5),
	]
	for p: Vector3 in itens:
		_marcador(raiz, "ponto_item", p, p + Vector3(0, 0, 1))
	# --- rota do caçador (nesta ordem; a navegação liga cada um ao seguinte)
	var rota := [
		Vector3(0, yt, 4.5), Vector3(-3.0, yt, 3.7), Vector3(-6.1, yt, 3.7), Vector3(-5.0, yt, 0.9),
		Vector3(-5.0, yt, -1.0), Vector3(-6.9, yt, -4.4), Vector3(-6.1, yt, -7.2), Vector3(-3.0, yt, -9.0),
		Vector3(1.5, yt, -8.5), Vector3(9.0, yt, -4.8), Vector3(8.85, yt, 3.0), Vector3(5.0, yt, 8.4),
		Vector3(0, yt, 7.6), Vector3(0, yt, 3.0), Vector3(5.0, yt, 3.6), Vector3(5.0, yt, 1.0),
		Vector3(7.0, yt, -4.8), Vector3(0, yt, -7.0), Vector3(0, yt, -3.0), Vector3(-1.4, yt, 0.8),
		Vector3(-1.4, yc, -5.5), Vector3(0.5, yc, -4.0), Vector3(4.5, yc, -3.0), Vector3(0.5, yc, 2.0),
		Vector3(4.5, yc, 3.5), Vector3(-4.5, yc, 3.8), Vector3(-4.8, yc, -1.3), Vector3(0.0, yc, -5.3),
		Vector3(1.4, yt, -5.4), Vector3(1.4, yp, 0.3), Vector3(0, yp, 3.5), Vector3(-5.0, yp, 3.9),
		Vector3(-5.0, yp, -1.2), Vector3(0, yp, -3.5), Vector3(5.0, yp, 3.0), Vector3(4.0, yp, -4.5),
		Vector3(1.4, yp, 1.5),
	]
	for i in rota.size():
		var m := _marcador(raiz, "rota_cacador", rota[i], rota[(i + 1) % rota.size()])
		m.set_meta("ordem", i)


var _cont_marc: Dictionary = {}

func _marcador(pai: Node3D, grupo: String, pos: Vector3, olhar: Vector3) -> Marker3D:
	var m := Marker3D.new()
	var n: int = _cont_marc.get(grupo, 0)
	_cont_marc[grupo] = n + 1
	m.name = "%s_%d" % [grupo, n]
	m.position = pos
	var d := olhar - pos
	if Vector2(d.x, d.z).length() > 0.01:
		m.rotation.y = atan2(-d.x, -d.z)
	m.gizmo_extents = 0.4
	pai.add_child(m)
	m.add_to_group(grupo)
	return m


## Sineta do quintal num cavalete de madeira (o chamado do sino).
func _sineta(c: Vector3) -> void:
	for s: int in [-1, 1]:
		_caixa("madeira_escura", c + Vector3(s * 0.6, 1.25, 0), Vector3(0.14, 2.5, 0.14))
		_caixa("madeira_escura", c + Vector3(s * 0.6, 0.6, 0.35), Vector3(0.08, 1.4, 0.08), false, Basis(Vector3.RIGHT, 0.45))
	_caixa("madeira_escura", c + Vector3(0, 2.45, 0), Vector3(1.5, 0.16, 0.18), false)
	_placa("telhado", c + Vector3(0, 2.6, 0.45), c + Vector3(0, 2.9, 0), 1.7, 0.05, false)
	_placa("telhado", c + Vector3(0, 2.6, -0.45), c + Vector3(0, 2.9, 0), 1.7, 0.05, false)
	# o sino e a corda balançam: são do chamados_visual.gd


# ==============================================================================
# PORTAS
# ==============================================================================

func _criar_portas() -> void:
	# [nome, eixo, fixo, s0, s1, y0, graus (sinal = lado), dupla?]
	var lista := [
		["frente", "x", 6, -0.55, 0.55, Y_TERREO, 100, false],
		["sala", "z", -2, 3.2, 4.3, Y_TERREO, -100, false],
		["cozinha", "x", 0, -5.6, -4.5, Y_TERREO, -100, false],
		["fundos_cozinha", "x", -6, -6.65, -5.55, Y_TERREO, -100, false],
		["fundos", "x", -6, -0.55, 0.55, Y_TERREO, -100, false],
		["capela", "z", 2, 2.8, 4.5, Y_TERREO, 95, true],
		["capela_lateral", "z", 8, -5.35, -4.25, Y_TERREO, -100, false],
		["q_casal", "z", -2, 3.0, 4.1, Y_CIMA, -100, false],
		["rouparia", "z", -2, -1.45, -0.35, Y_CIMA, -100, false],
		["q_falecido", "z", 2, 3.0, 4.1, Y_CIMA, 100, false],
		["banheiro", "z", 2, -3.2, -2.1, Y_CIMA, 100, false],
		["deposito", "z", -2, 3.0, 4.1, Y_PORAO, -100, false],
		["cripta", "z", -2, -3.0, -1.9, Y_PORAO, -100, false],
		["cripta_deposito", "x", 0, -5.5, -4.4, Y_PORAO, -100, false],
		["caldeira", "z", 2, 2.0, 3.1, Y_PORAO, 100, false],
	]
	for p in lista:
		if p[7]:
			var meio: float = (p[3] + p[4]) * 0.5
			_porta(p[0] + "_a", p[1], p[2], p[3], meio, p[5], p[6])
			_porta(p[0] + "_b", p[1], p[2], p[4], meio, p[5], -p[6])
		else:
			_porta(p[0], p[1], p[2], p[3], p[4], p[5], p[6])


## Porta com dobradiça em s0; a folha vai até s1 (s1 pode ser menor que s0).
## graus > 0: em paredes "x" abre para -z; em paredes "z" (s1 > s0) abre para +x.
func _porta(nome: String, eixo: String, fixo: float, s0: float, s1: float, y0: float, graus: float) -> void:
	var p := PortaCasa.new()
	p.name = "Porta_" + nome
	p.largura = absf(s1 - s0) - 0.03
	p.altura = ALT_PORTA - 0.03
	p.abertura_graus = graus
	p.material = _mat_porta()
	var sinal := signf(s1 - s0)
	if eixo == "x":
		p.position = Vector3(s0 + 0.015 * sinal, y0 + 0.01, fixo)
		p.rotation.y = 0.0 if sinal > 0 else PI
	else:
		p.position = Vector3(fixo, y0 + 0.01, s0 + 0.015 * sinal)
		p.rotation.y = -PI * 0.5 if sinal > 0 else PI * 0.5
	_portas.add_child(p)


# ==============================================================================
# MÓVEIS
# ==============================================================================

func _mobiliar_terreo() -> void:
	var y := Y_TERREO
	# ---------------- HALL
	_encostar("ClassicConsole_01", HALL, "L", 0.2, y)
	_encostar("ornate_mirror_01", HALL, "L", 0.2, y + 1.75, 1.0, false)
	_mv("wooden_candlestick", _pt(HALL, "L", 0.1, y + 0.95, 0.3), 0, 1.3, false)
	_vela(_pt(HALL, "L", 0.1, y + 0.95 + 0.27, 0.3))
	_mv("antique_ceramic_vase_01", _pt(HALL, "L", 0.27, y + 0.95, 0.3), 30, 0.8, false)
	_flores_secas(_pt(HALL, "L", 0.27, y + 0.95 + 0.33, 0.3), 9, 0.4)
	_encostar("vintage_grandfather_clock_01", HALL, "O", 0.2, y)
	_encostar("hanging_picture_frame_02", HALL, "O", 0.88, y + 1.7, 1.0, false)
	_encostar("fancy_picture_frame_01", HALL, "L", 0.88, y + 1.65, 1.0, false)
	_mv("dining_chair_02", Vector3(1.45, y, 5.3), -100)
	_mv("vintage_suitcase", Vector3(-1.35, y, 5.45), 70, 0.85)
	_tapete(Vector3(0, y, 3.0), Vector2(1.5, 4.6), "tapete", 0.0)
	# corredor (entre as escadas)
	_encostar("hanging_picture_frame_03", Rect2(-0.8, -6, 1.6, 6), "O", 0.35, y + 1.65, 1.0, false)
	_encostar("hanging_picture_frame_01", Rect2(-0.8, -6, 1.6, 6), "O", 0.7, y + 1.6, 0.8, false)
	_tapete(Vector3(0, y, -3.2), Vector2(0.9, 5.0), "tapete", 0.0)
	# ---------------- SALA
	_encostar("scandinavian_masonry_heater", SALA, "N", 0.13, y)
	_encostar("wooden_bookshelf_worn", SALA, "N", 0.83, y)
	_mv("book_encyclopedia_set_01", _pt(SALA, "N", 0.79, y + 0.78, 0.3), 0, 1.0, false)
	_mv("book_encyclopedia_set_01", _pt(SALA, "N", 0.86, y + 1.18, 0.3), 0, 1.0, false)
	_encostar("GothicCommode_01", SALA, "L", 0.25, y)
	_mv("mantel_clock_01", _pt(SALA, "L", 0.25, y + 1.21, 0.28), -90, 1.0, false)
	_mv("standing_picture_frame_02", _pt(SALA, "L", 0.17, y + 1.21, 0.25), -70, 1.0, false)
	_mv("ceramic_vase_02", _pt(SALA, "L", 0.33, y + 1.21, 0.28), 0, 1.0, false)
	_flores_secas(_pt(SALA, "L", 0.33, y + 1.21 + 0.28, 0.28), 6, 0.35)
	_encostar("fancy_picture_frame_02", SALA, "L", 0.25, y + 1.95, 1.0, false)
	_encostar("hanging_picture_frame_01", SALA, "L", 0.88, y + 1.7, 1.0, false)
	_encostar("Sofa_01", SALA, "S", 0.5, y)
	_mv("ArmChair_01", Vector3(-6.6, y, 2.4), 140)
	_mv("ArmChair_01", Vector3(-3.5, y, 2.3), -150)
	_mv("Rockingchair_01", Vector3(-7.1, y, 4.6), 70)
	_mv("gothic_coffee_table", Vector3(-5.0, y, 3.75), 0, 0.72)
	_mv("tea_set_01", Vector3(-5.2, y + 0.41, 3.6), 20, 0.5, false)
	_mv("vintage_oil_lamp", Vector3(-4.7, y + 0.41, 3.95), 0, 0.6, false)
	_encostar("spinning_wheel_01", SALA, "S", 0.88, y)
	_encostar("fancy_picture_frame_01", SALA, "O", 0.83, y + 1.7, 1.0, false)
	_mv("Chandelier_01", Vector3(-5.0, y + ALT_TERREO, 3.4), 0, 1.0, false)
	_tapete(Vector3(-5.0, y, 3.6), Vector2(3.4, 2.6), "tapete", 0.04)
	# ---------------- COZINHA
	_mv("barrel_stove", Vector3(-7.35, y, -5.35), 30)
	_bancada(Vector3(-3.5, y, -5.55), 2.2)
	_mv("dining_table", Vector3(-4.9, y, -2.7), 0, 0.9)
	_mv("dining_chair_02", Vector3(-5.6, y, -1.9), 180)
	_mv("dining_chair_02", Vector3(-4.2, y, -1.95), 170)
	_mv("dining_chair_02", Vector3(-4.6, y, -3.55), 10)
	_mv_torto("dining_chair_02", Vector3(-6.4, y + 0.22, -3.1), Vector3(0, 75, 90))
	_mv("pot_enamel_01", Vector3(-5.4, y + 0.79, -2.8), 15, 1.0, false)
	_mv("wooden_candlestick", Vector3(-5.0, y + 0.79, -2.45), 0, 0.85, false)
	_vela_pura(Vector3(-5.0, y + 0.79 + 0.17, -2.45), 0.0)
	_mv("wooden_cutting_board", Vector3(-4.4, y + 0.79, -2.9), -20, 1.0, false)
	_mv("jug_01", Vector3(-4.0, y + 0.79, -2.45), 60, 1.0, false)
	_mv("wooden_bowl_01", Vector3(-5.7, y + 0.79, -2.85), 0, 1.0, false)
	_encostar("vintage_cabinet_01", COZINHA, "L", 0.27, y)
	_encostar("painted_wooden_cabinet", COZINHA, "L", 0.78, y)
	_mv("wine_bottles_01", _pt(COZINHA, "L", 0.85, y + 1.18, 0.3), -90, 1.0, false)
	_mv("brass_pot_01", _pt(COZINHA, "L", 0.7, y + 1.18, 0.3), 0, 0.8, false)
	_mv("wooden_display_shelves_01", Vector3(-7.7, y, -0.85), 0)
	_mv("wicker_basket_01", Vector3(-7.3, y, -1.2), 25, 1.0, false)
	_mv("wooden_bucket_01", Vector3(-6.95, y, -5.45), 0, 0.9)
	_mv_torto("wooden_broom", Vector3(-5.2, y + 0.02, -5.82), Vector3(-12, 0, 8))
	# ---------------- CAPELA (velório)
	var cy := y
	_altar(Vector3(5.0, cy, -5.55))
	_mv("brass_candleholders", Vector3(5.0, cy + 1.0, -5.6), 0, 0.75, false)
	for vx: float in [4.66, 5.0, 5.34]:
		_vela_pura(Vector3(vx, cy + 1.0 + 0.6, -5.6))
	_caixao(Vector3(5.0, cy, -2.6))
	for c: Vector3 in [Vector3(3.55, cy, -3.4), Vector3(6.45, cy, -3.4), Vector3(3.55, cy, -1.8), Vector3(5.0, cy, -1.8), Vector3(6.45, cy, -1.8)]:
		_castical_alto(c)   # os três da frente (z -1,8) são os do chamado das velas (noite.gd)
	_coroa(Vector3(3.05, cy, -4.6), 35)
	_coroa(Vector3(7.35, cy, -3.3), -60)
	_retrato_morto(Vector3(7.3, cy, -1.4), -100)
	_mv("gothic_statue", Vector3(2.75, cy, -5.35), 40, 0.6)
	_mv("WoodenChair_01", Vector3(2.6, cy, -0.8), 60)
	var fileiras := [0.0, 1.15, 2.3]
	for i in fileiras.size():
		for x: float in [3.0, 3.75, 6.25, 7.0]:
			var r := 180.0 + _rng.randf_range(-6, 6)
			if i == 2 and x == 3.75:
				_mv_torto("dining_chair_02", Vector3(x + 0.1, cy + 0.22, fileiras[i] + 0.3), Vector3(90, 160, 0))
				continue
			_mv("dining_chair_02", Vector3(x + _rng.randf_range(-0.05, 0.05), cy, fileiras[i]), r)
	for p in [Vector3(4.0, cy, -4.6), Vector3(6.0, cy, -4.6)]:
		_mv("antique_ceramic_vase_01", p, _rng.randf_range(0, 360), 1.1, false)
		_flores_secas(p + Vector3(0, 0.48, 0), 12, 0.55)
	_tapete(Vector3(5.0, cy, 1.4), Vector2(1.6, 4.6), "tapete", 0.0)
	_tapete(Vector3(5.0, cy, -2.6), Vector2(3.4, 2.2), "veludo_preto", 0.0)


func _mobiliar_cima() -> void:
	var y := Y_CIMA
	# ---------------- QUARTO DO CASAL
	_encostar("GothicBed_01", Q_CASAL, "N", 0.5, y)
	_encostar("ClassicNightstand_01", Q_CASAL, "N", 0.27, y)
	_encostar("ClassicNightstand_01", Q_CASAL, "N", 0.73, y)
	_mv("vintage_oil_lamp", _pt(Q_CASAL, "N", 0.27, y + 0.7, 0.2), 0, 0.7, false)
	_mv("standing_picture_frame_01", _pt(Q_CASAL, "N", 0.73, y + 0.7, 0.18), 160, 1.0, false)
	_mv_torto("vintage_crutches_01", _pt(Q_CASAL, "N", 0.82, y, 0.55), Vector3(0, 90, 14))
	_encostar("GothicCabinet_01", Q_CASAL, "L", 0.2, y)
	_mv("vintage_suitcase", _pt(Q_CASAL, "L", 0.2, y + 2.36, 0.5), 90, 0.7, false)
	_encostar("vintage_wooden_drawer_01", Q_CASAL, "S", 0.83, y)
	_encostar("ornate_mirror_01", Q_CASAL, "S", 0.83, y + 1.75, 1.0, false)
	_mv("ArmChair_01", Vector3(-7.25, y, 5.2), 135)
	_encostar("wall_clock", Q_CASAL, "O", 0.15, y + 2.1, 1.0, false)
	_encostar("hanging_picture_frame_03", Q_CASAL, "N", 0.5, y + 2.05, 1.2, false)
	_tapete(Vector3(-5.0, y, 2.6), Vector2(2.6, 1.6), "tapete_azul", 0.0)
	_teia_canto(Vector3(-7.9, y + ALT_CIMA, 5.9), Vector3(1, 0, 0), Vector3(0, 0, -1))
	# ---------------- QUARTO DO FALECIDO
	_encostar("old_bed_frame", Q_FALECIDO, "N", 0.75, y)
	_caixa("colchao", _pt(Q_FALECIDO, "N", 0.75, y + 0.47, 1.0), Vector3(0.84, 0.16, 1.86), false)
	_caixa("lencol", _pt(Q_FALECIDO, "N", 0.75, y + 0.56, 1.25), Vector3(0.9, 0.03, 1.2), false, Basis(Vector3.RIGHT, 0.02))
	_caixa("lencol", _pt(Q_FALECIDO, "N", 0.75, y + 0.6, 0.25), Vector3(0.55, 0.1, 0.3), false)
	_encostar("ClassicNightstand_01", Q_FALECIDO, "N", 0.55, y)
	_mv("jug_01", _pt(Q_FALECIDO, "N", 0.53, y + 0.7, 0.2), 40, 1.0, false)
	_mv("wine_bottles_01", _pt(Q_FALECIDO, "N", 0.5, y + 0.7, 0.12), 15, 0.6, false)
	_mv("wheelchair_01", Vector3(3.3, y, 5.2), 35)        # longe dos espelhos do chamado
	_encostar("ornate_mirror_01", Q_FALECIDO, "N", 0.2, y + 1.45, 2.0, false)
	_encostar("ornate_mirror_01", Q_FALECIDO, "N", 2.8 / 6.0, y + 1.45, 2.0, false)
	_encostar("GothicCommode_01", Q_FALECIDO, "O", 0.2, y)
	_mv("vintage_oil_lamp", _pt(Q_FALECIDO, "O", 0.27, y + 1.21, 0.3), 0, 0.6, false)
	_mv("Rockingchair_01", Vector3(5.2, y, 5.0), -160)    # fora da frente do rádio
	_encostar("side_table_01", Q_FALECIDO, "S", 0.87, y)
	_mv("vintage_radio_transceiver", _pt(Q_FALECIDO, "S", 0.87, y + 0.55, 0.22), 180, 0.75, false)
	_crucifixo(_pt(Q_FALECIDO, "N", 0.75, y + 1.75, 0.03), 0.0)
	_encostar("hanging_picture_frame_02", Q_FALECIDO, "O", 0.6, y + 1.7, 1.0, false)
	_teia_canto(Vector3(7.9, y + ALT_CIMA, 0.1), Vector3(-1, 0, 0), Vector3(0, 0, 1))
	# ---------------- BANHEIRO
	_banheira(Vector3(7.45, y, -1.75))
	_pia(_pt(BANHEIRO, "S", 0.45, y, 0.3))
	_encostar("ornate_mirror_01", BANHEIRO, "S", 0.45, y + 1.6, 1.0, false)
	_latrina(_pt(BANHEIRO, "N", 0.2, y, 0.3))
	_mv("wooden_bucket_01", Vector3(6.3, y, -5.4), 10, 0.85)
	_mv("wicker_basket_01", Vector3(5.0, y, -5.4), -20, 1.0, false)
	_caixa("lencol", Vector3(5.0, y + 0.14, -5.4), Vector3(0.3, 0.08, 0.22), false)
	# ---------------- ROUPARIA (móveis cobertos com lençol)
	_coberto(Vector3(-6.8, y, -4.6), Vector3(1.3, 1.0, 0.7), 10)
	_coberto(Vector3(-4.0, y, -5.4), Vector3(1.6, 1.8, 0.6), 0)
	_coberto(Vector3(-6.9, y, -1.8), Vector3(0.7, 1.3, 0.7), -15)
	_mv("spinning_wheel_01", Vector3(-4.6, y, -2.6), 120)
	_encostar("worn_metal_rack", ROUPARIA, "S", 0.3, y)
	_encostar("painted_wooden_cabinet", ROUPARIA, "S", 0.72, y)
	_mv("wooden_crate_01", Vector3(-2.75, y, -5.4), 85)
	_mv("old_military_crate", Vector3(-7.4, y, -3.1), 90, 0.8)
	_mv("vintage_suitcase", Vector3(-3.3, y, -4.2), -15, 0.9)
	_mv_torto("wooden_ladder", Vector3(-2.35, y, -3.2), Vector3(0, -90, -18))
	_teia_canto(Vector3(-7.9, y + ALT_CIMA, -5.9), Vector3(1, 0, 0), Vector3(0, 0, 1))
	_teia_canto(Vector3(-2.1, y + ALT_CIMA, -5.9), Vector3(-1, 0, 0), Vector3(0, 0, 1))
	# ---------------- CORREDOR DE CIMA
	_encostar("side_table_01", CORREDOR_CIMA, "L", 0.9, y)
	_mv("vintage_oil_lamp", _pt(CORREDOR_CIMA, "L", 0.9, y + 0.55, 0.22), 0, 0.55, false)
	_encostar("hanging_picture_frame_01", CORREDOR_CIMA, "L", 0.6, y + 1.65, 1.0, false)
	_encostar("fancy_picture_frame_02", CORREDOR_CIMA, "L", 0.15, y + 1.7, 0.8, false)
	_encostar("hanging_picture_frame_03", CORREDOR_CIMA, "O", 0.92, y + 1.65, 1.0, false)
	_mv("dining_chair_02", Vector3(1.45, y, -5.4), -60)
	_tapete(Vector3(0.6, y, 1.5), Vector2(1.0, 7.0), "tapete", 0.0)


func _mobiliar_porao() -> void:
	var y := Y_PORAO
	# ---------------- CORREDOR
	_encostar("worn_metal_rack", CORREDOR_PORAO, "O", 0.93, y)
	_mv("jug_01", _pt(CORREDOR_PORAO, "O", 0.9, y + 0.95, 0.3), 0, 1.0, false)
	_mv("wine_barrel_01", Vector3(1.45, y, 5.2), 20)
	_mv("wine_barrel_01", Vector3(1.45, y, 4.3), 70)
	for x: float in [-1.5, 1.5]:
		_cano(Vector3(x, y + ALT_PORAO - 0.35, -5.9), Vector3(x, y + ALT_PORAO - 0.35, 5.9), 0.06)
	# ---------------- CRIPTA
	_nichos(Vector3(-7.9, y, -3.0))
	_sarcofago(Vector3(-4.6, y, -3.2))
	_altar(Vector3(-5.0, y, -5.55))
	_crucifixo(Vector3(-5.0, y + 1.9, -5.87), 0.0)
	for vx: float in [-5.55, -5.3, -4.5]:
		_vela_pura(Vector3(vx, y + 1.01, -5.5), _rng.randf_range(0.12, 0.3))
	_mv("marble_bust_01", Vector3(-2.7, y + 1.0, -5.4), -30, 1.0, false)
	_caixa("pedra", Vector3(-2.7, y + 0.5, -5.4), Vector3(0.45, 1.0, 0.45))
	for p in [Vector3(-5.6, y, -1.5), Vector3(-3.6, y, -4.9), Vector3(-6.0, y, -4.8)]:
		_vela_chao(p)
	_teia_canto(Vector3(-7.9, y + ALT_PORAO, -0.1), Vector3(1, 0, 0), Vector3(0, 0, -1))
	_teia_canto(Vector3(-2.1, y + ALT_PORAO, -5.9), Vector3(-1, 0, 0), Vector3(0, 0, 1))
	# ---------------- DEPÓSITO
	_mv("wine_barrel_01", Vector3(-7.4, y, 5.35), 10)
	_mv("wine_barrel_01", Vector3(-6.6, y, 5.4), 50)
	_mv("Barrel_01" if ResourceLoader.exists(MODELOS + "Barrel_01.glb") else "wine_barrel_01", Vector3(-7.4, y, 4.5), 0)
	_mv("wooden_crate_02", Vector3(-3.2, y, 5.3), 90)
	_mv("wooden_crate_01", Vector3(-4.6, y, 5.5), 5)
	_mv("wooden_crate_01", Vector3(-4.6, y + 0.35, 5.5), -8, 1.0, false)
	_mv("old_military_crate", Vector3(-7.4, y, 2.2), 90)
	_encostar("worn_metal_rack", DEPOSITO, "N", 0.3, y)
	_mv("brass_pot_01", _pt(DEPOSITO, "N", 0.25, y + 0.95, 0.3), 0, 0.8, false)
	_mv("pot_enamel_01", _pt(DEPOSITO, "N", 0.35, y + 1.42, 0.3), 0, 1.0, false)
	_mv_torto("rusted_spade_01", Vector3(-2.3, y + 0.5, 1.0), Vector3(0, 90, 12))
	_mv("wooden_ladder", Vector3(-3.0, y, 2.0), 30)
	_mv("wooden_stool_01", Vector3(-4.8, y, 2.8), 25)
	_mv("vintage_suitcase", Vector3(-5.4, y, 4.6), 160, 0.9)
	_teia_canto(Vector3(-7.9, y + ALT_PORAO, 5.9), Vector3(1, 0, 0), Vector3(0, 0, -1))
	# ---------------- CALDEIRA
	_caldeira(Vector3(5.8, y, -2.4))
	_mv("barrel_stove", Vector3(7.3, y, 4.8), 0)
	_carvao(Vector3(6.8, y, -5.0))
	_encostar("power_box_01", CALDEIRA, "O", 0.17, y + 2.1, 1.0, false)   # as chaves ficam embaixo (chamados_visual.gd)
	_encostar("worn_metal_rack", CALDEIRA, "S", 0.3, y)
	_mv("wooden_crate_02", Vector3(7.2, y, 2.4), 0)
	_mv("wooden_bucket_01", Vector3(5.0, y, -5.3), 0, 0.9)
	_cano(Vector3(5.8, y + 2.2, -2.4), Vector3(5.8, y + ALT_PORAO - 0.3, -2.4), 0.12)
	_cano(Vector3(5.8, y + ALT_PORAO - 0.3, -2.4), Vector3(2.4, y + ALT_PORAO - 0.3, -2.4), 0.1)
	_cano(Vector3(6.6, y + 1.2, -2.4), Vector3(7.85, y + 1.2, -2.4), 0.06)
	_teia_canto(Vector3(7.9, y + ALT_PORAO, 5.9), Vector3(-1, 0, 0), Vector3(0, 0, -1))


func _mobiliar_exterior() -> void:
	# poço
	_poco(POCO)
	# árvore morta e tronco caído
	_arvore_morta(Vector3(-5.5, 0, -11.2))
	_mv("dead_tree_trunk", Vector3(-6.0, 0.05, -13.3), 12)
	_mv("large_iron_gate", Vector3(0, 0, 10.1), 0, 0.6, false)
	_mv("large_iron_gate", Vector3(0, 0, -14.1), 0, 0.6, false)
	_mv("tree_stump_01", Vector3(7.3, 0, -12.6), 40, 0.7)
	# cova recente com a pá fincada
	_caixa("terra", Vector3(-1.5, 0.12, -11.6), Vector3(1.0, 0.3, 2.1), true, Basis(Vector3.UP, 0.2))
	_mv_torto("rusted_spade_01", Vector3(-0.85, 0.45, -10.5), Vector3(8, 20, -10))
	_cruz_madeira(Vector3(-1.75, 0, -12.75))
	# varal com lençol
	for x: float in [-7.5, -4.2]:
		_caixa("madeira_escura", Vector3(x, 1.0, -7.4), Vector3(0.1, 2.0, 0.1))
	_caixa("ferro", Vector3(-5.85, 1.95, -7.4), Vector3(3.3, 0.015, 0.015), false)
	_caixa("lencol", Vector3(-6.2, 1.25, -7.4), Vector3(1.4, 1.4, 0.02), false, Basis(Vector3.UP, 0.08))
	# caixotes, balde, lanterna apagada
	_mv("wooden_crate_02", Vector3(8.4, 0, -6.9), 0)
	_mv("wooden_bucket_01", Vector3(4.6, 0, -9.6), 0, 0.9)
	_mv("wooden_lantern_01", Vector3(-0.5, 0, 6.6), 0, 1.0, false)
	_mv("Rockingchair_01", Vector3(2.2, 0, 7.0), 160)
	# moitas secas na frente
	for p in [Vector3(-6.5, 0, 8.8), Vector3(-3.8, 0, 9.3), Vector3(5.0, 0, 8.7), Vector3(7.6, 0, 9.1), Vector3(-8.9, 0, -3), Vector3(8.9, 0, 2.5)]:
		_moita(p)


func _detalhes_gerais() -> void:
	_manchas()
	# teias nos cantos de cima do térreo
	_teia_canto(Vector3(-7.9, ALT_TERREO, 0.1), Vector3(1, 0, 0), Vector3(0, 0, 1))
	_teia_canto(Vector3(-2.1, ALT_TERREO, 5.9), Vector3(-1, 0, 0), Vector3(0, 0, -1))
	_teia_canto(Vector3(7.9, ALT_TERREO, -5.9), Vector3(-1, 0, 0), Vector3(0, 0, 1))
	_teia_canto(Vector3(2.1, ALT_TERREO, 5.9), Vector3(1, 0, 0), Vector3(0, 0, -1))
	_teia_canto(Vector3(-7.9, ALT_TERREO, -5.9), Vector3(1, 0, 0), Vector3(0, 0, 1))
	_teia_canto(Vector3(-1.9, ALT_TERREO, -0.1), Vector3(1, 0, 0), Vector3(0, 0, -1))
	_teia_canto(Vector3(0.7, ALT_TERREO, -5.9), Vector3(-1, 0, 0), Vector3(0, 0, 1))
	_sineta(SINO)


# ------------------------------------------------------------------------------
# peças feitas por código
# ------------------------------------------------------------------------------

func _tapete(c: Vector3, tam: Vector2, mat: String, ang: float) -> void:
	_caixa(mat, c + Vector3(0, 0.006, 0), Vector3(tam.x, 0.012, tam.y), false, Basis(Vector3.UP, ang))
	# franja
	for s: int in [-1, 1]:
		_caixa("lencol", c + Basis(Vector3.UP, ang) * Vector3(0, 0.004, s * (tam.y * 0.5 + 0.04)), Vector3(tam.x, 0.008, 0.08), false, Basis(Vector3.UP, ang))


func _bancada(c: Vector3, larg: float) -> void:
	_caixa("madeira", c + Vector3(0, 0.43, 0), Vector3(larg, 0.86, 0.6))
	_caixa("pedra", c + Vector3(0, 0.88, 0), Vector3(larg + 0.04, 0.05, 0.64), false)
	_caixa("esmalte", c + Vector3(0.3, 0.84, 0.0), Vector3(0.6, 0.06, 0.42), false)
	_caixa("agua_suja", c + Vector3(0.3, 0.875, 0.0), Vector3(0.52, 0.01, 0.34), false)
	_cano(c + Vector3(0.3, 0.92, -0.25), c + Vector3(0.3, 1.15, -0.25), 0.02)
	_cano(c + Vector3(0.3, 1.15, -0.25), c + Vector3(0.3, 1.15, -0.08), 0.018)
	for k in 3:
		_caixa("madeira_escura", c + Vector3(-larg * 0.5 + 0.38 + k * 0.72, 0.45, 0.305), Vector3(0.62, 0.7, 0.02), false)


func _altar(c: Vector3) -> void:
	_caixa("pedra", c + Vector3(0, 0.5, 0), Vector3(2.0, 1.0, 0.6))
	_caixa("veludo_preto", c + Vector3(0, 1.005, 0.02), Vector3(2.1, 0.02, 0.66), false)
	_caixa("veludo_preto", c + Vector3(0, 0.75, 0.33), Vector3(1.2, 0.5, 0.015), false)
	_caixa("latao", c + Vector3(0, 0.75, 0.342), Vector3(0.04, 0.3, 0.005), false)
	_caixa("latao", c + Vector3(0, 0.82, 0.342), Vector3(0.18, 0.04, 0.005), false)
	_crucifixo(c + Vector3(0, 2.2, -0.27), 0.0, 1.6)


func _crucifixo(p: Vector3, ang: float, esc: float = 1.0) -> void:
	var b := Basis(Vector3.UP, ang)
	_caixa("madeira_escura", p, Vector3(0.06, 0.55, 0.04) * esc, false, b)
	_caixa("madeira_escura", p + Vector3(0, 0.1, 0) * esc, Vector3(0.32, 0.06, 0.04) * esc, false, b)


func _caixao(c: Vector3) -> void:
	# essa (catafalco) coberta de veludo preto até o chão
	_caixa("veludo_preto", c + Vector3(0, 0.36, 0), Vector3(2.1, 0.72, 0.8))
	_caixa("veludo_preto", c + Vector3(0, 0.71, 0), Vector3(2.2, 0.03, 0.9), false)
	for s: int in [-1, 1]:
		_caixa("latao", c + Vector3(0, 0.66, s * 0.452), Vector3(2.1, 0.03, 0.005), false)
	# corpo hexagonal (ombros mais largos), ao longo de x
	var pts := [Vector2(-1.0, 0.0), Vector2(-0.62, 0.34), Vector2(0.95, 0.24), Vector2(1.0, 0.0),
		Vector2(0.95, -0.24), Vector2(-0.62, -0.34)]
	var y0 := c.y + 0.73
	var y1 := y0 + 0.46
	_prisma_poligono("caixao", c, pts, y0, y1)
	# tampa em dois degraus, entreaberta (deslocada e girada)
	var tampa := []
	var tampa2 := []
	for p in pts:
		tampa.append(p * 1.05)
		tampa2.append(p * 0.8)
	var desl := Vector3(0.05, 0.0, 0.1)
	var gira := Basis(Vector3.UP, 0.05)
	_prisma_poligono("caixao", c + desl, tampa, y1 + 0.005, y1 + 0.08, gira)
	_prisma_poligono("caixao", c + desl, tampa2, y1 + 0.08, y1 + 0.16, gira)
	# cetim aparecendo na fresta
	_caixa("cetim", c + Vector3(-0.15, y1 - c.y - 0.01, -0.29), Vector3(1.3, 0.025, 0.05), false)
	# cruz de latão na tampa e alças
	_caixa("latao", c + desl + gira * Vector3(-0.2, y1 + 0.165 - c.y, 0), Vector3(0.5, 0.012, 0.06), false, gira)
	_caixa("latao", c + desl + gira * Vector3(-0.32, y1 + 0.165 - c.y, 0), Vector3(0.06, 0.012, 0.28), false, gira)
	for dx: float in [-0.55, 0.05, 0.6]:
		for s: int in [-1, 1]:
			var w := 0.36 if dx < 0 else 0.3
			_caixa("latao", c + Vector3(dx, y0 + 0.24 - c.y, s * (w - 0.01)), Vector3(0.2, 0.03, 0.04), false)
	_col_caixa(c + Vector3(0, (y1 + 0.16 - c.y) * 0.5, 0), Vector3(2.2, y1 + 0.16 - c.y, 0.9))


func _prisma_poligono(mat: String, c: Vector3, pts: Array, y0: float, y1: float, base: Basis = Basis()) -> void:
	var cima := []
	var baixo := []
	for p in pts:
		cima.append(c + base * Vector3(p.x, y1 - c.y, p.y) - Vector3(0, 0, 0))
		baixo.append(c + base * Vector3(p.x, y0 - c.y, p.y))
	_poligono(mat, cima, Vector3.UP)
	_poligono(mat, baixo, Vector3.DOWN)
	var n := pts.size()
	for i in n:
		var j := (i + 1) % n
		var a: Vector3 = baixo[i]
		var b: Vector3 = baixo[j]
		var nn := (b - a).cross(Vector3.UP).normalized()
		var centro := Vector3(c.x, a.y, c.z)
		if nn.dot((a + b) * 0.5 - centro) < 0:
			nn = -nn
		_poligono(mat, [a, b, cima[j], cima[i]], nn)


func _castical_alto(p: Vector3) -> void:
	_prisma("ferro", p + Vector3(0, 0.02, 0), 0.16, 0.04, 8)
	_prisma("ferro", p + Vector3(0, 0.65, 0), 0.025, 1.25, 6)
	_prisma("latao", p + Vector3(0, 1.28, 0), 0.08, 0.03, 8)
	_vela_pura(p + Vector3(0, 1.3, 0), 0.3)
	pass   # sem colisão: haste fina (não fecha a passagem do caçador em volta do caixão)


func _vela(topo: Vector3) -> void:
	_vela_pura(topo - Vector3(0, 0.0, 0), 0.0)


## Vela de cera em pé com a base em `base`; registra a chama.
func _vela_pura(base: Vector3, alt: float = 0.18) -> void:
	if alt <= 0.0:
		velas.append(base + Vector3(0, 0.03, 0))
		return
	_prisma("cera", base + Vector3(0, alt * 0.5, 0), 0.025, alt, 7)
	velas.append(base + Vector3(0, alt + 0.03, 0))


func _vela_chao(p: Vector3) -> void:
	for k in 3:
		var o := Vector3(_rng.randf_range(-0.12, 0.12), 0, _rng.randf_range(-0.12, 0.12))
		var a := _rng.randf_range(0.08, 0.28)
		_prisma("cera", p + o + Vector3(0, a * 0.5, 0), _rng.randf_range(0.025, 0.04), a, 7)
		if k == 0:
			velas.append(p + o + Vector3(0, a + 0.03, 0))
	_caixa("cera", p + Vector3(0, 0.004, 0), Vector3(0.36, 0.008, 0.3), false)


func _coroa(p: Vector3, ang: float) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(ang))
	# cavalete
	for s: int in [-1, 1]:
		_caixa("madeira_escura", p + b * Vector3(s * 0.28, 0.7, 0.0), Vector3(0.04, 1.4, 0.04), false, b * Basis(Vector3.BACK, s * 0.12))
	_caixa("madeira_escura", p + b * Vector3(0, 0.7, -0.35), Vector3(0.04, 1.4, 0.04), false, b * Basis(Vector3.RIGHT, -0.25))
	# (sem colisão: cavalete leve)
	# anel de folhas secas e flores
	var centro := p + b * Vector3(0, 1.25, 0.05)
	var n := 16
	for i in n:
		var a := TAU * i / n
		var q := centro + b * Vector3(cos(a) * 0.38, sin(a) * 0.38, 0)
		var rb := b * Basis(Vector3.BACK, a + _rng.randf_range(-0.3, 0.3))
		_caixa("folha_seca", q, Vector3(0.2, 0.12, 0.1), false, rb)
		if i % 3 == 0:
			_caixa("petala_seca", q + b * Vector3(0, 0, 0.05), Vector3(0.08, 0.08, 0.06), false, rb)
	# faixa
	_caixa("veludo_preto", centro + b * Vector3(0.1, -0.45, 0.04), Vector3(0.1, 0.5, 0.01), false, b * Basis(Vector3.BACK, 0.25))
	_caixa("veludo_preto", centro + b * Vector3(-0.1, -0.45, 0.04), Vector3(0.1, 0.5, 0.01), false, b * Basis(Vector3.BACK, -0.25))


func _retrato_morto(p: Vector3, ang: float) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(ang))
	for s: int in [-1, 1]:
		_caixa("madeira_escura", p + b * Vector3(s * 0.25, 0.8, 0), Vector3(0.04, 1.6, 0.04), false, b * Basis(Vector3.BACK, s * 0.08))
	_caixa("madeira_escura", p + b * Vector3(0, 0.75, -0.35), Vector3(0.04, 1.5, 0.04), false, b * Basis(Vector3.RIGHT, -0.25))
	_caixa("madeira_escura", p + b * Vector3(0, 0.98, 0.03), Vector3(0.6, 0.04, 0.08), false, b)
	var q := _mv("fancy_picture_frame_02", p + b * Vector3(0, 1.4, 0.06), ang, 0.85, false)
	if q:
		q.rotation.x = deg_to_rad(-8)
	# fita de luto
	_caixa("veludo_preto", p + b * Vector3(0.18, 1.62, 0.12), Vector3(0.05, 0.4, 0.01), false, b * Basis(Vector3.BACK, 0.8))


func _banheira(c: Vector3) -> void:
	# ao longo de z, encostada na parede leste
	var L := 1.7
	var W := 0.75
	var H := 0.6
	_caixa("esmalte", c + Vector3(0, 0.12, 0), Vector3(W - 0.1, 0.06, L - 0.1), false)
	_caixa("esmalte", c + Vector3(-W * 0.5, H * 0.5 + 0.1, 0), Vector3(0.06, H, L), false)
	_caixa("esmalte", c + Vector3(W * 0.5, H * 0.5 + 0.1, 0), Vector3(0.06, H, L), false)
	_caixa("esmalte", c + Vector3(0, H * 0.5 + 0.1, -L * 0.5), Vector3(W, H, 0.06), false)
	_caixa("esmalte", c + Vector3(0, H * 0.5 + 0.1, L * 0.5), Vector3(W, H, 0.06), false)
	_caixa("agua_suja", c + Vector3(0, 0.35, 0), Vector3(W - 0.08, 0.01, L - 0.08), false)
	for dx: float in [-0.28, 0.28]:
		for dz: float in [-0.7, 0.7]:
			_prisma("latao", c + Vector3(dx, 0.05, dz), 0.04, 0.1, 6)
	_col_caixa(c + Vector3(0, 0.36, 0), Vector3(W, 0.72, L))
	_cano(c + Vector3(0.0, 0.7, -L * 0.5 - 0.02), c + Vector3(0.0, 0.95, -L * 0.5 - 0.02), 0.02)


func _pia(c: Vector3) -> void:
	_prisma("esmalte", c + Vector3(0, 0.4, 0), 0.09, 0.8, 8)
	_caixa("esmalte", c + Vector3(0, 0.86, 0), Vector3(0.55, 0.14, 0.42))
	_caixa("agua_suja", c + Vector3(0, 0.935, 0), Vector3(0.42, 0.01, 0.3), false)
	_cano(c + Vector3(0, 0.93, -0.2), c + Vector3(0, 1.1, -0.2), 0.015)


func _latrina(c: Vector3) -> void:
	_caixa("madeira_escura", c + Vector3(0, 0.22, 0), Vector3(0.5, 0.44, 0.5))
	_caixa("madeira", c + Vector3(0, 0.46, 0), Vector3(0.52, 0.04, 0.52), false)
	_caixa("madeira", c + Vector3(0, 0.75, -0.24), Vector3(0.5, 0.55, 0.04), false, Basis(Vector3.RIGHT, -0.12))


func _coberto(c: Vector3, tam: Vector3, ang: float) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(ang))
	_caixa("lencol", c + Vector3(0, tam.y * 0.5, 0), tam, true, b)
	# barra do lençol caída no chão
	_caixa("lencol", c + Vector3(0, 0.015, 0), Vector3(tam.x + 0.25, 0.03, tam.z + 0.25), false, b)
	_caixa("lencol", c + Vector3(0, tam.y + 0.03, 0), Vector3(tam.x * 0.7, 0.06, tam.z * 0.7), false, b * Basis(Vector3.UP, 0.2))


func _nichos(c: Vector3) -> void:
	# gavetas de ossos na parede oeste da cripta: 3 linhas x 4 colunas
	for linha in 3:
		for col in 4:
			var z := c.z - 2.4 + col * 1.4
			var y := c.y + 0.35 + linha * 0.75
			var aberta := (linha * 4 + col) % 5 == 2
			_caixa("pedra", Vector3(c.x + 0.15, y + 0.35, z), Vector3(0.3, 0.08, 1.3), false)
			_caixa("pedra", Vector3(c.x + 0.15, y, z - 0.62), Vector3(0.3, 0.75, 0.08), false)
			if aberta:
				_caixa("preto", Vector3(c.x + 0.05, y, z), Vector3(0.05, 0.6, 1.1), false)
				_caixa("pedra", Vector3(c.x + 0.55, c.y + 0.05, z + 0.2), Vector3(0.6, 0.06, 1.0), false, Basis(Vector3.BACK, 0.2))
			else:
				_caixa("pedra_porao", Vector3(c.x + 0.27, y, z), Vector3(0.04, 0.62, 1.18), false)
				_caixa("latao", Vector3(c.x + 0.3, y + 0.05, z), Vector3(0.01, 0.12, 0.3), false)
	_col_caixa(Vector3(c.x + 0.15, c.y + 1.2, c.z - 0.3), Vector3(0.32, 2.4, 5.8))


func _sarcofago(c: Vector3) -> void:
	_caixa("pedra", c + Vector3(0, 0.12, 0), Vector3(1.05, 0.24, 2.3))
	_caixa("pedra_porao", c + Vector3(0, 0.55, 0), Vector3(0.9, 0.62, 2.1))
	_caixa("pedra", c + Vector3(0.08, 0.92, 0.05), Vector3(1.0, 0.12, 2.25), false, Basis(Vector3.UP, 0.09))
	_crucifixo(c + Vector3(0.08, 0.99, 0.05), 0.0, 1.0)


func _caldeira(c: Vector3) -> void:
	_prisma("ferro", c + Vector3(0, 1.1, 0), 0.75, 2.2, 14)
	_prisma("ferro", c + Vector3(0, 2.25, 0), 0.55, 0.12, 14)
	for y: float in [0.3, 1.1, 1.9]:
		_prisma("ferro", c + Vector3(0, y, 0), 0.78, 0.06, 14)
	_caixa("ferro", c + Vector3(-0.72, 0.55, 0), Vector3(0.1, 0.5, 0.55), false)
	_caixa("preto", c + Vector3(-0.77, 0.55, 0), Vector3(0.02, 0.36, 0.42), false)
	_mv("wall_clock", c + Vector3(-0.78, 1.55, 0.25), -90, 0.6, false)
	_col_caixa(c + Vector3(0, 1.1, 0), Vector3(1.5, 2.2, 1.5))


func _carvao(c: Vector3) -> void:
	for k in 14:
		var o := Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.5, 0.5))
		var t := _rng.randf_range(0.2, 0.45)
		var alt := maxf(0.05, 0.5 - o.length() * 0.45)
		_caixa("carvao", c + o + Vector3(0, alt * 0.5, 0), Vector3(t, alt, t), false, Basis.from_euler(Vector3(_rng.randf(), _rng.randf() * 3, _rng.randf())))
	_col_caixa(c + Vector3(0, 0.25, 0), Vector3(1.6, 0.5, 1.0))


func _cano(a: Vector3, b: Vector3, r: float) -> void:
	var d := b - a
	var L := d.length()
	var y := d / L
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	_prisma("ferro", (a + b) * 0.5, r, L, 8, Basis(x, y, z))


func _poco(c: Vector3) -> void:
	var n := 12
	for i in n:
		var a := TAU * i / n
		var p := c + Vector3(cos(a) * 0.72, 0.42, sin(a) * 0.72)
		_caixa("pedra", p, Vector3(0.3, 0.84, 0.4), false, Basis(Vector3.UP, -a))
	_prisma("preto", c + Vector3(0, 0.5, 0), 0.6, 0.02, 12)
	_prisma("pedra", c + Vector3(0, 0.86, 0), 0.86, 0.06, 12)
	for s: int in [-1, 1]:
		_caixa("madeira_escura", c + Vector3(s * 0.82, 1.2, 0), Vector3(0.1, 2.4, 0.1), false)
	_caixa("madeira_escura", c + Vector3(0, 2.1, 0), Vector3(1.8, 0.12, 0.12), false)
	_placa("telhado", c + Vector3(0, 2.25, 0.75), c + Vector3(0, 2.75, 0), 2.0, 0.06, false)
	_placa("telhado", c + Vector3(0, 2.25, -0.75), c + Vector3(0, 2.75, 0), 2.0, 0.06, false)
	_caixa("lencol", c + Vector3(0, 1.6, 0), Vector3(0.012, 1.0, 0.012), false)
	_mv("wooden_bucket_01", c + Vector3(0, 0.85, 0.0), 0, 0.7, false)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 0.9
	cy.height = 1.0
	cs.shape = cy
	cs.position = c + Vector3(0, 0.5, 0)
	_corpo.add_child(cs)


func _arvore_morta(c: Vector3) -> void:
	_prisma("casca", c + Vector3(0, 1.6, 0), 0.3, 3.2, 8, Basis(), 0.18)
	var galhos := [[2.4, 40.0, 0.7, 1.6], [2.9, -60.0, 0.6, 1.4], [2.0, 160.0, 0.55, 1.2], [3.1, 100.0, 0.4, 1.1]]
	for g in galhos:
		var b := Basis(Vector3.UP, deg_to_rad(g[1])) * Basis(Vector3.BACK, g[2])
		var base := c + Vector3(0, g[0], 0)
		_prisma("casca", base + b * Vector3(0, g[3] * 0.5, 0), 0.09, g[3], 6, b, 0.03)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 0.35
	cy.height = 3.2
	cs.shape = cy
	cs.position = c + Vector3(0, 1.6, 0)
	_corpo.add_child(cs)


func _cruz_madeira(p: Vector3) -> void:
	_caixa("madeira", p + Vector3(0, 0.45, 0), Vector3(0.07, 0.9, 0.05), false, Basis(Vector3.BACK, 0.08))
	_caixa("madeira", p + Vector3(0.03, 0.7, 0), Vector3(0.4, 0.06, 0.05), false, Basis(Vector3.BACK, 0.08))


func _moita(p: Vector3) -> void:
	for k in 9:
		var b := Basis.from_euler(Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf() * TAU, _rng.randf_range(-0.7, 0.7)))
		var alt := _rng.randf_range(0.4, 0.9)
		_caixa("flor_seca", p + b * Vector3(0, alt * 0.5, 0), Vector3(0.02, alt, 0.02), false, b)


func _flores_secas(p: Vector3, n: int, alt: float) -> void:
	for k in n:
		var inc := _rng.randf_range(0.05, 0.4)
		var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.BACK, inc)
		var a := alt * _rng.randf_range(0.7, 1.1)
		_caixa("flor_seca", p + b * Vector3(0, a * 0.5, 0), Vector3(0.008, a, 0.008), false, b)
		var cab := p + b * Vector3(0, a, 0)
		var murcha := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.BACK, _rng.randf_range(0.8, 2.2))
		_caixa("petala_seca", cab + murcha * Vector3(0, 0.03, 0), Vector3(0.06, 0.05, 0.06), false, murcha)
		if k % 2 == 0:
			_caixa("folha_seca", p + b * Vector3(0.03, a * 0.4, 0), Vector3(0.06, 0.012, 0.025), false, b * Basis(Vector3.BACK, 0.9))


## Teia num canto do teto. `a` e `b` apontam para dentro do cômodo ao longo das duas paredes.
func _teia_canto(canto: Vector3, a: Vector3, b: Vector3) -> void:
	var t := _rng.randf_range(0.55, 0.9)
	var p0 := canto + a * t - Vector3(0, 0.02, 0)
	var p1 := canto + b * t - Vector3(0, 0.02, 0)
	var p2 := canto + (a + b) * 0.04 - Vector3(0, t * 0.9, 0)
	var n := (p1 - p0).cross(p2 - p0).normalized()
	if n.dot(a + b) < 0:
		n = -n
	_face("teia", [p0, p1, p2], n, [Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1)])


# ------------------------------------------------------------------------------
# modelos
# ------------------------------------------------------------------------------

func _cena(nome: String) -> PackedScene:
	if not _cena_cache.has(nome):
		var caminho := MODELOS + nome + ".glb"
		_cena_cache[nome] = load(caminho) if ResourceLoader.exists(caminho) else null
	return _cena_cache[nome]


func _aabb(nome: String) -> AABB:
	if _aabb_cache.has(nome):
		return _aabb_cache[nome]
	var ab := AABB()
	var cena := _cena(nome)
	if cena:
		var raiz := cena.instantiate()
		var primeiro := true
		for mi in raiz.find_children("*", "MeshInstance3D", true, false):
			var t := Transform3D()
			var n: Node = mi
			while n != raiz and n is Node3D:
				t = (n as Node3D).transform * t
				n = n.get_parent()
			var a: AABB = t * (mi as MeshInstance3D).get_aabb()
			ab = a if primeiro else ab.merge(a)
			primeiro = false
		raiz.free()
	_aabb_cache[nome] = ab
	return ab


## Põe um modelo com a origem em `pos`, girado em y (graus). Frente dos modelos = +Z.
func _mv(nome: String, pos: Vector3, graus: float, esc: float = 1.0, colide: bool = true) -> Node3D:
	return _mv_torto(nome, pos, Vector3(0, graus, 0), esc, colide)


func _mv_torto(nome: String, pos: Vector3, graus: Vector3, esc: float = 1.0, colide: bool = true) -> Node3D:
	var cena := _cena(nome)
	if cena == null:
		push_warning("[CASA] modelo não encontrado: " + nome)
		return null
	var n := cena.instantiate() as Node3D
	n.name = nome
	n.position = pos
	n.rotation_degrees = graus
	n.scale = Vector3.ONE * esc
	_moveis.add_child(n)
	# objeto pequeno não faz sombra (as sombras das velas renderizam a cena 2x por luz: corta muito triângulo)
	if _aabb(nome).size.length() * esc < 0.9:
		for g in n.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if colide:
		var ab := _aabb(nome)
		if ab.size.length() * esc > 0.4:
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = ab.size * esc
			cs.shape = bs
			var base := Basis.from_euler(graus * PI / 180.0)
			cs.transform = Transform3D(base, pos + base * (ab.get_center() * esc))
			_moveis_corpo.add_child(cs)
	return n


## Ponto junto à parede de um cômodo (lado N/S/O/L), na fração t ao longo dela, a `dist` da parede.
func _pt(r: Rect2, lado: String, t: float, y: float, dist: float) -> Vector3:
	match lado:
		"N":
			return Vector3(r.position.x + t * r.size.x, y, r.position.y + 0.1 + dist)
		"S":
			return Vector3(r.position.x + t * r.size.x, y, r.end.y - 0.1 - dist)
		"O":
			return Vector3(r.position.x + 0.1 + dist, y, r.position.y + t * r.size.y)
		_:
			return Vector3(r.end.x - 0.1 - dist, y, r.position.y + t * r.size.y)


## Encosta o fundo do modelo na parede, de frente para o cômodo.
func _encostar(nome: String, r: Rect2, lado: String, t: float, y: float, esc: float = 1.0, colide: bool = true) -> Node3D:
	var ang := 0.0
	match lado:
		"N": ang = 0.0
		"S": ang = PI
		"O": ang = PI * 0.5
		_: ang = -PI * 0.5
	var ab := _aabb(nome)
	var costas := Vector3(ab.position.x + ab.size.x * 0.5, 0, ab.position.z) * esc
	var alvo := _pt(r, lado, t, y, 0.025)
	var pos := alvo - Basis(Vector3.UP, ang) * costas
	return _mv(nome, pos, rad_to_deg(ang), esc, colide)


# ==============================================================================
# MALHA (acumula caixas por material; uma malha por material no fim)
# ==============================================================================

func _col_caixa(centro: Vector3, tam: Vector3, base: Basis = Basis()) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = tam
	cs.shape = bs
	cs.transform = Transform3D(base, centro)
	_corpo.add_child(cs)


func _caixa(mat: String, centro: Vector3, tam: Vector3, colide: bool = true, base: Basis = Basis()) -> void:
	var h := tam * 0.5
	var dirs := [
		[Vector3.RIGHT, Vector3.UP * h.y, Vector3.BACK * h.z, h.x],
		[Vector3.LEFT, Vector3.BACK * h.z, Vector3.UP * h.y, h.x],
		[Vector3.UP, Vector3.BACK * h.z, Vector3.RIGHT * h.x, h.y],
		[Vector3.DOWN, Vector3.RIGHT * h.x, Vector3.BACK * h.z, h.y],
		[Vector3.BACK, Vector3.RIGHT * h.x, Vector3.UP * h.y, h.z],
		[Vector3.FORWARD, Vector3.UP * h.y, Vector3.RIGHT * h.x, h.z],
	]
	for d in dirs:
		var n: Vector3 = d[0]
		var u: Vector3 = d[1]
		var v: Vector3 = d[2]
		var fc: Vector3 = n * d[3]
		var pts := [fc - u - v, fc + u - v, fc + u + v, fc - u + v]
		for i in 4:
			pts[i] = centro + base * pts[i]
		_face(mat, pts, base * n)
	if colide:
		_col_caixa(centro, tam, base)


func _prisma(mat: String, centro: Vector3, raio: float, alt: float, lados: int, base: Basis = Basis(), raio_topo: float = -1.0) -> void:
	if raio_topo < 0.0:
		raio_topo = raio
	var cima := []
	var baixo := []
	for i in lados:
		var a := TAU * i / lados
		baixo.append(centro + base * Vector3(cos(a) * raio, -alt * 0.5, sin(a) * raio))
		cima.append(centro + base * Vector3(cos(a) * raio_topo, alt * 0.5, sin(a) * raio_topo))
	_poligono(mat, cima, base * Vector3.UP)
	_poligono(mat, baixo, base * Vector3.DOWN)
	for i in lados:
		var j := (i + 1) % lados
		var am := TAU * (i + 0.5) / lados
		_face(mat, [baixo[i], baixo[j], cima[j], cima[i]], base * Vector3(cos(am), 0, sin(am)))


func _poligono(mat: String, pts: Array, n: Vector3) -> void:
	_face(mat, pts, n)


## Face plana (triângulo ou polígono convexo) com a normal n. Acerta a ordem dos vértices
## (no Godot a frente é no sentido horário).
func _face(mat: String, pts: Array, n: Vector3, uvs: Array = []) -> void:
	if not _acc.has(mat):
		_acc[mat] = Acc.new()
	var a: Acc = _acc[mat]
	var p: Array = pts
	var q: Array = uvs
	var cr: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
	if cr.dot(n) > 0.0:
		p = pts.duplicate()
		p.reverse()
		if not uvs.is_empty():
			q = uvs.duplicate()
			q.reverse()
	n = n.normalized()
	# sem UV dada: projeção de caixa em coordenadas de mundo (1 unidade = 1 m; o material escala).
	# Antes era triplanar no material: 3 leituras por textura em cada pixel (o mais caro da casa na GPU integrada).
	var ax := absf(n.x)
	var ay := absf(n.y)
	var az := absf(n.z)
	var tan_u: Vector3
	var dir_v: Vector3
	if ay >= ax and ay >= az:
		tan_u = Vector3(1, 0, 0)
		dir_v = Vector3(0, 0, 1)
	elif ax >= az:
		tan_u = Vector3(0, 0, -signf(n.x))
		dir_v = Vector3(0, -1, 0)
	else:
		tan_u = Vector3(signf(n.z), 0, 0)
		dir_v = Vector3(0, -1, 0)
	var w := signf(n.cross(tan_u).dot(dir_v))
	if w == 0.0:
		w = 1.0
	for i in range(1, p.size() - 1):
		for k in [0, i, i + 1]:
			var pk: Vector3 = p[k]
			a.v.append(pk)
			a.n.append(n)
			a.uv.append(q[k] if not q.is_empty() else Vector2(pk.dot(tan_u), pk.dot(dir_v)))
			a.tg.append_array([tan_u.x, tan_u.y, tan_u.z, w])


func _fechar_malhas() -> void:
	var raiz := Node3D.new()
	raiz.name = "Malhas"
	add_child(raiz)
	for mat in _acc:
		var a: Acc = _acc[mat]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = a.v
		arr[Mesh.ARRAY_NORMAL] = a.n
		arr[Mesh.ARRAY_TEX_UV] = a.uv
		arr[Mesh.ARRAY_TANGENT] = a.tg
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.name = "M_" + mat
		mi.mesh = m
		mi.material_override = _mat(mat)
		if mat in ["teia", "vidro", "preto", "carvao", "flor_seca", "petala_seca", "folha_seca", "latao", "cera"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(mi)
	_acc.clear()


func _mat(chave: String) -> Material:
	if _mats.has(chave):
		return _mats[chave]
	var d: Array = MATS.get(chave, ["", "", 1.0, Color.MAGENTA, 1.0])
	var m := StandardMaterial3D.new()
	m.albedo_color = d[3]
	m.roughness = d[4]
	var pbr: String = d[0]
	if pbr != "" and ResourceLoader.exists(PBR + pbr + "_diff.jpg"):
		m.albedo_texture = load(PBR + pbr + "_diff.jpg")
		if ResourceLoader.exists(PBR + pbr + "_nor.jpg") and Config.qualidade >= 1:
			m.normal_enabled = true
			m.normal_texture = load(PBR + pbr + "_nor.jpg")
		if ResourceLoader.exists(PBR + pbr + "_arm.jpg"):
			var arm: Texture2D = load(PBR + pbr + "_arm.jpg")
			m.roughness_texture = arm
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			m.roughness = 1.0
			m.ao_enabled = true
			m.ao_texture = arm
			m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	elif d[1] != "":
		var tx := Texturas.textura(d[1])
		if tx:
			m.albedo_texture = tx
		var nm := Texturas.normal(d[1])
		if nm:
			m.normal_enabled = true
			m.normal_texture = nm
	if m.albedo_texture:
		m.uv1_scale = Vector3.ONE / float(d[2])
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	match chave:
		"latao":
			m.metallic = 0.85
		"ferro":
			m.metallic = 0.4
		"vidro":
			m.metallic = 0.3
			m.metallic_specular = 0.9
		"agua_suja":
			m.metallic_specular = 0.8
		"preto", "carvao":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if chave == "preto" else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		"teia":
			m.albedo_texture = _textura_teia()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.35
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.uv1_scale = Vector3.ONE
		"cera":
			m.subsurf_scatter_enabled = false
			m.rim_enabled = false
	_mats[chave] = m
	return m


## Folha da porta (BoxMesh: UV em grade 3x2, uma face inteira por textura de porta).
func _mat_porta() -> Material:
	if _mats.has("_porta_box"):
		return _mats["_porta_box"]
	var m := (_mat("porta") as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.uv1_scale = Vector3(3, 2, 1)
	_mats["_porta_box"] = m
	return m


## Teia desenhada por código: fios saindo do canto (uv 0,0 / 1,0 no topo) e arcos.
func _textura_teia() -> Texture2D:
	if _tex_teia:
		return _tex_teia
	var tam := 256
	var img := Image.create(tam, tam, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var centro := Vector2(tam * 0.5, tam * 0.08)
	var raios := 11
	var angs: Array = []
	for i in raios:
		angs.append(lerpf(0.15, PI - 0.15, float(i) / (raios - 1)) + _rng.randf_range(-0.08, 0.08))
	var plot := func(p: Vector2, alfa: float) -> void:
		var x := int(p.x)
		var y := int(p.y)
		if x >= 0 and y >= 0 and x < tam and y < tam:
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(1, 1, 1, maxf(c.a, alfa)))
	for a in angs:
		var d := Vector2(cos(a), sin(a))
		for s in range(0, tam):
			plot.call(centro + d * s, 0.75)
	for k in range(1, 14):
		var r := k * 15.0 + _rng.randf_range(-3, 3)
		for i in raios - 1:
			var p0: Vector2 = centro + Vector2(cos(angs[i]), sin(angs[i])) * r
			var p1: Vector2 = centro + Vector2(cos(angs[i + 1]), sin(angs[i + 1])) * r
			var meio := (p0 + p1) * 0.5 + (centro - (p0 + p1) * 0.5).normalized() * r * 0.06
			for s in 24:
				var t := s / 23.0
				var pt := p0.lerp(meio, t).lerp(meio.lerp(p1, t), t)
				plot.call(pt, 0.6 if _rng.randf() > 0.08 else 0.0)
	img.generate_mipmaps()
	_tex_teia = ImageTexture.create_from_image(img)
	return _tex_teia

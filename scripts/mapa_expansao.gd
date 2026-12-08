extends Node3D

# ==============================================================================
# EXPANSÃO DO CEMITÉRIO + CAPELA NOVA
# ==============================================================================
# Este script roda dentro do Cemiterio (todos os jogadores montam o mesmo mapa,
# porque tudo aqui é determinístico: a semente é fixa).
#
#  - Mapa bem maior (mais túmulos, árvores secas, ruínas da igreja queimada)
#  - Capela grande: nave comprida, bancos, altar, vitrais, cadeira do padre
#  - Entrada do subsolo escondida atrás de um banco (empurra com E)
#  - Marca a navegação do fantasma pra ser refeita (rebake) com o mapa novo

const LampScene := preload("res://scenes/lamp_post.tscn")
const Interagivel := preload("res://scripts/interagivel.gd")
const Texturas := preload("res://scripts/texturas.gd")
const Casas := preload("res://scripts/casas.gd")
const Sub2 := preload("res://scripts/subsolo2.gd")
# Multiplica a cor das texturas de arquivo para ficarem no tom das antigas (noite, escuro)
const FATOR_TEXTURA := {
	"pedra": Color(0.42, 0.43, 0.48),
	"reboco": Color(0.6, 0.58, 0.56),
	"madeira": Color(0.32, 0.27, 0.24),
	"terra": Color(0.2, 0.24, 0.19),
	"piso_capela": Color(0.5, 0.48, 0.46),
	"reboco_interno": Color(0.6, 0.58, 0.55),
	"lambri": Color(0.42, 0.36, 0.3),
}

# Limites do cemitério novo
@export var oeste_x: float = -76.0
@export var leste_x: float = 76.0
@export var norte_z: float = -150.0
@export var sul_z: float = 35.0

# Capela: x de -7 a 7, z de -46 (altar, norte) a -20 (porta, sul)
const CAP_X := 7.0
# Escadaria do subsolo (vala ao leste da capela): topo ao sul (z -12), desce para o norte
const ESC_X0 := 7.5
const ESC_X1 := 10.0
const ESC_Z_TOPO := -12.0
const ESC_Z_FIM_RAMPA := -21.5
const ESC_Z_FUNDO := -26.0
const ESC_PROF := 3.5
const CAP_NORTE := -46.0
const CAP_SUL := -20.0
const ALTURA := 6.0
const ESPESSURA := 0.5

var _region: NavigationRegion3D
var _enfeite_capela: Node3D = null   # onde vai o revestimento interno das paredes da capela
var _buildings: Node3D
var _mats: Dictionary = {}
var _texs: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _ocupados: Array[Vector3] = []  # posições já usadas por túmulos/árvores (x, 0, z)

func _ready() -> void:
	_rng.seed = 424242
	_region = get_parent().get_node_or_null("NavigationRegion3D") as NavigationRegion3D
	if _region == null:
		push_warning("[MAPA] NavigationRegion3D não encontrado; expansão cancelada.")
		return
	_buildings = _region.get_node_or_null("Buildings") as Node3D
	if _buildings == null:
		return

	var t0: int = Time.get_ticks_msec()
	_mover_casas()
	_reservar_areas_antigas()
	_reconstruir_perimetro()
	_estender_chao()
	_escadaria()
	_ocupados.append(Vector3(36, 0, -26))
	_reconstruir_capela()
	_ruinas_igreja_queimada()
	_espalhar_tumulos()
	_trocar_tumulos_antigos()
	_arvores_secas()
	_postes_novos()
	_pontos_de_item_novos()
	_pontos_de_patrulha_novos()

	var jaulas := Node3D.new()
	jaulas.set_script(preload("res://scripts/jaulas_mundo.gd"))
	add_child(jaulas)

	# A cripta agora é trancada: ninguém pode ser jogado lá dentro
	var spot_cripta := get_parent().get_node_or_null("CapturedSpots/Spot_Crypt")
	if spot_cripta:
		spot_cripta.remove_from_group("captured_spots")

	var esconderijos := Node3D.new()
	esconderijos.set_script(preload("res://scripts/esconderijos_mundo.gd"))
	add_child(esconderijos)

	var puzzles := Node3D.new()
	puzzles.set_script(preload("res://scripts/puzzles_mundo.gd"))
	add_child(puzzles)

	# Exterior: casas com textura e telhado, portão de grade, muro com pilares,
	# monumentos, entulho e manchas de chão
	var ext := Node3D.new()
	ext.name = "ExteriorDetalhes"
	ext.set_script(preload("res://scripts/exterior_detalhes.gd"))
	ext.set("mapa", self)
	add_child(ext)

	var cadeira := get_parent().get_node_or_null("PadreAssento") as Node3D
	if cadeira:
		cadeira.position = Vector3(0, 0, -45.0)  # atrás do altar, de frente pra nave

	_region.set_meta("rebake", true)
	print("[MAPA] Expansão montada em %d ms." % (Time.get_ticks_msec() - t0))

# ==============================================================================
# TEXTURAS E MATERIAIS (geradas por código, sem arquivos)
# ==============================================================================

func _tex(tipo: String) -> ImageTexture:
	if _texs.has(tipo):
		return _texs[tipo]
	var n := FastNoiseLite.new()
	n.seed = hash(tipo)
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_octaves = 4
	n.frequency = 0.06
	var lo := Color(0.1, 0.1, 0.1)
	var hi := Color(0.3, 0.3, 0.3)
	match tipo:
		"pedra":
			lo = Color(0.14, 0.15, 0.18); hi = Color(0.30, 0.31, 0.35); n.frequency = 0.08
		"reboco":
			lo = Color(0.26, 0.24, 0.21); hi = Color(0.46, 0.43, 0.38)
		"madeira":
			lo = Color(0.05, 0.03, 0.018); hi = Color(0.20, 0.12, 0.07)
		"terra":
			lo = Color(0.04, 0.06, 0.04); hi = Color(0.11, 0.14, 0.09); n.frequency = 0.1
		"carvao":
			lo = Color(0.015, 0.015, 0.015); hi = Color(0.09, 0.08, 0.07)
		"telha":
			lo = Color(0.07, 0.04, 0.035); hi = Color(0.18, 0.1, 0.08)
	var tam: int = 96
	var img := Image.create(tam, tam, false, Image.FORMAT_RGB8)
	for y in range(tam):
		for x in range(tam):
			var v: float = n.get_noise_2d(x, y) * 0.5 + 0.5
			if tipo == "madeira":
				v = 0.5 + 0.5 * sin(y * 0.55 + n.get_noise_2d(x * 0.15, y * 0.15) * 6.0)
				v = clampf(v * 0.8 + 0.1, 0.0, 1.0)
			elif tipo == "telha":
				v = 0.5 + 0.5 * sin(y * 0.4) * (0.6 + 0.4 * n.get_noise_2d(x, y))
			img.set_pixel(x, y, lo.lerp(hi, clampf(v, 0.0, 1.0)))
	var t := ImageTexture.create_from_image(img)
	_texs[tipo] = t
	return t

func _mat(tipo: String, ladrilho: float = 3.0, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var chave: String = "%s_%s_%s" % [tipo, ladrilho, tint.to_html()]
	if _mats.has(chave):
		return _mats[chave]
	var m := StandardMaterial3D.new()
	m.roughness = 0.95
	# Textura de arquivo (CC0) quando existe; o fator deixa o brilho parecido com o antigo
	if Texturas.aplicar(m, tipo, ladrilho):
		var f: Color = FATOR_TEXTURA.get(tipo, Color.WHITE)
		m.albedo_color = Color(tint.r * f.r, tint.g * f.g, tint.b * f.b)
		_mats[chave] = m
		return m
	m.albedo_texture = _tex(tipo)
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / ladrilho
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mats[chave] = m
	return m

func _mat_cor(cor: Color, emissivo: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = 1.0
	if emissivo > 0.0:
		m.emission_enabled = true
		m.emission = cor
		m.emission_energy_multiplier = emissivo
	return m

# Caixa com colisão (opcional). Retorna o nó criado.
func _caixa(pai: Node, centro: Vector3, tam: Vector3, mat: Material, colisao: bool = true, camada: int = 1) -> Node3D:
	var malha := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	malha.mesh = bm
	malha.material_override = mat
	if not colisao:
		malha.position = centro
		pai.add_child(malha)
		return malha
	var corpo := StaticBody3D.new()
	corpo.position = centro
	corpo.collision_layer = camada
	corpo.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = tam
	cs.shape = shape
	corpo.add_child(cs)
	corpo.add_child(malha)
	pai.add_child(corpo)
	return corpo

# ==============================================================================
# ÁREAS JÁ OCUPADAS (pra não nascer túmulo dentro de prédio)
# ==============================================================================

# Leva as 3 casas (e tudo que está dentro delas) para longe da entrada. Ver scripts/casas.gd.
func _mover_casas() -> void:
	for par in [["cripta", "Crypt"], ["coveiro", "Gravedigger"], ["galpao", "Shed"]]:
		var no := _buildings.get_node_or_null(par[1]) as Node3D
		if no:
			no.position += Casas.d(par[0])
	var cena := get_parent()
	for raiz_nome in ["ItemSpawnPoints", "PatrolPoints", "StreetLights", "CapturedSpots", "GhostRooms"]:
		var raiz := cena.get_node_or_null(raiz_nome)
		if raiz == null:
			continue
		for c in raiz.get_children():
			if not (c is Node3D):
				continue
			for nome in Casas.DESLOC:
				if (Casas.RETS[nome] as Rect2).has_point(Vector2(c.position.x, c.position.z)):
					c.position += Casas.d(nome)
					break

func _reservar_areas_antigas() -> void:
	# Cada item: centro x, z e raio de folga
	for a in [Vector3(0, 0, -33), Vector3(15, 0, -24), Vector3(-18, 0, -24) + Casas.d("cripta")]:
		_ocupados.append(a)
	# Os 4 selos (puzzles nas pontas): reserva o terreno de cada um
	for c in preload("res://scripts/historia.gd").SEQ_POS:
		for dx in [-8.0, 0.0, 8.0]:
			for dz in [-8.0, 0.0, 8.0]:
				_ocupados.append(Vector3(c.x + dx, 0, c.z + dz))

func _livre(x: float, z: float, folga: float) -> bool:
	# Dentro da capela (com folga)
	if absf(x) < CAP_X + folga + 1.0 and z > CAP_NORTE - folga and z < CAP_SUL + folga:
		return false
	# Subsolo e cripta
	if x > 8.0 - folga and x < 21.0 + folga and z > -29.0 - folga and z < -19.0 + folga:
		return false
	if x > -24.0 - folga and x < -12.0 + folga and z > -28.0 - folga and z < -20.0 + folga:
		return false
	# Vala da escadaria do subsolo
	if x > ESC_X0 - 1.0 - folga and x < ESC_X1 + 1.5 + folga and z > ESC_Z_FUNDO - folga and z < ESC_Z_TOPO + 4.0 + folga:
		return false
	# Cela (onde o padre prende quem ele pega)
	if x > 29.0 - folga and x < 41.0 + folga and z > -31.0 - folga and z < -21.0 + folga:
		return false
	# As 3 casas nos lugares novos
	for nome in Casas.DESLOC:
		if Casas.ret_novo(nome, folga).has_point(Vector2(x, z)):
			return false
	# Os 4 selos
	for c in preload("res://scripts/historia.gd").SEQ_POS:
		if absf(x - c.x) < 9.5 + folga and absf(z - c.z) < 9.5 + folga:
			return false
	# Ruínas da igreja queimada
	if x > -10.0 - folga and x < 10.0 + folga and z > -86.0 - folga and z < -66.0 + folga:
		return false
	return true

# ==============================================================================
# PERÍMETRO E CHÃO
# ==============================================================================

func _reconstruir_perimetro() -> void:
	var muros := _region.get_node_or_null("PerimeterWalls")
	if muros == null:
		return
	for nome in ["WallEast", "WallWest", "WallNorth"]:
		var antigo := muros.get_node_or_null(nome)
		if antigo:
			muros.remove_child(antigo)
			antigo.queue_free()

	var mat := _mat("pedra", 2.5, Color(0.8, 0.8, 0.85))
	var altura: float = 2.2
	var comp_z: float = sul_z - norte_z
	var cz: float = (sul_z + norte_z) / 2.0
	_caixa(muros, Vector3(oeste_x, altura / 2.0, cz), Vector3(0.6, altura, comp_z), mat)
	_caixa(muros, Vector3(leste_x, altura / 2.0, cz), Vector3(0.6, altura, comp_z), mat)
	_caixa(muros, Vector3(0, altura / 2.0, norte_z), Vector3(leste_x - oeste_x, altura, 0.6), mat)
	# Continuação do muro sul (dos 30 m antigos até os novos limites)
	var extra: float = leste_x - 30.0
	_caixa(muros, Vector3(30.0 + extra / 2.0, altura / 2.0, sul_z), Vector3(extra, altura, 0.6), mat)
	_caixa(muros, Vector3(-30.0 - extra / 2.0, altura / 2.0, sul_z), Vector3(extra, altura, 0.6), mat)

func _estender_chao() -> void:
	var comp_x: float = leste_x - oeste_x + 2.0
	var comp_z: float = sul_z - norte_z + 2.0
	var cz: float = (sul_z + norte_z) / 2.0
	# Um pouco abaixo do chão antigo pra não brigar com ele (z-fighting)
	# Com buraco para a escada do subsolo (x 7..10, z -25.2..-22.8)
	var mt := _mat("terra", 4.0)
	var x0: float = -comp_x / 2.0
	var x1: float = comp_x / 2.0
	var z0: float = cz - comp_z / 2.0
	var z1: float = cz + comp_z / 2.0
	var fatias: Array = _fatias_com_buraco(x0, x1, z0, z1)
	for f in fatias:
		_caixa(_region, Vector3((f[0] + f[1]) / 2.0, -0.53, (f[2] + f[3]) / 2.0), Vector3(f[1] - f[0], 1.0, f[3] - f[2]), mt)

func _fatias_com_buraco(x0: float, x1: float, z0: float, z1: float) -> Array:
	# Retângulo do chão com o buraco da escadaria
	return [
		[x0, ESC_X0, z0, z1],
		[ESC_X1, x1, z0, z1],
		[ESC_X0, ESC_X1, z0, ESC_Z_FUNDO],
		[ESC_X0, ESC_X1, ESC_Z_TOPO, z1],
	]

# ==============================================================================
# ESCADARIA DO SUBSOLO (o padre e os jogadores descem a pé)
# ==============================================================================

func _escadaria() -> void:
	# 1) Chão antigo da cena: troca a caixa única por pedaços com o buraco
	var antigo := _region.get_node_or_null("Ground") as StaticBody3D
	if antigo:
		var malha_antiga := antigo.get_node_or_null("MeshInstance3D") as MeshInstance3D
		var forma_antiga := antigo.get_node_or_null("CollisionShape3D")
		var mat: Material = null
		if malha_antiga and malha_antiga.mesh:
			mat = malha_antiga.mesh.material
		if malha_antiga:
			antigo.remove_child(malha_antiga)
			malha_antiga.queue_free()
		if forma_antiga:
			antigo.remove_child(forma_antiga)
			forma_antiga.queue_free()
		for f in _fatias_com_buraco(-32.0, 32.0, -37.0, 37.0):
			var tam := Vector3(f[1] - f[0], 1.0, f[3] - f[2])
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = tam
			cs.shape = bs
			cs.position = Vector3((f[0] + f[1]) / 2.0, 0, (f[2] + f[3]) / 2.0)
			antigo.add_child(cs)
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = tam
			bm.material = mat
			mi.mesh = bm
			mi.position = cs.position
			antigo.add_child(mi)
	# 2) Remove a escada e a porta antigas do subsolo (ficavam enterradas)
	var sub := _buildings.get_node_or_null("Basement")
	if sub:
		for nome in ["Stairs", "LockedBasementDoor"]:
			var n := sub.get_node_or_null(nome)
			if n:
				sub.remove_child(n)
				n.queue_free()
	# 3) O poste do subsolo estava onde agora é a vala
	var poste := get_parent().get_node_or_null("StreetLights/LampPost_Basement") as Node3D
	if poste:
		poste.position = Vector3(11.4, poste.position.y, -17.0)

	var pedra := _mat("reboco", 3.0, Color(0.55, 0.55, 0.6))
	var larg: float = ESC_X1 - ESC_X0
	var cx: float = (ESC_X0 + ESC_X1) / 2.0
	var prof: float = ESC_PROF
	# Paredes da vala (de y -3.5 a 0). Rodada 11: a face de dentro fica 2 cm PARA DENTRO do buraco.
	# Antes ela caía no mesmo plano da borda da laje do chão (1 m de terra com folhas, y -1..0):
	# as duas brigavam (z-fighting) e aparecia uma faixa verde "musgosa" esticada na parede.
	var dentro: float = 0.02
	_caixa(_buildings, Vector3(ESC_X0 - 0.15 + dentro, -prof / 2.0 + 0.05, (ESC_Z_TOPO + ESC_Z_FUNDO) / 2.0), Vector3(0.3, prof + 0.1, ESC_Z_TOPO - ESC_Z_FUNDO), pedra)
	_caixa(_buildings, Vector3(ESC_X1 + 0.15 - dentro, -prof / 2.0 + 0.05, ESC_Z_TOPO - 4.0), Vector3(0.3, prof + 0.1, 8.0), pedra)
	_caixa(_buildings, Vector3(cx, -prof / 2.0 + 0.05, ESC_Z_FUNDO - 0.15 + dentro), Vector3(larg + 0.6, prof + 0.1, 0.3), pedra)
	# Faixa de pedra em cima da porta do salão (x 10, z -26..-20, y -1.05..0.05; porta fica com 2,45 m): tapa a ponta do teto
	# antigo do subsolo (CSG "Roof", material cinza sem textura = o "bloco cinza na porta") e a borda
	# da laje de terra. Só visual.
	_caixa(_buildings, Vector3(ESC_X1 - 0.135, -0.5, ESC_Z_FUNDO + 3.0), Vector3(0.27, 1.1, 6.0), pedra, false)
	# Mureta em volta da vala (oeste, leste e norte): acabamento e impede pular
	# lá dentro pelo lado sem abrir a grade (a grade fica no lado sul, z -12.4)
	var mureta := _mat("pedra", 2.0, Color(0.75, 0.75, 0.8))
	var topo := _mat("pedra", 2.0, Color(0.5, 0.5, 0.55))
	var alt_mur: float = 1.0
	var z_sul: float = -12.4
	var z_norte: float = ESC_Z_FUNDO - 0.3
	var comp_lado: float = z_sul - z_norte
	var cz_lado: float = (z_sul + z_norte) / 2.0
	for xm in [ESC_X0 - 0.15, ESC_X1 + 0.15]:
		_caixa(_buildings, Vector3(xm, alt_mur / 2.0, cz_lado), Vector3(0.3, alt_mur, comp_lado), mureta)
		_caixa(_buildings, Vector3(xm, alt_mur + 0.04, cz_lado), Vector3(0.42, 0.08, comp_lado + 0.12), topo, false)
	_caixa(_buildings, Vector3(cx, alt_mur / 2.0, ESC_Z_FUNDO - 0.15), Vector3(larg + 0.6, alt_mur, 0.3), mureta)
	_caixa(_buildings, Vector3(cx, alt_mur + 0.04, ESC_Z_FUNDO - 0.15), Vector3(larg + 0.72, 0.08, 0.42), topo, false)
	# Pilares nos cantos da grade (onde a mureta encontra o portão)
	for xp in [ESC_X0 - 0.2, ESC_X1 + 0.2]:
		_caixa(_buildings, Vector3(xp, 1.85, z_sul), Vector3(0.4, 3.7, 0.4), mureta)
		_caixa(_buildings, Vector3(xp, 3.74, z_sul), Vector3(0.5, 0.08, 0.5), topo, false)
	# Patamar lá embaixo
	_caixa(_buildings, Vector3(cx + 0.05, -prof - 0.25, (ESC_Z_FIM_RAMPA + ESC_Z_FUNDO) / 2.0), Vector3(larg + 0.1, 0.5, ESC_Z_FIM_RAMPA - ESC_Z_FUNDO), pedra)
	# Rampa invisível (colisão suave) e degraus só visuais
	var run: float = ESC_Z_TOPO - ESC_Z_FIM_RAMPA
	var ang: float = atan2(prof, run)
	var comp: float = sqrt(run * run + prof * prof)
	var rampa := StaticBody3D.new()
	rampa.name = "RampaEscada"
	rampa.collision_layer = 1
	rampa.collision_mask = 0
	var cs2 := CollisionShape3D.new()
	var b2 := BoxShape3D.new()
	b2.size = Vector3(larg, 0.3, comp)
	cs2.shape = b2
	rampa.add_child(cs2)
	rampa.position = Vector3(cx, -prof / 2.0, (ESC_Z_TOPO + ESC_Z_FIM_RAMPA) / 2.0) + Vector3(0, cos(ang), -sin(ang)) * -0.15
	rampa.rotation.x = -ang
	_buildings.add_child(rampa)
	_subsolo_ampliado()
	var degraus := Node3D.new()
	degraus.name = "DegrausEscada"
	add_child(degraus)
	var prof_deg: float = 0.5
	var n: int = int(run / prof_deg)
	var madeira := _mat("madeira", 2.0)
	for i in range(n):
		var z: float = ESC_Z_TOPO - prof_deg * (i + 0.5)
		var y: float = -prof * (ESC_Z_TOPO - z) / run
		var d := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(larg - 0.05, 0.4, prof_deg - 0.02)
		d.mesh = bm2
		d.material_override = pedra
		d.position = Vector3(cx, y - 0.2, z)
		degraus.add_child(d)

# ==============================================================================
# CAPELA
# ==============================================================================

func _reconstruir_capela() -> void:
	var antiga := _buildings.get_node_or_null("Chapel")
	if antiga:
		_buildings.remove_child(antiga)
		antiga.queue_free()

	var cap := Node3D.new()
	cap.name = "Capela"
	_buildings.add_child(cap)
	# Telhado, vitrais e enfeites ficam FORA da região de navegação
	# (senão o telhado vira "chão" andável pro fantasma)
	var enfeite := Node3D.new()
	enfeite.name = "CapelaEnfeites"
	add_child(enfeite)

	var parede := _mat("reboco", 3.0, Color(0.85, 0.85, 0.92))
	var madeira := _mat("madeira", 2.0)
	var comp: float = CAP_SUL - CAP_NORTE
	var cz: float = (CAP_NORTE + CAP_SUL) / 2.0
	_enfeite_capela = enfeite

	# Piso de pedra gasta (lajes de mosteiro)
	_caixa(cap, Vector3(0, -0.04, cz), Vector3(CAP_X * 2.0, 0.12, comp), _mat("piso_capela", 2.5, Color(0.95, 0.92, 0.9)))

	# Paredes laterais com vitrais; a leste tem a passagem do subsolo (z -25 a -23)
	var janelas: Array = [-28.5, -33.0, -37.5, -42.0]
	_parede_lateral(cap, enfeite, -CAP_X, janelas, [], parede)
	_parede_lateral(cap, enfeite, CAP_X, janelas, [], parede)

	# Parede do fundo (altar) e da frente (porta de 4 m)
	_caixa(cap, Vector3(0, ALTURA / 2.0, CAP_NORTE), Vector3(CAP_X * 2.0 + ESPESSURA, ALTURA, ESPESSURA), parede)
	var larg_lado: float = CAP_X - 2.0 + ESPESSURA / 2.0
	_caixa(cap, Vector3(-(2.0 + larg_lado / 2.0), ALTURA / 2.0, CAP_SUL), Vector3(larg_lado, ALTURA, ESPESSURA), parede)
	_caixa(cap, Vector3((2.0 + larg_lado / 2.0), ALTURA / 2.0, CAP_SUL), Vector3(larg_lado, ALTURA, ESPESSURA), parede)
	_caixa(cap, Vector3(0, (3.6 + ALTURA) / 2.0, CAP_SUL), Vector3(4.0, ALTURA - 3.6, ESPESSURA), parede)
	# Revestimento interno (fundo e frente; as laterais ganham em _trecho_parede)
	var zf: float = CAP_NORTE + ESPESSURA / 2.0 + 0.011
	_revestir(Vector3(0, 0, zf), CAP_X * 2.0 - ESPESSURA, 0.0, ALTURA, false)
	var zs: float = CAP_SUL - ESPESSURA / 2.0 - 0.011
	for lado in [-1.0, 1.0]:
		_revestir(Vector3(lado * (2.0 + (CAP_X - ESPESSURA / 2.0 - 2.0) / 2.0), 0, zs), CAP_X - ESPESSURA / 2.0 - 2.0, 0.0, ALTURA, false)
	_revestir(Vector3(0, 0, zs), 4.0, 3.6, ALTURA, false)

	# Telhado de duas águas (sem colisão, fora da navegação)
	var tel := _mat("telha", 2.0)
	var meia: float = CAP_X + 0.7
	var subida: float = 2.6
	var ang: float = atan2(subida, meia)
	var larg_tel: float = sqrt(meia * meia + subida * subida)
	for lado in [-1, 1]:
		var placa := _caixa(enfeite, Vector3(lado * meia / 2.0, ALTURA + subida / 2.0 + 0.1, cz),
			Vector3(larg_tel, 0.3, comp + 1.4), tel, false)
		placa.rotation.z = -lado * ang
	# Empenas (triângulos nas paredes da frente e do fundo)
	for z in [CAP_NORTE, CAP_SUL]:
		var prisma := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(CAP_X * 2.0 + 1.0, subida, ESPESSURA)
		prisma.mesh = pm
		prisma.material_override = parede
		prisma.position = Vector3(0, ALTURA + subida / 2.0, z)
		enfeite.add_child(prisma)
	# Vigas aparentes
	for i in range(7):
		var zz: float = CAP_NORTE + 2.0 + i * (comp - 4.0) / 6.0
		_caixa(enfeite, Vector3(0, ALTURA + 0.2, zz), Vector3(CAP_X * 2.0, 0.28, 0.3), madeira, false)

	# Rosácea (vitral redondo) atrás do altar
	var rosa := MeshInstance3D.new()
	var tex_rosa: Texture2D = _tex_capela("rosacea")
	if tex_rosa:
		var qm := QuadMesh.new()
		qm.size = Vector2(3.0, 3.0)
		rosa.mesh = qm
		rosa.material_override = _mat_vidro(tex_rosa, 1.4)
	else:
		var cil := CylinderMesh.new()
		cil.top_radius = 1.5
		cil.bottom_radius = 1.5
		cil.height = 0.1
		cil.radial_segments = 16
		rosa.mesh = cil
		rosa.material_override = _mat_cor(Color(0.75, 0.15, 0.1), 1.2)
		rosa.rotation.x = PI / 2.0
	rosa.position = Vector3(0, 4.3, CAP_NORTE + 0.33)
	enfeite.add_child(rosa)

	# Luz quente fraca atrás do altar pra enxergar o padre sentado
	var luz_padre := OmniLight3D.new()
	luz_padre.light_color = Color(1.0, 0.55, 0.3)
	luz_padre.light_energy = 0.8
	luz_padre.omni_range = 4.0
	luz_padre.position = Vector3(0, 2.4, -44.2)
	enfeite.add_child(luz_padre)

	# Altar de pedra com cruz e velas
	var pedra := _mat("pedra", 2.0)
	_caixa(cap, Vector3(0, 0.55, -43.3), Vector3(2.8, 1.1, 1.1), pedra)
	_caixa(cap, Vector3(0, 0.1, -42.4), Vector3(3.4, 0.2, 1.2), pedra)
	# Cruz grande atrás do altar (modelo do kit; sem ele, duas caixas)
	var cruz := _modelo(enfeite, "cross", Vector3(0, 2.0, -45.45), 2.4)
	if cruz == null:
		_caixa(enfeite, Vector3(0, 2.6, -45.5), Vector3(0.18, 2.2, 0.18), madeira, false)
		_caixa(enfeite, Vector3(0, 3.1, -45.5), Vector3(1.0, 0.18, 0.18), madeira, false)
	for vx in [-1.0, 1.0]:
		_vela(enfeite, Vector3(vx, 1.1, -43.3))

	# Bancos: duas colunas, sete fileiras. O lado leste deixa um corredor junto à parede.
	# (giro PI: o encosto fica pro lado da porta e quem senta olha pro altar)
	for i in range(6):
		var zz: float = -27.0 - i * 2.4
		_banco(cap, Vector3(-4.2, 0, zz), 4.4, PI, madeira)
		_banco(cap, Vector3(3.9, 0, zz), 3.8, PI, madeira)
	# Vão estreito entre os bancos do oeste e a parede (0,6 m): o jogador cabia, mas o padre não.
	# Fecha com um bloco invisível alto, para ninguém ficar onde ele não alcança.
	var bloco := StaticBody3D.new()
	bloco.collision_layer = 1
	bloco.collision_mask = 0
	var bcs := CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	bsh.size = Vector3(0.9, 2.6, 20.0)
	bcs.shape = bsh
	bloco.add_child(bcs)
	bloco.position = Vector3(-6.6, 1.3, -30.2)
	cap.add_child(bloco)
	# Bancos junto à parede oeste (fazem o banco secreto não destoar)
	_banco(cap, Vector3(-6.3, 0, -23.8), 2.6, PI / 2.0, madeira)
	_banco(cap, Vector3(-6.3, 0, -21.6), 1.2, PI / 2.0, madeira)

	# Luz fria entrando pelos vitrais (poucas luzes: o modo compatível limita 8 por objeto)
	for z in [-31.0, -40.0]:
		var l := OmniLight3D.new()
		l.light_color = Color(0.5, 0.55, 1.0)
		l.light_energy = 1.5
		l.omni_range = 14.0
		l.position = Vector3(0, 4.2, z)
		enfeite.add_child(l)
	# Candelabros, púlpito, confessionário, colunas, quadros, teias, manchas...
	var det := Node3D.new()
	det.name = "CapelaDetalhes"
	det.set_script(preload("res://scripts/capela_detalhes.gd"))
	det.set("mapa", self)
	det.set("cap", cap)
	add_child(det)

func _mat_vitral(cor: Color) -> StandardMaterial3D:
	var key := "vitral_%s" % cor.to_html()
	if _mats.has(key):
		return _mats[key]
	var w := 24
	var h := 48
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = hash(key)
	var chumbo := Color(0.03, 0.03, 0.04)
	for cy in range(0, h, 6):
		for cx in range(0, w, 6):
			var k: float = r.randf_range(0.5, 1.25)
			var c := Color(clampf(cor.r * k, 0, 1), clampf(cor.g * k, 0, 1), clampf(cor.b * k, 0, 1))
			for y in range(6):
				for x in range(6):
					var borda: bool = x == 0 or y == 0
					img.set_pixel(cx + x, cy + y, chumbo if borda else c)
	# cruz de chumbo no meio
	for y in range(h):
		img.set_pixel(w / 2, y, chumbo)
	for x in range(w):
		img.set_pixel(x, h / 2, chumbo)
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.emission_enabled = true
	m.emission_texture = tex
	m.emission_energy_multiplier = 1.6
	_mats[key] = m
	return m

func _parede_lateral(cap: Node3D, enfeite: Node3D, x: float, janelas: Array, buracos: Array, mat: Material) -> void:
	# Lista de aberturas: [z0, z1, y0, y1]
	var aberturas: Array = []
	for jz in janelas:
		aberturas.append([jz - 0.9, jz + 0.9, 1.7, 4.4])
	for b in buracos:
		aberturas.append([b.x, b.y, 0.0, 2.8])
	aberturas.sort_custom(func(a, b): return a[0] < b[0])

	var z_atual: float = CAP_NORTE
	for ab in aberturas:
		if ab[0] > z_atual:
			_trecho_parede(cap, x, z_atual, ab[0], 0.0, ALTURA, mat)
		if ab[2] > 0.0:
			_trecho_parede(cap, x, ab[0], ab[1], 0.0, ab[2], mat)
		_trecho_parede(cap, x, ab[0], ab[1], ab[3], ALTURA, mat)
		# Vitral colorido (só visual, sem colisão)
		if ab[2] > 0.0:
			var cores: Array = [Color(0.7, 0.12, 0.1), Color(0.15, 0.25, 0.75), Color(0.75, 0.55, 0.12), Color(0.2, 0.55, 0.3)]
			var idx: int = int((absf(ab[0]) - 27.0) / 4.5) % 4
			var desenhos: Array = ["vitral_santo", "vitral_cruz", "vitral_calice", "vitral_pomba"]
			var tex_v: Texture2D = _tex_capela(desenhos[(idx + (1 if x > 0 else 0)) % 4])
			if tex_v:
				# Vitral com desenho (pixel art): um quad visto dos dois lados
				var vq := MeshInstance3D.new()
				var qmv := QuadMesh.new()
				qmv.size = Vector2(ab[1] - ab[0], ab[3] - ab[2])
				vq.mesh = qmv
				vq.material_override = _mat_vidro(tex_v, 1.6)
				vq.position = Vector3(x, (ab[2] + ab[3]) / 2.0, (ab[0] + ab[1]) / 2.0)
				vq.rotation.y = PI / 2.0
				vq.name = "Vitral"
				enfeite.add_child(vq)
			else:
				var vidro := _caixa(enfeite, Vector3(x, (ab[2] + ab[3]) / 2.0, (ab[0] + ab[1]) / 2.0),
					Vector3(0.08, ab[3] - ab[2], ab[1] - ab[0]), _mat_vitral(cores[idx]), false)
				vidro.name = "Vitral"
		z_atual = ab[1]
	if z_atual < CAP_SUL:
		_trecho_parede(cap, x, z_atual, CAP_SUL, 0.0, ALTURA, mat)

func _trecho_parede(cap: Node3D, x: float, z0: float, z1: float, y0: float, y1: float, mat: Material) -> void:
	if z1 - z0 < 0.05 or y1 - y0 < 0.05:
		return
	_caixa(cap, Vector3(x, (y0 + y1) / 2.0, (z0 + z1) / 2.0), Vector3(ESPESSURA, y1 - y0, z1 - z0), mat)
	var xi: float = x - signf(x) * (ESPESSURA / 2.0 + 0.011)
	_revestir(Vector3(xi, 0, (z0 + z1) / 2.0), z1 - z0, y0, y1, true)

# Revestimento interno da capela (só visual, fora da navegação): lambri de madeira até
# 1,2 m e reboco descascado acima. "lateral" = parede ao longo de z (fina em x).
const LAMBRI_ALT := 1.2
func _revestir(centro: Vector3, largura: float, y0: float, y1: float, lateral: bool) -> void:
	if _enfeite_capela == null or largura < 0.05:
		return
	var faixas: Array = []
	if y0 < LAMBRI_ALT:
		faixas.append([y0, minf(y1, LAMBRI_ALT), _mat("lambri", 1.5)])
	if y1 > LAMBRI_ALT:
		faixas.append([maxf(y0, LAMBRI_ALT), y1, _mat("reboco_interno", 2.5)])
	for f in faixas:
		var alt: float = f[1] - f[0]
		if alt < 0.05:
			continue
		var tam := Vector3(0.02, alt, largura) if lateral else Vector3(largura, alt, 0.02)
		_caixa(_enfeite_capela, Vector3(centro.x, (f[0] + f[1]) / 2.0, centro.z), tam, f[2], false)
	# Rodapé/friso de madeira escura na emenda
	if y0 < LAMBRI_ALT and y1 > LAMBRI_ALT:
		var friso := Vector3(0.05, 0.08, largura) if lateral else Vector3(largura, 0.08, 0.05)
		_caixa(_enfeite_capela, Vector3(centro.x, LAMBRI_ALT, centro.z), friso, _mat("madeira", 1.0, Color(0.7, 0.6, 0.55)), false)

# Texturas próprias da capela (pixel art em assets/texturas/capela)
func _tex_capela(nome: String) -> Texture2D:
	var c: String = "res://assets/texturas/capela/%s.png" % nome
	return load(c) as Texture2D if ResourceLoader.exists(c) else null

# Vidro colorido: recorta o alfa (arco), brilha um pouco, visto dos dois lados
func _mat_vidro(t: Texture2D, brilho: float) -> StandardMaterial3D:
	var key := "vidro_%s" % t.resource_path
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = t
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.emission_enabled = true
	m.emission_texture = t
	m.emission_energy_multiplier = brilho
	_mats[key] = m
	return m

func _banco(pai: Node3D, pos: Vector3, comprimento: float, giro: float, mat: Material, camada: int = 1) -> void:
	var b := Node3D.new()
	b.position = pos
	b.rotation.y = giro
	pai.add_child(b)
	# Colisão única
	var corpo := StaticBody3D.new()
	corpo.collision_layer = camada
	corpo.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	# Colisor ALTO (2,6 m): ninguém sobe no banco nem fica num lugar onde o padre não alcança
	sh.size = Vector3(comprimento, 2.6, 0.6)
	cs.shape = sh
	cs.position = Vector3(0, 1.3, 0)
	corpo.add_child(cs)
	b.add_child(corpo)
	# Visual: assento, encosto, laterais
	_caixa(corpo, Vector3(0, 0.45, 0.05), Vector3(comprimento, 0.07, 0.5), mat, false)
	_caixa(corpo, Vector3(0, 0.82, -0.25), Vector3(comprimento, 0.6, 0.06), mat, false)
	for sx in [-1.0, 1.0]:
		_caixa(corpo, Vector3(sx * (comprimento / 2.0 - 0.05), 0.45, 0.0), Vector3(0.08, 0.9, 0.6), mat, false)
	# Entalhe (só visual, 1 malha por comprimento): orelhas redondas nas laterais,
	# almofada rebaixada com cruz, corrimão no encosto, frisos e genuflexório atrás
	var ent := MeshInstance3D.new()
	ent.mesh = _malha_entalhe_banco(comprimento, mat)
	ent.layers = camada
	corpo.add_child(ent)

var _entalhes := {}
func _malha_entalhe_banco(comp: float, mat: Material) -> Mesh:
	var chave := "%.2f" % comp
	if _entalhes.has(chave):
		return _entalhes[chave]
	var claro := SurfaceTool.new()
	claro.begin(Mesh.PRIMITIVE_TRIANGLES)
	var escuro := SurfaceTool.new()
	escuro.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cil := CylinderMesh.new()
	cil.top_radius = 0.3
	cil.bottom_radius = 0.3
	cil.height = 0.08
	cil.radial_segments = 10
	cil.rings = 0
	var bx := BoxMesh.new()
	bx.size = Vector3.ONE
	var deitado := Basis(Vector3.FORWARD, PI / 2.0)
	for sx in [-1.0, 1.0]:
		var x: float = sx * (comp / 2.0 - 0.05)
		# orelha: meio disco no alto da lateral (o de baixo fica dentro da lateral)
		claro.append_from(cil, 0, Transform3D(Basis(Vector3.FORWARD, PI / 2.0), Vector3(x, 0.9, -0.0)))
		# almofada rebaixada nos dois lados da lateral + cruz em relevo
		for fx in [-1.0, 1.0]:
			var fora: float = x + fx * 0.045
			escuro.append_from(bx, 0, Transform3D(Basis().scaled(Vector3(0.012, 0.5, 0.36)), Vector3(fora, 0.45, 0.0)))
			claro.append_from(bx, 0, Transform3D(Basis().scaled(Vector3(0.02, 0.3, 0.05)), Vector3(fora + fx * 0.006, 0.47, 0.0)))
			claro.append_from(bx, 0, Transform3D(Basis().scaled(Vector3(0.02, 0.05, 0.2)), Vector3(fora + fx * 0.006, 0.54, 0.0)))
	# corrimão arredondado no alto do encosto
	var rolo := CylinderMesh.new()
	rolo.top_radius = 0.05
	rolo.bottom_radius = 0.05
	rolo.height = comp - 0.12
	rolo.radial_segments = 6
	rolo.rings = 0
	claro.append_from(rolo, 0, Transform3D(deitado, Vector3(0, 1.13, -0.25)))
	# frisos verticais no encosto (dos dois lados) e friso na frente do assento
	var n := int(comp / 0.45)
	for i in range(1, n):
		var fx2: float = -comp / 2.0 + i * comp / n
		for lado in [-1.0, 1.0]:
			escuro.append_from(bx, 0, Transform3D(Basis().scaled(Vector3(0.025, 0.5, 0.01)), Vector3(fx2, 0.82, -0.25 + lado * 0.031)))
	escuro.append_from(bx, 0, Transform3D(Basis().scaled(Vector3(comp - 0.2, 0.02, 0.01)), Vector3(0, 0.43, 0.301)))
	# genuflexório (barra baixa atrás do encosto, para quem senta no banco de trás)
	claro.append_from(bx, 0, Transform3D(Basis().scaled(Vector3(comp - 0.2, 0.08, 0.14)), Vector3(0, 0.16, -0.5)))
	for sx2 in [-1.0, 1.0]:
		claro.append_from(bx, 0, Transform3D(Basis().scaled(Vector3(0.05, 0.16, 0.26)), Vector3(sx2 * (comp / 2.0 - 0.15), 0.08, -0.4)))
	var m := claro.commit()
	escuro.commit(m)
	m.surface_set_material(0, mat)
	var mat_escuro: Material = mat
	if mat is StandardMaterial3D:
		var d := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		d.albedo_color = d.albedo_color.darkened(0.55)
		mat_escuro = d
	m.surface_set_material(1, mat_escuro)
	_entalhes[chave] = m
	return m

func _vela(pai: Node3D, pos: Vector3, altura: float = 0.0) -> void:
	var cera := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.04
	cm.bottom_radius = 0.05
	cm.height = 0.3 + altura * 0.7
	cera.mesh = cm
	cera.material_override = _mat_cor(Color(0.85, 0.8, 0.65))
	cera.position = pos + Vector3(0, cm.height / 2.0, 0)
	pai.add_child(cera)
	var chama := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.04
	sm.height = 0.1
	chama.mesh = sm
	chama.material_override = _mat_cor(Color(1.0, 0.7, 0.2), 3.0)
	chama.position = pos + Vector3(0, cm.height + 0.04, 0)
	pai.add_child(chama)
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.65, 0.3)
	luz.light_energy = 0.7
	luz.omni_range = 4.5
	luz.position = chama.position
	pai.add_child(luz)

# ==============================================================================
# RUÍNAS DA IGREJA QUEIMADA (onde a história começou)
# ==============================================================================

func _ruinas_igreja_queimada() -> void:
	var raiz := Node3D.new()
	raiz.name = "RuinasIgreja"
	_buildings.add_child(raiz)
	var carvao := _mat("carvao", 2.0)
	var pedra := _mat("pedra", 2.0, Color(0.55, 0.52, 0.5))
	# Paredes quebradas em volta de um retângulo de 16 x 18
	var segs: Array = [
		[Vector3(-8, 1.2, -85), Vector3(0.6, 2.4, 6.0)],
		[Vector3(-8, 0.8, -77), Vector3(0.6, 1.6, 7.0)],
		[Vector3(-8, 1.6, -69), Vector3(0.6, 3.2, 5.0)],
		[Vector3(8, 1.0, -84), Vector3(0.6, 2.0, 7.0)],
		[Vector3(8, 2.0, -75), Vector3(0.6, 4.0, 5.0)],
		[Vector3(8, 0.7, -69), Vector3(0.6, 1.4, 4.0)],
		[Vector3(-4, 1.4, -86), Vector3(7.0, 2.8, 0.6)],
		[Vector3(4.5, 0.9, -86), Vector3(5.0, 1.8, 0.6)],
		[Vector3(-5, 0.9, -67), Vector3(6.0, 1.8, 0.6)],
		[Vector3(5, 1.8, -67), Vector3(5.0, 3.6, 0.6)],
	]
	for s in segs:
		_caixa(raiz, s[0], s[1], carvao if _rng.randf() < 0.7 else pedra)
	# Vigas caídas e escombros
	for i in range(14):
		var p := Vector3(_rng.randf_range(-6.5, 6.5), 0.2, _rng.randf_range(-84.0, -68.0))
		var viga := _caixa(raiz, p, Vector3(_rng.randf_range(0.2, 0.3), 0.3, _rng.randf_range(1.5, 3.5)), carvao, false)
		viga.rotation.y = _rng.randf_range(0.0, PI)
		viga.rotation.z = _rng.randf_range(-0.12, 0.12)
	# Um altar queimado no fundo
	_caixa(raiz, Vector3(0, 0.6, -83.5), Vector3(2.4, 1.2, 1.0), carvao)

# ==============================================================================
# TÚMULOS, ÁRVORES SECAS, POSTES, ITENS
# ==============================================================================

func _espalhar_tumulos() -> void:
	var raiz := Node3D.new()
	raiz.name = "TumulosNovos"
	_region.add_child(raiz)
	var pedra := _mat("pedra", 2.0, Color(0.85, 0.85, 0.9))
	var lapide_mesh := BoxMesh.new()
	lapide_mesh.size = Vector3(0.75, 1.15, 0.18)
	var tentativas: int = 0
	var criados: int = 0
	while criados < 260 and tentativas < 5000:
		tentativas += 1
		var x: float = _rng.randf_range(oeste_x + 2.5, leste_x - 2.5)
		var z: float = _rng.randf_range(norte_z + 2.5, sul_z - 6.0)
		# Só na parte nova do mapa (a parte antiga já tem túmulos)
		if absf(x) < 30.0 and z > -35.0:
			continue
		if not _livre(x, z, 3.0):
			continue
		var perto: bool = false
		for o in _ocupados:
			if Vector2(o.x, o.z).distance_to(Vector2(x, z)) < 3.4:
				perto = true
				break
		if perto:
			continue
		_ocupados.append(Vector3(x, 0, z))
		criados += 1
		var yaw: float = _rng.randf_range(-0.35, 0.35) + (PI if _rng.randf() < 0.5 else 0.0)
		var tipo: float = _rng.randf()
		var g := Node3D.new()
		g.position = Vector3(x, 0, z)
		g.rotation.y = yaw
		raiz.add_child(g)
		# Visual: modelos do Graveyard Kit (Kenney, CC0). Qual modelo sai depende só de
		# "criados" (não gasta _rng, então o resto do mapa fica igual em todos os PCs).
		# Sem o arquivo, volta para as caixas antigas.
		if tipo < 0.55:
			# Lápide em pé (levemente torta) + montinho de terra
			var torto: float = _rng.randf_range(-0.12, 0.12)
			var lap := _modelo(g, LAPIDES[criados % LAPIDES.size()], Vector3.ZERO, 1.8)
			if lap:
				lap.rotation.z = torto
				_colisor(g, Vector3(0, 0.5, 0), Vector3(0.8, 1.0, 0.3))
			else:
				var l := _caixa(g, Vector3(0, 0.55, 0), lapide_mesh.size, pedra)
				l.rotation.z = torto
			_caixa(g, Vector3(0, 0.12, 1.1), Vector3(0.9, 0.24, 1.8), _mat("terra", 1.5), false)
		elif tipo < 0.85:
			# Cruz (madeira ou pedra)
			if _modelo(g, CRUZES[criados % CRUZES.size()], Vector3.ZERO, 1.4):
				_colisor(g, Vector3(0, 0.7, 0), Vector3(0.3, 1.4, 0.3))
			else:
				var madeira := _mat("madeira", 1.5)
				_caixa(g, Vector3(0, 0.7, 0), Vector3(0.12, 1.4, 0.12), madeira)
				_caixa(g, Vector3(0, 1.0, 0), Vector3(0.7, 0.12, 0.12), madeira, false)
			_caixa(g, Vector3(0, 0.1, 1.0), Vector3(0.9, 0.2, 1.8), _mat("terra", 1.5), false)
		else:
			# Túmulo de pedra deitado, com lápide na cabeceira
			if _modelo(g, "grave-border" if criados % 2 == 0 else "grave", Vector3(0, 0, 0.5), 1.65):
				_modelo(g, LAPIDES[(criados + 3) % LAPIDES.size()], Vector3(0, 0, -0.75), 1.6)
				_colisor(g, Vector3(0, 0.12, 0.5), Vector3(1.25, 0.24, 2.2))
				_colisor(g, Vector3(0, 0.5, -0.75), Vector3(0.75, 1.0, 0.3))
			else:
				_caixa(g, Vector3(0, 0.35, 0.5), Vector3(1.2, 0.7, 2.2), pedra)
	print("[MAPA] %d túmulos novos." % criados)

func _arvores_secas() -> void:
	var raiz := Node3D.new()
	raiz.name = "ArvoresSecas"
	_region.add_child(raiz)
	var tronco_mat := _mat("carvao", 1.5, Color(1.3, 1.2, 1.1))
	var criadas: int = 0
	var tentativas: int = 0
	while criadas < 100 and tentativas < 3500:
		tentativas += 1
		var x: float = _rng.randf_range(oeste_x + 1.5, leste_x - 1.5)
		var z: float = _rng.randf_range(norte_z + 1.5, sul_z - 6.0)
		if absf(x) < 31.0 and z > -36.0:
			continue
		if not _livre(x, z, 2.0):
			continue
		var perto: bool = false
		for o in _ocupados:
			if Vector2(o.x, o.z).distance_to(Vector2(x, z)) < 2.8:
				perto = true
				break
		if perto:
			continue
		_ocupados.append(Vector3(x, 0, z))
		criadas += 1
		var alt: float = _rng.randf_range(3.2, 5.5)
		var corpo := StaticBody3D.new()
		corpo.position = Vector3(x, 0, z)
		corpo.collision_mask = 0
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.28
		sh.height = alt
		cs.shape = sh
		cs.position = Vector3(0, alt / 2.0, 0)
		corpo.add_child(cs)
		raiz.add_child(corpo)
		var tronco := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.1
		cm.bottom_radius = 0.3
		cm.height = alt
		cm.radial_segments = 6
		tronco.mesh = cm
		tronco.material_override = tronco_mat
		tronco.position = Vector3(0, alt / 2.0, 0)
		corpo.add_child(tronco)
		# Galhos tortos
		for i in range(_rng.randi_range(3, 5)):
			var galho := MeshInstance3D.new()
			var gm := CylinderMesh.new()
			gm.top_radius = 0.02
			gm.bottom_radius = 0.07
			gm.height = _rng.randf_range(1.2, 2.2)
			gm.radial_segments = 4
			galho.mesh = gm
			galho.material_override = tronco_mat
			var h: float = alt * _rng.randf_range(0.5, 0.95)
			galho.position = Vector3(0, h, 0)
			galho.rotation = Vector3(_rng.randf_range(-0.9, 0.9), _rng.randf_range(0, TAU), _rng.randf_range(0.7, 1.2))
			corpo.add_child(galho)

func _postes_novos() -> void:
	var raiz := get_parent().get_node_or_null("StreetLights")
	if raiz == null:
		return
	var posicoes: Array = [
		Vector3(-12.0, 0, -45.0), Vector3(12.0, 0, -45.0),
		Vector3(-12.0, 0, -62.0), Vector3(12.0, 0, -62.0),
		Vector3(-36.0, 0, -50.0), Vector3(33.5, 0, -50.0),
		Vector3(-38.0, 0, -15.0), Vector3(38.0, 0, -15.0),
		Vector3(-38.0, 0, 15.0), Vector3(38.0, 0, 15.0),
		Vector3(0.0, 0, -90.0), Vector3(-30.0, 0, -80.0), Vector3(30.0, 0, -80.0),
		Vector3(-3.0, 0, -65.6),   # entrada das ruínas (vão na parede norte, x -2 a 2,5)
		# parte nova do cemitério (x ±76, z até -150): sem estes ficava breu total
		Vector3(-62.0, 0, 12.0), Vector3(62.0, 0, 12.0),
		Vector3(-60.0, 0, -35.0), Vector3(60.0, 0, -35.0),
		Vector3(-58.0, 0, -84.0), Vector3(58.0, 0, -80.0),
		Vector3(-45.0, 0, -120.0), Vector3(45.0, 0, -120.0),
		Vector3(-12.0, 0, -118.0), Vector3(17.0, 0, -137.0),
	]
	var n: int = 1
	for p in posicoes:
		var poste := LampScene.instantiate()
		poste.name = "LampPost_Novo%d" % n
		n += 1
		poste.position = p
		raiz.add_child(poste)

# Pontos de patrulha do padre na parte nova do mapa (a grade tem ~28 m; ele passa a andar por tudo)
func _pontos_de_patrulha_novos() -> void:
	var n: int = 0
	var x: float = oeste_x + 8.0
	while x <= leste_x - 8.0:
		var z: float = norte_z + 8.0
		while z <= sul_z - 10.0:
			if not (absf(x) < 32.0 and z > -37.0):
				var px: float = x + _rng.randf_range(-5.0, 5.0)
				var pz: float = z + _rng.randf_range(-5.0, 5.0)
				if _livre(px, pz, 2.0):
					var m := Marker3D.new()
					m.name = "PatrulhaNova%d" % n
					n += 1
					m.position = Vector3(px, 0.0, pz)
					m.add_to_group("patrol_points")
					add_child(m)
			z += 28.0
		x += 28.0
	print("[MAPA] %d pontos de patrulha novos." % n)

func _pontos_de_item_novos() -> void:
	var raiz := get_parent().get_node_or_null("ItemSpawnPoints")
	if raiz == null:
		return
	var criados: int = 0
	var tentativas: int = 0
	while criados < 48 and tentativas < 3000:
		tentativas += 1
		var x: float = _rng.randf_range(oeste_x + 3.0, leste_x - 3.0)
		var z: float = _rng.randf_range(norte_z + 3.0, sul_z - 8.0)
		if absf(x) < 30.0 and z > -35.0:
			continue
		if not _livre(x, z, 1.0):
			continue
		var perto: bool = false
		for o in _ocupados:
			if Vector2(o.x, o.z).distance_to(Vector2(x, z)) < 2.2:
				perto = true
				break
		if perto:
			continue
		_ocupados.append(Vector3(x, 0, z))
		criados += 1
		var m := Marker3D.new()
		m.name = "Item_Norte_%d" % criados
		m.position = Vector3(x, 0.3, z)
		m.add_to_group("item_spawn")
		raiz.add_child(m)

# ==============================================================================
# SUBSOLO AMPLIADO: salão (retratos) + sala sul (caixa de ferro) + sala leste (alavancas)
# + sala do pentagrama (nordeste). O teto é o próprio chão do cemitério.
# ==============================================================================

func _parede_sub(pai: Node, x0: float, x1: float, z0: float, z1: float, mat: Material) -> void:
	# Caixa de parede: de y -3.5 a -0.5
	_caixa(pai, Vector3((x0 + x1) / 2.0, -2.0, (z0 + z1) / 2.0), Vector3(x1 - x0, 3.0, z1 - z0), mat)

func _piso_sub(pai: Node, x0: float, x1: float, z0: float, z1: float, mat: Material) -> void:
	_caixa(pai, Vector3((x0 + x1) / 2.0, -3.75, (z0 + z1) / 2.0), Vector3(x1 - x0, 0.5, z1 - z0), mat)

func _subsolo_ampliado() -> void:
	var sub := _buildings.get_node_or_null("Basement")
	if sub == null:
		return
	# Tira as paredes leste e sul do salão: elas ganham passagens
	for nome in ["WallEast", "WallSouth"]:
		var n := sub.get_node_or_null(nome)
		if n:
			sub.remove_child(n)
			n.queue_free()
	# Cada sala com parede e piso próprios (ajuda a se localizar): salão de blocos
	# de pedra, sul úmido (musgo), leste de tijolo, pentagrama de tijolo vermelho
	var mat := _mat("sub_salao_parede", 2.5, Color(0.5, 0.47, 0.45))
	var mat_sul := _mat("sub_sul_parede", 2.5, Color(0.5, 0.56, 0.5))
	var mat_leste := _mat("sub_leste_parede", 2.0, Color(0.52, 0.46, 0.42))
	var mat_pent := _mat("sub_pent_parede", 2.0, Color(0.5, 0.36, 0.34))
	var piso_salao := _mat("sub_salao_piso", 2.0, Color(0.42, 0.4, 0.38))
	var piso_sul := _mat("sub_sul_piso", 2.0, Color(0.42, 0.45, 0.4))
	var piso_leste := _mat("sub_leste_piso", 2.0, Color(0.5, 0.45, 0.42))
	var piso_pent := _mat("sub_pent_piso", 2.0, Color(0.48, 0.4, 0.38))
	var chao_velho := sub.get_node_or_null("Floor") as CSGBox3D
	if chao_velho:
		chao_velho.material = piso_salao
	# Paredes antigas do salão (da cena) ficam iguais às novas
	for nome in ["WallNorth", "WallWestN", "WallWestS"]:
		var w := sub.get_node_or_null(nome) as CSGBox3D
		if w:
			w.material = mat
	var raiz := Node3D.new()
	raiz.name = "SubsoloAmpliado"
	_buildings.add_child(raiz)
	# Salão: parede leste com passagem (z -25..-23); parede sul com passagem (x 14..16)
	_parede_sub(raiz, 19.75, 20.25, -28.25, -25.0, mat)
	_parede_sub(raiz, 19.75, 20.25, -23.0, -19.75, mat)
	_parede_sub(raiz, 9.75, 14.0, -20.25, -19.75, mat)
	_parede_sub(raiz, 16.0, 20.25, -20.25, -19.75, mat)
	# Sala sul (cofre): x 11..19, z -19.75..-12.75
	_piso_sub(raiz, 11.0, 19.0, -20.0, -12.5, piso_sul)
	_parede_sub(raiz, 10.75, 11.25, -19.75, -12.5, mat_sul)
	_parede_sub(raiz, 18.75, 19.25, -19.75, -12.5, mat_sul)
	_parede_sub(raiz, 10.75, 19.25, -13.0, -12.5, mat_sul)
	# Sala leste (alavancas): x 20.25..28.75, z -28..-20 (passagem ao norte, x 24..26)
	_piso_sub(raiz, 20.0, 29.0, -28.25, -19.75, piso_leste)
	_parede_sub(raiz, 20.25, 29.25, -20.25, -19.75, mat_leste)
	_parede_sub(raiz, 28.75, 29.25, -28.25, -19.75, mat_leste)
	_parede_sub(raiz, 20.25, 24.0, -28.25, -27.75, mat_leste)
	_parede_sub(raiz, 26.0, 29.25, -28.25, -27.75, mat_leste)
	# Sala do pentagrama: x 21..29, z -37.5..-28
	_piso_sub(raiz, 20.75, 29.25, -38.0, -28.0, piso_pent)
	_parede_sub(raiz, 20.5, 21.0, -38.0, -28.25, mat_pent)
	_parede_sub(raiz, 29.0, 29.5, -38.0, -28.25, mat_pent)
	_parede_sub(raiz, 20.5, Sub2.RAMPA_X0, -38.0, -37.5, mat_pent)    # passagem da escada do 2º subsolo
	_parede_sub(raiz, Sub2.RAMPA_X1, 29.5, -38.0, -37.5, mat_pent)
	_props_subsolo(raiz)
	_subsolo_fundo()
	# Teto de tábuas, barris, correntes, ossos, velas, teias e manchas
	var det := Node3D.new()
	det.name = "SubsoloDetalhes"
	det.set_script(preload("res://scripts/subsolo_detalhes.gd"))
	det.set("mapa", self)
	det.set("nav", raiz)
	add_child(det)
	# Depois que os puzzles montarem os objetos, tira o subsolo da luz da lua
	_subsolo_sem_lua.call_deferred()

# ==============================================================================
# 2º SUBSOLO (y -7): escada a partir da sala do pentagrama + 4 salas. Ver scripts/subsolo2.gd.
# ==============================================================================
func _parede_fundo(pai: Node, x0: float, x1: float, z0: float, z1: float, mat: Material) -> void:
	_caixa(pai, Vector3((x0 + x1) / 2.0, Sub2.Y + 1.5, (z0 + z1) / 2.0), Vector3(x1 - x0, 3.0, z1 - z0), mat)

func _sala_fundo(pai: Node, r: Rect2, mat_parede: Material, mat_piso: Material, mat_teto: Material) -> void:
	var x0: float = r.position.x
	var x1: float = r.position.x + r.size.x
	var z0: float = r.position.y
	var z1: float = r.position.y + r.size.y
	_caixa(pai, Vector3((x0 + x1) / 2.0, Sub2.Y - 0.25, (z0 + z1) / 2.0), Vector3(x1 - x0 + 1.0, 0.5, z1 - z0 + 1.0), mat_piso)
	_caixa(pai, Vector3((x0 + x1) / 2.0, Sub2.Y + 3.25, (z0 + z1) / 2.0), Vector3(x1 - x0 + 1.0, 0.5, z1 - z0 + 1.0), mat_teto, false)

func _subsolo_fundo() -> void:
	var raiz := Node3D.new()
	raiz.name = "Subsolo2"
	_buildings.add_child(raiz)
	var par := _mat("sub_fundo_parede", 2.5, Color(0.4, 0.38, 0.42))
	var par_b := _mat("sub_fundo_parede_b", 2.5, Color(0.36, 0.4, 0.44))
	var par_c := _mat("sub_fundo_parede_c", 2.0, Color(0.44, 0.38, 0.36))
	var par_d := _mat("sub_fundo_parede_d", 2.0, Color(0.34, 0.32, 0.36))
	var piso := _mat("sub_fundo_piso", 2.0, Color(0.34, 0.33, 0.35))
	var teto := _mat("sub_fundo_teto", 2.0, Color(0.25, 0.22, 0.2))
	# --- Escada: piso do subsolo 1 (y -3.5) até y -7, descendo para o norte (-z) ---
	var x0: float = Sub2.RAMPA_X0
	var x1: float = Sub2.RAMPA_X1
	var larg: float = x1 - x0
	var cx: float = (x0 + x1) / 2.0
	var zt: float = Sub2.RAMPA_Z_TOPO
	var zf: float = Sub2.RAMPA_Z_FIM
	var prof: float = Sub2.Y_TOPO - Sub2.Y
	var run: float = zt - zf
	var ang: float = atan2(prof, run)
	var comp: float = sqrt(run * run + prof * prof)
	var rampa := StaticBody3D.new()
	rampa.name = "RampaEscada2"
	rampa.collision_layer = 1
	rampa.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(larg, 0.3, comp)
	cs.shape = bx
	rampa.add_child(cs)
	rampa.position = Vector3(cx, Sub2.Y_TOPO - prof / 2.0, (zt + zf) / 2.0) + Vector3(0, cos(ang), -sin(ang)) * -0.15
	rampa.rotation.x = -ang
	raiz.add_child(rampa)
	# paredes e piso do poço da escada (de y -7.1 até -1, sob o chão de cima)
	for xm in [x0 - 0.125, x1 + 0.125]:
		_caixa(raiz, Vector3(xm, -4.05, (zt + zf - 0.5) / 2.0), Vector3(0.25, 6.1, zt - zf + 0.5), par)
	_caixa(raiz, Vector3(cx, Sub2.Y - 0.25, zf - 0.5), Vector3(larg + 0.5, 0.5, 1.0), piso)
	# teto do poço da escada (sem ele, de dentro se via a grama do lado de baixo do chão de cima)
	# placa fina colada embaixo do chão de cima (que vai até y -1,03): mais baixo que isso tira a altura do navmesh
	# no topo da rampa e o padre deixa de descer (com -1,55 o 2º subsolo ficou desligado do resto)
	_caixa(raiz, Vector3(cx, -1.07, (zt + zf) / 2.0 - 0.25), Vector3(larg + 0.5, 0.06, zt - zf + 0.5), teto, false)
	# ponta norte do poço, acima do teto da sala A (y -3,5 a -0,5): era um vão para o vazio
	_caixa(raiz, Vector3(cx, -2.27, zf - 0.5), Vector3(larg + 0.5, 2.46, 0.5), par, false)
	var deg := Node3D.new()
	deg.name = "DegrausEscada2"
	raiz.add_child(deg)
	var n: int = int(run / 0.5)
	for i in range(n):
		var z: float = zt - 0.5 * (i + 0.5)
		var y: float = Sub2.Y_TOPO - prof * (zt - z) / run
		var d := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(larg - 0.05, 0.4, 0.48)
		d.mesh = bm
		d.material_override = par
		d.position = Vector3(cx, y - 0.2, z)
		deg.add_child(d)
	# --- Sala A (casa de força): x 14..36, z -58..-48 ---
	_sala_fundo(raiz, Sub2.SALA_A, par, piso, teto)
	_parede_fundo(raiz, 13.5, x0, -48.5, -48.0, par)           # sul, com passagem da escada
	_parede_fundo(raiz, x1, 36.5, -48.5, -48.0, par)
	_parede_fundo(raiz, 13.5, 14.0, -58.5, -53.0, par)         # oeste, passagem z -53..-51
	_parede_fundo(raiz, 13.5, 14.0, -51.0, -48.0, par)
	_parede_fundo(raiz, 36.0, 36.5, -58.5, -53.0, par)         # leste, passagem z -53..-51
	_parede_fundo(raiz, 36.0, 36.5, -51.0, -48.0, par)
	_parede_fundo(raiz, 13.5, x0, -58.5, -58.0, par)           # norte, passagem x 24..26 (para a sala D)
	_parede_fundo(raiz, x1, 36.5, -58.5, -58.0, par)
	# --- Sala B (oeste): x 1..13.5, z -64..-48 ---
	_sala_fundo(raiz, Sub2.SALA_B, par_b, piso, teto)
	_parede_fundo(raiz, 0.5, 13.5, -48.5, -48.0, par_b)
	_parede_fundo(raiz, 0.5, 13.5, -64.5, -64.0, par_b)
	_parede_fundo(raiz, 0.5, 1.0, -64.5, -48.0, par_b)
	_parede_fundo(raiz, 13.5, 14.0, -64.5, -58.5, par_b)       # leste (sul da passagem): antes era vão sem chão até a sala D
	# --- Sala C (leste): x 36.5..49.5, z -64..-48 ---
	_sala_fundo(raiz, Sub2.SALA_C, par_c, piso, teto)
	_parede_fundo(raiz, 36.5, 50.0, -48.5, -48.0, par_c)
	_parede_fundo(raiz, 36.5, 50.0, -64.5, -64.0, par_c)
	_parede_fundo(raiz, 49.5, 50.0, -64.5, -48.0, par_c)
	_parede_fundo(raiz, 36.0, 36.5, -64.5, -58.5, par_c)       # oeste (sul da passagem): antes era vão sem chão até a sala D
	# --- Sala D (norte): x 16..34, z -78..-58.5; cela do cofre ao fundo ---
	_sala_fundo(raiz, Sub2.SALA_D, par_d, piso, teto)
	_parede_fundo(raiz, 15.5, 16.0, -78.5, -58.0, par_d)
	_parede_fundo(raiz, 34.0, 34.5, -78.5, -58.0, par_d)
	_parede_fundo(raiz, 15.5, 34.5, -78.5, -78.0, par_d)
	_parede_fundo(raiz, 21.5, 22.0, -78.0, -72.0, par_d)       # cela: oeste, leste, sul (com a porta em x 24..26)
	_parede_fundo(raiz, 28.0, 28.5, -78.0, -72.0, par_d)
	_parede_fundo(raiz, 22.0, 24.0, -72.5, -72.0, par_d)
	_parede_fundo(raiz, 26.0, 28.0, -72.5, -72.0, par_d)
	# Caixotes e pilares só para quebrar a vista (sem bilhete, longe das passagens)
	var madeira := _mat("madeira", 1.0, Color(0.9, 0.85, 0.8))
	var pedra := _mat("sub_salao_parede", 2.0, Color(0.5, 0.48, 0.47))    # pilares e pedestais: pedra bruta
	for c in [[16.0, -50.5, 0.9, 0.2], [34.5, -56.5, 0.8, -0.3], [3.0, -62.0, 0.9, 0.1], [11.5, -50.0, 0.7, 0.4], [47.5, -62.0, 0.9, -0.2], [38.5, -50.0, 0.8, 0.3],
			[18.0, -76.0, 0.8, 0.0], [32.0, -61.0, 0.7, 0.5]]:
		var t: float = c[2]
		var cxx := _caixa(raiz, Vector3(c[0], Sub2.Y + t / 2.0, c[1]), Vector3(t, t, t), madeira)
		cxx.rotation.y = c[3]
	for pz in [-63.0, -70.0]:
		for px in [19.0, 31.0]:
			_caixa(raiz, Vector3(px, Sub2.Y + 1.5, pz), Vector3(0.7, 3.0, 0.7), pedra)
	_caixa(raiz, Vector3(7.0, Sub2.Y + 0.5, -56.0), Vector3(2.0, 1.0, 2.0), pedra)     # pedestal (sala B)
	_caixa(raiz, Vector3(43.0, Sub2.Y + 0.5, -56.0), Vector3(2.0, 1.0, 2.0), pedra)    # pedestal (sala C)
	# Ambientação das 4 salas (ossário, tortura, arquivo, depósito): scripts/subsolo_ambiente.gd
	var amb := Node3D.new()
	amb.set_script(preload("res://scripts/subsolo_ambiente.gd"))
	amb.set("mapa", self)
	raiz.add_child(amb)
	# Pontos de patrulha do padre lá embaixo
	for k in range(Sub2.PATRULHA.size()):
		var m := Marker3D.new()
		m.name = "PatrulhaFundo%d" % k
		m.position = Sub2.PATRULHA[k]
		m.add_to_group("patrol_points")
		add_child(m)

# Props simples do subsolo (só visual + colisão nos caixotes). Longe dos bilhetes
# (s_sub_* em historia.gd) e das passagens.
func _props_subsolo(raiz: Node3D) -> void:
	var madeira := _mat("madeira", 1.0, Color(1.1, 1.0, 0.95))
	var y0: float = -3.5
	# [x, z, tamanho, giro]
	var caixotes: Array = [
		[19.2, -20.8, 0.8, 0.1], [10.9, -20.9, 0.7, -0.2], [19.25, -21.55, 0.5, 0.5],   # salão
		[11.8, -18.9, 0.8, 0.0], [18.1, -14.0, 0.7, 0.3],                              # sala sul
		[21.0, -27.1, 0.8, -0.15], [21.05, -26.2, 0.55, 0.4],                          # sala leste
		[28.2, -36.7, 0.8, 0.2], [21.8, -29.0, 0.6, -0.3],                             # pentagrama
	]
	for c in caixotes:
		var t: float = c[2]
		var cx := _caixa(raiz, Vector3(c[0], y0 + t / 2.0, c[1]), Vector3(t, t, t), madeira)
		cx.rotation.y = c[3]
	# Velas acesas SEM luz própria em volta do pentagrama
	# (o lampião da sala ilumina; aqui é só a chama emissiva)
	var centro := Vector3(25.0, y0, -33.0)
	for k in range(7):
		var ang: float = k * TAU / 7.0 + 0.3
		_vela_sem_luz(raiz, centro + Vector3(cos(ang) * 2.55, 0.0, sin(ang) * 2.55), 0.06 * float(k % 3))

func _vela_sem_luz(pai: Node3D, pos: Vector3, extra: float) -> void:
	var cera := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.04
	cm.bottom_radius = 0.05
	cm.height = 0.14 + extra
	cm.radial_segments = 6
	cera.mesh = cm
	cera.material_override = _mat_cor(Color(0.8, 0.74, 0.6))
	cera.position = pos + Vector3(0, cm.height / 2.0, 0)
	pai.add_child(cera)
	var chama := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.035
	sm.height = 0.09
	sm.radial_segments = 6
	sm.rings = 3
	chama.mesh = sm
	chama.material_override = _mat_cor(Color(1.0, 0.65, 0.25), 3.0)
	chama.position = pos + Vector3(0, cm.height + 0.04, 0)
	pai.add_child(chama)

# A lua (DirectionalLight) vazava pelas juntas parede/teto e deixava faixas azuis
# no subsolo. Tudo que está lá embaixo vai para a camada visual 2, que a lua não
# ilumina (light_cull_mask em visual_polish.gd). Lampiões e lanterna iluminam normal.
const CAMADA_SUBSOLO := 2
func _subsolo_sem_lua() -> void:
	_marcar_subsolo(get_parent())

func _marcar_subsolo(n: Node) -> void:
	if n is GeometryInstance3D:
		var g := n as GeometryInstance3D
		var p: Vector3 = g.global_position
		if p.y < -0.9 and p.x > 7.0 and p.x < 30.0 and p.z > -39.0 and p.z < -12.0:
			g.layers = CAMADA_SUBSOLO
		elif p.y < -3.9 and p.x > -1.0 and p.x < 51.0 and p.z > -80.0 and p.z < -37.0:
			g.layers = CAMADA_SUBSOLO      # 2º subsolo
	for c in n.get_children():
		_marcar_subsolo(c)

# ==============================================================================
# MODELOS 3D (Graveyard Kit do Kenney, CC0 — assets/LICENCAS.md)
# ==============================================================================
const PASTA_KENNEY := "res://assets/modelos/kenney_graveyard/"
const LAPIDES: Array[String] = ["gravestone-round", "gravestone-bevel", "gravestone-roof", "gravestone-decorative",
	"gravestone-wide", "gravestone-cross", "gravestone-broken", "gravestone-cross-large"]
const CRUZES: Array[String] = ["cross-wood", "cross", "cross-wood"]
var _cenas_modelo: Dictionary = {}
var _mat_kenney: ShaderMaterial = null
# Cor do kit (colormap chapado) x pedra gasta em triplanar no mundo: o túmulo não fica liso.
const SHADER_KENNEY := """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D cor : source_color, filter_nearest;
uniform sampler2D pedra : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(0.78, 0.78, 0.8, 1.0);
uniform float escala = 0.9;
uniform float media = 0.586;
uniform float forca = 0.9;
varying vec3 wpos;
varying vec3 wnor;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 b = pow(abs(wnor), vec3(4.0));
	b /= (b.x + b.y + b.z);
	vec3 p = wpos * escala;
	float l = dot(texture(pedra, p.zy).rgb, vec3(0.333)) * b.x
		+ dot(texture(pedra, p.xz).rgb, vec3(0.333)) * b.y
		+ dot(texture(pedra, p.xy).rgb, vec3(0.333)) * b.z;
	// sujeira escorrendo: mais escuro perto do chão
	float base = mix(0.62, 1.0, smoothstep(0.0, 0.7, wpos.y));
	ALBEDO = texture(cor, UV).rgb * tint.rgb * mix(1.0, l / media, forca) * base;
	ROUGHNESS = 1.0;
}
"""

# Põe um modelo do kit (com a paleta escurecida, filtro nearest). Sem colisão.
# Retorna null se o arquivo não existe (quem chamou usa as caixas antigas).
func _modelo(pai: Node3D, nome: String, pos: Vector3, escala: float) -> Node3D:
	if not _cenas_modelo.has(nome):
		var caminho: String = PASTA_KENNEY + nome + ".glb"
		_cenas_modelo[nome] = load(caminho) if ResourceLoader.exists(caminho) else null
	var cena: PackedScene = _cenas_modelo[nome]
	if cena == null:
		return null
	if _mat_kenney == null:
		var sh := Shader.new()
		sh.code = SHADER_KENNEY
		_mat_kenney = ShaderMaterial.new()
		_mat_kenney.shader = sh
		_mat_kenney.set_shader_parameter("cor", load(PASTA_KENNEY + "Textures/colormap.png"))
		_mat_kenney.set_shader_parameter("pedra", Texturas.textura("reboco_interno"))
	var n := cena.instantiate() as Node3D
	n.position = pos
	n.scale = Vector3.ONE * escala
	pai.add_child(n)
	for m in n.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = _mat_kenney
	return n

# Só colisão (caixa invisível), para os modelos
func _colisor(pai: Node3D, centro: Vector3, tam: Vector3) -> void:
	var corpo := StaticBody3D.new()
	corpo.position = centro
	corpo.collision_layer = 1
	corpo.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = tam
	cs.shape = sh
	corpo.add_child(cs)
	pai.add_child(corpo)

# Lápides antigas da cena (Tombs/TombsOld e TombsNew, 36 caixas CSG): troca o visual pelos
# modelos do kit, no mesmo lugar e giro, com caixa invisível de colisão do mesmo tamanho.
# Escolha do modelo pelo índice (sem _rng). Sem os arquivos, as caixas ficam como estavam.
func _trocar_tumulos_antigos() -> void:
	if not ResourceLoader.exists(PASTA_KENNEY + LAPIDES[0] + ".glb"):
		return
	var tumulos := _region.get_node_or_null("Tombs")
	if tumulos == null:
		return
	var i: int = 0
	for grupo in tumulos.get_children():
		for c in grupo.get_children():
			var caixa := c as CSGBox3D
			if caixa == null:
				continue
			var t: Transform3D = caixa.transform
			var tam: Vector3 = caixa.size
			var g := Node3D.new()
			g.name = caixa.name
			# Base no chão (a caixa tinha o centro na metade da altura)
			g.transform = Transform3D(t.basis, t.origin - Vector3(0, tam.y / 2.0, 0))
			grupo.remove_child(caixa)
			caixa.queue_free()
			grupo.add_child(g)
			# Cruz de vez em quando, para variar; o resto, lápide
			var nome: String = CRUZES[i % CRUZES.size()] if i % 5 == 4 else LAPIDES[(i * 3) % LAPIDES.size()]
			_modelo(g, nome, Vector3.ZERO, 1.4 if nome in CRUZES else 1.8)
			_colisor(g, Vector3(0, tam.y / 2.0, 0), tam)
			_caixa(g, Vector3(0, 0.1, 1.0), Vector3(0.9, 0.2, 1.8), _mat("terra", 1.5), false)
			i += 1
	print("[MAPA] %d lápides antigas trocadas por modelos." % i)


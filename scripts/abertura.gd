extends Node3D

# ==============================================================================
# CENA DE ABERTURA - ESTRADA DE TERRA, FLORESTA DENSA, OLHOS E LIMITES
# ==============================================================================

const SoundBank = preload("res://scripts/sound_bank.gd")
const Texturas = preload("res://scripts/texturas.gd")
const Olhos = preload("res://scripts/olhos.gd")

# 1. Configurações das Placas de Aviso
@export var sign_phrases: Array[String] = [
	"NÃO ENTRE",
	"PROPRIEDADE AMALDIÇOADA",
	"ELES ESTÃO OLHANDO",
	"VOLTE ENQUANTO PODE",
	"O PORTÃO NÃO SE ABRE DE DENTRO",
	"NENHUMA ALMA ESCAPA",
	"TERRENO SAGRADO DOS MORTOS",
	"ÚLTIMO AVISO",
	"NÃO OLHE PRA TRÁS",
	"ELE JÁ SABE SEU NOME",
	"SÓ OS MORTOS PASSAM",
	"FUJA",
	"VOCÊ FOI AVISADO",
	"AQUI FICAM OS ESQUECIDOS",
	"NÃO EXISTE SAÍDA",
	"CALE-SE"
]

# Densidade da floresta: 1.0 = bem fechada, 0.4 = esparsa (menos árvores, mais fácil de olhar)
@export_range(0.15, 1.0, 0.05) var forest_density: float = 0.4

# 2. Configurações de Olhos Aleatórios na Floresta
@export var eyes_min_interval: float = 2.0        # segundos mínimos entre eventos
@export var eyes_max_interval: float = 6.0        # segundos máximos entre eventos
@export var eyes_fov_half_deg: float = 60.0       # metade do campo de visão aceito (graus)
@export var eyes_min_distance: float = 8.0        # distância mínima da câmera
@export var eyes_max_distance: float = 28.0       # distância máxima da câmera
@export var eyes_forest_depth_min: float = 1.0    # metros dentro da floresta (mínimo)
@export var eyes_forest_depth_max: float = 6.0    # metros dentro da floresta (máximo)
@export var eyes_height_min: float = 1.0          # altura mínima dos olhos
@export var eyes_height_max: float = 5.0          # altura máxima dos olhos
@export var double_eyes_chance: float = 0.30      # chance de segundo par de olhos
@export var whisper_chance: float = 0.40          # chance de tocar sussurro junto
@export var eyes_scare_distance: float = 12.0     # distância de susto (< N m + direto)
@export var eyes_scare_angle_deg: float = 15.0    # ângulo de susto (olhar direto)

# 3. Referências aos nós filhos
@onready var wind_player: AudioStreamPlayer = $WindAudioPlayer
@onready var signs_container: Node3D = $Signs
@onready var spawn_points_container: Node3D = $SpawnPoints
@onready var void_area: Area3D = $VoidSafetyArea
@onready var eyes_container: Node3D = $EyesContainer  # nó pai dos pares de olhos gerados

# MultiMeshInstances para a floresta densa (desempenho otimizado)
@onready var mm_straight: MultiMeshInstance3D = $Forest/MultiMeshStraight
@onready var mm_crooked: MultiMeshInstance3D = $Forest/MultiMeshCrooked
@onready var mm_curved: MultiMeshInstance3D = $Forest/MultiMeshCurved

# Chão do mato (folhas e terra) e a estrada (cascalho), Poly Haven CC0.
# As texturas têm brilho médio ~0,59: o albedo sobe para o tom ficar o mesmo.
func _texturizar_chao() -> void:
	var chao := get_node_or_null("Ground/MeshInstance3D") as MeshInstance3D
	var estrada := get_node_or_null("Ground/RoadMesh") as MeshInstance3D
	for par in [[chao, "chao_floresta", 2.5], [estrada, "cascalho", 2.0]]:
		var mi: MeshInstance3D = par[0]
		if mi == null or mi.mesh == null:
			continue
		var m := (mi.mesh.surface_get_material(0) as StandardMaterial3D)
		if m == null:
			continue
		m = m.duplicate() as StandardMaterial3D
		if Texturas.aplicar(m, par[1], par[2]):
			m.albedo_color = m.albedo_color / Texturas.BRILHO_MEDIO * 1.1
			mi.material_override = m

# Estado interno dos olhos ativos (para evitar pontos muito próximos)
var _active_eye_positions: Array[Vector3] = []

func _ready() -> void:
	# 0. Chão da entrada e estrada de terra com textura (antes eram cor lisa)
	_texturizar_chao()

	# 1. Gera a floresta densa otimizada nos MultiMeshInstances
	_build_dense_forest()

	# 1b. Entrada do cemitério: árvores mortas, neblina, corvos, nome no arco, anjos
	var entrada := Node3D.new()
	entrada.name = "EntradaDetalhes"
	entrada.set_script(preload("res://scripts/entrada_detalhes.gd"))
	add_child(entrada)

	# 2. Troca as placas por bilhetes de papel "NÃO ENTRE" com sangue
	_setup_notes()

	# 3. Inicia o som de vento contínuo em loop
	if wind_player:
		wind_player.stream = SoundBank.get_sound("vento")
		wind_player.volume_db = -6.0
		wind_player.play()

	# 4. Conecta a rede de segurança da área de queda
	if void_area:
		void_area.body_entered.connect(_on_void_area_body_entered)

	# 5. Inicia o novo sistema de olhos aleatórios na floresta (local)
	_run_eyes_loop()

# ==============================================================================
# REDE DE SEGURANÇA (TELEPORTE MULTIPLAYER CASO CAIA ABAIXO DE Y = -15)
# ==============================================================================

func _physics_process(_delta: float) -> void:
	# Somente o servidor executa a verificação e coordena o teleporte seguro
	if not multiplayer.is_server():
		return

	var players = get_tree().get_nodes_in_group("players")
	for p in players:
		if is_instance_valid(p) and p is CharacterBody3D:
			if p.global_position.y < -15.0:
				_teleport_player_to_safety(p)

func _on_void_area_body_entered(body: Node) -> void:
	if not multiplayer.is_server():
		return
	if body.is_in_group("players") and body is CharacterBody3D:
		_teleport_player_to_safety(body)

func _teleport_player_to_safety(player: CharacterBody3D) -> void:
	var safe_pos = Vector3(0, 0.5, 85.0)
	if spawn_points_container and spawn_points_container.get_child_count() > 0:
		var pts = spawn_points_container.get_children()
		var picked = pts.pick_random() as Node3D
		if picked:
			safe_pos = picked.global_position

	print("[SEGURANÇA] Jogador caiu no vazio! Teleportando para posição segura: ", safe_pos)
	if player.has_method("rpc_teleport"):
		player.rpc_teleport.rpc(safe_pos)
	else:
		player.global_position = safe_pos

# ==============================================================================
# FLORESTA DENSA PROCEDURAL (3 TIPOS DE ÁRVORE EM MULTIMESHINSTANCE3D)
# ==============================================================================

func _build_dense_forest() -> void:
	if not mm_straight or not mm_crooked or not mm_curved:
		return

	# Materiais escuros e fantasmagóricos da casca e copa
	# (Texturas Poly Haven CC0: casca e folhas; sem o arquivo fica só a cor)
	var mat_bark = StandardMaterial3D.new()
	mat_bark.albedo_color = Color(0.09, 0.07, 0.05, 1.0)
	mat_bark.roughness = 0.95
	if Texturas.aplicar(mat_bark, "casca", 1.2):
		mat_bark.albedo_color = Color(0.34, 0.3, 0.28)

	var mat_foliage = StandardMaterial3D.new()
	mat_foliage.albedo_color = Color(0.03, 0.05, 0.03, 1.0)
	mat_foliage.roughness = 0.95
	if Texturas.aplicar(mat_foliage, "folhagem", 2.0):
		mat_foliage.albedo_color = Color(0.13, 0.17, 0.12)

	# Tipo A: Tronco reto e alto
	var mesh_a = _create_straight_tree_mesh(mat_bark, mat_foliage)
	# Tipo B: Tronco torto, inclinado de 8 a 25 graus
	var mesh_b = _create_crooked_tree_mesh(mat_bark, mat_foliage)
	# Tipo C: Tronco com curva (dois segmentos em ângulo) com galhos secos finos
	var mesh_c = _create_curved_tree_mesh(mat_bark, mat_foliage)

	# Listas de matrizes de transformação para cada tipo
	var straight_xforms: Array[Transform3D] = []
	var crooked_xforms: Array[Transform3D] = []
	var curved_xforms: Array[Transform3D] = []

	# Usa semente determinística para consistência perfeita em multiplayer
	seed(777123)

	# Fileiras organizadas dos dois lados (todas em pé), atrás das árvores mortas da
	# beira da estrada (entrada_detalhes.gd). Espaçamento quase regular (2,2 m ± 0,25)
	# e pouco desvio lateral; começa em z 38 para não encostar no muro do cemitério.
	# Na primeira fileira, abre espaço em volta de cada árvore morta (galhos não entram na copa).
	var mortas: Array = []
	for a in EntradaDetalhes.ARVORES:
		mortas.append(Vector2(a[0], a[1]))
	for lado in [-1.0, 1.0]:
		for i in range(FILEIRAS_X.size()):
			var r_x: float = FILEIRAS_X[i] * lado
			var z: float = 38.0 + i * 0.7   # fileiras desencontradas (não alinha em diagonal)
			while z <= 93.0:
				var pos = Vector3(r_x + randf_range(-0.15, 0.15), 0.0, z + randf_range(-0.2, 0.2))
				var livre := true
				if i == 0:
					for m in mortas:
						if signf(m.x) == lado and absf(m.y - pos.z) < 2.8:
							livre = false
				if livre:
					_categorize_tree_transform(pos, straight_xforms, crooked_xforms, curved_xforms)
				z += randf_range(1.95, 2.45) / forest_density

	# Floresta Sul (fundo atrás da van fechando o mapa): 3 fileiras, X = -16 a 16
	var south_rows = [95.0, 98.0, 101.5]
	for j in range(south_rows.size()):
		var x: float = -16.0 + j * 0.8
		while x <= 16.0:
			var pos = Vector3(x + randf_range(-0.15, 0.15), 0.0, south_rows[j] + randf_range(-0.2, 0.2))
			_categorize_tree_transform(pos, straight_xforms, crooked_xforms, curved_xforms)
			x += randf_range(2.0, 2.5) / forest_density

	# Restaura a semente aleatória para o gameplay
	randomize()

	# Aplica nos MultiMeshInstances
	_setup_multimesh(mm_straight, mesh_a, straight_xforms)
	_setup_multimesh(mm_crooked, mesh_b, crooked_xforms)
	_setup_multimesh(mm_curved, mesh_c, curved_xforms)
	print("[FLORESTA] MultiMesh populado: %d Retas, %d Tortas, %d Curvas. Total: %d árvores." % [
		straight_xforms.size(), crooked_xforms.size(), curved_xforms.size(),
		straight_xforms.size() + crooked_xforms.size() + curved_xforms.size()
	])

const FILEIRAS_X := [8.8, 11.6, 14.4, 17.2]
const EntradaDetalhes := preload("res://scripts/entrada_detalhes.gd")

func _categorize_tree_transform(pos: Vector3, list_a: Array[Transform3D], list_b: Array[Transform3D], list_c: Array[Transform3D]) -> void:
	# Rotação aleatória de Yaw e escala de altura/espessura
	var yaw = randf() * TAU
	var s_xz = randf_range(0.85, 1.25)
	var s_y = randf_range(0.85, 1.35)
	var tree_basis = Basis(Vector3.UP, yaw).scaled(Vector3(s_xz, s_y, s_xz))
	var xf = Transform3D(tree_basis, pos)

	# Proporção: ~55% retas, ~25% tortas, ~20% curvas com galhos secos
	var roll = randf()
	if roll < 0.55:
		list_a.append(xf)
	elif roll < 0.80:
		list_b.append(xf)
	else:
		list_c.append(xf)

func _setup_multimesh(mmi: MultiMeshInstance3D, mesh: Mesh, xforms: Array[Transform3D]) -> void:
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	mmi.multimesh = mm

# Casca e copa em superfícies separadas: o SurfaceTool.append_from não leva o
# material do mesh de origem (antes as árvores saíam brancas/azuladas).
func _duas_superficies(casca: SurfaceTool, copa: SurfaceTool, mat_bark: Material, mat_foliage: Material) -> Mesh:
	var m: ArrayMesh = casca.commit()
	copa.commit(m)
	m.surface_set_material(0, mat_bark)
	m.surface_set_material(1, mat_foliage)
	return m

func _novo_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

func _create_straight_tree_mesh(mat_bark: Material, mat_foliage: Material) -> Mesh:
	var st := _novo_st()
	var sf := _novo_st()
	var cyl = CylinderMesh.new()
	cyl.top_radius = 0.18
	cyl.bottom_radius = 0.26
	cyl.height = 6.2
	cyl.radial_segments = 7
	st.append_from(cyl, 0, Transform3D(Basis(), Vector3(0, 3.1, 0)))
	# copa de pinheiro em 3 cones empilhados
	for k in range(3):
		var cone = CylinderMesh.new()
		cone.top_radius = 0.05
		cone.bottom_radius = 1.6 - k * 0.4
		cone.height = 2.2
		cone.radial_segments = 7
		sf.append_from(cone, 0, Transform3D(Basis(Vector3.UP, k * 0.7), Vector3(0, 4.2 + k * 1.1, 0)))
	return _duas_superficies(st, sf, mat_bark, mat_foliage)

func _create_crooked_tree_mesh(mat_bark: Material, mat_foliage: Material) -> Mesh:
	var st := _novo_st()
	var sf := _novo_st()
	# Segmento inferior reto
	var cyl_low = CylinderMesh.new()
	cyl_low.top_radius = 0.22
	cyl_low.bottom_radius = 0.28
	cyl_low.height = 2.8
	cyl_low.radial_segments = 7
	st.append_from(cyl_low, 0, Transform3D(Basis(), Vector3(0, 1.4, 0)))

	# Segmento superior em pé (antes inclinava 18 graus)
	var rot_b = Basis(Vector3.RIGHT, deg_to_rad(2.0))
	var cyl_up = CylinderMesh.new()
	cyl_up.top_radius = 0.14
	cyl_up.bottom_radius = 0.22
	cyl_up.height = 3.4
	cyl_up.radial_segments = 7
	st.append_from(cyl_up, 0, Transform3D(rot_b, Vector3(0, 4.5, 0.03)))

	# Copa torta deslocada no sentido da inclinação (duas bolas irregulares)
	var foliage_b = SphereMesh.new()
	foliage_b.radius = 1.5
	foliage_b.height = 3.2
	foliage_b.radial_segments = 8
	foliage_b.rings = 5
	sf.append_from(foliage_b, 0, Transform3D(Basis(), Vector3(0, 6.0, 0.1)))
	sf.append_from(foliage_b, 0, Transform3D(Basis().scaled(Vector3(0.6, 0.55, 0.6)), Vector3(0.5, 7.0, 0.2)))
	return _duas_superficies(st, sf, mat_bark, mat_foliage)

func _create_curved_tree_mesh(mat_bark: Material, mat_foliage: Material) -> Mesh:
	var st := _novo_st()
	var sf := _novo_st()
	# Segmento 1 inclinado para um lado
	var rot_c1 = Basis(Vector3.FORWARD, deg_to_rad(3.0))   # em pé (antes 14)
	var cyl_c1 = CylinderMesh.new()
	cyl_c1.top_radius = 0.22
	cyl_c1.bottom_radius = 0.28
	cyl_c1.height = 2.6
	cyl_c1.radial_segments = 7
	st.append_from(cyl_c1, 0, Transform3D(rot_c1, Vector3(-0.05, 1.3, 0)))

	# Segmento 2 curvando para o lado oposto
	var rot_c2 = Basis(Vector3.FORWARD, deg_to_rad(-3.0))   # em pé (antes -16)
	var cyl_c2 = CylinderMesh.new()
	cyl_c2.top_radius = 0.14
	cyl_c2.bottom_radius = 0.22
	cyl_c2.height = 3.2
	cyl_c2.radial_segments = 7
	st.append_from(cyl_c2, 0, Transform3D(rot_c2, Vector3(-0.05, 4.1, 0)))

	# Galhos finos secos pontiagudos
	var branch_mesh = CylinderMesh.new()
	branch_mesh.top_radius = 0.04
	branch_mesh.bottom_radius = 0.09
	branch_mesh.height = 1.8
	branch_mesh.radial_segments = 5

	var rot_br1 = Basis(Vector3(0.4, 0.2, 0.8).normalized(), deg_to_rad(48.0))
	st.append_from(branch_mesh, 0, Transform3D(rot_br1, Vector3(-0.6, 3.6, 0.2)))

	var rot_br2 = Basis(Vector3(-0.3, 0.1, -0.9).normalized(), deg_to_rad(52.0))
	st.append_from(branch_mesh, 0, Transform3D(rot_br2, Vector3(0.7, 4.4, -0.3)))

	# Copa irregular
	var foliage_c = SphereMesh.new()
	foliage_c.radius = 1.3
	foliage_c.height = 2.5
	foliage_c.radial_segments = 8
	foliage_c.rings = 5
	sf.append_from(foliage_c, 0, Transform3D(Basis(), Vector3(0.0, 5.9, 0)))
	return _duas_superficies(st, sf, mat_bark, mat_foliage)

# ==============================================================================
# BILHETES "NÃO ENTRE" (PAPEL NO CHÃO OU PREGADO, CADA UM MAIS SUJO DE SANGUE)
# ==============================================================================

# Cada item: [posição, virado pra (graus em Y), "chao" ou "arvore", largura do papel, gravidade 0..1]
const NOTES_DATA := [
	[Vector3(-1.2, 0.03, 79.0), 20.0, "chao", 0.55, 0.10],
	[Vector3(5.9, 1.6, 69.0), -90.0, "arvore", 0.55, 0.25],   # na árvore morta de z 69
	[Vector3(1.4, 0.03, 63.0), -35.0, "chao", 0.60, 0.40],
	[Vector3(-5.9, 1.5, 51.0), 90.0, "arvore", 0.60, 0.55],   # na árvore morta de z 51
	[Vector3(-0.6, 0.03, 48.0), 160.0, "chao", 0.70, 0.75],
	[Vector3(0.0, 0.03, 40.5), 0.0, "chao", 1.20, 1.00]  # A última, antes do portão: a pior
]

func _setup_notes() -> void:
	# Remove as placas de madeira antigas (os nós continuam na cena, só ficam vazios)
	if signs_container:
		for c in signs_container.get_children():
			c.queue_free()
	var raiz := Node3D.new()
	raiz.name = "Bilhetes"
	add_child(raiz)
	for i in range(NOTES_DATA.size()):
		var d: Array = NOTES_DATA[i]
		raiz.add_child(_make_note(i, d[0], d[1], d[2] == "chao", d[3], d[4]))

func _make_note(indice: int, pos: Vector3, yaw_deg: float, no_chao: bool, largura: float, gravidade: float) -> Node3D:
	var altura: float = largura * 1.35
	var no := Node3D.new()
	no.name = "Bilhete%d" % (indice + 1)
	no.position = pos
	no.rotation_degrees.y = yaw_deg
	if no_chao:
		no.rotation_degrees.x = -90.0
	else:
		no.rotation_degrees.z = (indice * 37 % 11) - 5.0 # tortinho

	# Papel amarelado, manchado e com sangue (textura gerada por código, igual em todos os jogadores)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _paper_texture(indice, gravidade)
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST # visual retrô
	var quad := QuadMesh.new()
	quad.size = Vector2(largura, altura)
	var papel := MeshInstance3D.new()
	papel.mesh = quad
	papel.material_override = mat
	no.add_child(papel)

	# Texto escrito com sangue, meio torto; no último fica borrado e enorme
	var texto := Label3D.new()
	texto.text = "NÃO\nENTRE"
	texto.font_size = 56
	texto.pixel_size = largura / 330.0
	texto.modulate = Color(0.30 - 0.12 * gravidade, 0.02, 0.02, 1.0)
	texto.outline_size = 0
	texto.rotation_degrees.z = ((indice * 53) % 17) - 8.0
	texto.position = Vector3(0.0, altura * 0.05, 0.004)
	texto.double_sided = true
	no.add_child(texto)
	if gravidade > 0.5:
		# Camada de borrão por baixo do texto, deslocada (parece escorrido)
		var borrao := Label3D.new()
		borrao.text = texto.text
		borrao.font_size = texto.font_size
		borrao.pixel_size = texto.pixel_size * 1.06
		borrao.modulate = Color(0.25, 0.0, 0.0, 0.55)
		borrao.outline_size = 0
		borrao.rotation_degrees.z = texto.rotation_degrees.z + 2.0
		borrao.position = Vector3(0.012, altura * 0.05 - 0.02, 0.002)
		borrao.double_sided = true
		no.add_child(borrao)
	return no

func _paper_texture(indice: int, gravidade: float) -> ImageTexture:
	var w: int = 64
	var h: int = 86
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + indice * 17
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var base := Color(0.62, 0.55, 0.40)
	for y in range(h):
		for x in range(w):
			var ruido: float = rng.randf_range(-0.05, 0.05)
			var borda: float = 0.0
			var dx: float = minf(x, w - 1 - x) / float(w)
			var dy: float = minf(y, h - 1 - y) / float(h)
			if minf(dx, dy) < 0.05:
				borda = -0.12 # borda escurecida e velha
			img.set_pixel(x, y, Color(base.r + ruido + borda, base.g + ruido + borda, base.b + ruido + borda))

	var cor_sangue := Color(0.22, 0.015, 0.015)
	# Respingos redondos
	var respingos: int = 2 + int(gravidade * 16.0)
	for i in range(respingos):
		var cx: int = rng.randi_range(0, w - 1)
		var cy: int = rng.randi_range(0, h - 1)
		var r: int = rng.randi_range(1, 2 + int(gravidade * 5.0))
		for yy in range(-r, r + 1):
			for xx in range(-r, r + 1):
				if xx * xx + yy * yy <= r * r:
					var px: int = cx + xx
					var py: int = cy + yy
					if px >= 0 and px < w and py >= 0 and py < h:
						img.set_pixel(px, py, cor_sangue)
	# Escorridos (fios que descem)
	var fios: int = 1 + int(gravidade * 9.0)
	for i in range(fios):
		var fx: int = rng.randi_range(2, w - 3)
		var fy: int = rng.randi_range(0, int(h * 0.5))
		var comp: int = rng.randi_range(8, 14 + int(gravidade * 40.0))
		for k in range(comp):
			var py2: int = fy + k
			if py2 < h:
				img.set_pixel(fx, py2, cor_sangue)
				if gravidade > 0.6 and fx + 1 < w:
					img.set_pixel(fx + 1, py2, cor_sangue)
	# Último bilhete: mancha enorme embaixo e marca de mão
	if gravidade >= 0.99:
		for y in range(int(h * 0.55), h):
			for x in range(w):
				if rng.randf() < 0.75:
					img.set_pixel(x, y, cor_sangue.lerp(Color(0.1, 0.0, 0.0), rng.randf()))
		for y in range(int(h * 0.25), int(h * 0.5)): # palma
			for x in range(int(w * 0.3), int(w * 0.62)):
				img.set_pixel(x, y, Color(0.30, 0.02, 0.02))
		for f in range(4): # dedos
			var dedo_x: int = int(w * 0.30) + f * 7
			for y in range(int(h * 0.14), int(h * 0.25)):
				for x in range(dedo_x, dedo_x + 4):
					img.set_pixel(x, y, Color(0.30, 0.02, 0.02))
	return ImageTexture.create_from_image(img)

# ==============================================================================
# CONFIGURAÇÃO DAS PLACAS DE AVISO COM SANGUE (antigo, não é mais usado)
# ==============================================================================

func _setup_signs() -> void:
	if not signs_container:
		return

	var sign_nodes = signs_container.get_children()
	for i in range(sign_nodes.size()):
		var sign_node = sign_nodes[i]
		if i < sign_phrases.size():
			if "text" in sign_node:
				sign_node.text = sign_phrases[i]

		# Placas que ficaram na floresta: vão pra frente da primeira fileira,
		# viradas pra estrada, e perdem o poste (ficam grudadas na árvore)
		if sign_node is Node3D:
			var gx: float = sign_node.global_position.x
			if absf(gx) > 4.0:
				var lado: float = signf(gx)
				var pos: Vector3 = sign_node.global_position
				pos.x = lado * 5.9
				pos.y = clampf(pos.y, 1.5, 2.2)
				sign_node.global_position = pos
				sign_node.rotation.y = -lado * PI / 2.0
				print("[PLACA] filhos de ", sign_node.name, ": ", sign_node.get_children().map(func(c): return c.name))
				_remover_pe_da_placa(sign_node)

func _remover_pe_da_placa(no: Node) -> void:
	for filho in no.get_children():
		var nome: String = String(filho.name).to_lower()
		if nome.contains("post") or nome.contains("pole") or nome.contains("stand") or nome.contains("leg"):
			filho.queue_free()
		else:
			_remover_pe_da_placa(filho)

# ==============================================================================
# OLHOS ALEATÓRIOS NA BORDA DA FLORESTA (CLIENT-SIDE / LOCAL, SEM SINCRONIZAR)
# ==============================================================================

func _run_eyes_loop() -> void:
	# Aguarda um frame para garantir que a câmera local foi criada
	await get_tree().process_frame
	while is_inside_tree():
		var delay: float = randf_range(eyes_min_interval, eyes_max_interval)
		await get_tree().create_timer(delay).timeout
		if not is_inside_tree():
			return

		var cam = get_viewport().get_camera_3d()
		if not cam:
			continue

		# Sorteia o ponto principal dentro do campo de visão da câmera
		var point_a = _pick_eye_point(cam, Vector3.ZERO)
		if point_a == Vector3.ZERO:
			continue

		# 40% de chance de tocar um sussurro 3D no ponto antes/junto dos olhos
		if randf() < whisper_chance:
			_play_whisper_at(point_a)

		# Cria os olhos nesse ponto (sem await, para o segundo par poder ser paralelo)
		_spawn_eye_pair(cam, point_a)

		# 30% de chance de um segundo par com 0,5 a 1,5 s de atraso
		if randf() < double_eyes_chance:
			_spawn_delayed_second_pair(cam, point_a)

func _spawn_delayed_second_pair(cam: Camera3D, exclude_pos: Vector3) -> void:
	# Executa em paralelo (sem bloquear o loop principal)
	var delay = randf_range(0.5, 1.5)
	await get_tree().create_timer(delay).timeout
	if not is_inside_tree():
		return
	var cam2 = get_viewport().get_camera_3d()
	if not cam2:
		return
	var point_b = _pick_eye_point(cam2, exclude_pos)
	if point_b != Vector3.ZERO:
		_spawn_eye_pair(cam2, point_b)

func _pick_eye_point(cam: Camera3D, exclude_near: Vector3) -> Vector3:
	# Tenta até 8 vezes sortear um ponto válido na borda da floresta
	for _attempt in range(8):
		# Escolhe lado Oeste (X negativo) ou Leste (X positivo) aleatoriamente
		var side_x: float = -1.0 if randf() < 0.5 else 1.0
		# Profundidade dentro da floresta: 1 a 6 m além da borda da estrada (X=±3 m)
		var depth = randf_range(eyes_forest_depth_min, eyes_forest_depth_max)
		var pos_x = side_x * (3.0 + depth)
		# Posição Z ao longo da estrada (Z 36 a 92)
		var pos_z = randf_range(36.0, 92.0)
		var pos_y = randf_range(eyes_height_min, eyes_height_max)
		var candidate = Vector3(pos_x, pos_y, pos_z)

		# Rejeita pontos em cima ou dentro da estrada (|X| < 3.5 m)
		if abs(candidate.x) < 3.5:
			continue

		# Verifica distância à câmera
		var dist = cam.global_position.distance_to(candidate)
		if dist < eyes_min_distance or dist > eyes_max_distance:
			continue

		# Verifica se está dentro do campo de visão da câmera
		var to_point = (candidate - cam.global_position).normalized()
		var cam_forward = -cam.global_transform.basis.z
		var angle_deg = rad_to_deg(cam_forward.angle_to(to_point))
		if angle_deg > eyes_fov_half_deg:
			continue

		# Rejeita se muito próximo de outro par de olhos ativo (< 3 m)
		var too_close = false
		for active_pos in _active_eye_positions:
			if candidate.distance_to(active_pos) < 3.0:
				too_close = true
				break
		if too_close:
			continue

		# Rejeita se igual ao ponto anterior excluído (< 4 m)
		if exclude_near != Vector3.ZERO and candidate.distance_to(exclude_near) < 4.0:
			continue

		return candidate

	return Vector3.ZERO  # Falhou em todos os 8 tentativas

func _spawn_eye_pair(cam: Camera3D, world_pos: Vector3) -> void:
	if not eyes_container:
		return

	# Registra posição ativa para evitar sobreposição
	_active_eye_positions.append(world_pos)

	# --- Cria o nó raiz do par ---
	var pair_root = Node3D.new()
	eyes_container.add_child(pair_root)
	pair_root.global_position = world_pos

	# Vira os olhos sempre em direção à câmera
	pair_root.look_at(cam.global_position, Vector3.UP)

	# --- Dois olhos em amêndoa com fenda e halo (scripts/olhos.gd) ---
	var cor_olho := Color(1.0, 0.08, 0.02) if randf() < 0.7 else Color(0.95, 0.75, 0.1)
	for lado in [-1.0, 1.0]:
		var olho := Olhos.criar(cor_olho, 0.05)
		olho.position = Vector3(0.12 * lado, 0.0, 0.0)
		olho.rotation.z = -0.18 * lado  # canto de fora mais alto: cara de raiva
		pair_root.add_child(olho)

	# --- Aparecimento rápido via Tween (0.2 s) ---
	pair_root.scale = Vector3.ZERO
	var tween_in = create_tween()
	tween_in.tween_property(pair_root, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween_in.finished

	# --- Permanência de 1 a 2 s, monitorando susto ---
	var stay_time = randf_range(1.0, 2.0)
	var elapsed = 0.0
	var step = 0.05
	var scared_away = false

	while elapsed < stay_time and is_instance_valid(pair_root):
		await get_tree().create_timer(step).timeout
		elapsed += step

		var current_cam = get_viewport().get_camera_3d()
		if not current_cam:
			break

		var to_pair = pair_root.global_position - current_cam.global_position
		var dist_now = to_pair.length()
		var angle_now = rad_to_deg((-current_cam.global_transform.basis.z).angle_to(to_pair.normalized()))

		# Susto: jogador chegou perto E olhou direto
		if dist_now < eyes_scare_distance and angle_now < eyes_scare_angle_deg:
			scared_away = true
			break

	if not is_instance_valid(pair_root):
		_active_eye_positions.erase(world_pos)
		return

	# --- Piscada (achatamento vertical por ~0.1 s) se não foi assustado ---
	if not scared_away:
		var tween_blink = create_tween()
		tween_blink.tween_property(pair_root, "scale:y", 0.08, 0.08).set_trans(Tween.TRANS_SINE)
		tween_blink.tween_property(pair_root, "scale:y", 1.0, 0.08).set_trans(Tween.TRANS_SINE)
		await tween_blink.finished
		# Pequena pausa após piscada
		await get_tree().create_timer(0.15).timeout

	# --- Desaparecimento ---
	if is_instance_valid(pair_root):
		var tween_out = create_tween()
		tween_out.tween_property(pair_root, "scale", Vector3.ZERO, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tween_out.finished

	_active_eye_positions.erase(world_pos)
	if is_instance_valid(pair_root):
		pair_root.queue_free()

func _play_whisper_at(world_pos: Vector3) -> void:
	# Cria um AudioStreamPlayer3D temporário para o sussurro 3D posicionado na floresta
	var asp = AudioStreamPlayer3D.new()
	asp.stream = SoundBank.get_sound("sussurro")
	asp.unit_size = 4.0
	asp.max_distance = 32.0
	asp.pitch_scale = randf_range(0.88, 1.18)
	asp.volume_db = randf_range(-3.0, 1.0)   # sussurro_N.ogg ficou 5 dB mais baixo
	eyes_container.add_child(asp)
	asp.global_position = world_pos
	asp.play()
	# Remove o player depois que o som terminar (máx 3 s)
	await get_tree().create_timer(3.0).timeout
	if is_instance_valid(asp):
		asp.queue_free()

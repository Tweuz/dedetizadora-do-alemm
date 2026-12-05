extends Node3D

# ==============================================================================
# DETALHES DA CAPELA (só visual, determinístico; criado por mapa_expansao)
# ==============================================================================
# Candelabros, toalha do altar, cálice, púlpito, confessionário, meias-colunas
# com capitel e friso, quadros da Via-Sacra, crucifixos, pias de água benta,
# livros nos bancos, teias, rachaduras e manchas (decals).
# Peças grandes com colisão (púlpito, confessionário) ficam em `cap` (dentro da
# navegação); o resto fica aqui (fora da navegação, o padre não liga).
# Capela: x -7..7 (face interna ±6.75), z -45.75 (altar) .. -20.25 (porta).

var mapa = null               # mapa_expansao (helpers _caixa, _mat, _modelo, _colisor...)
var cap: Node3D = null        # nó Capela (dentro da NavigationRegion3D)

const XI := 6.75              # face interna das paredes laterais
const Z_FUNDO := -45.73       # face interna da parede do altar
const Z_PORTA := -20.27       # face interna da parede da porta
const PILARES_Z := [-21.6, -26.25, -30.75, -35.25, -39.75, -44.4]

var _decal_cache: Dictionary = {}

func _ready() -> void:
	if mapa == null or cap == null:
		return
	_candelabros()
	_altar()
	_pulpito()
	_confessionario()
	_colunas_e_friso()
	_quadros_e_crucifixos()
	_agua_benta()
	_livros_nos_bancos()
	_teias()
	_sujeira()

# ------------------------------------------------------------------------------
# Ajudantes
# ------------------------------------------------------------------------------
func _quad(pai: Node3D, tex: Texture2D, tam: Vector2, pos: Vector3, giro_y: float, alfa: bool = false, brilho: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = tam
	mi.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 1.0
	if alfa:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.35
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if brilho > 0.0:
		m.emission_enabled = true
		m.emission_texture = tex
		m.emission_energy_multiplier = brilho
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = giro_y
	pai.add_child(mi)
	return mi

func _chama(pai: Node3D, pos: Vector3, raio: float = 0.035) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = raio
	sm.height = raio * 2.6
	sm.radial_segments = 6
	sm.rings = 3
	mi.mesh = sm
	mi.material_override = mapa._mat_cor(Color(1.0, 0.68, 0.25), 3.0)
	mi.position = pos
	pai.add_child(mi)

func _decal(tex_nome: String, pos: Vector3, tam: Vector3, rot: Vector3, mod: Color = Color.WHITE) -> void:
	var t: Texture2D = mapa._tex_capela(tex_nome)
	if t == null:
		return
	var d := Decal.new()
	d.texture_albedo = t
	d.size = tam
	d.position = pos
	d.rotation = rot
	d.modulate = mod
	d.cull_mask = 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = 18.0
	d.distance_fade_length = 4.0
	add_child(d)

# ------------------------------------------------------------------------------
# Candelabros de pé (pilar + castiçal de 3 velas + luz quente)
# ------------------------------------------------------------------------------
func _candelabros() -> void:
	for p in [Vector3(-2.6, 0, -41.0), Vector3(2.6, 0, -41.0), Vector3(-1.6, 0, -32.0), Vector3(1.6, 0, -32.0)]:
		var base: Node3D = mapa._modelo(self, "pillar-small", p, 1.7)
		var topo_y: float = 0.76 * 1.7
		if base == null:
			mapa._vela(self, p, 1.0)
			continue
		mapa._modelo(self, "candle-multiple", p + Vector3(0, topo_y, 0), 2.0)
		# chamas das três velas (o modelo tem a vela, a chama é nossa)
		for o in [Vector3(0.0, 0.42, 0.0), Vector3(-0.13, 0.33, 0.08), Vector3(0.12, 0.3, -0.09)]:
			_chama(self, p + Vector3(0, topo_y, 0) + o, 0.03)
		var luz := OmniLight3D.new()
		luz.light_color = Color(1.0, 0.65, 0.3)
		luz.light_energy = 0.75
		luz.omni_range = 4.5
		luz.position = p + Vector3(0, topo_y + 0.4, 0)
		add_child(luz)

# ------------------------------------------------------------------------------
# Altar: toalha (tampo + pano da frente), cálice
# ------------------------------------------------------------------------------
func _altar() -> void:
	var tex: Texture2D = mapa._tex_capela("toalha")
	var pano: Material
	if tex:
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.albedo_color = Color(0.4, 0.38, 0.36)
		m.roughness = 1.0
		pano = m
		# pano da frente (cai do tampo até 0,35 m)
		var q := _quad(self, tex, Vector2(2.5, 0.75), Vector3(0, 0.74, -42.735), 0.0)
		q.material_override = m
	else:
		pano = mapa._mat_cor(Color(0.45, 0.42, 0.38))
	mapa._caixa(self, Vector3(0, 1.112, -43.3), Vector3(2.95, 0.025, 1.18), pano, false)
	mapa._modelo(self, "detail-chalice", Vector3(0.5, 1.125, -43.6), 1.6)

# ------------------------------------------------------------------------------
# Púlpito (lado leste, na frente do altar). Com colisão, dentro da navegação.
# ------------------------------------------------------------------------------
func _pulpito() -> void:
	var raiz := Node3D.new()
	raiz.name = "Pulpito"
	raiz.position = Vector3(4.9, 0, -42.3)
	raiz.rotation.y = deg_to_rad(-35.0)   # virado para os bancos
	cap.add_child(raiz)
	var madeira: Material = mapa._mat("lambri", 1.0, Color(0.85, 0.8, 0.75))
	var escura: Material = mapa._mat("madeira", 1.0, Color(0.7, 0.62, 0.58))
	mapa._colisor(raiz, Vector3(0, 0.6, 0), Vector3(1.0, 1.2, 0.9))
	mapa._caixa(raiz, Vector3(0, 0.05, 0), Vector3(1.15, 0.1, 1.0), escura, false)         # base
	mapa._caixa(raiz, Vector3(0, 0.6, 0), Vector3(0.95, 1.0, 0.85), madeira, false)        # corpo
	mapa._caixa(raiz, Vector3(0, 1.12, 0), Vector3(1.08, 0.06, 0.98), escura, false)       # moldura de cima
	# painéis em relevo na frente (+z local)
	for px in [-0.27, 0.0, 0.27]:
		mapa._caixa(raiz, Vector3(px, 0.62, 0.43), Vector3(0.2, 0.62, 0.03), escura, false)
	# estante inclinada com livro aberto
	var est: Node3D = mapa._caixa(raiz, Vector3(0, 1.22, -0.05), Vector3(0.6, 0.04, 0.42), escura, false)
	est.rotation.x = deg_to_rad(18.0)
	var livro: Node3D = mapa._caixa(raiz, Vector3(0, 1.26, -0.04), Vector3(0.44, 0.03, 0.3), mapa._mat_cor(Color(0.55, 0.5, 0.42)), false)
	livro.rotation.x = deg_to_rad(18.0)
	mapa._caixa(raiz, Vector3(0, 1.275, -0.04), Vector3(0.015, 0.012, 0.3), mapa._mat_cor(Color(0.3, 0.05, 0.05)), false)

# ------------------------------------------------------------------------------
# Confessionário (canto sudeste, encostado na parede da porta). Com colisão.
# ------------------------------------------------------------------------------
func _confessionario() -> void:
	var raiz := Node3D.new()
	raiz.name = "Confessionario"
	raiz.position = Vector3(5.45, 0, -20.85)
	cap.add_child(raiz)
	var madeira: Material = mapa._mat("lambri", 1.0, Color(0.75, 0.68, 0.62))
	var escura: Material = mapa._mat("madeira", 1.0, Color(0.6, 0.52, 0.48))
	var tam := Vector3(2.4, 2.3, 1.0)
	mapa._colisor(raiz, Vector3(0, tam.y / 2.0, 0), tam)
	mapa._caixa(raiz, Vector3(0, tam.y / 2.0, 0), tam, madeira, false)
	mapa._caixa(raiz, Vector3(0, tam.y + 0.06, 0), Vector3(tam.x + 0.16, 0.12, tam.z + 0.14), escura, false)   # cornija
	# frontão com cruz
	mapa._caixa(raiz, Vector3(0, tam.y + 0.3, -0.05), Vector3(0.7, 0.36, 0.08), escura, false)
	mapa._caixa(raiz, Vector3(0, tam.y + 0.7, -0.05), Vector3(0.06, 0.42, 0.06), escura, false)
	mapa._caixa(raiz, Vector3(0, tam.y + 0.78, -0.05), Vector3(0.26, 0.06, 0.06), escura, false)
	# duas portinhas (lado -z = para dentro da nave), cortina escura no meio, grade
	for dx in [-0.72, 0.72]:
		mapa._caixa(raiz, Vector3(dx, 1.05, -0.51), Vector3(0.7, 1.75, 0.04), escura, false)
		mapa._caixa(raiz, Vector3(dx + (0.25 if dx < 0 else -0.25), 1.05, -0.54), Vector3(0.04, 0.12, 0.04), mapa._mat_cor(Color(0.35, 0.28, 0.12)), false)
	mapa._caixa(raiz, Vector3(0, 1.0, -0.51), Vector3(0.55, 1.85, 0.03), mapa._mat_cor(Color(0.13, 0.03, 0.04)), false)
	for gy in [1.5, 1.62, 1.74]:
		mapa._caixa(raiz, Vector3(0, gy, -0.54), Vector3(0.36, 0.025, 0.02), mapa._mat_cor(Color(0.08, 0.08, 0.09)), false)

# ------------------------------------------------------------------------------
# Meias-colunas de pedra nas paredes (entre os vitrais) + capitel + friso no alto
# Só visual (fora da navegação). Ficam rasas (0,16 m) para não fechar o corredor leste.
# ------------------------------------------------------------------------------
func _colunas_e_friso() -> void:
	var pedra: Material = mapa._mat("pedra", 1.5, Color(0.95, 0.93, 0.9))
	var capitel: Material = mapa._mat("pedra", 1.0, Color(0.75, 0.73, 0.7))
	for lado in [-1.0, 1.0]:
		var x: float = lado * (XI - 0.08)
		for z in PILARES_Z:
			mapa._caixa(self, Vector3(x, 2.85, z), Vector3(0.16, 5.5, 0.42), pedra, false)
			mapa._caixa(self, Vector3(lado * (XI - 0.12), 0.12, z), Vector3(0.24, 0.24, 0.56), capitel, false)   # base
			mapa._caixa(self, Vector3(lado * (XI - 0.14), 5.6, z), Vector3(0.28, 0.2, 0.6), capitel, false)    # capitel
		# friso contínuo no alto da parede
		mapa._caixa(self, Vector3(lado * (XI - 0.1), 5.82, -33.0), Vector3(0.2, 0.16, 25.4), capitel, false)
	# arcos (meio-ponto) feitos de 5 pedras sobre cada vitral
	for lado in [-1.0, 1.0]:
		for jz in [-28.5, -33.0, -37.5, -42.0]:
			for k in range(5):
				var a: float = PI * (0.1 + 0.8 * k / 4.0)
				var p := Vector3(lado * (XI - 0.05), 4.4 + sin(a) * 0.55, jz + cos(a) * 1.0)
				var bloco: Node3D = mapa._caixa(self, p, Vector3(0.1, 0.18, 0.42), capitel, false)
				bloco.rotation.x = -(a - PI / 2.0)

# ------------------------------------------------------------------------------
# Via-Sacra (quadros) nas paredes, crucifixos dos lados da rosácea
# ------------------------------------------------------------------------------
func _quadros_e_crucifixos() -> void:
	var zs := [-24.0, -26.25, -30.75, -35.25, -39.75]
	var n: int = 0
	for lado in [-1.0, 1.0]:
		for z in zs:
			var t: Texture2D = mapa._tex_capela("quadro_%d" % (n % 4))
			n += 1
			if t == null:
				continue
			# Fica ao lado da coluna (a coluna ocupa o meio do vão)
			var zz: float = z + (0.85 if z != -24.0 else 0.0)
			_quad(self, t, Vector2(0.5, 0.66), Vector3(lado * (XI - 0.03), 1.95, zz), -lado * PI / 2.0)
	for cx in [-4.6, 4.6]:
		mapa._modelo(self, "cross-wood", Vector3(cx, 1.9, Z_FUNDO + 0.06), 0.75)

# ------------------------------------------------------------------------------
# Pias de água benta perto da porta
# ------------------------------------------------------------------------------
func _agua_benta() -> void:
	for x in [-2.7, 2.7]:
		var p := Vector3(x, 0, -21.0)
		if mapa._modelo(self, "pillar-small", p, 1.25) == null:
			continue
		# a tigela do kit tem o pivô na borda (x -0.2..0): centraliza
		mapa._modelo(self, "detail-bowl", p + Vector3(0.24, 0.95, -0.24), 2.4)
		# água escura
		var agua := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.17
		cm.bottom_radius = 0.17
		cm.height = 0.01
		cm.radial_segments = 10
		agua.mesh = cm
		var ma := StandardMaterial3D.new()
		ma.albedo_color = Color(0.05, 0.07, 0.09)
		ma.roughness = 0.05
		ma.metallic_specular = 1.0
		agua.material_override = ma
		agua.position = p + Vector3(0, 1.21, 0)
		add_child(agua)
		mapa._colisor(self, p + Vector3(0, 0.6, 0), Vector3(0.35, 1.2, 0.35))

# ------------------------------------------------------------------------------
# Bíblias/livros esquecidos nos bancos
# ------------------------------------------------------------------------------
func _livros_nos_bancos() -> void:
	var cores := [Color(0.25, 0.05, 0.05), Color(0.1, 0.08, 0.06), Color(0.12, 0.1, 0.16), Color(0.3, 0.22, 0.12)]
	var lugares := [[-5.4, 0], [-3.1, 1], [2.8, 2], [-4.6, 3], [4.6, 3], [-2.6, 5], [3.4, 4], [-5.6, 2]]
	var k: int = 0
	for l in lugares:
		var z: float = -27.0 - float(l[1]) * 2.4 - 0.05
		var livro: Node3D = mapa._caixa(self, Vector3(l[0], 0.51, z), Vector3(0.17, 0.05, 0.23), mapa._mat_cor(cores[k % 4]), false)
		livro.rotation.y = 0.3 + k * 0.7
		# páginas (borda clara)
		mapa._caixa(livro, Vector3(0.01, 0, 0), Vector3(0.16, 0.035, 0.22), mapa._mat_cor(Color(0.6, 0.56, 0.45)), false)
		k += 1

# ------------------------------------------------------------------------------
# Teias nos cantos altos e entre as vigas
# ------------------------------------------------------------------------------
func _teias() -> void:
	var t: Texture2D = mapa._tex_capela("teia")
	if t == null:
		return
	# [posição, giro_y]  (o canto da textura (0,0) fica no canto da parede)
	var cantos := [
		[Vector3(-XI + 0.5, 5.5, Z_FUNDO + 0.5), PI * 0.25],
		[Vector3(XI - 0.5, 5.5, Z_FUNDO + 0.5), -PI * 0.25],
		[Vector3(-XI + 0.5, 5.5, Z_PORTA - 0.5), PI * 0.75],
		[Vector3(XI - 0.5, 5.5, Z_PORTA - 0.5), -PI * 0.75],
		[Vector3(-XI + 0.45, 0.45, -44.9), PI * 0.25],
		[Vector3(XI - 0.45, 0.45, -24.0), -PI * 0.75],
	]
	for c in cantos:
		var q := _quad(self, t, Vector2(1.4, 1.4), c[0], c[1], true)
		q.material_override.albedo_color = Color(0.55, 0.55, 0.6, 1.0)
	# entre vigas do teto (horizontais)
	for z in [-30.0, -36.5, -41.0]:
		var q2 := _quad(self, t, Vector2(1.6, 1.6), Vector3(-3.0 if int(z) % 2 == 0 else 3.5, 6.02, z), 0.0, true)
		q2.rotation.x = -PI / 2.0
		q2.material_override.albedo_color = Color(0.5, 0.5, 0.55, 1.0)

# ------------------------------------------------------------------------------
# Rachaduras nas paredes e manchas no chão (decals: projeção, custo baixo)
# ------------------------------------------------------------------------------
func _sujeira() -> void:
	# Paredes laterais: decal deitado na parede (eixo -Y local aponta para a parede)
	var rach := [[-1.0, 3.2, -24.6], [1.0, 2.6, -31.8], [-1.0, 1.6, -40.6], [1.0, 4.7, -44.0], [-1.0, 5.0, -35.0]]
	for r in rach:
		var lado: float = r[0]
		_decal("rachadura", Vector3(lado * XI, r[1], r[2]), Vector3(1.4, 0.5, 1.6),
			Vector3(0, 0, lado * PI / 2.0), Color(1, 1, 1, 0.9))
	_decal("rachadura", Vector3(-3.5, 3.4, Z_FUNDO), Vector3(1.6, 0.5, 1.8), Vector3(PI / 2.0, 0, 0))
	# Chão
	var manchas := [[0.0, -22.5, 2.6], [-0.4, -34.5, 1.6], [0.6, -40.2, 2.0], [-5.6, -44.2, 2.4], [5.6, -26.0, 1.8], [1.5, -28.0, 1.2]]
	for m in manchas:
		_decal("mancha", Vector3(m[0], 0.05, m[1]), Vector3(m[2], 0.6, m[2] * 0.8), Vector3(0, float(m[1]) * 0.7, 0), Color(1, 1, 1, 0.85))

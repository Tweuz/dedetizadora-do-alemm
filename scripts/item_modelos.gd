extends RefCounted

# ==============================================================================
# MODELOS DOS ITENS (low poly, estilo PS1, feitos por código)
# ==============================================================================
# Uso: var n: Node3D = ItemModelos.construir("chave_cela")
# Devolve um Node3D com a base no y 0 (deitado no chão). Pode ser usado também
# no item da mão (player.gd, `_setup_held_item`): é só pôr o nó no held_pivot.
# O visual depende só do id: soltar o item (G) não muda mais a cor.
#
# Ids: chave_cela, chave_subsolo, chave_cripta, pe_de_cabra, arma, bala, seringa,
#      livro, extra, pertence_1..5 (aliança, chapéu, medalhão, relógio, boneco).
#      Qualquer outro id vira uma trouxinha de pano com a cor do item.

const Texturas := preload("res://scripts/texturas.gd")

static var _mats: Dictionary = {}

# Cor da etiqueta de cada chave (ajuda a diferenciar no escuro)
const COR_ETIQUETA := {
	"chave_cela": Color(0.85, 0.5, 0.1),
	"chave_subsolo": Color(0.15, 0.65, 0.8),
	"chave_cripta": Color(0.85, 0.8, 0.15),
}

static func construir(item_id: String, cor: Color = Color(0.6, 0.6, 0.6)) -> Node3D:
	var n := Node3D.new()
	n.name = "Modelo"
	if item_id.begins_with("chave"):
		var k := Node3D.new()
		k.scale = Vector3.ONE * 0.8
		n.add_child(k)
		_chave(k, COR_ETIQUETA.get(item_id, cor))
	else:
		match item_id:
			"pe_de_cabra": _pe_de_cabra(n)
			"arma": _revolver(n)
			"bala": _balas(n)
			"seringa": _seringa(n)
			"livro": _livro(n)
			"pilha": _pilha(n)
			"extra": _quebrado(n)
			"pertence_1": _alianca(n)
			"pertence_2": _chapeu(n)
			"pertence_3": _medalhao(n)
			"pertence_4": _relogio(n)
			"pertence_5": _boneco(n)
			_: _trouxa(n, cor)
	return n

# ------------------------------------------------------------------------------
# Materiais
# ------------------------------------------------------------------------------
static func _cor(c: Color, rug: float = 0.85, metal: float = 0.0, brilho: float = 0.0) -> StandardMaterial3D:
	var k := "c%s_%s_%s_%s" % [c.to_html(), rug, metal, brilho]
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rug
	m.metallic = metal
	if brilho > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = brilho
	_mats[k] = m
	return m

static func _tex(tipo: String, tint: Color, escala: float) -> StandardMaterial3D:
	var k := "t%s_%s_%s" % [tipo, tint.to_html(), escala]
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.roughness = 0.8
	if Texturas.aplicar(m, tipo, escala):
		m.albedo_color = tint
		# no item pequeno o triplanar do mundo fica estranho quando ele cai/gira: usa o do objeto
		m.uv1_world_triplanar = false
	else:
		m.albedo_color = tint * 0.6
	_mats[k] = m
	return m

static func _ferro(tint: Color = Color(0.55, 0.5, 0.48)) -> StandardMaterial3D:
	return _tex("ferro", tint, 0.25)

static func _madeira(tint: Color = Color(0.8, 0.7, 0.6)) -> StandardMaterial3D:
	return _tex("madeira", tint, 0.35)

# ------------------------------------------------------------------------------
# Formas
# ------------------------------------------------------------------------------
# Malhas iguais são criadas uma vez só e repartidas entre os itens (o sorteio na
# batida do portão monta ~25 itens no mesmo quadro)
static var _malhas := {}

static func _box(pai: Node3D, pos: Vector3, tam: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var k := "b%s" % tam
	if not _malhas.has(k):
		var bm := BoxMesh.new()
		bm.size = tam
		_malhas[k] = bm
	mi.mesh = _malhas[k]
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	pai.add_child(mi)
	return mi

static func _cil(pai: Node3D, pos: Vector3, r0: float, r1: float, alt: float, mat: Material, rot: Vector3 = Vector3.ZERO, lados: int = 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var k := "c%s_%s_%s_%d" % [r0, r1, alt, lados]
	if not _malhas.has(k):
		var cm := CylinderMesh.new()
		cm.bottom_radius = r0
		cm.top_radius = r1
		cm.height = alt
		cm.radial_segments = lados
		cm.rings = 0
		_malhas[k] = cm
	mi.mesh = _malhas[k]
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	pai.add_child(mi)
	return mi

static func _esfera(pai: Node3D, pos: Vector3, r: float, mat: Material, achata: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var k := "e%s_%s" % [r, achata]
	if not _malhas.has(k):
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * 2.0 * achata
		sm.radial_segments = 8
		sm.rings = 4
		_malhas[k] = sm
	mi.mesh = _malhas[k]
	mi.material_override = mat
	mi.position = pos
	pai.add_child(mi)
	return mi

static func _anel(pai: Node3D, pos: Vector3, r: float, grossura: float, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var k := "t%s_%s" % [r, grossura]
	if not _malhas.has(k):
		var tm := TorusMesh.new()
		tm.inner_radius = r - grossura
		tm.outer_radius = r + grossura
		tm.rings = 10
		tm.ring_segments = 4
		_malhas[k] = tm
	mi.mesh = _malhas[k]
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	pai.add_child(mi)
	return mi

# ------------------------------------------------------------------------------
# Itens
# ------------------------------------------------------------------------------

# Chave antiga grande, deitada, com etiqueta de pano colorida amarrada no anel
static func _chave(n: Node3D, etiqueta: Color) -> void:
	var f := _ferro(Color(0.75, 0.62, 0.5))
	_anel(n, Vector3(-0.17, 0.018, 0), 0.065, 0.016, f)
	_box(n, Vector3(0.04, 0.018, 0), Vector3(0.3, 0.026, 0.026), f)
	_box(n, Vector3(-0.09, 0.018, 0), Vector3(0.03, 0.04, 0.05), f)          # colarinho
	_box(n, Vector3(0.15, 0.018, 0.04), Vector3(0.025, 0.026, 0.07), f)      # dentes
	_box(n, Vector3(0.1, 0.018, 0.03), Vector3(0.025, 0.026, 0.05), f)
	_box(n, Vector3(0.18, 0.018, 0.035), Vector3(0.02, 0.026, 0.06), f)
	# etiqueta presa por um barbante
	_box(n, Vector3(-0.3, 0.006, -0.06), Vector3(0.1, 0.008, 0.07), _cor(etiqueta, 0.9, 0.0, 0.35), Vector3(0, 0.5, 0))
	_box(n, Vector3(-0.245, 0.01, -0.03), Vector3(0.06, 0.006, 0.006), _cor(Color(0.6, 0.55, 0.45)), Vector3(0, 0.6, 0))

static func _pe_de_cabra(n: Node3D) -> void:
	# aço cinza metálico; só o cabo tem uma faixa de fita vermelha (acha no escuro)
	var aco := _cor(Color(0.5, 0.53, 0.58), 0.4, 0.6)
	var fita := _cor(Color(0.6, 0.12, 0.1), 0.9)
	var f := _cor(Color(0.4, 0.42, 0.46), 0.5, 0.6)
	_box(n, Vector3(0.0, 0.025, 0), Vector3(0.62, 0.04, 0.04), aco)
	_box(n, Vector3(-0.2, 0.025, 0), Vector3(0.12, 0.046, 0.046), fita)
	# ponta curva (gancho) com unha bipartida
	_box(n, Vector3(0.35, 0.05, 0), Vector3(0.12, 0.04, 0.04), f, Vector3(0, 0, 0.7))
	_box(n, Vector3(0.39, 0.1, 0.012), Vector3(0.07, 0.025, 0.016), f, Vector3(0, 0, 1.6))
	_box(n, Vector3(0.39, 0.1, -0.012), Vector3(0.07, 0.025, 0.016), f, Vector3(0, 0, 1.6))
	# ponta chata do outro lado
	_box(n, Vector3(-0.34, 0.03, 0), Vector3(0.08, 0.018, 0.05), f, Vector3(0, 0, -0.25))

static func _revolver(n: Node3D) -> void:
	var aco := _ferro(Color(0.32, 0.31, 0.33))
	var cabo := _madeira(Color(0.42, 0.28, 0.2))
	var r := Node3D.new()
	r.rotation = Vector3(PI / 2.0, 0, 0)   # deitado de lado
	r.position = Vector3(0, 0.04, 0)
	n.add_child(r)
	_cil(r, Vector3(0.11, 0.06, 0), 0.016, 0.016, 0.15, aco, Vector3(0, 0, PI / 2.0), 6)      # cano
	_cil(r, Vector3(0.0, 0.06, 0), 0.042, 0.042, 0.07, aco, Vector3(0, 0, PI / 2.0), 6)      # tambor
	_box(r, Vector3(-0.04, 0.07, 0), Vector3(0.1, 0.06, 0.04), aco)                           # armação
	_box(r, Vector3(-0.09, 0.0, 0), Vector3(0.045, 0.12, 0.04), cabo, Vector3(0, 0, 0.35))     # coronha
	_box(r, Vector3(-0.075, 0.105, 0), Vector3(0.03, 0.025, 0.015), aco, Vector3(0, 0, -0.6)) # cão
	_anel(r, Vector3(-0.02, 0.015, 0), 0.025, 0.005, aco, Vector3(PI / 2.0, 0, 0))            # guarda-mato

static func _balas(n: Node3D) -> void:
	var latao := _cor(Color(0.75, 0.55, 0.2), 0.35, 0.8)
	var cobre := _cor(Color(0.6, 0.32, 0.18), 0.4, 0.8)
	# caixinha de papelão aberta com 6 cartuchos em pé
	var papel := _cor(Color(0.35, 0.28, 0.2))
	_box(n, Vector3(0, 0.02, 0), Vector3(0.16, 0.04, 0.11), papel)
	for i in range(6):
		var p := Vector3(-0.05 + (i % 3) * 0.05, 0.04, -0.025 + (i / 3) * 0.05)
		_cil(n, p + Vector3(0, 0.025, 0), 0.011, 0.011, 0.05, latao, Vector3.ZERO, 6)
		_cil(n, p + Vector3(0, 0.062, 0), 0.011, 0.004, 0.025, cobre, Vector3.ZERO, 6)
	# um cartucho caído do lado
	_cil(n, Vector3(0.13, 0.011, 0.03), 0.011, 0.011, 0.05, latao, Vector3(0, 0.4, PI / 2.0), 6)

static func _seringa(n: Node3D) -> void:
	var vidro := StandardMaterial3D.new()
	vidro.albedo_color = Color(0.4, 0.95, 0.5, 0.55)
	vidro.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vidro.emission_enabled = true
	vidro.emission = Color(0.3, 0.9, 0.4)
	vidro.emission_energy_multiplier = 0.4
	var metal := _cor(Color(0.7, 0.7, 0.72), 0.3, 0.9)
	var r := Node3D.new()
	r.rotation = Vector3(0, 0, PI / 2.0)
	r.position = Vector3(0, 0.025, 0)
	n.add_child(r)
	_cil(r, Vector3(0, 0, 0), 0.022, 0.022, 0.16, vidro, Vector3.ZERO, 8)
	_cil(r, Vector3(0, 0, 0), 0.016, 0.016, 0.12, _cor(Color(0.2, 0.8, 0.3), 0.6, 0.0, 0.5), Vector3.ZERO, 6)  # líquido
	_cil(r, Vector3(0, 0.11, 0), 0.008, 0.008, 0.08, metal, Vector3.ZERO, 4)    # êmbolo
	_cil(r, Vector3(0, 0.155, 0), 0.025, 0.025, 0.01, metal, Vector3.ZERO, 6)
	_box(r, Vector3(0, -0.08, 0), Vector3(0.06, 0.008, 0.02), metal)              # aba
	_cil(r, Vector3(0, -0.13, 0), 0.002, 0.002, 0.08, metal, Vector3.ZERO, 3)     # agulha

static func _pilha(n: Node3D) -> void:
	# duas pilhas grandes deitadas: corpo verde vivo, faixa amarela que brilha de leve (para achar no
	# escuro, a lanterna pega de longe) e a ponta de metal. (Visual: Claude Code, rodada 9)
	var corpo := _cor(Color(0.18, 0.75, 0.25), 0.35, 0.3, 0.0)
	var faixa := _cor(Color(1.0, 0.85, 0.2), 0.4, 0.0, 0.9)
	var ponta := _cor(Color(0.85, 0.85, 0.88), 0.25, 0.9, 0.0)
	for k in range(2):
		var z: float = -0.042 + 0.084 * k
		_cil(n, Vector3(0, 0.038, z), 0.036, 0.036, 0.18, corpo, Vector3(0, 0, PI / 2.0))
		_cil(n, Vector3(-0.03, 0.038, z), 0.037, 0.037, 0.04, faixa, Vector3(0, 0, PI / 2.0))
		_cil(n, Vector3(0.1, 0.038, z), 0.014, 0.014, 0.022, ponta, Vector3(0, 0, PI / 2.0))

static func _livro(n: Node3D) -> void:
	var capa := _cor(Color(0.35, 0.16, 0.06))
	_box(n, Vector3(0, 0.03, 0), Vector3(0.24, 0.06, 0.17), capa)
	_box(n, Vector3(0.008, 0.03, 0), Vector3(0.23, 0.048, 0.162), _cor(Color(0.75, 0.7, 0.58)))   # páginas
	_box(n, Vector3(-0.118, 0.03, 0), Vector3(0.012, 0.064, 0.172), capa)                          # lombada
	_box(n, Vector3(0.02, 0.061, 0), Vector3(0.08, 0.003, 0.02), _cor(Color(0.7, 0.55, 0.2), 0.4, 0.8))

# "Objeto quebrado": lampião velho caído, vidro rachado
static func _quebrado(n: Node3D) -> void:
	var f := _ferro(Color(0.4, 0.38, 0.36))
	var r := Node3D.new()
	r.rotation = Vector3(0, 0.3, PI / 2.0)
	r.position = Vector3(0, 0.08, 0)
	n.add_child(r)
	_box(r, Vector3(0, -0.11, 0), Vector3(0.14, 0.03, 0.14), f)
	_box(r, Vector3(0, 0.11, 0), Vector3(0.14, 0.03, 0.14), f)
	for c in [Vector2(-0.06, -0.06), Vector2(0.06, -0.06), Vector2(-0.06, 0.06)]:
		_box(r, Vector3(c.x, 0, c.y), Vector3(0.015, 0.22, 0.015), f)
	_cil(r, Vector3(0, 0.15, 0), 0.05, 0.02, 0.05, f, Vector3.ZERO, 4)
	_anel(r, Vector3(0, 0.19, 0), 0.04, 0.006, f, Vector3(PI / 2.0, 0, 0))
	# cacos de vidro no chão
	var vidro := _cor(Color(0.5, 0.55, 0.5), 0.2, 0.0)
	for i in range(4):
		_box(n, Vector3(0.14 + i * 0.03, 0.004, -0.06 + i * 0.04), Vector3(0.04, 0.004, 0.03), vidro, Vector3(0, i * 1.3, 0))

static func _alianca(n: Node3D) -> void:
	# caixinha de veludo aberta com a aliança
	var veludo := _cor(Color(0.35, 0.04, 0.06))
	_box(n, Vector3(0, 0.035, 0), Vector3(0.12, 0.07, 0.12), veludo)
	_box(n, Vector3(0, 0.1, -0.075), Vector3(0.12, 0.08, 0.03), veludo, Vector3(-0.5, 0, 0))   # tampa aberta
	_box(n, Vector3(0, 0.071, 0.01), Vector3(0.1, 0.004, 0.08), _cor(Color(0.15, 0.02, 0.03)))
	_anel(n, Vector3(0, 0.09, 0.015), 0.028, 0.006, _cor(Color(0.95, 0.75, 0.3), 0.25, 1.0, 0.3), Vector3(PI / 2.0, 0, 0))

static func _chapeu(n: Node3D) -> void:
	var feltro := _cor(Color(0.16, 0.13, 0.11))
	_cil(n, Vector3(0, 0.006, 0), 0.19, 0.19, 0.012, feltro, Vector3(0.08, 0, 0), 10)     # aba (meio torta)
	_cil(n, Vector3(0, 0.075, 0), 0.105, 0.095, 0.13, feltro, Vector3.ZERO, 10)          # copa
	_cil(n, Vector3(0, 0.03, 0), 0.108, 0.108, 0.03, _cor(Color(0.08, 0.05, 0.04)), Vector3.ZERO, 10)  # fita
	_box(n, Vector3(0, 0.142, 0), Vector3(0.12, 0.02, 0.03), feltro)                      # vinco

static func _medalhao(n: Node3D) -> void:
	var ouro := _cor(Color(0.85, 0.65, 0.28), 0.3, 1.0, 0.25)
	_cil(n, Vector3(0, 0.008, 0), 0.05, 0.05, 0.016, ouro, Vector3.ZERO, 10)
	_cil(n, Vector3(0, 0.017, 0), 0.036, 0.036, 0.004, _cor(Color(0.4, 0.3, 0.15), 0.5, 0.6), Vector3.ZERO, 10)
	_anel(n, Vector3(0, 0.008, -0.058), 0.012, 0.003, ouro, Vector3(0, 0, 0))
	# corrente largada em curva
	for i in range(14):
		var a: float = -1.2 + i * 0.32
		_anel(n, Vector3(sin(a) * 0.11, 0.004, -0.13 + cos(a) * 0.06), 0.007, 0.002, ouro, Vector3(0, a + float(i % 2) * 1.2, PI / 2.0 * float(i % 2)))

static func _relogio(n: Node3D) -> void:
	var prata := _cor(Color(0.75, 0.73, 0.7), 0.3, 1.0, 0.2)
	_cil(n, Vector3(0, 0.012, 0), 0.055, 0.055, 0.024, prata, Vector3.ZERO, 12)
	_cil(n, Vector3(0, 0.025, 0), 0.046, 0.046, 0.004, _cor(Color(0.85, 0.82, 0.72)), Vector3.ZERO, 12)   # mostrador
	var pont := _cor(Color(0.05, 0.05, 0.05))
	_box(n, Vector3(0.012, 0.028, 0), Vector3(0.03, 0.002, 0.004), pont, Vector3(0, 0.4, 0))
	_box(n, Vector3(0, 0.028, -0.015), Vector3(0.004, 0.002, 0.035), pont)
	_cil(n, Vector3(0, 0.012, -0.064), 0.009, 0.009, 0.014, prata, Vector3(PI / 2.0, 0, 0), 6)            # coroa
	_anel(n, Vector3(0, 0.012, -0.08), 0.012, 0.003, prata, Vector3(0, 0, PI / 2.0))
	# vidro rachado
	_box(n, Vector3(-0.01, 0.0285, 0.01), Vector3(0.05, 0.001, 0.002), _cor(Color(0.9, 0.9, 0.9)), Vector3(0, -0.7, 0))

static func _boneco(n: Node3D) -> void:
	# boneca de pano sentada, encardida, um olho de botão só
	var pano := _cor(Color(0.55, 0.42, 0.34))
	var vestido := _cor(Color(0.4, 0.12, 0.12))
	_esfera(n, Vector3(0, 0.07, 0), 0.06, vestido, 1.1)                 # corpo
	_esfera(n, Vector3(0, 0.17, 0), 0.055, pano)                        # cabeça
	_esfera(n, Vector3(-0.02, 0.18, 0.05), 0.01, _cor(Color(0.02, 0.02, 0.02)))   # botão
	_box(n, Vector3(0.02, 0.18, 0.052), Vector3(0.018, 0.003, 0.003), _cor(Color(0.1, 0.05, 0.05)), Vector3(0, 0, 0.7))  # X costurado
	_box(n, Vector3(0.02, 0.18, 0.052), Vector3(0.018, 0.003, 0.003), _cor(Color(0.1, 0.05, 0.05)), Vector3(0, 0, -0.7))
	_box(n, Vector3(0, 0.215, 0), Vector3(0.12, 0.03, 0.09), _cor(Color(0.3, 0.15, 0.08)))   # cabelo de lã
	for lado in [-1.0, 1.0]:
		_cil(n, Vector3(lado * 0.075, 0.09, 0.01), 0.016, 0.014, 0.1, pano, Vector3(0.3, 0, lado * 0.9), 5)    # braços
		_cil(n, Vector3(lado * 0.03, 0.02, 0.07), 0.018, 0.016, 0.11, pano, Vector3(PI / 2.0, 0, 0), 5)        # pernas

static func _trouxa(n: Node3D, cor: Color) -> void:
	var pano := _cor(cor * 0.7)
	_esfera(n, Vector3(0, 0.06, 0), 0.1, pano, 0.65)
	_box(n, Vector3(0, 0.12, 0), Vector3(0.05, 0.04, 0.05), pano, Vector3(0, 0.6, 0.3))
	_box(n, Vector3(0, 0.1, 0), Vector3(0.02, 0.02, 0.2), _cor(Color(0.5, 0.45, 0.35)))

extends Node3D
# ==============================================================================
# CORPO DO JOGADOR (nó "Corpo" no player.tscn; o player.gd não muda)
# ==============================================================================
# Cada jogador aparece para os outros como um dedetizador (macacão escuro, máscara de
# gás, botas), em vez da cápsula. Modelo: "character-keeper" do Graveyard Kit do Kenney
# (CC0), com proporções ajustadas por código e o colormap repintado (5 variações).
# - Variação: vem do id do peer (nome do nó do player), com a mesma conta em todos os
#   PCs (cor_do_jogador: sem repetir cor entre os jogadores) -> o amigo vê o meu igual ao que eu vejo dele. Nada de rede.
# - O próprio jogador não vê o próprio corpo (só a sombra).
# - Animação pela velocidade (parado, andando, correndo; agachado se a cabeça baixar).
# - Lanterna na mão quando a lanterna dele está ligada (a luz em si é a do player).
# - Item na mão: o item escolhido vai num MultiplayerSynchronizer pequeno deste nó
#   (o player.gd não sincroniza qual slot está na mão).

const ItemModelos := preload("res://scripts/item_modelos.gd")
const MODELO := preload("res://assets/modelos/jogador/character-keeper.glb")
const CORES := [
	preload("res://assets/modelos/jogador/colormap_dedetizador_0_cinza.png"),
	preload("res://assets/modelos/jogador/colormap_dedetizador_1_oliva.png"),
	preload("res://assets/modelos/jogador/colormap_dedetizador_2_marinho.png"),
	preload("res://assets/modelos/jogador/colormap_dedetizador_3_caqui.png"),
	preload("res://assets/modelos/jogador/colormap_dedetizador_4_laranja.png"),
]

const ALTURA := 1.74            # altura final do boneco (a cápsula tem 1,8)
# Proporção (o original é cabeçudo: cabeça = metade da altura)
const ESC_CABECA := 0.58
const ESC_TRONCO_Y := 1.45
const ESC_PERNA_Y := 1.75
const VEL_ANDAR := 0.35         # m/s: abaixo disso, parado
const VEL_CORRER := 4.6         # m/s: acima disso, correndo (o player corre a ~6)
const CABECA_AGACHADO := 1.3    # se a cabeça do player descer abaixo disto: agachado

# O jogador VÊ o próprio corpo (pescoço para baixo) ao olhar pra baixo; a cabeça/máscara some e o boneco
# recua um pouco para a câmera não ficar dentro do peito. Se ficar estranho na tela: PROPRIO_VISIVEL = false.
const PROPRIO_VISIVEL := true
const PROPRIO_RECUO := 0.2

var item_mao: String = ""       # sincronizado (autoridade = dono do player)
var cansado_vis: bool = false   # sincronizado: o dono está sem fôlego (os outros veem o corpo cansado)

var _p: Node3D = null
var _modelo: Node3D = null
var _anim: AnimationPlayer = null
var _partes := {}               # nome -> MeshInstance3D do modelo
var _lanterna: Node3D = null
var _item_no: Node3D = null
var _item_id := ""
var _prev := Vector3.ZERO
var _vel := 0.0
var _atual := ""
var _local := false

static func variacao_de(nome: String) -> int:
	var id := nome.to_int()
	if id <= 0:
		id = absi(nome.hash())
	# mistura os bits (ids de peer são aleatórios; 1 = anfitrião) e tira o módulo
	return int((id * 2654435761) % 4294967296) % CORES.size()

# Cor de cada jogador sem repetir: em ordem de id, cada um fica com a sua cor
# preferida (variacao_de) ou, se já foi pega, a próxima livre. Todas as máquinas
# veem os mesmos jogadores, então a conta dá igual em todas (sem rede).
static func cor_do_jogador(nome: String, arvore: SceneTree) -> int:
	var ids: Array[int] = []
	for q in arvore.get_nodes_in_group("players"):
		ids.append(str(q.name).to_int())
	var meu := nome.to_int()
	if not meu in ids:
		ids.append(meu)
	ids.sort()
	var usadas := {}
	for id in ids:
		var c := variacao_de(str(id))
		var k := 0
		while usadas.has(c) and k < CORES.size():
			c = (c + 1) % CORES.size()
			k += 1
		usadas[c] = true
		if id == meu:
			return c
	return variacao_de(nome)

func _ready() -> void:
	name = "Corpo"
	process_priority = 10       # roda depois do AnimationPlayer (sobrepõe braço/escala)
	_p = get_parent() as Node3D
	if _p == null:
		return
	_criar_sync()
	_montar.call_deferred()

func _criar_sync() -> void:
	var cfg := SceneReplicationConfig.new()
	cfg.add_property(NodePath(".:item_mao"))
	cfg.property_set_spawn(NodePath(".:item_mao"), true)
	cfg.property_set_replication_mode(NodePath(".:item_mao"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	cfg.add_property(NodePath(".:cansado_vis"))
	cfg.property_set_spawn(NodePath(".:cansado_vis"), true)
	cfg.property_set_replication_mode(NodePath(".:cansado_vis"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var s := MultiplayerSynchronizer.new()
	s.name = "SyncMao"
	s.root_path = NodePath("..")
	s.replication_config = cfg
	add_child(s)
	s.set_multiplayer_authority(_p.get_multiplayer_authority())

func _montar() -> void:
	if not is_instance_valid(_p):
		return
	_local = _p.is_multiplayer_authority()
	# a cápsula fica só como sombra (1 peça só: barato; as ~16 peças do boneco não fazem sombra)
	var capsula := _p.get_node_or_null("MeshInstance3D") as GeometryInstance3D
	if capsula:
		capsula.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var pivo := Node3D.new()
	pivo.name = "Pivo"
	pivo.rotation.y = PI          # o modelo olha para +Z; o player olha para -Z
	add_child(pivo)
	_modelo = MODELO.instantiate()
	pivo.add_child(_modelo)
	for mi in _modelo.find_children("*", "MeshInstance3D", true, false):
		_partes[str(mi.name)] = mi
	_anim = _modelo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim:
		for a in ["idle", "walk", "sprint", "crouch", "holding-right"]:
			if _anim.has_animation(a):
				_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	# cor
	var mat := StandardMaterial3D.new()
	_cor_idx = cor_do_jogador(str(_p.name), get_tree())
	mat.albedo_texture = CORES[_cor_idx]
	_mat_cor = mat
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.roughness = 0.85
	for mi in _partes.values():
		(mi as MeshInstance3D).material_override = mat
	_proporcao()
	# pernas esticadas a partir do quadril descem abaixo do chão: sobe o boneco o mesmo tanto
	var pe := 0.2232 - 0.2012 * ESC_PERNA_Y          # ponta do pé (unidades do modelo)
	var topo := 0.2232 + 0.224 * ESC_TRONCO_Y + 0.4373 * ESC_CABECA
	var esc := ALTURA / (topo - pe)
	pivo.scale = Vector3.ONE * esc
	pivo.position.y = -pe * esc
	_mascara()
	_equipamento()
	_lanterna_mao()
	_sem_sombra(self)
	# o próprio jogador: vê o corpo do pescoço para baixo (sem cabeça/máscara) e não vê o que está na mão dele
	# do corpo (a lanterna/o item da mão em primeira pessoa são do player). A sombra continua sendo a da cápsula.
	if _local:
		if PROPRIO_VISIVEL:
			var cab0: Node3D = _partes.get("head")
			if cab0:
				cab0.visible = false
			pivo.position.z = PROPRIO_RECUO
		else:
			pivo.visible = false
			if _anim:
				_anim.active = false
			return
	_prev = _p.global_position
	_tocar("idle")

# Cabeça menor, tronco e pernas mais compridos (refeito a cada quadro: a animação mexe)
func _proporcao() -> void:
	var tronco: Node3D = _partes.get("torso")
	if tronco:
		tronco.scale = Vector3(1.0, ESC_TRONCO_Y, 1.0)
		for nome in ["arm-right", "arm-left"]:
			var b: Node3D = _partes.get(nome)
			if b:
				b.scale = Vector3(1.0, 1.0 / ESC_TRONCO_Y, 1.0)
		var cab: Node3D = _partes.get("head")
		if cab:
			cab.scale = Vector3(ESC_CABECA, ESC_CABECA / ESC_TRONCO_Y, ESC_CABECA)
	for nome in ["leg-right", "leg-left"]:
		var pe: Node3D = _partes.get(nome)
		if pe:
			pe.scale = Vector3(1.0, ESC_PERNA_Y, 1.0)

# Máscara de gás: placa de borracha preta no rosto, dois visores e dois filtros
func _mascara() -> void:
	var cab: Node3D = _partes.get("head")
	if cab == null:
		return
	var borracha := StandardMaterial3D.new()
	borracha.albedo_color = Color(0.05, 0.05, 0.055)
	borracha.roughness = 0.6
	var vidro := StandardMaterial3D.new()
	vidro.albedo_color = Color(0.08, 0.1, 0.1)
	vidro.metallic = 0.6
	vidro.roughness = 0.12
	var filtro := StandardMaterial3D.new()
	filtro.albedo_color = Color(0.32, 0.3, 0.22)
	filtro.roughness = 0.7
	var raiz := Node3D.new()
	raiz.name = "Mascara"
	cab.add_child(raiz)
	# frente do rosto do modelo = +Z (aabb do head: z de -0,26 a +0,27; y de 0 a 0,44)
	_caixa(raiz, borracha, Vector3(0.44, 0.26, 0.06), Vector3(0, 0.17, 0.27))
	for sx in [-1.0, 1.0]:
		var v := _cilindro(raiz, vidro, 0.07, 0.03, Vector3(sx * 0.11, 0.22, 0.305))
		v.rotation.x = PI / 2.0
		var f := _cilindro(raiz, filtro, 0.065, 0.12, Vector3(sx * 0.12, 0.06, 0.33))
		f.rotation = Vector3(PI / 2.0 - 0.5, 0, sx * 0.5)
	var bico := _cilindro(raiz, borracha, 0.06, 0.08, Vector3(0, 0.07, 0.32))
	bico.rotation.x = PI / 2.0

# Dedetizador: tanque de veneno nas costas (com alças) e faixas refletivas no macacão
func _equipamento() -> void:
	var tronco: Node3D = _partes.get("torso")
	if tronco == null:
		return
	var tanque_m := StandardMaterial3D.new()
	tanque_m.albedo_color = Color(0.46, 0.41, 0.1)
	tanque_m.roughness = 0.45
	tanque_m.metallic = 0.3
	var preto := StandardMaterial3D.new()
	preto.albedo_color = Color(0.06, 0.06, 0.06)
	preto.roughness = 0.7
	var faixa := StandardMaterial3D.new()
	faixa.albedo_color = Color(0.78, 0.78, 0.68)
	faixa.roughness = 0.25
	faixa.metallic_specular = 1.0
	# filhos do tronco desfazem o esticão em Y do tronco (ESC_TRONCO_Y)
	var raiz := Node3D.new()
	raiz.name = "Equipamento"
	raiz.scale = Vector3(1.0, 1.0 / ESC_TRONCO_Y, 1.0)
	tronco.add_child(raiz)
	var h := 0.244 * ESC_TRONCO_Y            # altura do tronco já esticado
	# tanque (costas = -Z do modelo)
	_cilindro(raiz, tanque_m, 0.078, h * 0.72, Vector3(0, h * 0.5, -0.2))
	_cilindro(raiz, preto, 0.04, 0.05, Vector3(0, h * 0.89, -0.2))         # tampa
	_cilindro(raiz, preto, 0.082, 0.025, Vector3(0, h * 0.13, -0.2))       # base
	# mangueira: desce do tanque e vem para o lado direito do quadril
	var mang := _cilindro(raiz, preto, 0.017, 0.3, Vector3(-0.12, h * 0.12, -0.12))
	mang.rotation = Vector3(0.9, 0.0, 0.5)
	# alças por cima dos ombros
	for sx in [-1.0, 1.0]:
		_caixa(raiz, preto, Vector3(0.045, 0.02, 0.26), Vector3(sx * 0.08, h + 0.005, 0.0))
		_caixa(raiz, preto, Vector3(0.045, h * 0.85, 0.02), Vector3(sx * 0.08, h * 0.55, 0.125))
	# faixa refletiva na cintura e no peito
	_caixa(raiz, faixa, Vector3(0.305, 0.025, 0.246), Vector3(0, h * 0.12, 0.0))
	_caixa(raiz, faixa, Vector3(0.305, 0.02, 0.246), Vector3(0, h * 0.62, 0.0))
	# faixa refletiva abaixo do joelho
	for nome in ["leg-right", "leg-left"]:
		var perna: Node3D = _partes.get(nome)
		if perna:
			var pr := Node3D.new()
			pr.scale = Vector3(1.0, 1.0 / ESC_PERNA_Y, 1.0)
			perna.add_child(pr)
			_caixa(pr, faixa, Vector3(0.145, 0.022, 0.192), Vector3(0, -0.2 * ESC_PERNA_Y * 0.55, 0.018))

func _lanterna_mao() -> void:
	var braco: Node3D = _partes.get("arm-right")
	if braco == null:
		return
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.12, 0.12, 0.13)
	metal.metallic = 0.5
	metal.roughness = 0.4
	var lente := StandardMaterial3D.new()
	lente.albedo_color = Color(1.0, 0.95, 0.8)
	lente.emission_enabled = true
	lente.emission = Color(1.0, 0.92, 0.75)
	lente.emission_energy_multiplier = 2.0
	_lanterna = Node3D.new()
	_lanterna.name = "LanternaMao"
	# ponta do braço direito do modelo (o braço sai para -X)
	_lanterna.position = Vector3(-0.27, -0.02, 0.0)
	braco.add_child(_lanterna)
	var corpo := _cilindro(_lanterna, metal, 0.035, 0.22, Vector3(0, 0, 0.06))
	corpo.rotation.x = PI / 2.0
	var vidro := _cilindro(_lanterna, lente, 0.04, 0.012, Vector3(0, 0, 0.175))
	vidro.rotation.x = PI / 2.0
	_lanterna.visible = false

func _sem_sombra(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_sem_sombra(c)

func _caixa(pai: Node3D, mat: Material, tam: Vector3, pos: Vector3) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = tam
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	pai.add_child(mi)
	return mi

func _cilindro(pai: Node3D, mat: Material, raio: float, alt: float, pos: Vector3) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = raio
	c.bottom_radius = raio
	c.height = alt
	c.radial_segments = 8
	c.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	pai.add_child(mi)
	return mi

var _cor_idx := -1
var _mat_cor: StandardMaterial3D = null
var _n_jogadores := 0

func _process(dt: float) -> void:
	if _modelo == null or not is_instance_valid(_p) or dt <= 0.0:
		return
	# alguém entrou/saiu: confere se a cor continua sem repetir
	var n := get_tree().get_nodes_in_group("players").size()
	if n != _n_jogadores and _mat_cor:
		_n_jogadores = n
		var c := cor_do_jogador(str(_p.name), get_tree())
		if c != _cor_idx:
			_cor_idx = c
			_mat_cor.albedo_texture = CORES[c]
	# o dono escreve o item da mão (os outros recebem pelo SyncMao)
	if _local:
		item_mao = _item_do_dono()
		cansado_vis = _p.get("cansado") == true
		if not PROPRIO_VISIVEL:
			return
	var pos := _p.global_position
	var d := pos - _prev
	d.y = 0.0
	_prev = pos
	_vel = lerpf(_vel, minf(d.length() / dt, 9.0), clampf(dt * 8.0, 0.0, 1.0))
	# direção do passo em relação ao corpo: frente (+1), costas (-1) ou de lado
	var yaw: float = _p.global_rotation.y
	var loc := Vector2(d.x, d.z).rotated(yaw)        # x = direita, y = trás (o corpo olha para -Z)
	var norma: float = maxf(loc.length(), 0.0001)
	var frente_k: float = clampf(-loc.y / norma, -1.0, 1.0)
	var lado_k: float = clampf(loc.x / norma, -1.0, 1.0)
	_frente_k = lerpf(_frente_k, frente_k if _vel > VEL_ANDAR else 1.0, clampf(dt * 8.0, 0.0, 1.0))
	_lado_k = lerpf(_lado_k, lado_k if _vel > VEL_ANDAR else 0.0, clampf(dt * 8.0, 0.0, 1.0))
	var cabeca := _p.get_node_or_null("Head") as Node3D
	var agachado := cabeca != null and cabeca.position.y < CABECA_AGACHADO
	var morto: bool = _p.get("is_dead") == true
	visible = not morto
	var anim := "idle"
	if agachado:
		anim = "crouch"
	elif _vel > VEL_CORRER:
		anim = "sprint"
	elif _vel > VEL_ANDAR:
		anim = "walk"
	_tocar(anim)
	# cansado: passada curta e arrastada (anda mais devagar de verdade, o player já corta a velocidade)
	var arrasto: float = 0.78 if cansado_vis else 1.0
	# de costas a passada toca ao contrário (senão parece andar de frente deslizando para trás)
	var sentido: float = -1.0 if _frente_k < -0.35 else 1.0
	if _anim and anim == "walk":
		_anim.speed_scale = clampf(_vel / 2.6, 0.6, 1.6) * arrasto * sentido
	elif _anim and anim == "sprint":
		_anim.speed_scale = clampf(_vel / 4.5, 1.0, 1.6) * sentido   # passada acompanha a velocidade (pé não escorrega)
	elif _anim and anim == "crouch":
		_anim.speed_scale = clampf(_vel / 1.2, 0.5, 1.3) if _vel > VEL_ANDAR else 1.0
	elif _anim:
		_anim.speed_scale = 1.0
	_proporcao()
	_vida(anim, dt, cabeca)
	# lanterna ligada ou item na mão: braço direito para a frente (segue o olhar)
	var lanterna_on := false
	var fl = _p.get("flashlight")
	if fl is Node3D:
		lanterna_on = (fl as Node3D).visible
	if _local:
		return      # em primeira pessoa quem mostra lanterna/item na mão é o próprio player
	_lanterna.visible = lanterna_on and item_mao == ""
	_atualizar_item()
	if lanterna_on or item_mao != "":
		var braco: Node3D = _partes.get("arm-right")
		if braco:
			var pitch := cabeca.rotation.x if cabeca else 0.0
			# braço do modelo aponta para -X; gira para a frente (+Z do modelo) e acompanha o olhar
			braco.rotation = Vector3(-pitch, PI / 2.0, 0.0)

# Camada por cima da animação do Kenney (que é dura): inclina para a frente e balança
# no passo (mais na corrida); parado respira e olha em volta devagar; a cabeça segue
# o olhar do jogador para cima/baixo.
var _incl := 0.0
var _frente_k := 1.0
var _lado_k := 0.0
var _t := 0.0
var _olhar := 0.0
var _olhar_alvo := 0.0
var _prox_olhar := 2.0

func _vida(anim: String, dt: float, cabeca: Node3D) -> void:
	_t += dt
	var k := clampf(dt * 6.0, 0.0, 1.0)
	var alvo := 0.0
	var bob := 0.0
	var pos := 0.0
	if _anim and _anim.current_animation != "":
		pos = _anim.current_animation_position / maxf(_anim.current_animation_length, 0.01)
	match anim:
		"sprint":
			alvo = 0.13
			bob = absf(sin(pos * TAU)) * 0.07
		"walk":
			alvo = 0.07
			bob = absf(sin(pos * TAU)) * 0.035
	if cansado_vis:
		# sem fôlego: corcunda para a frente, passo pesado, peito subindo e descendo rápido
		alvo = maxf(alvo, 0.0) + 0.1
		bob *= 1.5
	if anim == "walk" or anim == "sprint":
		if _frente_k < -0.35:
			alvo *= 0.3                  # de costas não se joga o corpo para a frente
	_incl = lerpf(_incl, alvo, k)
	rotation.x = -_incl                  # topo para -Z (para a frente)
	rotation.z = lerpf(rotation.z, -_lado_k * 0.09, k)   # inclina para o lado em que anda
	position.y = bob
	position.z = -_incl * 0.35           # o pé fica embaixo do corpo inclinado
	var tronco: Node3D = _partes.get("torso")
	var cab: Node3D = _partes.get("head")
	if cansado_vis and tronco:
		tronco.scale.y *= 1.0 + 0.04 * sin(_t * 4.0)       # ofegando: peito sobe e desce rápido
	# parado: respira (peito sobe e desce) e olha para os lados de vez em quando
	if anim == "idle" or anim == "crouch":
		if tronco and not cansado_vis:
			tronco.scale.y *= 1.0 + 0.018 * sin(_t * 2.1)
		_prox_olhar -= dt
		if _prox_olhar <= 0.0:
			_prox_olhar = randf_range(2.5, 5.5)
			_olhar_alvo = randf_range(-0.6, 0.6) if randf() < 0.75 else 0.0
	else:
		_olhar_alvo = 0.0
	_olhar = lerpf(_olhar, _olhar_alvo, clampf(dt * 2.5, 0.0, 1.0))
	if cab:
		var pitch := cabeca.rotation.x if cabeca else 0.0
		cab.rotation.y += _olhar
		cab.rotation.x += -pitch * 0.6 + _incl * 0.5 + (0.3 if cansado_vis else 0.0)   # na corrida a cabeça olha para a frente; cansado, cai

func _tocar(a: String) -> void:
	if _anim == null or a == _atual or not _anim.has_animation(a):
		return
	_atual = a
	_anim.play(a, 0.2)

func _item_do_dono() -> String:
	if _p.get("_hands_empty") != false:
		return ""
	var inv = _p.get("inventory")
	var i = _p.get("selected_slot_index")
	if inv is Array and i is int and i >= 0 and i < (inv as Array).size():
		return str((inv as Array)[i].get("id", ""))
	return ""

func _atualizar_item() -> void:
	if item_mao == _item_id:
		return
	_item_id = item_mao
	if is_instance_valid(_item_no):
		_item_no.queue_free()
	_item_no = null
	var braco: Node3D = _partes.get("arm-right")
	if item_mao == "" or braco == null:
		return
	var cor := Color(0.6, 0.6, 0.6)
	var inv = _p.get("inventory")
	if inv is Array:
		for it in inv:
			if str(it.get("id", "")) == item_mao:
				cor = it.get("color", cor)
	_item_no = ItemModelos.construir(item_mao, cor)
	_item_no.scale = Vector3.ONE * 0.5
	_item_no.position = Vector3(-0.29, -0.02, 0.05)
	_item_no.rotation = Vector3(0, -PI / 2.0, 0)
	braco.add_child(_item_no)
	_sem_sombra(_item_no)

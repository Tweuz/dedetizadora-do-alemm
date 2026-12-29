extends Node3D
# ==============================================================================
# CORPO DO JOGADOR (nó "Corpo" no player.tscn; o player.gd não muda)
# ==============================================================================
# Cada jogador aparece como um dedetizador (macacão, máscara de gás, chapéu, luvas, botas e
# tanque nas costas). O boneco e o andar são do `corpo_boneco.gd` (tudo por código, rodada 13);
# este nó lê o estado do player (velocidade, direção, olhar, cansaço, mãos) e passa para ele.
# - Cor: vem do id do peer (nome do nó do player), com a mesma conta em todos os
#   PCs (cor_do_jogador: sem repetir cor entre os jogadores) -> o amigo vê o meu igual ao que eu vejo dele. Nada de rede.
# - O próprio jogador vê o corpo do pescoço para baixo; a cabeça dele só faz sombra.
# - Lanterna na mão direita quando a lanterna está ligada (a luz em si é a do player); o item
#   escolhido também (o dono vê o item do player e a mão do corpo em volta dele). Mão esquerda:
#   detector (só o dono) e vela do ritual (`vela_ritual.gd` liga `com_vela`).
# - Item na mão: o item escolhido vai num MultiplayerSynchronizer pequeno deste nó
#   (o player.gd não sincroniza qual slot está na mão).

const ItemModelos := preload("res://scripts/item_modelos.gd")
const ItemNaMao := preload("res://scripts/item_na_mao.gd")
const Boneco := preload("res://scripts/corpo_boneco.gd")
const Config := preload("res://scripts/configuracoes.gd")
const CORES := [
	Color(0.36, 0.37, 0.39),      # cinza
	Color(0.29, 0.33, 0.19),      # oliva
	Color(0.15, 0.21, 0.36),      # marinho
	Color(0.5, 0.41, 0.26),       # caqui
	Color(0.6, 0.27, 0.1),        # laranja
]
const CABECA_EM_PE := 1.6       # altura da cabeça do player em pé (abaixo disso: agachado)

# O jogador VÊ o próprio corpo ao olhar pra baixo. O boneco recua para a câmera ficar onde estariam
# os olhos (na frente do pescoço) e recua mais quando o olhar desce (a cabeça de verdade vai para a frente).
const PROPRIO_VISIVEL := true
const PROPRIO_RECUO := 0.17
const PROPRIO_RECUO_BAIXO := 0.1
# primeira pessoa, no espaço da câmera: onde a mão segura a lanterna e de onde sai o braço
const LANTERNA_CAM := Vector3(0.27, -0.25, -0.43)
const ITEM_EIXO := Basis(Vector3(0.966, 0, -0.259), Vector3.UP, Vector3(0.259, 0, 0.966))   # o item fica 15° para a esquerda (GIRO_MAO)
const OMBRO_CAM := Vector3(0.21, -0.3, 0.04)

var item_mao: String = ""       # sincronizado (autoridade = dono do player)
var cansado_vis: bool = false   # sincronizado: o dono está sem fôlego (os outros veem o corpo cansado)
var com_balde: bool = false     # este jogador leva o balde da água benta (balde_mao.gd)
var com_vela: bool = false      # este jogador leva a vela do ritual (vela_ritual.gd)

var _p: Node3D = null
var boneco: Node3D = null
var _lanterna: Node3D = null
var _item_no: Node3D = null
var _item_id := ""
var _prev := Vector3.ZERO
var _yaw_prev := 0.0
var _vel := 0.0
var _dir := Vector2(0, 1)       # para onde anda em relação ao corpo: x = direita, y = frente
var _giro := 0.0
var _local := false
var _sombra_mao := true
var _cor_idx := -1
var _n_jogadores := 0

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
	boneco = Boneco.new()
	boneco.name = "Pivo"
	add_child(boneco)
	_cor_idx = cor_do_jogador(str(_p.name), get_tree())
	boneco.montar(CORES[_cor_idx])
	boneco.proprio = _local
	_lanterna_mao()
	# sombra: do próprio boneco; na qualidade Baixo, só a da cápsula (uma peça em vez de ~22)
	var capsula := _p.get_node_or_null("MeshInstance3D") as GeometryInstance3D
	var leve: bool = Config.qualidade == 0 or (_local and not PROPRIO_VISIVEL)
	if capsula:
		capsula.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		capsula.visible = leve
	if leve:
		_sem_sombra(boneco)
	_sombra_mao = not leve
	if _local:
		if PROPRIO_VISIVEL:
			# a cabeça ficaria na frente da câmera: só a sombra dela aparece
			if leve:
				boneco.pecas["cabeca"].visible = false
			for mi in boneco.malhas_de("cabeca"):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			boneco.position.z = PROPRIO_RECUO
		else:
			boneco.visible = false
	_prev = _p.global_position
	_yaw_prev = _p.global_rotation.y

# Lanterna de mão (só o modelo; a luz é a do player). Aponta para -Z da mão.
func _lanterna_mao() -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.1, 0.1, 0.11)
	metal.metallic = 0.4
	metal.roughness = 0.45
	var lente := StandardMaterial3D.new()
	lente.albedo_color = Color(1.0, 0.95, 0.8)
	lente.emission_enabled = true
	lente.emission = Color(1.0, 0.92, 0.75)
	lente.emission_energy_multiplier = 2.0
	_lanterna = Node3D.new()
	_lanterna.name = "LanternaMao"
	boneco.pega_d.add_child(_lanterna)
	_cilindro(metal, 0.019, 0.019, 0.17, 0.0)
	_cilindro(metal, 0.032, 0.02, 0.035, -0.1)
	_cilindro(metal, 0.032, 0.032, 0.03, -0.132)
	_cilindro(lente, 0.028, 0.028, 0.004, -0.148)
	_sem_sombra(_lanterna)
	_lanterna.visible = false

func _cilindro(mat: Material, raio_frente: float, raio_tras: float, alt: float, z: float) -> void:
	var c := CylinderMesh.new()
	c.top_radius = raio_tras
	c.bottom_radius = raio_frente
	c.height = alt
	c.radial_segments = 12
	c.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = mat
	mi.position.z = z
	mi.rotation.x = PI / 2.0         # +Y (tampa de cima) vira +Z: a frente é a de baixo
	_lanterna.add_child(mi)

func _sem_sombra(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_sem_sombra(c)

func _process(dt: float) -> void:
	if boneco == null or not is_instance_valid(_p) or dt <= 0.0:
		return
	# alguém entrou/saiu: confere se a cor continua sem repetir
	var n := get_tree().get_nodes_in_group("players").size()
	if n != _n_jogadores:
		_n_jogadores = n
		var c := cor_do_jogador(str(_p.name), get_tree())
		if c != _cor_idx:
			_cor_idx = c
			boneco.mat_pano.albedo_color = CORES[c]
	# o dono escreve o item da mão (os outros recebem pelo SyncMao)
	if _local:
		item_mao = _item_do_dono()
		cansado_vis = _p.get("cansado") == true
		if not PROPRIO_VISIVEL:
			return
	visible = _p.get("is_dead") != true and int(_p.get("escondido_em")) < 0   # escondido: senão ficava em pé atravessando o móvel
	_medir(dt)
	if not visible or not _p.is_visible_in_tree():
		return
	var cabeca := _p.get_node_or_null("Head") as Node3D
	var pitch: float = cabeca.rotation.x if cabeca else 0.0
	var e := {
		"vel": _vel, "dir": _dir, "giro": _giro, "pitch": pitch, "cansado": cansado_vis,
		"agachado": CABECA_EM_PE - cabeca.position.y if cabeca else 0.0,
	}
	var fl = _p.get("flashlight")
	var lanterna_on: bool = fl is Node3D and (fl as Node3D).visible
	_lanterna.visible = lanterna_on and item_mao == ""
	if _local:
		boneco.position.z = PROPRIO_RECUO + PROPRIO_RECUO_BAIXO * maxf(sin(-pitch), 0.0)
		_maos_proprias(e, lanterna_on)
	else:
		_atualizar_item()
		_maos_de_fora(e, lanterna_on, pitch)
	# a mão levantada fica colada na luz da lanterna: sem sombra, senão escurece o feixe
	var sombra: bool = Config.qualidade > 0 and not e.has("mao_d")
	if sombra != _sombra_mao:
		_sombra_mao = sombra
		for nome in ["braco_d", "ante_d", "mao_d"]:
			for mi in boneco.malhas_de(nome):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boneco.mover(dt, e)

# Velocidade e direção saem da posição (vale igual para o dono e para os outros jogadores)
func _medir(dt: float) -> void:
	var pos := _p.global_position
	var d := pos - _prev
	d.y = 0.0
	_prev = pos
	var yaw: float = _p.global_rotation.y
	_giro = wrapf(yaw - _yaw_prev, -PI, PI) / dt
	_yaw_prev = yaw
	if d.length() > 1.5 or _p.get("_carregado_por") != null:
		d = Vector3.ZERO             # teleporte, ou o padre está carregando: não é passo
	_vel = lerpf(_vel, minf(d.length() / dt, 9.0), clampf(dt * 8.0, 0.0, 1.0))
	if d.length() / dt > 0.35:
		var loc := Vector2(d.x, d.z).rotated(yaw)        # x = direita, y = trás (o corpo olha para -Z)
		_dir = Vector2(loc.x, -loc.y).normalized()

# Primeira pessoa: a mão vai até onde o player já desenha o item (ou segura a lanterna)
func _maos_proprias(e: Dictionary, lanterna_on: bool) -> void:
	var cam := _p.get("camera") as Node3D
	if cam == null:
		return
	var para := boneco.global_transform.affine_inverse() * cam.global_transform
	var ombro_e := Vector3(-OMBRO_CAM.x, OMBRO_CAM.y, OMBRO_CAM.z)
	var pivo_item := _p.get("held_pivot") as Node3D
	if item_mao != "" and pivo_item and pivo_item.visible:
		e["mao_d"] = para * Transform3D(ITEM_EIXO, pivo_item.position + ItemNaMao.POS_MAO + Vector3(0.02, -0.03, 0.08))
		e["ombro_d"] = para * OMBRO_CAM
	elif lanterna_on:
		var b: float = minf(_vel / 6.0, 1.0)
		var balanco := Vector3(sin(TAU * boneco.fase) * 0.008, -absf(sin(TAU * boneco.fase)) * 0.012, 0) * b
		e["mao_d"] = para * Transform3D(Basis(Vector3.UP, 0.05), LANTERNA_CAM + balanco + Vector3(0, -0.07, 0))
		e["ombro_d"] = para * OMBRO_CAM
	var det := _p.get("detector") as Node3D
	if com_vela:
		e["mao_e"] = para * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(-0.13, -0.5, -0.43))
		e["ombro_e"] = para * ombro_e
	elif com_balde:
		e["mao_e"] = para * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(-0.36, -0.13, -0.66))
		e["ombro_e"] = para * ombro_e
	elif det and det.visible:
		e["mao_e"] = para * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), det.position + Vector3(0.0, -0.12, 0.06))
		e["ombro_e"] = para * ombro_e

# Visto pelos outros: lanterna/item à frente do ombro, seguindo o olhar; vela na mão esquerda
func _maos_de_fora(e: Dictionary, lanterna_on: bool, pitch: float) -> void:
	if item_mao != "" or lanterna_on:
		var g := Basis(Vector3.RIGHT, pitch)
		var frente := 0.14 if cansado_vis else 0.0
		e["mao_d"] = Transform3D(g, Vector3(0.21, 1.4 - frente, -frente) + g * Vector3(0, -0.13, -0.34))
	if com_vela:
		e["mao_e"] = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(-0.24, 0.99, -0.27))
	elif com_balde:
		e["mao_e"] = Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(-0.33, 0.9, -0.14))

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
	if item_mao == "":
		return
	var cor := Color(0.6, 0.6, 0.6)
	var inv = _p.get("inventory")
	if inv is Array:
		for it in inv:
			if str(it.get("id", "")) == item_mao:
				cor = it.get("color", cor)
	_item_no = ItemModelos.construir(item_mao, cor)
	_item_no.scale = Vector3.ONE * ItemNaMao.ESCALA_MAO
	_item_no.rotation = ItemNaMao.GIRO_MAO
	boneco.pega_d.add_child(_item_no)
	_sem_sombra(_item_no)

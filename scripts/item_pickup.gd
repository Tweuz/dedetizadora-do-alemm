extends Node3D

# ==============================================================================
# SCRIPT DE ITEM COLETÁVEL NO MUNDO
# ==============================================================================

signal picked_up(by_player: Node)

@export var item_id: String = "extra"
@export var display_name: String = "Objeto Antigo"
@export var item_color: Color = Color(0.6, 0.6, 0.6, 1.0)

@onready var mesh_instance: MeshInstance3D = $MeshInstance3D
@onready var interaction_area: Area3D = $InteractionArea
@onready var synchronizer: MultiplayerSynchronizer = $MultiplayerSynchronizer

func _enter_tree() -> void:
	# Autoridade sempre do servidor
	set_multiplayer_authority(1)
	if has_node("MultiplayerSynchronizer"):
		$MultiplayerSynchronizer.set_multiplayer_authority(1)

func _ready() -> void:
	add_to_group("items")
	_apply_visual()
	# Som (em todas as máquinas): soltar = baque ao aparecer; pegar = ao sumir.
	# Os itens do sorteio nascem juntos (lote): no lote não toca (o 1º cai junto
	# com a batida do portão).
	var agora := Time.get_ticks_msec()
	var em_lote := agora - _ultimo_ready_ms < 400
	_ultimo_ready_ms = agora
	if not em_lote:
		_som_item(SOM_SOLTAR, -4.0)
	tree_exiting.connect(_ao_sair)

const SOM_PEGAR := preload("res://audio/efeitos/item_pegar.ogg")
const SOM_SOLTAR := preload("res://audio/efeitos/item_soltar.ogg")
const SOM_RECARGA := preload("res://audio/efeitos/pilha_recarga.ogg")
static var _ultimo_ready_ms: int = -100000

func _ao_sair() -> void:
	# queue_free do servidor (alguém pegou) ou o despawn nos clientes; se a cena
	# inteira estiver sendo apagada (fim da partida), não toca.
	var arv := get_tree()
	# Conexão caiu (cliente saiu / host caiu): todos os itens somem de uma vez; não toca nada
	var mp := multiplayer.multiplayer_peer
	if mp == null or mp is OfflineMultiplayerPeer or mp.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	if is_queued_for_deletion() and arv and arv.current_scene and not arv.current_scene.is_queued_for_deletion():
		if item_id == "pilha":
			_som_item(SOM_RECARGA, 0.0)   # clique de pôr pilha na lanterna
		else:
			_som_item(SOM_PEGAR, -2.0)

func _som_item(s: AudioStream, vol: float) -> void:
	var cena: Node = get_tree().current_scene if get_tree() else null
	if cena == null or not is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = vol
	p.unit_size = 6.0
	p.pitch_scale = randf_range(0.93, 1.07)
	# a cena (Main) fica na origem: posição local = global. add_child adiado: no despawn
	# o pai pode estar ocupado ("Parent node is busy")
	p.position = global_position
	p.autoplay = true
	p.finished.connect(p.queue_free)
	cena.add_child.call_deferred(p)

func setup_item(p_id: String, p_name: String, p_color: Color) -> void:
	item_id = p_id
	display_name = p_name
	item_color = p_color
	_apply_visual()

const ItemModelos := preload("res://scripts/item_modelos.gd")
const ESCALA_MODELO := 1.35   # um pouco maior que o real, para achar no escuro
var _modelo: Node3D = null
var _modelo_id: String = ""

func _apply_visual() -> void:
	if not is_inside_tree():
		return
	# Modelo pelo id (o cubo da cena fica escondido; a área de pegar continua a mesma)
	if _modelo_id != item_id:
		if _modelo:
			_modelo.queue_free()
		_modelo = ItemModelos.construir(item_id, item_color)
		_modelo.scale = Vector3.ONE * ESCALA_MODELO
		# giro "aleatório" mas igual em todos os peers (vem da posição)
		_modelo.rotation.y = fposmod(position.x * 12.9898 + position.z * 78.233, TAU)
		add_child(_modelo)
		_modelo_id = item_id
		_assentar_no_chao.call_deferred()
	if mesh_instance:
		mesh_instance.visible = false

# Alguns pontos de item ficam um pouco acima do chão: o modelo desce até encostar.
# (Só o visual; a posição do item, que é sincronizada, não muda.)
func _assentar_no_chao() -> void:
	if not is_instance_valid(_modelo) or not is_inside_tree():
		return
	var mundo := get_world_3d()
	if mundo == null:
		return
	var de := global_position + Vector3(0, 0.25, 0)
	var q := PhysicsRayQueryParameters3D.create(de, de + Vector3(0, -1.5, 0), 1)
	var r := mundo.direct_space_state.intersect_ray(q)
	if r.is_empty():
		return
	var desce: float = global_position.y - (r["position"] as Vector3).y
	if desce > 0.0 and desce < 1.0:
		_modelo.position.y = -desce + 0.005

# Interação acionada quando o jogador pressiona E olhando para este item
func interact_pickup(player: Node) -> void:
	if not multiplayer.is_server():
		# Se chamado no cliente, avisa o servidor
		rpc_id(1, "server_request_pickup", player.get_path())
		return
	_server_process_pickup(player)

@rpc("any_peer", "call_local", "reliable")
func server_request_pickup(player_path: NodePath) -> void:
	if not multiplayer.is_server():
		return
	var player = get_node_or_null(player_path)
	if player == null:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender != 0 and sender != str(player.name).to_int():
		return
	_server_process_pickup(player)

var _taken: bool = false

func _server_process_pickup(player: Node) -> void:
	# Servidor valida: item único (nada de pegar duas vezes no mesmo frame), jogador vivo e perto
	if _taken or is_queued_for_deletion() or not (player is Node3D):
		return
	if player.get("is_dead") == true or player.get("_carregado_por") != null:
		return
	if (player as Node3D).global_position.distance_to(global_position) > 4.5:
		return
	# Pilha não vai para o inventário: recarrega a lanterna na hora
	if item_id == "pilha" and player.has_method("server_recarregar"):
		if player.server_recarregar():
			_taken = true
			picked_up.emit(player)
			queue_free()
		return
	if player.has_method("server_try_add_item"):
		var added = player.server_try_add_item(item_id, display_name, item_color)
		if added:
			_taken = true
			picked_up.emit(player)
			# Despacha sinal global no servidor se necessário
			var nm = get_tree().current_scene
			if nm and nm.has_signal("item_picked_up"):
				nm.item_picked_up.emit(player, item_id)
			queue_free()

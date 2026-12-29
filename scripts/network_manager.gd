extends Node3D

# ==============================================================================
# GERENCIADOR DE REDE E MULTIPLAYER (ENetMultiplayerPeer)
# ==============================================================================

signal item_picked_up(jogador: Node, item_id: String)

# Definições da sala
const PORT: int = 7777
const MAX_PLAYERS: int = 4

# Cenas instanciáveis na rede
@export var player_scene: PackedScene = preload("res://scenes/player.tscn")
@export var ghost_scene: PackedScene = preload("res://scenes/ghost.tscn")
@export var item_pickup_scene: PackedScene = preload("res://scenes/item_pickup.tscn")

# Configurações do Sorteio de Itens
@export_group("Sorteio de Itens")
@export var debug_seed: int = 0 # 0 = aleatório; != 0 para repetir em testes

# Referências aos nós da cena principal
@onready var menu: Control = $UI/Menu
@onready var players_container: Node3D = $Players
@onready var spawner: MultiplayerSpawner = $MultiplayerSpawner
@onready var spawn_points_container: Node3D = (
	get_node_or_null("SpawnPoints") if has_node("SpawnPoints")
	else (get_node_or_null("Abertura/SpawnPoints") if has_node("Abertura/SpawnPoints")
	else (get_node_or_null("Cemiterio/SpawnPoints") if has_node("Cemiterio/SpawnPoints")
	else find_child("SpawnPoints", true, false)))
)

# Variáveis globais de partida
var _next_spawn_index: int = 0
var _my_player_name: String = "Jogador"
var _nomes: Dictionary = {}   # servidor: peer -> nome que ele registrou
var gate_slammed_time: float = -1.0 # Momento (segundos) em que o portão bateu
var _items_already_spawned: bool = false
var _spawned_items_data: Array[Dictionary] = [] # Salva para sincronizar clientes que conectam depois

func _ready() -> void:
	# Menu de pausa (Esc na partida)
	add_child(preload("res://ui/pausa.gd").new())
	# Tela de morte / fim (grupo "tela_fim")
	add_child(preload("res://ui/tela_fim.gd").new())
	# Conecta os sinais da interface de usuário (menu)
	menu.host_requested.connect(_on_host_requested)
	menu.join_requested.connect(_on_join_requested)

	# Conecta os sinais nativos de multiplayer da Godot
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

	# Conecta com o portão para detectar o sinal gate_slammed
	_connect_to_gate()

	# Configura o MultiplayerSpawner via código para garantir redundância
	_setup_spawner()

	# Polimento visual provisório (luz, névoa, texturas geradas por código)
	var polimento := Node.new()
	polimento.set_script(preload("res://scripts/visual_polish.gd"))
	polimento.name = "VisualPolish"
	add_child(polimento)

	# Pré-gera os sons procedurais agora (evita travadinha no susto/portão)
	var banco = preload("res://scripts/sound_bank.gd")
	for nome in ["grito", "sussurro", "rangido", "vento", "pancada", "passos"]:
		banco.get_sound(nome)
	# Aquece os modelos dos itens (materiais e texturas ficam no cache): o sorteio
	# na batida do portão só monta as malhas
	_aquecer_itens.call_deferred()

	# Nó da história/puzzles (mesmo nome em todos os jogadores, senão os RPCs não casam)
	var historia := Node.new()
	historia.set_script(preload("res://scripts/historia.gd"))
	historia.name = "Historia"
	add_child(historia)
	# Modo noite (Vigília): nó separado, sem efeito até a partida ser iniciada em modo noite
	var noite := Node.new()
	noite.set_script(preload("res://scripts/noite.gd"))
	noite.name = "Noite"
	add_child(noite)
	# "Jogar de novo": a cena foi recarregada e a partida recomeça sozinha
	_auto_recomecar.call_deferred()

func _connect_to_gate() -> void:
	var gate = get_node_or_null("Cemiterio/Portao")
	if not gate:
		gate = find_child("Portao", true, false)
	if gate and gate.has_signal("gate_slammed"):
		gate.gate_slammed.connect(_on_gate_slammed)

func _on_gate_slammed() -> void:
	gate_slammed_time = Time.get_ticks_msec() / 1000.0
	print("[MULTIPLAYER] Portão bateu em t = %.2f s." % gate_slammed_time)
	if multiplayer.is_server():
		rpc_sync_gate_time.rpc(gate_slammed_time)

	# O sorteio roda uma vez por partida, depois que o portão bate, no servidor
	if multiplayer.is_server() and not _items_already_spawned:
		_items_already_spawned = true
		_server_spawn_items()

@rpc("call_local", "reliable")
func rpc_sync_gate_time(t: float) -> void:
	gate_slammed_time = t

func _setup_spawner() -> void:
	spawner.spawn_path = players_container.get_path()
	spawner.clear_spawnable_scenes()
	spawner.add_spawnable_scene("res://scenes/player.tscn")
	spawner.add_spawnable_scene("res://scenes/ghost.tscn")
	spawner.add_spawnable_scene("res://scenes/item_pickup.tscn")

# ==============================================================================
# CRIAÇÃO DE SALA (HOST) E ENTRADA (CLIENT)
# ==============================================================================

func _on_host_requested(p_name: String, p_dificuldade: int = 1, p_solo: bool = false) -> void:
	_my_player_name = p_name
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_server(PORT, MAX_PLAYERS)
	
	if error != OK:
		menu.set_status("Erro ao criar o servidor na porta %d (Código: %d). A porta já está em uso?" % [PORT, error])
		return

	multiplayer.multiplayer_peer = peer
	if p_solo:
		peer.refuse_new_connections = true   # solo é solo: ninguém entra no meio
	menu.visible = false
	print("[MULTIPLAYER] Servidor criado com sucesso na porta %d. Máximo de %d jogadores." % [PORT, MAX_PLAYERS])

	_ensure_navmesh()
	var hist_nova = get_node_or_null("Historia")
	if hist_nova:
		hist_nova.iniciar_partida(debug_seed, p_dificuldade, p_solo)
	var noite_nova = get_node_or_null("Noite")
	var modo_noite: bool = noite_nova != null and noite_nova.modo_noite_pedido()
	if modo_noite:
		# Vigília: monta a casa (tela de carregamento) antes de qualquer jogador nascer
		noite_nova.monta_casa = true
		await noite_nova.iniciar(debug_seed, p_dificuldade, p_solo)
	_spawn_player(1, _my_player_name)
	_spawn_ghost()
	if modo_noite:
		noite_nova.preparar_padre()

func _on_join_requested(ip: String, p_name: String) -> void:
	_my_player_name = p_name
	_ultimo_ip = ip
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_client(ip, PORT)
	
	if error != OK:
		menu.set_status("Erro ao tentar conectar a %s:%d (Código: %d)" % [ip, PORT, error])
		return

	multiplayer.multiplayer_peer = peer
	menu.set_status("Conectando a %s:%d... Aguarde." % [ip, PORT])
	print("[MULTIPLAYER] Tentando conectar ao Host: %s:%d" % [ip, PORT])

# ==============================================================================
# SINAIS DE REDE
# ==============================================================================

func _on_peer_connected(id: int) -> void:
	print("[MULTIPLAYER] Novo peer conectado com ID: ", id)
	if multiplayer.is_server():
		var noite_c = get_node_or_null("Noite")
		if noite_c and noite_c.monta_casa:
			noite_c.preparar_cliente(id)   # monta a casa no cliente e chama _concluir_entrada quando ele estiver pronto
			return
		_concluir_entrada(id)

# Parte do servidor depois que o cliente já pode nascer
func _concluir_entrada(id: int) -> void:
	if multiplayer.is_server():
		_spawn_player(id, _nomes.get(id, "Jogador"))
		var hist = get_node_or_null("Historia")
		if hist:
			hist.enviar_estado_para(id)
		var portao = get_node_or_null("Cemiterio/Portao")
		if portao == null:
			portao = find_child("Portao", true, false)
		if portao and portao.has_method("enviar_estado_para"):
			portao.enviar_estado_para(id)
		# Se os itens já foram gerados, envia o estado do portão e dos itens para o novo cliente
		if gate_slammed_time > 0.0:
			rpc_id(id, "rpc_sync_gate_time", gate_slammed_time)

func _on_peer_disconnected(id: int) -> void:
	print("[MULTIPLAYER] Peer desconectado: ", id)
	if multiplayer.is_server():
		var player_node = players_container.get_node_or_null(str(id))
		if player_node:
			# Itens do jogador que saiu caem no chão e o fim de jogo é reavaliado
			if player_node.has_method("server_soltar_inventario"):
				player_node.server_soltar_inventario()
			player_node.queue_free()
			# Se o padre estava levando/assustando esse jogador, solta o padre
			var padre: Node = get_tree().get_first_node_in_group("ghost")
			if padre and padre.get("_script_lock") == true and padre.has_method("liberar_trava"):
				padre.liberar_trava()
			_checar_todos_mortos(str(id))

# Se quem saiu era o último vivo, a partida acaba (senão ninguém recebia a tela de fim)
func _checar_todos_mortos(saiu: String) -> void:
	var restantes: Array = []
	for p in players_container.get_children():
		if str(p.name) != saiu and is_instance_valid(p) and not p.is_queued_for_deletion():
			restantes.append(p)
	if restantes.is_empty():
		return
	for p in restantes:
		if p.get("is_dead") != true:
			return
	if restantes[0].has_method("rpc_show_game_over"):
		restantes[0].rpc_show_game_over.rpc()

func _on_connected_to_server() -> void:
	print("[MULTIPLAYER] Conexão bem-sucedida! Meu ID de peer é: ", multiplayer.get_unique_id())
	_auto_join_tentativas = 0
	menu.visible = false
	rpc_id(1, "server_register_player_name", multiplayer.get_unique_id(), _my_player_name)

@rpc("any_peer", "call_local", "reliable")
func server_register_player_name(peer_id: int, p_name: String) -> void:
	if not multiplayer.is_server():
		return
	# O nome vale para quem enviou (um cliente não renomeia outro) e tem tamanho limitado
	var real: int = multiplayer.get_remote_sender_id()
	if real == 0:
		real = peer_id
	var limpo: String = p_name.strip_edges().left(20)
	if limpo == "":
		limpo = "Jogador"
	_nomes[real] = limpo   # na Vigília o nome chega antes do jogador nascer (ele ainda está montando a casa)
	var player_node = players_container.get_node_or_null(str(real))
	if player_node and player_node.has_method("set_player_name"):
		player_node.set_player_name.rpc(limpo)

func _on_connection_failed() -> void:
	print("[MULTIPLAYER] Falha ao conectar ao servidor.")
	# Offline em vez de null: com null, quem pergunta get_unique_id() no _physics_process enche o log de erro
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	# Voltando pra partida recomeçada: o anfitrião pode ainda estar subindo, tenta de novo
	if _auto_join_tentativas > 0 and _auto_join_tentativas < AUTO_JOIN_MAX:
		menu.set_status("Aguardando o anfitrião... (%d)" % _auto_join_tentativas)
		get_tree().create_timer(1.5).timeout.connect(_tentar_auto_join)
		return
	_auto_join_tentativas = 0
	menu.visible = true
	menu.set_status("Falha na conexão! Verifique se o Host está rodando e se o IP está correto.")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_server_disconnected() -> void:
	print("[MULTIPLAYER] O servidor foi desconectado.")
	# Offline em vez de null: com null, quem pergunta get_unique_id() no _physics_process enche o log de erro
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	# O mundo todo tinha o estado do anfitrião (portão, itens, padre, puzzles): recomeça limpo
	# e volta ao menu com o aviso.
	Engine.set_meta("menu_status", "O anfitrião saiu da partida. Você voltou ao menu.")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().call_deferred("reload_current_scene")

# ==============================================================================
# JOGAR DE NOVO / VOLTAR AO MENU (tela de morte e tela do fim)
# ==============================================================================

const AUTO_JOIN_MAX: int = 12
var _ultimo_ip: String = ""
var _auto_join_tentativas: int = 0
var _auto_join_ip: String = ""
var _recomecando: bool = false

# Só o anfitrião: avisa os clientes, fecha a sala e abre outra igual (mesma dificuldade).
func recomecar_partida() -> void:
	if _recomecando or not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	_recomecando = true
	var hist := get_node_or_null("Historia")
	var dif: int = hist.dificuldade() if hist else 1
	var so: bool = hist.solo() if hist else false
	if multiplayer.get_peers().size() > 0:
		rpc_recomecar.rpc()
		await get_tree().create_timer(0.6).timeout   # o aviso chega antes da sala fechar
	Engine.set_meta("auto_host", [_my_player_name, dif, so])
	ir_ao_menu("")

@rpc("authority", "call_remote", "reliable")
func rpc_recomecar() -> void:
	if _ultimo_ip == "":
		return
	Engine.set_meta("auto_join", [_ultimo_ip, _my_player_name])
	ir_ao_menu("Aguardando o anfitrião...")

# Sai da partida e recarrega a cena. tela = "dificuldade" abre direto a escolha de dificuldade.
func ir_ao_menu(aviso: String, tela: String = "", solo: bool = false) -> void:
	var Config = preload("res://scripts/configuracoes.gd")
	Config.salvar()
	Engine.set_meta("menu_status", aviso)   # sem intro na volta
	if tela != "":
		Engine.set_meta("menu_ir", [tela, solo])
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	get_tree().call_deferred("reload_current_scene")

func _auto_recomecar() -> void:
	if Engine.has_meta("auto_host"):
		var a: Array = Engine.get_meta("auto_host")
		Engine.remove_meta("auto_host")
		menu.visible = false
		_on_host_requested(str(a[0]), int(a[1]), bool(a[2]))
	elif Engine.has_meta("auto_join"):
		var a: Array = Engine.get_meta("auto_join")
		Engine.remove_meta("auto_join")
		_auto_join_ip = str(a[0])
		_my_player_name = str(a[1])
		_auto_join_tentativas = 0
		menu.set_status("Aguardando o anfitrião...")
		get_tree().create_timer(1.5).timeout.connect(_tentar_auto_join)

func _tentar_auto_join() -> void:
	if menu == null or not menu.visible:
		return   # já entrou em outra partida
	_auto_join_tentativas += 1
	_on_join_requested(_auto_join_ip, _my_player_name)

# ==============================================================================
# SPAWN DE PERSONAGENS E FANTASMA
# ==============================================================================

# Onde cada jogador nasceu (o cliente é dono da própria posição e pede esse ponto ao entrar)
var spawn_pos_de: Dictionary = {}

func _spawn_player(id: int, initial_name: String = "Jogador") -> void:
	if players_container.has_node(str(id)):
		return

	var player = player_scene.instantiate()
	player.name = str(id)
	player.player_name = initial_name
	
	if not spawn_points_container:
		spawn_points_container = (
			get_node_or_null("SpawnPoints") if has_node("SpawnPoints")
			else (get_node_or_null("Abertura/SpawnPoints") if has_node("Abertura/SpawnPoints")
			else (get_node_or_null("Cemiterio/SpawnPoints") if has_node("Cemiterio/SpawnPoints")
			else find_child("SpawnPoints", true, false)))
		)

	var spawn_pos: Vector3 = Vector3(0, 0.5, 85.0)
	var noite_s = get_node_or_null("Noite")
	var nascer: Array = get_tree().get_nodes_in_group("spawn_jogador") if noite_s and noite_s.monta_casa else []
	if not nascer.is_empty():
		spawn_pos = (nascer[_next_spawn_index % nascer.size()] as Node3D).global_position + Vector3(0, 0.3, 0)
		_next_spawn_index += 1
		spawn_pos_de[id] = spawn_pos
		player.position = spawn_pos
		players_container.add_child(player, true)
		print("[MULTIPLAYER] Jogador %d nasceu na casa em %v" % [id, spawn_pos])
		return
	if spawn_points_container and spawn_points_container.get_child_count() > 0:
		var points = spawn_points_container.get_children()
		var selected_marker = points[_next_spawn_index % points.size()] as Node3D
		spawn_pos = selected_marker.global_position
		_next_spawn_index += 1
	else:
		spawn_pos = Vector3(randf_range(-1.5, 1.5), 0.5, randf_range(84.0, 86.0))

	# Quem entra DEPOIS do portão trancar nasce logo dentro do cemitério (senão ficaria preso do lado de fora)
	var portao: Node = find_child("Portao", true, false)
	if portao and portao.get("is_locked") == true:
		spawn_pos = Vector3(randf_range(-2.0, 2.0), 0.5, 31.0 + randf_range(0.0, 1.5))
	spawn_pos_de[id] = spawn_pos
	player.position = spawn_pos
	players_container.add_child(player, true)
	print("[MULTIPLAYER] Jogador instanciado com sucesso para o peer: %d na posição %v" % [id, spawn_pos])

# Garante que o mapa de navegação do fantasma existe. Se o NavigationMesh salvo na cena
# estiver vazio (nunca foi "baked"), gera agora. Só o servidor precisa disso.
func _ensure_navmesh() -> void:
	var region = find_child("NavigationRegion3D", true, false) as NavigationRegion3D
	if not region or not region.navigation_mesh:
		push_warning("[NAV] NavigationRegion3D não encontrado.")
		return
	if region.navigation_mesh.get_polygon_count() > 0 and not region.has_meta("rebake"):
		return
	var t0: int = Time.get_ticks_msec()
	# Com o mapa novo, o PuzzlesMundo lê a geometria uma vez e guarda (abrir grade depois não trava)
	var pm: Node = find_child("PuzzlesMundo", true, false)
	if pm and pm.has_method("preparar_nav"):
		pm.preparar_nav(region)
		return
	region.bake_navigation_mesh(false)
	print("[NAV] NavigationMesh gerado na hora (mapa novo): %d polígonos (%d ms)." % [
		region.navigation_mesh.get_polygon_count(), Time.get_ticks_msec() - t0])

func _spawn_ghost() -> void:
	if players_container.has_node("Ghost"):
		return

	var ghost = ghost_scene.instantiate()
	ghost.name = "Ghost"
	players_container.add_child(ghost, true)
	print("[MULTIPLAYER] Fantasma instanciado no servidor com sucesso.")

# ==============================================================================
# SORTEIO E SPAWN DE ITENS NO CEMITÉRIO (EXCLUSIVO DO SERVIDOR)
# ==============================================================================

func _server_spawn_items() -> void:
	if debug_seed != 0:
		seed(debug_seed)
		print("[ITENS] Semente de depuração ativa: %d" % debug_seed)

	# 1. Agrupa os Marker3D válidos do grupo "item_spawn" por região (excluindo subsolo)
	var all_spawns = get_tree().get_nodes_in_group("item_spawn")
	var valid_spawns: Array[Marker3D] = []

	var chapel_points: Array[Marker3D] = []
	var crypt_points: Array[Marker3D] = []
	var old_graves_points: Array[Marker3D] = []
	var gravedigger_points: Array[Marker3D] = []
	var shed_points: Array[Marker3D] = []
	var new_graves_points: Array[Marker3D] = []

	for s in all_spawns:
		if not (s is Marker3D):
			continue
		# Regra: Nenhum item nasce dentro do subsolo (Z <= -20 com Y < -1.0)
		if s.name.begins_with("Item_Basement") or s.global_position.y < -1.0:
			continue

		valid_spawns.append(s)
		var sname = s.name
		if sname.begins_with("Item_Chapel"):
			chapel_points.append(s)
		elif sname.begins_with("Item_Crypt"):
			crypt_points.append(s)
		elif sname.begins_with("Item_OldGraves"):
			old_graves_points.append(s)
		elif sname.begins_with("Item_Gravedigger"):
			gravedigger_points.append(s)
		elif sname.begins_with("Item_Shed"):
			shed_points.append(s)
		elif sname.begins_with("Item_NewGraves"):
			new_graves_points.append(s)

	var used_markers: Array[Marker3D] = []
	var chosen_positions: Array[Vector3] = []

	# Função auxiliar para selecionar um ponto respeitando distância mínima de 5 metros
	var pick_marker_func = func(pool: Array[Marker3D], require_dist: bool = true) -> Marker3D:
		var shuffled = pool.duplicate()
		shuffled.shuffle()
		for candidate in shuffled:
			if used_markers.has(candidate):
				continue
			var pos = candidate.global_position
			var too_close = false
			if require_dist:
				for existing_pos in chosen_positions:
					if pos.distance_to(existing_pos) < 5.0:
						too_close = true
						break
			if not too_close:
				used_markers.append(candidate)
				chosen_positions.append(pos)
				return candidate
		# Se não encontrar com 5m, relaxa a distância se o pool tiver candidatos não usados
		for candidate in shuffled:
			if not used_markers.has(candidate):
				used_markers.append(candidate)
				chosen_positions.append(candidate.global_position)
				return candidate
		return null

	# Um print só no fim (cada print para o console custava ~3-15 ms: 25 linhas
	# na hora da batida do portão davam uma travada de até 0,4 s)
	_log_sorteio = PackedStringArray()

	# 1. Arma: casa do coveiro ou galpão
	var pool_arma: Array[Marker3D] = gravedigger_points + shed_points
	var marker_arma = pick_marker_func.call(pool_arma)
	_spawn_item_at_marker("arma", "Revólver Velho", Color(0.15, 0.15, 0.2), marker_arma)

	# Chave da cela e pé de cabra: espalhados pelo mapa, só quem explora acha
	var marker_chave = pick_marker_func.call(valid_spawns)
	_spawn_item_at_marker("chave_cela", "Chave da Cela", Color(0.9, 0.55, 0.1), marker_chave)
	# 4 pés de cabra (um por jaula): 2 em cima, sorteados, e 2 no subsolo, em pontos fixos
	for k in range(2):
		var marker_pe = pick_marker_func.call(valid_spawns)
		_spawn_item_at_marker("pe_de_cabra", "Pé de Cabra", Color(0.56, 0.58, 0.63), marker_pe)
	for pos_pe in preload("res://scripts/jaulas_mundo.gd").PES_DE_CABRA_SUBSOLO:
		spawn_item_in_world("pe_de_cabra", "Pé de Cabra", pos_pe, Color(0.56, 0.58, 0.63))

	# Chaves, pertences e o diário agora vêm dos puzzles (scripts/historia.gd)
	var hist = get_node_or_null("Historia")
	if hist:
		hist.spawn_fixos()

	# 6. Balas (6 unidades) em pontos aleatórios
	for i in range(6):
		var marker_bala = pick_marker_func.call(valid_spawns)
		_spawn_item_at_marker("bala", "Munição", Color(0.95, 0.7, 0.1), marker_bala)

	# 7. Seringas (3 unidades - cubo verde claro)
	for i in range(3):
		var marker_seringa = pick_marker_func.call(valid_spawns)
		_spawn_item_at_marker("seringa", "Seringa", Color(0.4, 0.95, 0.5), marker_seringa)

	# 8. Extras (10 cubos cinza)
	for i in range(10):
		var marker_extra = pick_marker_func.call(valid_spawns)
		_spawn_item_at_marker("extra", "Objeto Quebrado", Color(0.5, 0.5, 0.5), marker_extra)

	print("[SORTEIO DE ITENS] " + " | ".join(_log_sorteio))

var _log_sorteio := PackedStringArray()

func _aquecer_itens() -> void:
	var modelos := preload("res://scripts/item_modelos.gd")
	var ids := ["arma", "chave_cela", "pe_de_cabra", "bala", "seringa", "extra", "livro",
			"chave_subsolo", "chave_cripta", "item_pentagrama_1", "pertence_1", "pertence_5"]
	for id in ids:
		(modelos.construir(id, Color(0.5, 0.5, 0.5)) as Node).free()

func _spawn_item_at_marker(item_id: String, display_name: String, color: Color, marker: Marker3D) -> void:
	if not marker:
		push_warning("[ITENS] Não foi possível encontrar ponto para o item: " + item_id)
		return

	var pos = marker.global_position
	spawn_item_in_world(item_id, display_name, pos, color)
	_log_sorteio.append("%s@%s" % [item_id, marker.name])

# Chamado tanto no sorteio inicial quanto quando um jogador solta um item (tecla G)
func spawn_item_in_world(item_id: String, display_name: String, pos: Vector3, custom_color: Color = Color.WHITE) -> Node:
	if not multiplayer.is_server():
		return null

	var item = item_pickup_scene.instantiate()
	var final_color = custom_color
	if final_color == Color.WHITE:
		# Cores padrão por tipo de item
		match item_id:
			"livro": final_color = Color(0.85, 0.45, 0.1)
			"chave_cela": final_color = Color(0.85, 0.5, 0.1)
			"pe_de_cabra": final_color = Color(0.45, 0.45, 0.5)
			"chave_subsolo": final_color = Color(0.2, 0.8, 0.9)
			"chave_cripta": final_color = Color(0.9, 0.85, 0.1)
			"arma": final_color = Color(0.15, 0.15, 0.2)
			"bala": final_color = Color(0.95, 0.7, 0.1)
			"seringa": final_color = Color(0.4, 0.95, 0.5)
			"pilha": final_color = Color(0.2, 0.7, 0.3)
			_:
				if item_id.begins_with("item_pentagrama"):
					final_color = Color(0.9, 0.1, 0.3)
				else:
					final_color = Color(0.5, 0.5, 0.5)

	item.item_id = item_id
	item.display_name = display_name
	item.item_color = final_color
	item.position = pos

	players_container.add_child(item, true)
	return item

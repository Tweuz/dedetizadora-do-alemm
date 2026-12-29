extends CharacterBody3D

# ==============================================================================
# JOGO DE TERROR COOPERATIVO - SCRIPT DO JOGADOR (PRIMEIRA PESSOA)
# ==============================================================================

const SoundBank = preload("res://scripts/sound_bank.gd")
const Susto = preload("res://scripts/susto.gd")
const ItemPickupScene = preload("res://scenes/item_pickup.tscn")

# Velocidades de locomoção
const WALK_SPEED: float = 3.5
const SPRINT_SPEED: float = 6.0
const SPECTATOR_SPEED: float = 7.0
const ACCELERATION: float = 10.0
const GRAVITY: float = 18.0

# Sensibilidade do mouse e limite vertical do olhar
@export var mouse_sensitivity: float = 0.003
var pitch_limit: float = deg_to_rad(89.0)

# Vidas e Identificação
@export var player_name: String = "Jogador"
@export var max_lives: int = 3
@export var lives: int = 3

# Inventário
@export var inventory_slots: int = 4
# Array de dicionários: {"id": String, "name": String, "count": int}
var inventory: Array[Dictionary] = []
var selected_slot_index: int = 0
var cutscene_lock: bool = false   # Parado olhando uma cena (ex.: o padre te trancando na cela)

# Configurações de Jumpscare por Nível de Captura (Captura 1, 2 e 3)
@export_group("Jumpscare Escalável")
@export var jumpscare_durations: Array[float] = [1.1, 1.3, 1.5]   # susto novo: ui/susto_hud.gd (mesmas durações)
@export var jumpscare_pitches: Array[float] = [1.0, 0.85, 0.70]
@export var jumpscare_volumes_db: Array[float] = [-80.0, -80.0, -80.0] # grito antigo do banco mudo: o grito vem do ui/susto_hud.gd
@export var jumpscare_shake_multipliers: Array[float] = [1.0, 1.5, 2.0]

# Barulho que o fantasma pode ouvir
@export_group("Barulho")
@export var run_noise_radius: float = 28.0     # Alcance do barulho de correr
@export var walk_noise_radius: float = 14.0   # Alcance do barulho de andar normal
@export var run_noise_interval: float = 0.4    # De quanto em quanto tempo avisa enquanto corre
@export var item_noise_radius: float = 12.0    # Alcance do barulho de pegar/soltar item

# Passos
@export_group("Passos")
@export var walk_step_interval: float = 0.42   # igual ao RITMO_ANDAR do corpo_boneco.gd (som junto com o pé)
@export var sprint_step_interval: float = 0.34
@export var step_volume_db: float = -6.0

# Item na mão
@export_group("Item na Mão")
@export var held_offset: Vector3 = Vector3(0.35, -0.3, -0.6)
@export var held_bob_amount: float = 0.01

# Depuração
@export_group("Depuração")
@export var debug_overlay_enabled: bool = true

# Frases do Jumpscare
@export var jumpscare_phrases: Array[String] = [
	"[nome]... você não devia ter vindo.",
	"Achei você, [nome].",
	"Fica comigo, [nome].",
	"Eu já cavei o seu lugar, [nome].",
	"Por que você corre, [nome]?",
	"Ninguém vai te ouvir, [nome].",
	"Você faz companhia, [nome].",
	"Mais um pra minha coleção, [nome].",
	"[nome]. [nome]. [nome]."
]

# Referências aos nós filhos
@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var interact_ray: RayCast3D = $Head/Camera3D/InteractRay
@onready var flashlight: SpotLight3D = $Head/Flashlight
@onready var detector: Node3D = $Head/Detector
@onready var mesh: MeshInstance3D = $MeshInstance3D
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var synchronizer: MultiplayerSynchronizer = $MultiplayerSynchronizer
@onready var scream_audio_player: AudioStreamPlayer3D = $ScreamAudioPlayer

# Referências de HUD
@onready var hud: CanvasLayer = $HUD
@onready var interact_prompt_label: Label = $HUD/InteractPromptLabel
@onready var inventory_slots_vbox: VBoxContainer = $HUD/InventoryMargin/InventoryVBox/InventorySlotsVBox
@onready var inventory_status_label: Label = $HUD/InventoryMargin/InventoryVBox/InventoryStatusLabel
@onready var debug_panel: PanelContainer = $HUD/DebugPanel
@onready var debug_label: Label = $HUD/DebugPanel/Margin/DebugLabel
@onready var jumpscare_control: Control = $HUD/JumpscareControl
@onready var game_over_control: Control = $HUD/GameOverControl

# Variáveis internas
var _shake_timer: float = 0.0
var _shake_intensity: float = 0.0
var is_dead: bool = false
var _spectator_target_index: int = 0
var _last_jumpscare_phrase_idx: int = -1
var _debug_timer: float = 0.0
var _current_target_item: Node = null
var _status_clear_timer: float = 0.0
var _noise_timer: float = 0.0
var held_pivot: Node3D = null
var held_mesh: MeshInstance3D = null
var _bob_time: float = 0.0
var _hands_empty: bool = true    # true = item guardado (só a mão). Aperte o número do slot pra sacar.
var _step_player: AudioStreamPlayer = null
var _step_timer: float = 0.0

func _enter_tree() -> void:
	var peer_id: int = name.to_int()
	if peer_id <= 0:
		peer_id = 1
	
	set_multiplayer_authority(peer_id)
	
	if has_node("MultiplayerSynchronizer"):
		$MultiplayerSynchronizer.set_multiplayer_authority(peer_id)

func _ready() -> void:
	add_to_group("players")
	_setup_default_inputs()
	
	# O cliente é o dono da própria posição, então o ponto de nascimento que o servidor escolheu não chega sozinho: ele pede.
	if is_multiplayer_authority() and multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		get_tree().create_timer(0.4).timeout.connect(_pedir_spawn)
	
	if is_multiplayer_authority():
		camera.current = true
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		
		if has_node("Head/Detector"):
			# O detector saiu do jogo: some da mão e não processa
			detector.set_active(false)
			detector.visible = false
			detector.set_process(false)
		
		_setup_held_item()
		_setup_footsteps()

		if hud:
			hud.visible = true
			_update_inventory_ui()
	else:
		camera.current = false
		set_physics_process(false)
		set_process_unhandled_input(false)
		
		if has_node("Head/Detector"):
			detector.visible = false
			detector.set_process(false)
		
		if hud:
			hud.visible = false

# ==============================================================================
# ENTRADAS DE USUÁRIO (MOUSE, TECLAS RÁPIDAS, INTERAÇÃO, F3)
# ==============================================================================
func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return

	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return

	# Escondido: só o E (sair) funciona; o resto fica travado
	if escondido_em >= 0 and event.is_action_pressed("interact") and not is_dead:
		var h: Node = get_tree().root.find_child("Historia", true, false)
		if h and h.has_method("pedir"):
			h.pedir.rpc_id(1, "esc_sair")
		get_viewport().set_input_as_handled()
		return

	if cutscene_lock and (event is InputEventMouseMotion or event is InputEventKey):
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clamp(head.rotation.x, -pitch_limit, pitch_limit)
		get_viewport().set_input_as_handled()
		return

	# Tecla F3: Liga/Desliga Painel de Depuração
	if event.is_action_pressed("debug_overlay") and debug_overlay_enabled:
		if debug_panel:
			debug_panel.visible = not debug_panel.visible
		get_viewport().set_input_as_handled()
		return

	# Modo Espectador
	if is_dead and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_cycle_spectator_target()
		get_viewport().set_input_as_handled()
		return

	if not is_dead:
		# Tecla E: Interagir / Pegar Item
		if event.is_action_pressed("interact"):
			_try_interact()
			get_viewport().set_input_as_handled()
			return

		# Tecla G: Soltar Item
		if event.is_action_pressed("drop_item"):
			_try_drop_item()
			get_viewport().set_input_as_handled()
			return

		# Seleção de Slots (1 a 4)
		if event.is_action_pressed("slot_1"):
			_select_slot(0, true)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("slot_2"):
			_select_slot(1, true)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("slot_3"):
			_select_slot(2, true)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("slot_4"):
			_select_slot(3, true)
			get_viewport().set_input_as_handled()
			return

		# Rodinha do Mouse para alternar slots
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_select_slot((selected_slot_index - 1 + inventory_slots) % inventory_slots)
				get_viewport().set_input_as_handled()
				return
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_select_slot((selected_slot_index + 1) % inventory_slots)
				get_viewport().set_input_as_handled()
				return

		# Tecla F: Lanterna
		if event.is_action_pressed("toggle_flashlight"):
			toggle_flashlight()
			get_viewport().set_input_as_handled()
			return

		# Botão direito (segurar): feixe forte da lanterna
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			_pedir_feixe(event.pressed)
			get_viewport().set_input_as_handled()
			return

		# Tecla Q: Detector
		if false and event.is_action_pressed("toggle_detector"):
			if has_node("Head/Detector"):
				detector.toggle_active()
			get_viewport().set_input_as_handled()
			return

# ==============================================================================
# FÍSICA E MOVIMENTAÇÃO
# ==============================================================================
# O padre fala com o jogador (legenda na tela vem da Historia; aqui só a voz, se o sistema tiver)
@rpc("any_peer", "call_local", "reliable")
func rpc_falar(frase: String) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	if is_multiplayer_authority():
		Susto.falar(frase)

# Carregado pelo padre: o dono do jogador segue o padre (todos veem ele sendo levado)
var _carregado_por: Node3D = null
var _lock_por_carga: bool = false

@rpc("any_peer", "call_local", "reliable")
func rpc_carregar(path: NodePath) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	if path.is_empty():
		_carregado_por = null
		if _lock_por_carga:
			cutscene_lock = false
		_lock_por_carga = false
		return
	_carregado_por = get_node_or_null(path) as Node3D
	if _carregado_por != null and not cutscene_lock:
		_lock_por_carga = true
	cutscene_lock = _carregado_por != null or cutscene_lock

func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return

	if _carregado_por != null:
		if not is_instance_valid(_carregado_por):
			_carregado_por = null
			cutscene_lock = false
		else:
			var frente: Vector3 = -_carregado_por.global_transform.basis.z
			global_position = _carregado_por.global_position + frente * 1.15 + Vector3(0, 0.2, 0)   # a cabeça do monstro vai até 0,65 m na frente
			velocity = Vector3.ZERO
			var d: Vector3 = _carregado_por.global_position - global_position
			rotation.y = atan2(-d.x, -d.z)
			return

	if _shake_timer > 0.0:
		_shake_timer -= delta
		camera.h_offset = randf_range(-_shake_intensity, _shake_intensity)
		camera.v_offset = randf_range(-_shake_intensity, _shake_intensity)
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0

	# Mensagem temporária de status (ex: "Inventário cheio")
	if _status_clear_timer > 0.0:
		_status_clear_timer -= delta
		if _status_clear_timer <= 0.0 and inventory_status_label:
			inventory_status_label.visible = false

	# Atualização do Painel de Depuração a cada 0,25 s
	if debug_panel and debug_panel.visible:
		_debug_timer -= delta
		if _debug_timer <= 0.0:
			_debug_timer = 0.25
			_update_debug_overlay()

	if is_dead:
		_physics_process_spectator(delta)
		return

	# Escondido no armário: parado lá dentro. (Sem isto a gravidade puxava o jogador, que está sem colisão,
	# através do chão; ele caía no vazio e a segurança da abertura.gd o mandava para a entrada, ainda "escondido".)
	if escondido_em >= 0:
		velocity = Vector3.ZERO
		if esc_dentro != Vector3.ZERO:
			global_position = esc_dentro
		return

	# Checagem contínua de interação para itens à frente
	_update_interact_ray()

	# Gravidade
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if cutscene_lock:
		input_dir = Vector2.ZERO
	var current_speed: float = _velocidade_com_stamina(delta, input_dir)
	var direction: Vector3 = (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	if direction != Vector3.ZERO:
		velocity.x = lerp(velocity.x, direction.x * current_speed, ACCELERATION * delta)
		velocity.z = lerp(velocity.z, direction.z * current_speed, ACCELERATION * delta)
	else:
		velocity.x = lerp(velocity.x, 0.0, ACCELERATION * delta)
		velocity.z = lerp(velocity.z, 0.0, ACCELERATION * delta)

	move_and_slide()

	_process_run_noise(delta)
	_process_footsteps(delta)
	_update_held_bob(delta)

func _physics_process_spectator(delta: float) -> void:
	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_basis = camera.global_transform.basis
	var fly_dir: Vector3 = (cam_basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	if fly_dir != Vector3.ZERO:
		global_position += fly_dir * SPECTATOR_SPEED * delta
	velocity = Vector3.ZERO

func _cycle_spectator_target() -> void:
	var alive_players: Array[Node] = []
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and p != self and not p.get("is_dead"):
			alive_players.append(p)
	if alive_players.is_empty():
		return
	_spectator_target_index = (_spectator_target_index + 1) % alive_players.size()
	var target = alive_players[_spectator_target_index]
	global_position = target.global_position + Vector3(0, 1.6, 0)

# ==============================================================================
# SISTEMA DE INTERAÇÃO E INVENTÁRIO (4 SLOTS)
# ==============================================================================

func _update_interact_ray() -> void:
	if not interact_ray or not interact_prompt_label:
		return

	if interact_ray.is_colliding():
		var col = interact_ray.get_collider()
		var item_node: Node = null
		if col:
			if col.is_in_group("items"):
				item_node = col
			elif col.get_parent() and col.get_parent().is_in_group("items"):
				item_node = col.get_parent()
			elif col.get_parent() and col.get_parent().is_in_group("interactables"):
				var inter: Node = col.get_parent()
				if inter.get("enabled") != false:
					_current_target_item = inter
					interact_prompt_label.text = "[E] " + str(inter.get("prompt_text"))
					interact_prompt_label.visible = true
					return

		if item_node and is_instance_valid(item_node):
			_current_target_item = item_node
			var item_name = item_node.get("display_name")
			if not item_name:
				item_name = "Item"
			interact_prompt_label.text = "[E] Pegar " + str(item_name)
			interact_prompt_label.visible = true
			return

	_current_target_item = null
	interact_prompt_label.visible = false

func _try_interact() -> void:
	if _current_target_item and is_instance_valid(_current_target_item):
		if _current_target_item.is_in_group("interactables"):
			_current_target_item.usar(self)
		# Solicita pegar o item
		elif _current_target_item.has_method("interact_pickup"):
			_current_target_item.interact_pickup(self)

# Executado no servidor para validar adição de item
func server_try_add_item(item_id: String, item_name: String, item_color: Color = Color(0.6, 0.6, 0.6)) -> bool:
	if not multiplayer.is_server():
		return false

	# Caso de balas: empilha se já existir
	if item_id == "bala":
		for slot in inventory:
			if slot["id"] == "bala":
				slot["count"] += 1
				rpc_sync_inventory.rpc(inventory)
				_server_make_noise(global_position, item_noise_radius)
				return true

	# Checa se há espaço livre
	if inventory.size() >= inventory_slots:
		rpc_notify_inventory_full.rpc_id(name.to_int())
		return false

	inventory.append({
		"id": item_id,
		"name": item_name,
		"count": 1,
		"color": item_color
	})
	rpc_sync_inventory.rpc(inventory)
	_server_make_noise(global_position, item_noise_radius)
	return true

# Usado pela história: confere e gasta itens (chaves, pertences) no servidor
func tem_item(item_id: String) -> bool:
	for slot in inventory:
		if slot["id"] == item_id:
			return true
	return false

func server_remove_item(item_id: String) -> bool:
	if not multiplayer.is_server():
		return false
	for i in range(inventory.size()):
		if inventory[i]["id"] == item_id:
			inventory.remove_at(i)
			selected_slot_index = clampi(selected_slot_index, 0, inventory_slots - 1)
			rpc_sync_inventory.rpc(inventory)
			return true
	return false

@rpc("any_peer", "call_local", "reliable")
func rpc_notify_inventory_full() -> void:
	if not is_multiplayer_authority():
		return
	if inventory_status_label:
		inventory_status_label.text = "Inventário cheio"
		inventory_status_label.visible = true
		_status_clear_timer = 1.5

@rpc("any_peer", "call_local", "reliable")
func rpc_sync_inventory(new_inventory: Array) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	var copia: Array = new_inventory.duplicate(true)
	inventory.clear()
	for item in copia:
		inventory.append(item)
	_update_inventory_ui()   
	
func _select_slot(index: int, from_key: bool = false) -> void:
	var new_index: int = clamp(index, 0, inventory_slots - 1)
	if from_key and new_index == selected_slot_index:
		# Apertou o mesmo número de novo: guarda/saca o item (fica só a mão)
		_hands_empty = not _hands_empty
	else:
		_hands_empty = false
	selected_slot_index = new_index
	_update_inventory_ui()

func _update_inventory_ui() -> void:
	if not inventory_slots_vbox or not is_multiplayer_authority():
		return

	_update_held_item()

	# Limpa labels anteriores
	for child in inventory_slots_vbox.get_children():
		child.queue_free()

	for i in range(inventory_slots):
		var lbl = Label.new()
		var slot_text = "%d: " % (i + 1)

		if i < inventory.size():
			var it = inventory[i]
			if it["id"] == "bala" and it["count"] > 1:
				slot_text += "%s x%d" % [it["name"], it["count"]]
			else:
				slot_text += "%s" % it["name"]
		else:
			slot_text += "(Vazio)"

		lbl.text = slot_text
		lbl.add_theme_font_size_override("font_size", 13)

		if i == selected_slot_index:
			lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2, 1.0)) # Destaque amarelo
			lbl.text = "► " + lbl.text
		else:
			lbl.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7, 0.8))

		inventory_slots_vbox.add_child(lbl)

func _try_drop_item() -> void:
	if selected_slot_index < inventory.size():
		var drop_pos = global_position + (-transform.basis.z * 1.2) + Vector3(0, 0.3, 0)
		rpc_id(1, "server_request_drop_item", selected_slot_index, drop_pos)

@rpc("any_peer", "call_local", "reliable")
func server_request_drop_item(slot_idx: int, _drop_pos_cliente: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var _sender: int = multiplayer.get_remote_sender_id()
	if _sender != 0 and _sender != name.to_int():
		return
	if is_dead or _carregado_por != null:
		return
	# O ponto onde o item cai é calculado no servidor (o cliente não escolhe)
	var drop_pos: Vector3 = global_position + (-global_transform.basis.z * 1.2) + Vector3(0, 0.3, 0)
	if slot_idx < 0 or slot_idx >= inventory.size():
		return

	var item_data = inventory[slot_idx]
	var item_id = item_data["id"]
	var item_name = item_data["name"]

	# Se for bala com contador > 1, decrementa apenas 1
	if item_id == "bala" and item_data["count"] > 1:
		item_data["count"] -= 1
	else:
		inventory.remove_at(slot_idx)

	rpc_sync_inventory.rpc(inventory)
	_server_make_noise(drop_pos, item_noise_radius)

	# Spawna o item de volta no chão
	var nm = get_tree().current_scene
	if nm and nm.has_method("spawn_item_in_world"):
		var cor_item: Color = item_data.get("color", Color.WHITE)
		nm.spawn_item_in_world(item_id, item_name, drop_pos, cor_item)

# ==============================================================================
# BARULHO (O FANTASMA OUVE) E ITEM NA MÃO
# ==============================================================================

# Corre fazendo barulho: o dono avisa o servidor, que avisa o fantasma
func _process_run_noise(delta: float) -> void:
	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	# Correr faz muito barulho; andar normal faz um pouco; parado não faz nada
	var raio: float = 0.0
	if Input.is_action_pressed("sprint") and horizontal_speed > 4.5:
		raio = run_noise_radius
	elif horizontal_speed > 1.2:
		raio = walk_noise_radius
	if raio > 0.0:
		_noise_timer -= delta
		if _noise_timer <= 0.0:
			_noise_timer = run_noise_interval
			if multiplayer.is_server():
				_server_make_noise(global_position, raio)
			else:
				server_report_noise.rpc_id(1, global_position, raio)
	else:
		_noise_timer = 0.0

@rpc("any_peer", "call_remote", "reliable")
func server_report_noise(pos: Vector3, raio: float = 0.0) -> void:
	if not multiplayer.is_server():
		return
	# Só aceita aviso vindo do próprio dono deste jogador
	if multiplayer.get_remote_sender_id() != name.to_int():
		return
	# O ponto do barulho tem que ser perto de onde o jogador realmente está
	var ponto: Vector3 = pos if pos.distance_to(global_position) <= 3.0 else global_position
	_server_make_noise(ponto, clampf(raio, walk_noise_radius, run_noise_radius))

func _server_make_noise(pos: Vector3, radius: float) -> void:
	if not multiplayer.is_server():
		return
	for g in get_tree().get_nodes_in_group("ghost"):
		if is_instance_valid(g) and g.has_method("hear_noise"):
			g.hear_noise(pos, radius)

# Passos: som local de quem anda (mais rápido e mais alto ao correr)
func _setup_footsteps() -> void:
	_step_player = AudioStreamPlayer.new()
	_step_player.name = "StepPlayer"
	_step_player.stream = SoundBank.get_sound("passos")
	add_child(_step_player)

func _process_footsteps(delta: float) -> void:
	if not _step_player:
		return
	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horizontal_speed > 1.0:
		_step_timer -= delta
		if _step_timer <= 0.0:
			var correndo: bool = Input.is_action_pressed("sprint") and horizontal_speed > 4.5
			# o ritmo segue a velocidade: correndo fica bem mais rápido; cansado arrasta o pé
			var k: float = clampf((horizontal_speed - WALK_SPEED) / (SPRINT_SPEED - WALK_SPEED), 0.0, 1.0)
			_step_timer = lerpf(walk_step_interval, sprint_step_interval * 0.85, k)
			if cansado:
				_step_timer = walk_step_interval * 1.12
			_step_player.pitch_scale = randf_range(0.85, 1.15) + (0.12 if correndo else 0.0) - (0.08 if cansado else 0.0)
			_step_player.volume_db = step_volume_db + (4.0 if correndo else 0.0)
			_step_player.play()
	else:
		_step_timer = 0.0 # o primeiro passo sai logo ao começar a andar

# Item na mão: bloco colorido na frente da câmera (provisório, até ter modelos)
func _setup_held_item() -> void:
	held_pivot = Node3D.new()
	held_pivot.name = "HeldItem"
	held_pivot.position = held_offset
	held_pivot.visible = false
	camera.add_child(held_pivot)

	held_mesh = MeshInstance3D.new()
	held_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	held_pivot.add_child(held_mesh)

func _update_held_item() -> void:
	if not held_pivot or not held_mesh:
		return
	if _hands_empty or selected_slot_index >= inventory.size():
		held_pivot.visible = false
		return

	var it: Dictionary = inventory[selected_slot_index]
	var col: Color = it.get("color", Color(0.6, 0.6, 0.6))

	if it["id"] == "bala":
		var cil := CylinderMesh.new()
		cil.top_radius = 0.04
		cil.bottom_radius = 0.04
		cil.height = 0.18
		held_mesh.mesh = cil
	else:
		var box := BoxMesh.new()
		box.size = Vector3(0.15, 0.15, 0.25)
		held_mesh.mesh = box

	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.5
	held_mesh.material_override = mat
	held_pivot.visible = true

# Balanço leve ao andar (só visual)
func _update_held_bob(delta: float) -> void:
	if not held_pivot or not held_pivot.visible:
		return
	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	if horizontal_speed > 0.5 and is_on_floor():
		_bob_time += delta * horizontal_speed * 2.0
		held_pivot.position = held_offset + Vector3(
			cos(_bob_time * 0.5) * held_bob_amount * 0.5,
			sin(_bob_time) * held_bob_amount,
			0.0)
	else:
		held_pivot.position = held_pivot.position.lerp(held_offset, 8.0 * delta)

# ==============================================================================
# PAINEL DE DEPURAÇÃO [F3]
# ==============================================================================

func _update_debug_overlay() -> void:
	if not debug_label:
		return

	var ghost = get_tree().get_first_node_in_group("ghost") as Node3D
	var nm = get_tree().current_scene

	# 1. Tempo desde o portão
	var gate_time_str = "Portão ainda não bateu"
	if nm and nm.get("gate_slammed_time") != null and nm.gate_slammed_time > 0.0:
		var elapsed = (Time.get_ticks_msec() / 1000.0) - nm.gate_slammed_time
		var m = int(elapsed / 60.0)
		var s = int(elapsed) % 60
		gate_time_str = "%02d:%02d" % [m, s]

	# 2. Fase e próximo tempo do fantasma
	var phase_str = "N/A"
	var phase_rem_str = "N/A"
	var ghost_state_str = "N/A"
	var ghost_dist_str = "Invisível / Desconhecido"

	if ghost and is_instance_valid(ghost):
		var p_num = ghost.get("current_phase")
		if p_num != null:
			phase_str = str(p_num)
			if p_num == 0:
				phase_rem_str = "antes do portão"
			elif p_num == 1:
				phase_rem_str = "vigia, esperando provocação"
			else:
				phase_rem_str = "caçada"

		var s_num = ghost.get("current_state")
		if p_num == 0 or not ghost.visible:
			ghost_state_str = "Invisível"
		elif p_num == 1:
			ghost_state_str = "Vigiando (parado)"
		else:
			if ghost.get("_chase_cooldown_timer") != null and ghost.get("_chase_cooldown_timer") > 0.0:
				ghost_state_str = "Pausa (%.1fs)" % ghost.get("_chase_cooldown_timer")
			elif s_num == 0:
				ghost_state_str = "Patrulha"
			elif s_num == 1:
				ghost_state_str = "Perseguição"
			elif s_num == 2:
				ghost_state_str = "Busca"
			elif s_num == 3:
				ghost_state_str = "Desconfiado"

		if ghost.visible:
			ghost_dist_str = "%.1f m" % global_position.distance_to(ghost.global_position)

	# 3. Vidas de cada jogador
	var players_info = ""
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p):
			var pname = p.get("player_name")
			var plives = p.get("lives")
			players_info += "  • %s: %d vidas\n" % [pname, plives]

	# 4. Item spawn mais próximo
	var nearest_spawn_name = "Nenhum"
	var min_s_dist = INF
	for sp in get_tree().get_nodes_in_group("item_spawn"):
		if sp is Node3D:
			var d = global_position.distance_to(sp.global_position)
			if d < min_s_dist:
				min_s_dist = d
				nearest_spawn_name = "%s (%.1fm)" % [sp.name, d]

	var ghost_extra: String = ""
	if ghost and is_instance_valid(ghost) and multiplayer.is_server():
		var dt = ghost.get("debug_text")
		if dt != null and dt != "":
			ghost_extra = "--- Fantasma (IA) ---\n%s\n" % dt

	debug_label.text = (
		"=== DEPURAÇÃO [F3] ===\n" +
		"Tempo Portão: %s\n" % gate_time_str +
		"Fantasma Fase: %s (%s)\n" % [phase_str, phase_rem_str] +
		"Fantasma Estado: %s\n" % ghost_state_str +
		"Distância Fantasma: %s\n" % ghost_dist_str +
		ghost_extra +
		"Vidas dos Jogadores:\n%s" % players_info +
		"Ponto Item mais próximo: %s" % nearest_spawn_name
	)

# ==============================================================================
# SINCRONIZAÇÃO DE NOME E LANTERNA
# ==============================================================================
@rpc("any_peer", "call_local", "reliable")
func set_player_name(p_name: String) -> void:
	# Só o servidor define o nome (antes a chamada do servidor era recusada nos clientes)
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	player_name = p_name

# ------------------------------------------------------------------------------
# STAMINA: correr gasta (12 s seguidos), parado/andando recupera (~9 s depois de uma espera curta).
# Zerou: fica cansado, anda um pouco mais devagar e só volta a correr com 25%.
# O padre também cansa (ghost.gd), só que um pouco antes: com pouca stamina o jogador provavelmente é pego.
# ------------------------------------------------------------------------------
const STAMINA_MAX := 100.0
const STAMINA_DRENO := 100.0 / 12.0
const STAMINA_RECUPERA := 100.0 / 9.0
const STAMINA_ESPERA := 1.2
const STAMINA_VOLTA := 25.0
var stamina: float = STAMINA_MAX
var cansado: bool = false
var _stamina_espera_t: float = 0.0

func _velocidade_com_stamina(delta: float, input_dir: Vector2) -> float:
	var quer_correr: bool = Input.is_action_pressed("sprint") and input_dir != Vector2.ZERO
	if quer_correr and not cansado and stamina > 0.0:
		stamina = maxf(0.0, stamina - STAMINA_DRENO * delta)
		_stamina_espera_t = STAMINA_ESPERA
		if stamina <= 0.0:
			cansado = true
		return SPRINT_SPEED
	if _stamina_espera_t > 0.0:
		_stamina_espera_t -= delta
	else:
		stamina = minf(STAMINA_MAX, stamina + STAMINA_RECUPERA * delta)
		if cansado and stamina >= STAMINA_VOLTA:
			cansado = false
	return WALK_SPEED * 0.85 if cansado else WALK_SPEED

# ------------------------------------------------------------------------------
# ESCONDERIJO (armário). Quem manda é o servidor (historia._pedido_esc / ghost.State.ESCONDERIJO).
# ------------------------------------------------------------------------------
var escondido_em: int = -1
var esc_frente: Vector3 = Vector3.ZERO
var esc_dentro: Vector3 = Vector3.ZERO
var _esc_lock_meu := false

@rpc("any_peer", "call_local", "reliable")
func rpc_esconder(k: int, dentro: Vector3, frente_pos: Vector3, yaw: float) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1] or is_dead:
		return
	escondido_em = k
	var meu: bool = is_multiplayer_authority()
	if k >= 0:
		esc_frente = frente_pos
		esc_dentro = dentro
		if meu:
			global_position = dentro
			velocity = Vector3.ZERO
			rotation.y = yaw
			if head:
				head.rotation.x = 0.0
			if not cutscene_lock:
				_esc_lock_meu = true
				cutscene_lock = true
			if collision_shape:
				collision_shape.disabled = true
		else:
			if mesh:
				mesh.visible = false
	else:
		if meu:
			global_position = frente_pos
			velocity = Vector3.ZERO
			if _esc_lock_meu:
				cutscene_lock = false
			_esc_lock_meu = false
			if collision_shape:
				collision_shape.disabled = false
		else:
			if mesh:
				mesh.visible = true

func toggle_flashlight() -> void:
	# Sem pilha não liga (o servidor também confere em _bateria_servidor)
	if not flashlight.visible and bateria <= 0.0:
		_aviso("Lanterna sem pilha")
		return
	set_flashlight_state.rpc(not flashlight.visible)

# ------------------------------------------------------------------------------
# PILHA DA LANTERNA (o servidor manda: gasta enquanto acesa, gasta mais ao
# espantar o padre, e a pilha achada no mapa recarrega)
# ------------------------------------------------------------------------------
const BATERIA_MAX := 100.0
const BATERIA_DRENO := 100.0 / 480.0   # por segundo ligada: ~8 min de luz contínua
const BATERIA_PILHA := 50.0            # quanto uma pilha recarrega
const BATERIA_FRACA := 20.0            # abaixo disso a luz enfraquece
var bateria: float = BATERIA_MAX
var _bat_envio: float = 0.0

func _process(delta: float) -> void:
	_bateria_servidor(delta)
	_dica_lanterna(delta)

# Dica (uma vez por partida, só pra quem joga nesta máquina): a primeira vez que chega perto
# do padre caçando com a lanterna ligada, explica que a luz firme nele o atordoa.
const DICA_LANTERNA_DIST := 14.0
var dica_lanterna_vista: bool = false
var _dica_t: float = 0.0

func _dica_lanterna(delta: float) -> void:
	if dica_lanterna_vista or is_dead or flashlight == null or not flashlight.visible:
		return
	_dica_t -= delta
	if _dica_t > 0.0:
		return
	_dica_t = 0.25
	if not is_multiplayer_authority():
		return
	var padre := get_tree().get_first_node_in_group("ghost") as Node3D
	if padre == null or int(padre.get("current_phase")) != 2 or float(padre.get("_wake_timer_visual")) > 0.0:
		return
	if global_position.distance_to(padre.global_position) > DICA_LANTERNA_DIST:
		return
	dica_lanterna_vista = true
	var hist := get_tree().current_scene.find_child("Historia", true, false) if get_tree().current_scene else null
	if hist and hist.has_method("mostrar_aviso"):
		hist.mostrar_aviso("Aponte a luz pro padre e segure firme: ele fica atordoado.
Segure o botão direito: feixe forte (mais rápido, gasta muito mais pilha).", 7.0)
	else:
		_aviso("Aponte a luz pro padre e segure firme: ele fica atordoado.")

# Roda só no servidor, para todos os jogadores (a luz ligada/desligada chega a todos por rpc)
func _bateria_servidor(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	if is_dead or flashlight == null or not flashlight.visible:
		return
	bateria = maxf(0.0, bateria - BATERIA_DRENO * (FEIXE_DRENO if feixe_forte else 1.0) * delta)
	_bat_envio -= delta
	if bateria <= 0.0:
		_enviar_bateria()
		set_flashlight_state.rpc(false)
		rpc_aviso.rpc_id(name.to_int(), "A pilha acabou. Procure uma pilha")
	elif _bat_envio <= 0.0:
		_enviar_bateria()
		if feixe_forte and bateria <= FEIXE_MIN_PILHA:
			set_feixe_forte.rpc(false)

func _enviar_bateria() -> void:
	_bat_envio = 0.5
	rpc_bateria.rpc(bateria)

@rpc("any_peer", "call_local", "unreliable")
func rpc_bateria(valor: float) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	bateria = clampf(valor, 0.0, BATERIA_MAX)
	# lanterna_perto.gd lê isto: pilha fraca = luz mais fraca
	if flashlight:
		var f: float = 1.0
		if bateria < BATERIA_FRACA:
			f = lerpf(0.3, 1.0, bateria / BATERIA_FRACA)
		flashlight.set_meta("bateria_fator", f)

func server_gastar_bateria(qtd: float) -> void:
	if not multiplayer.is_server():
		return
	bateria = maxf(0.0, bateria - qtd)
	_enviar_bateria()
	if bateria <= 0.0 and flashlight and flashlight.visible:
		set_flashlight_state.rpc(false)

# Chamado pelo item "pilha": devolve false se a pilha já está cheia (não gasta o item)
func server_recarregar(qtd: float = BATERIA_PILHA) -> bool:
	if not multiplayer.is_server() or is_dead:
		return false
	if bateria >= BATERIA_MAX - 0.5:
		rpc_aviso.rpc_id(name.to_int(), "A lanterna já está carregada")
		return false
	bateria = minf(BATERIA_MAX, bateria + qtd)
	_enviar_bateria()
	rpc_aviso.rpc_id(name.to_int(), "Pilha nova na lanterna (%d%%)" % int(bateria))
	return true

func _aviso(txt: String) -> void:
	if inventory_status_label:
		inventory_status_label.text = txt
		inventory_status_label.visible = true
		_status_clear_timer = 2.0

@rpc("any_peer", "call_local", "reliable")
func rpc_aviso(txt: String) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1] or not is_multiplayer_authority():
		return
	_aviso(txt)

# Quem pode: o dono do jogador (liga/desliga) e o servidor (apaga quando a pilha acaba).
# Antes era só "authority": o servidor não conseguia apagar a lanterna de um cliente sem pilha
# (o cliente ficava com luz fraca para sempre). Teste: tests/mp_lanterna.gd.
@rpc("any_peer", "call_local", "reliable")
func set_flashlight_state(is_on: bool) -> void:
	var quem: int = multiplayer.get_remote_sender_id()
	if quem != 0 and quem != 1 and quem != get_multiplayer_authority():
		return
	flashlight.visible = is_on
	if not is_on:
		feixe_forte = false
		flashlight.set_meta("forte", false)

# ------------------------------------------------------------------------------
# FEIXE FORTE (rodada 11, pedido do Mateus): segurar o botão direito com a lanterna
# acesa estreita e fortalece a luz. Atordoa o padre mais rápido e por mais tempo
# (ghost._vigiar_lanterna), mas gasta a pilha 4x mais rápido e cada atordoada custa mais.
# ------------------------------------------------------------------------------
const FEIXE_DRENO := 4.0          # x o dreno normal enquanto segura
const FEIXE_MIN_PILHA := 8.0      # abaixo disso não liga
var feixe_forte: bool = false

func _pedir_feixe(ligar: bool) -> void:
	if ligar and (flashlight == null or not flashlight.visible or bateria <= FEIXE_MIN_PILHA or is_dead):
		if ligar and flashlight and flashlight.visible and bateria <= FEIXE_MIN_PILHA:
			_aviso("Pilha fraca demais para o feixe forte")
		return
	if ligar == feixe_forte:
		return
	set_feixe_forte.rpc(ligar)

@rpc("any_peer", "call_local", "reliable")
func set_feixe_forte(on: bool) -> void:
	var quem: int = multiplayer.get_remote_sender_id()
	if quem != 0 and quem != 1 and quem != get_multiplayer_authority():
		return
	# o servidor confere: sem luz ou sem pilha não tem feixe
	if on and (flashlight == null or not flashlight.visible or (multiplayer.is_server() and bateria <= FEIXE_MIN_PILHA)):
		on = false
	feixe_forte = on
	if flashlight:
		flashlight.set_meta("forte", on)

# ==============================================================================
# SISTEMA DE CAPTURA, VIDAS E JUMPSCARE ESCALÁVEL
# ==============================================================================

var _em_captura: bool = false

func server_handle_caught() -> void:
	if not multiplayer.is_server() or is_dead or _em_captura:
		return
	_em_captura = true
	if escondido_em >= 0:
		rpc_esconder.rpc(-1, esc_dentro, esc_frente, 0.0)

	var capture_index = max_lives - lives # 0 para captura 1, 1 para captura 2, 2 para captura 3
	lives -= 1
	sync_lives.rpc(lives)

	rpc_play_distant_scream.rpc(global_position)
	rpc_trigger_jumpscare.rpc_id(name.to_int(), capture_index)

	# Duração baseada na captura
	var wait_time = 2.4
	if capture_index >= 0 and capture_index < jumpscare_durations.size():
		wait_time = jumpscare_durations[capture_index] + 0.4

	await get_tree().create_timer(wait_time).timeout
	if not is_inside_tree():
		return

	# Libera uma nova captura só depois da cena toda (com folga para o jogador fugir)
	var liberar := func(): get_tree().create_timer(4.0).timeout.connect(func(): _em_captura = false)
	if lives >= 1:
		# 1ª captura (lives 2): jaula trancada com cadeado. 2ª (lives 1): porta só encostada.
		var padre: Node = get_tree().get_first_node_in_group("ghost")
		var hist: Node = get_tree().root.find_child("Historia", true, false)
		var j: int = hist.jaula_livre(global_position) if hist and hist.has_method("jaula_livre") else -1
		if padre and j >= 0 and padre.has_method("prender_na_jaula"):
			await padre.prender_na_jaula(self, j, lives >= 2)
		else:
			await _server_levar_ao_local_capturado()   # sem jaula livre: o jeito antigo
		liberar.call()
	else:
		_server_set_player_dead()
		var padre_fim: Node = get_tree().get_first_node_in_group("ghost")
		if padre_fim and padre_fim.has_method("terminar_levada"):
			padre_fim.terminar_levada()

# O padre carrega o jogador até o local (visível para todos) e só então o solta
func _server_levar_ao_local_capturado() -> void:
	var spots = get_tree().get_nodes_in_group("captured_spots")
	var alvo: Vector3 = Vector3(0, 0.5, 0)
	if not spots.is_empty():
		alvo = (spots.pick_random() as Node3D).global_position
	var padre: Node = get_tree().get_first_node_in_group("ghost")
	if padre and padre.has_method("levar_ate"):
		await padre.levar_ate(self, alvo)
	if is_instance_valid(self) and not is_dead:
		rpc_teleport.rpc(alvo)
	if padre and padre.has_method("terminar_levada"):
		padre.terminar_levada()

func _server_teleport_to_captured_spot() -> void:
	var spots = get_tree().get_nodes_in_group("captured_spots")
	var target_pos: Vector3 = Vector3(0, 0.5, 0)
	if not spots.is_empty():
		var chosen = spots.pick_random() as Node3D
		target_pos = chosen.global_position
	else:
		target_pos = Vector3(randf_range(-15, 15), 0.5, randf_range(-10, 10))
	rpc_teleport.rpc(target_pos)

func _server_teleport_to_cell_spot() -> void:
	# TODO: cela fechada com grade e chave na cripta em tarefas futuras
	var cell_spot = get_tree().get_first_node_in_group("cell_spot")
	var target_pos: Vector3 = Vector3(-19.5, 0.5, -24.5)
	if cell_spot and cell_spot is Node3D:
		target_pos = cell_spot.global_position
	rpc_teleport.rpc(target_pos)

# Solta o inventário no chão em volta do jogador (morte/desconexão): nada some para sempre
func server_soltar_inventario() -> void:
	if not multiplayer.is_server():
		return
	var nm = get_tree().current_scene
	var n: int = 0
	for it in inventory:
		if nm and nm.has_method("spawn_item_in_world"):
			var ang: float = TAU * float(n) / maxf(1.0, float(inventory.size()))
			var pos: Vector3 = global_position + Vector3(cos(ang), 0.3, sin(ang)) * 0.9
			var qtd: int = int(it.get("count", 1)) if it.get("id") == "bala" else 1
			for k in range(qtd):
				nm.spawn_item_in_world(it["id"], it["name"], pos, it.get("color", Color.WHITE))
		n += 1
	inventory.clear()
	if multiplayer.has_multiplayer_peer() and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		rpc_sync_inventory.rpc(inventory)

func _server_set_player_dead() -> void:
	is_dead = true
	server_soltar_inventario()
	rpc_become_spectator.rpc()

	var all_dead: bool = true
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and not p.get("is_dead"):
			all_dead = false
			break

	if all_dead:
		print("[MULTIPLAYER] TODOS OS JOGADORES MORRERAM! FIM DE JOGO!")
		rpc_show_game_over.rpc()

@rpc("any_peer", "call_local", "reliable")
func sync_lives(new_lives: int) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	lives = new_lives

@rpc("any_peer", "call_local", "reliable")
func rpc_play_distant_scream(at_pos: Vector3) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	if is_multiplayer_authority() and not multiplayer.is_server():
		return
	if scream_audio_player:
		scream_audio_player.global_position = at_pos
		scream_audio_player.stream = SoundBank.get_sound("grito")
		scream_audio_player.pitch_scale = randf_range(0.9, 1.1)
		scream_audio_player.volume_db = 0.0
		scream_audio_player.play()

@rpc("any_peer", "call_local", "reliable")
func rpc_trigger_jumpscare(capture_index: int) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	if not is_multiplayer_authority():
		return

	var phrase_indices: Array[int] = []
	for i in range(jumpscare_phrases.size()):
		if i != _last_jumpscare_phrase_idx:
			phrase_indices.append(i)
	var chosen_idx: int = phrase_indices.pick_random()
	_last_jumpscare_phrase_idx = chosen_idx

	var chosen_phrase = jumpscare_phrases[chosen_idx].replace("[nome]", player_name)
	_play_jumpscare_sequence(chosen_phrase, capture_index)

func _play_jumpscare_sequence(phrase_text: String, capture_idx: int) -> void:
	if not jumpscare_control:
		return

	var idx: int = clampi(capture_idx, 0, 2)
	var duration: float = jumpscare_durations[idx]
	var p_pitch: float = jumpscare_pitches[idx]
	var p_vol: float = jumpscare_volumes_db[idx]
	var shake_mult: float = jumpscare_shake_multipliers[idx]

	# O susto antigo (tela preta + rosto quadrado) fica escondido
	for nome in ["BlackRect", "WhiteFlashRect", "MonsterFace"]:
		var velho := jumpscare_control.get_node_or_null(nome) as CanvasItem
		if velho:
			velho.visible = false
	var phrase_label = jumpscare_control.get_node_or_null("PhraseLabel") as Label
	if phrase_label:
		phrase_label.visible = false

	var tela_size: Vector2 = jumpscare_control.get_viewport_rect().size
	jumpscare_control.visible = true

	# Camadas novas, criadas na hora: vinheta, rosto, flash vermelho, frase
	var vinheta := TextureRect.new()
	vinheta.texture = Susto.fazer_vinheta()
	vinheta.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vinheta.stretch_mode = TextureRect.STRETCH_SCALE
	vinheta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jumpscare_control.add_child(vinheta)

	var rosto := TextureRect.new()
	var tex_a: ImageTexture = Susto.fazer_rosto(0.2, 11)
	var tex_b: ImageTexture = Susto.fazer_rosto(1.0, 12)
	rosto.texture = tex_a
	rosto.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rosto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rosto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var altura: float = tela_size.y * (0.95 + 0.12 * idx)
	var largura: float = altura * 0.75
	rosto.size = Vector2(largura, altura)
	rosto.pivot_offset = rosto.size / 2.0
	rosto.position = (tela_size - rosto.size) / 2.0
	rosto.scale = Vector2(0.15, 0.15)
	rosto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jumpscare_control.add_child(rosto)

	var flash := ColorRect.new()
	flash.color = Color(0.9, 0.0, 0.0, 0.0)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jumpscare_control.add_child(flash)

	var frase := Label.new()
	frase.text = phrase_text
	frase.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	frase.position = Vector2(-tela_size.x / 2.0, -tela_size.y * 0.22)
	frase.size = Vector2(tela_size.x, 90)
	frase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	frase.add_theme_font_size_override("font_size", 40 + 6 * idx)
	frase.add_theme_color_override("font_color", Color(0.85, 0.05, 0.05))
	frase.add_theme_color_override("font_outline_color", Color.BLACK)
	frase.add_theme_constant_override("outline_size", 10)
	frase.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jumpscare_control.add_child(frase)

	# Som principal do susto (alto, gerado por código) + camadas do banco de sons
	var som_susto := AudioStreamPlayer.new()
	som_susto.stream = Susto.fazer_som(maxf(duration, 2.6))
	som_susto.volume_db = 6.0
	add_child(som_susto)
	som_susto.finished.connect(som_susto.queue_free)
	som_susto.play()
	# Som: grito alto + batida grave + camada grave do grito
	if scream_audio_player:
		scream_audio_player.stream = SoundBank.get_sound("grito")
		scream_audio_player.pitch_scale = p_pitch
		scream_audio_player.volume_db = p_vol + 3.0
		scream_audio_player.play()
	_tocar_camada("pancada", 8.0, 0.55)
	_tocar_camada("grito", p_vol - 2.0, p_pitch * 0.5)
	# A voz fala o nome, logo depois do pulo
	get_tree().create_timer(0.25).timeout.connect(func(): Susto.falar(phrase_text))

	# O rosto salta pra frente em 0.12 s, depois cresce devagar e treme
	var pulo := create_tween()
	pulo.tween_property(rosto, "scale", Vector2(1.0, 1.0), 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	flash.color.a = 0.8
	var piscar := create_tween()
	piscar.tween_property(flash, "color:a", 0.0, 0.35)

	var elapsed: float = 0.0
	var base_shake: float = 10.0 * shake_mult
	var proximo_quadro: float = 0.0
	var quadro_b: bool = false
	while elapsed < duration:
		var delta_t: float = get_process_delta_time()
		elapsed += delta_t
		var cresce: float = 1.0 + 0.25 * (elapsed / duration)
		rosto.scale = Vector2(cresce, cresce) if elapsed > 0.12 else rosto.scale
		rosto.position = (tela_size - rosto.size) / 2.0 + Vector2(randf_range(-base_shake, base_shake), randf_range(-base_shake, base_shake))
		rosto.rotation = randf_range(-0.03, 0.03) * shake_mult
		proximo_quadro -= delta_t
		if proximo_quadro <= 0.0:
			quadro_b = not quadro_b
			rosto.texture = tex_b if quadro_b else tex_a
			proximo_quadro = randf_range(0.05, 0.12)
			if randf() < 0.3:
				flash.color.a = 0.35
				var f2 := create_tween()
				f2.tween_property(flash, "color:a", 0.0, 0.15)
		await get_tree().process_frame
		if not is_inside_tree():
			return

	# Corte seco, depois o escuro some devagar (a tela de morte/espectador assume)
	rosto.visible = false
	frase.visible = false
	vinheta.visible = false
	flash.color = Color(0, 0, 0, 1)
	var fim := create_tween()
	fim.tween_property(flash, "color:a", 0.0, 0.8)
	await fim.finished
	for n in [vinheta, rosto, flash, frase]:
		n.queue_free()
	jumpscare_control.visible = false

func _tocar_camada(nome: String, volume_db: float, pitch: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = SoundBank.get_sound(nome)
	p.volume_db = volume_db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

@rpc("any_peer", "call_local", "reliable")
func rpc_become_spectator() -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	is_dead = true
	# Morreu no meio de um bilhete/corda/carregada: não pode ficar travado
	cutscene_lock = false
	_carregado_por = null
	remove_from_group("players")
	if collision_shape:
		collision_shape.disabled = true
	if mesh:
		mesh.visible = false
	if flashlight:
		flashlight.visible = false
	if has_node("Head/Detector"):
		detector.visible = false
		detector.set_active(false)
	# Tela "VOCÊ MORREU" só pra quem morreu (depois encolhe pra ele espiar os outros)
	if is_multiplayer_authority():
		var tf := get_tree().get_first_node_in_group("tela_fim")
		if tf:
			tf.morreu()

@rpc("any_peer", "call_local", "reliable")
func rpc_show_game_over() -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	var tf := get_tree().get_first_node_in_group("tela_fim")
	if tf:
		tf.todos_morreram()
	elif game_over_control:
		game_over_control.visible = true

# Trava o jogador olhando pra um ponto (cena), e opcionalmente a voz fala uma frase
@rpc("any_peer", "call_local", "reliable")
func rpc_cutscene(duracao: float, olhar: Vector3, frase: String = "") -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	cutscene_lock = true
	var d: Vector3 = olhar - global_position
	rotation.y = atan2(-d.x, -d.z)
	if head:
		head.rotation.x = 0.0
	if frase != "" and is_multiplayer_authority():
		get_tree().create_timer(1.5).timeout.connect(func(): Susto.falar(frase))
	await get_tree().create_timer(duracao).timeout
	cutscene_lock = false

func _pedir_spawn() -> void:
	if is_inside_tree() and multiplayer.has_multiplayer_peer() and multiplayer.get_unique_id() == name.to_int():
		server_pedir_spawn.rpc_id(1)

var _spawn_entregue: bool = false
@rpc("any_peer", "call_remote", "reliable")
func server_pedir_spawn() -> void:
	if not multiplayer.is_server() or _spawn_entregue:
		return
	var quem: int = multiplayer.get_remote_sender_id()
	if quem != name.to_int():
		return
	_spawn_entregue = true
	var nm = get_tree().current_scene
	if nm and "spawn_pos_de" in nm and nm.spawn_pos_de.has(quem):
		rpc_teleport.rpc_id(quem, nm.spawn_pos_de[quem])
	# O dono replica o próprio nome: sem avisar ele, o "Jogador" padrão dele volta por cima do nome certo
	if nm and "_nomes" in nm and nm._nomes.has(quem):
		set_player_name.rpc(nm._nomes[quem])

@rpc("any_peer", "call_local", "reliable")
func rpc_teleport(target_position: Vector3) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	global_position = target_position
	velocity = Vector3.ZERO

# ==============================================================================
# CONFIGURAÇÃO AUTOMÁTICA DE INPUTS (FALLBACK DE SEGURANÇA)
# ==============================================================================
func _setup_default_inputs() -> void:
	_add_action_key("move_forward", KEY_W)
	_add_action_key("move_back", KEY_S)
	_add_action_key("move_left", KEY_A)
	_add_action_key("move_right", KEY_D)
	_add_action_key("sprint", KEY_SHIFT)
	_add_action_key("toggle_flashlight", KEY_F)
	_add_action_key("toggle_detector", KEY_Q)
	_add_action_key("interact", KEY_E)
	_add_action_key("drop_item", KEY_G)
	_add_action_key("debug_overlay", KEY_F3)
	_add_action_key("slot_1", KEY_1)
	_add_action_key("slot_2", KEY_2)
	_add_action_key("slot_3", KEY_3)
	_add_action_key("slot_4", KEY_4)

func _add_action_key(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = keycode
		InputMap.action_add_event(action, ev)

func shake_camera(duration: float, intensity: float = 0.25) -> void:
	if not is_multiplayer_authority():
		return
	_shake_timer = duration
	_shake_intensity = intensity

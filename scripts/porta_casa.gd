extends Node3D
## Porta da casa de velório (Vigília). Gira em volta da dobradiça (a origem deste nó).
## Interação: o raio do jogador (máscara 8) acerta a Area3D "InteractionArea", que é filha
## direta deste nó (grupo "interactables"), e chama usar(). O pedido vai ao servidor, que
## aplica em todos (RPC pequeno no próprio nó; os caminhos batem porque a casa é montada
## igual em todas as máquinas). A lógica pode usar `trancada`, `aberta` e `definir(v)`.

signal mudou(aberta: bool)

const SOM_ABRE := "res://audio/casa/porta_abre.ogg"
const SOM_FECHA := "res://audio/casa/porta_fecha.ogg"
const TEMPO := 0.9

var largura: float = 1.0
var altura: float = 2.15
var abertura_graus: float = 100.0      # o sinal escolhe para que lado ela abre
var material: Material = null
var trancada: bool = false
var aberta: bool = false
var enabled: bool = true
var prompt_text: String = "Abrir porta"

var _folha: Node3D
var _tw: Tween
var _som: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group("interactables")
	add_to_group("porta_casa")
	_folha = Node3D.new()
	_folha.name = "Folha"
	add_child(_folha)
	var esp := 0.05
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(largura, altura, esp)
	mi.mesh = bm
	mi.position = Vector3(largura * 0.5, altura * 0.5, 0)
	if material:
		mi.material_override = material
	_folha.add_child(mi)
	# almofadas (relevo da porta) e maçaneta
	for k in 2:
		var alm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(largura * 0.62, altura * 0.3, esp + 0.03)
		alm.mesh = am
		alm.position = Vector3(largura * 0.5, altura * (0.3 + 0.42 * k), 0)
		if material:
			alm.material_override = material
		_folha.add_child(alm)
	var mac := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.035
	sm.height = 0.07
	sm.radial_segments = 8
	sm.rings = 4
	mac.mesh = sm
	var latao := StandardMaterial3D.new()
	latao.albedo_color = Color(0.42, 0.33, 0.16)
	latao.metallic = 0.8
	latao.roughness = 0.45
	mac.material_override = latao
	mac.position = Vector3(largura - 0.09, 1.0, 0)
	mac.scale = Vector3(1, 1, 2.6)
	_folha.add_child(mac)
	# colisão que gira com a folha (bloqueia jogador, padre e visão do padre: camada 1)
	var corpo := AnimatableBody3D.new()
	corpo.name = "Corpo"
	corpo.sync_to_physics = false
	corpo.collision_layer = 1
	corpo.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(largura, altura, 0.08)
	cs.shape = bs
	cs.position = mi.position
	corpo.add_child(cs)
	_folha.add_child(corpo)
	# área de interação: fica no vão (não gira), filha direta deste nó
	var area := Area3D.new()
	area.name = "InteractionArea"
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitoring = false
	var acs := CollisionShape3D.new()
	var abs3 := BoxShape3D.new()
	abs3.size = Vector3(largura, altura, 0.12)
	acs.shape = abs3
	acs.position = Vector3(largura * 0.5, altura * 0.5, 0)
	area.add_child(acs)
	add_child(area)
	_som = AudioStreamPlayer3D.new()
	_som.position = Vector3(largura * 0.5, 1.2, 0)
	_som.unit_size = 4.0
	_som.max_distance = 22.0
	_som.bus = "Master"
	add_child(_som)
	_atualizar_prompt()
	# quem entra depois pede o estado ao servidor
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server() \
			and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_pedir_estado.rpc_id(1)


func usar(_player: Node) -> void:
	if not enabled:
		return
	if trancada:
		_tocar(SOM_FECHA, 0.6)
		return
	pedir_alternar.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func pedir_alternar() -> void:
	if not multiplayer.is_server():
		return
	var quem := multiplayer.get_remote_sender_id()
	if quem != 0 and quem != 1 and not multiplayer.get_peers().has(quem):
		return
	if trancada:
		return
	definir(not aberta)


## Só no servidor: abre/fecha para todos.
func definir(v: bool) -> void:
	if not multiplayer.is_server():
		return
	_aplicar.rpc(v)


@rpc("any_peer", "call_remote", "reliable")
func _pedir_estado() -> void:
	if multiplayer.is_server() and aberta:
		_aplicar.rpc_id(multiplayer.get_remote_sender_id(), true)


@rpc("authority", "call_local", "reliable")
func _aplicar(v: bool) -> void:
	if v == aberta:
		return
	aberta = v
	# Aberta não bloqueia ninguém (a folha só gira por enfeite): senão o padre e os jogadores
	# esbarram na folha aberta dentro do cômodo.
	var corpo := _folha.get_node_or_null("Corpo") as CollisionObject3D
	if corpo:
		corpo.collision_layer = 0 if v else 1
	_atualizar_prompt()
	if _tw and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	_tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var alvo := deg_to_rad(abertura_graus) if v else 0.0
	_tw.tween_property(_folha, "rotation:y", alvo, TEMPO)
	_tocar(SOM_ABRE if v else SOM_FECHA, 1.0)
	mudou.emit(v)


func _atualizar_prompt() -> void:
	prompt_text = "Fechar porta" if aberta else "Abrir porta"


func _tocar(caminho: String, vol: float) -> void:
	if not ResourceLoader.exists(caminho):
		return
	_som.stream = load(caminho)
	_som.volume_db = linear_to_db(vol)
	_som.pitch_scale = randf_range(0.92, 1.06)
	_som.play()

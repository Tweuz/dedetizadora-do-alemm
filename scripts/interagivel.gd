extends Node3D

# ==============================================================================
# OBJETO INTERAGÍVEL (tecla E): bancos, gavetas, alavancas, pentagrama...
# ==============================================================================
# O jogador olha pra ele (raio de interação, camada 8) e aparece "[E] <texto>".
# Ao apertar E, o pedido vai pro servidor (nó "Historia"), que decide o que acontece.

signal ajustado(ligado: bool)   # o servidor mexeu no `enabled` (mesmo para o mesmo valor): o visual escuta

@export var id: String = ""
@export var prompt_text: String = "Interagir"
@export var enabled: bool = true:
	set(v):
		enabled = v
		_update_area()
		ajustado.emit(v)
@export var area_size: Vector3 = Vector3(1.6, 1.6, 1.6)

var _area: Area3D = null

func _ready() -> void:
	add_to_group("interactables")
	_area = Area3D.new()
	_area.name = "InteractionArea"
	_area.collision_layer = 8
	_area.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = area_size
	cs.shape = bs
	_area.add_child(cs)
	add_child(_area)
	_update_area()

func _update_area() -> void:
	if _area:
		_area.collision_layer = 8 if enabled else 0

# Chamado no computador de quem apertou E
func usar(_player: Node) -> void:
	if not enabled:
		return
	var h: Node = get_tree().root.find_child("Historia", true, false)
	if h == null:
		return
	# Bilhetes e diário: só abre a leitura aqui (o diário ainda avisa o servidor)
	if id.begins_with("n_") or id == "diario":
		_som_papel()
		h.ler_nota(id, global_position)
		return
	if h.has_method("pedir"):
		h.pedir.rpc_id(1, id)


# Papel sendo aberto (só na tela de quem leu; audio/efeitos/papel.ogg)
func _som_papel() -> void:
	var p := AudioStreamPlayer.new()
	p.stream = preload("res://audio/efeitos/papel.ogg")
	p.volume_db = -6.0
	get_tree().current_scene.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

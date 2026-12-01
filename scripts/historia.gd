extends Node

# ==============================================================================
# HISTÓRIA E PUZZLES (o servidor decide; todos os jogadores recebem o resultado)
# ==============================================================================
# Cada coisa que pode mudar no jogo tem um "id" (ex.: "banco_secreto").
# O jogador pede (pedir), o servidor confere as regras, e manda aplicar pra todos.

const SoundBank = preload("res://scripts/sound_bank.gd")

signal mudou(id: String, valor)

var estado: Dictionary = {}

func tem(id: String) -> bool:
	return estado.get(id, false) == true

# Qualquer jogador pede pra interagir; só o servidor decide
@rpc("any_peer", "call_local", "reliable")
func pedir(id: String) -> void:
	if not multiplayer.is_server():
		return
	var remetente: int = multiplayer.get_remote_sender_id()
	_servidor_processa(id, remetente)

func _servidor_processa(id: String, _remetente: int) -> void:
	match id:
		"banco_secreto":
			if not tem(id):
				_definir(id, true)

func _definir(id: String, valor) -> void:
	estado[id] = valor
	aplicar.rpc(id, valor)

@rpc("authority", "call_local", "reliable")
func aplicar(id: String, valor) -> void:
	estado[id] = valor
	_efeito(id, valor)
	mudou.emit(id, valor)

# Quem entra no meio da partida recebe tudo que já aconteceu
func enviar_estado_para(peer: int) -> void:
	for k in estado:
		aplicar.rpc_id(peer, k, estado[k])

func _efeito(id: String, valor) -> void:
	match id:
		"banco_secreto":
			if valor == true:
				_abrir_banco_secreto()

func _abrir_banco_secreto() -> void:
	var banco: Node3D = get_tree().get_first_node_in_group("banco_secreto") as Node3D
	if banco == null:
		return
	var tw := create_tween()
	tw.tween_property(banco, "position:z", banco.position.z - 3.4, 1.6).set_trans(Tween.TRANS_SINE)
	var p := AudioStreamPlayer3D.new()
	p.stream = SoundBank.get_sound("rangido")
	p.unit_size = 10.0
	p.volume_db = 3.0
	banco.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

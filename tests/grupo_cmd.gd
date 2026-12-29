extends Node
# Canal de teste entre os processos (/root/Cmd em todos): o anfitrião manda fazer, o cliente responde.
signal resposta(quem: int, chave: String, valor)
var executar: Callable

@rpc("authority", "call_remote", "reliable")
func faz(cmd: String, args: Array) -> void:
	if executar.is_valid():
		executar.call(cmd, args)

@rpc("any_peer", "call_remote", "reliable")
func diz(chave: String, valor) -> void:
	resposta.emit(multiplayer.get_remote_sender_id(), chave, valor)

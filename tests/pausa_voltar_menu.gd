extends SceneTree
# Abre partida, pausa, muda volume, continua, volta ao menu e começa outra partida (sem erro no log).
# Voltar ao menu pela pausa e começar outra partida; também confere volume na hora e mouse
var f := 0
var fase := 0
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _pausa() -> Node:
	for c in current_scene.get_children():
		if c.get_script() and str(c.get_script().resource_path).ends_with("pausa.gd"): return c
	return null
func _process(_d: float) -> bool:
	f += 1
	if fase == 0 and f == 5:
		current_scene._on_host_requested("A", 1); fase = 1
	elif fase == 1 and f == 120:
		var p := _pausa()
		var antes := AudioServer.get_bus_volume_db(0)
		var Config = load("res://scripts/configuracoes.gd")
		p.abrir()
		Config.vol_geral = 0.3; Config.aplicar(self)
		var depois := AudioServer.get_bus_volume_db(0)
		print("OK   volume muda na hora (%.1f -> %.1f dB)" % [antes, depois] if depois < antes - 1.0 else "FALHA volume nao mudou %.1f %.1f" % [antes, depois])
		Config.vol_geral = 0.8; Config.aplicar(self)
		p.fechar()
		print("OK   mouse capturado ao continuar" if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else "FALHA mouse modo %d" % Input.mouse_mode)
		p.abrir()
		p._voltar_menu(); fase = 2; f = 0
	elif fase == 2 and f == 30:
		var menu = current_scene.get_node_or_null("UI/Menu")
		print("OK   voltou ao menu" if menu and menu.visible and root.multiplayer.multiplayer_peer is OfflineMultiplayerPeer else "FALHA nao voltou ao menu")
		print("OK   sem jogadores velhos" if get_nodes_in_group("players").is_empty() else "FALHA jogadores velhos: %d" % get_nodes_in_group("players").size())
		menu._fim_intro()
		current_scene._on_host_requested("B", 2); fase = 3; f = 0
	elif fase == 3 and f == 120:
		var ps := get_nodes_in_group("players")
		var h = current_scene.get_node_or_null("Historia")
		print("OK   segunda partida: 1 jogador, dificuldade 2" if ps.size() == 1 and h and h.dificuldade() == 2 else "FALHA segunda partida ps=%d" % ps.size())
		print("OK   padre existe" if get_first_node_in_group("ghost") != null else "FALHA sem padre")
		quit()
	return false

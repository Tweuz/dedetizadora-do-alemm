extends SceneTree
# Rodar junto com tests/mp_host_cai.gd: entra, o host sai, confere volta ao menu com aviso e sem intro.
var t := 0.0
var fase := 0
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(d: float) -> bool:
	t += d
	if fase == 0 and t > 5.0:
		current_scene._on_join_requested("127.0.0.1", "Cliente"); fase = 1
	if fase == 1 and get_nodes_in_group("players").size() >= 2:
		print("CLIENTE: entrou"); fase = 2; t = 0
	if fase == 2 and t > 8.0:
		var menu = current_scene.get_node_or_null("UI/Menu")
		var st: String = menu._status.text if menu else ""
		print("CLIENTE status: ", st)
		print("OK   voltou ao menu" if menu and menu.visible else "FALHA menu nao visivel")
		print("OK   sem intro" if menu and not menu._intro_ativa and menu._telas["principal"].visible else "FALHA intro tocou")
		print("OK   aviso do anfitriao" if "anfitrião saiu" in st else "FALHA sem aviso")
		print("OK   sem jogadores velhos" if get_nodes_in_group("players").is_empty() else "FALHA jogadores: %d" % get_nodes_in_group("players").size())
		print("OK   mouse visivel" if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE else "FALHA mouse %d" % Input.mouse_mode)
		quit()
	if t > 60: print("FALHA tempo"); quit()
	return false

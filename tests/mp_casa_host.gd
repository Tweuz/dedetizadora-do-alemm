extends SceneTree
# Par com tests/mp_casa_client.gd (host primeiro). Vigília de verdade: o cliente monta a casa sozinho,
# só nasce depois de pronto e vê o mesmo padre; o pedido de vela do cliente é decidido pelo host.
var main: Node
var n: Node
var t0 := 0.0
var step := 0
var falhas := 0
func ok(c: bool, m: String) -> void:
	if not c:
		falhas += 1
		print("HOST FALHA: ", m)
	else:
		print("HOST OK   ", m)
func _initialize() -> void:
	Engine.set_meta("modo_noite", true)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	t0 = Time.get_ticks_msec() / 1000.0
func agora() -> float: return Time.get_ticks_msec() / 1000.0 - t0
func _process(_d: float) -> bool:
	var t := agora()
	if step == 0 and t > 1.0:
		n = main.get_node("Noite")
		main._on_host_requested("Host", 1, false)
		step = 1
	if step == 1 and get_nodes_in_group("players").size() >= 2:
		print("HOST: 2 jogadores em ", snappedf(t, 0.1), " s")
		var spawns: Array = get_nodes_in_group("spawn_jogador")
		for p in get_nodes_in_group("players"):
			var perto := false
			for s in spawns:
				if p.global_position.distance_to((s as Node3D).global_position) < 1.5:
					perto = true
			ok(perto, "jogador %s nasceu no hall" % p.name)
		set_meta("t1", t); step = 2
	if step == 2 and t - get_meta("t1") > 3.0:
		n._novo_chamado("velas")
		set_meta("t2", t); step = 3
	if step == 3 and t - get_meta("t2") > 9.0:
		ok(not n.chamados.has("velas") or int(n.chamados["velas"].get("acesas", -1)) == 3, "cliente acendeu as velas pela rede")
		print("HOST CASA: ", "OK" if falhas == 0 else "%d falhas" % falhas)
		quit(falhas)
	return false

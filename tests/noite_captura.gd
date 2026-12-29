extends SceneTree
# Captura na casa:  no servidor: troca o cemitério pela casa, jogador nasce no hall, padre dorme na cripta,
# acorda na 1ª badalada e anda pela casa; pilhas nascem nos pontos de item.
var main: Node
var n: Node
var t0 := 0.0
var step := 0
var falhas := 0
var g: Node
var pos0 := Vector3.ZERO
var max_y := -99.0
var visitou := {}
func ok(c: bool, m: String) -> void:
	if not c:
		falhas += 1
		print("FALHA: ", m)
	else:
		print("OK   ", m)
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
		main._on_host_requested("Host", 1, true)
		step = 1; set_meta("t1", t)
	if step == 1 and n.mundo_pronto and get_nodes_in_group("players").size() >= 1 and get_first_node_in_group("ghost") != null:
		ok(main.get_node_or_null("Cemiterio") == null, "cemitério removido")
		ok(main.get_node_or_null("CasaVelorio") != null, "casa montada")
		var p: Node3D = get_nodes_in_group("players")[0]
		var spawns := get_nodes_in_group("spawn_jogador")
		var perto := false
		for s in spawns:
			if p.global_position.distance_to((s as Node3D).global_position) < 1.0:
				perto = true
		ok(perto, "jogador nasceu num ponto spawn_jogador (%v)" % p.global_position)
		g = get_first_node_in_group("ghost")
		ok(g.current_phase == g.Phase.PRESENCE, "padre dorme (vigília)")
		ok(g.global_position.y < -2.0, "padre dorme na cripta (%v)" % g.global_position)
		ok(get_nodes_in_group("patrol_points").size() >= 30, "rota do padre = pontos de patrulha (%d)" % get_nodes_in_group("patrol_points").size())
		var pilhas := 0
		for it in get_nodes_in_group("items"):
			if str(it.get("item_id")) == "pilha":
				pilhas += 1
		ok(pilhas >= 5, "pilhas nasceram na casa (%d)" % pilhas)
		print("casa montada em ", snappedf(t - get_meta("t1"), 0.1), " s")
		n.escala_tempo = 1.0
		n._badalada()
		ok(g.current_phase == g.Phase.PRESENCE and n._acordar_em > 20.0, "1ª badalada: o padre ainda dorme (folga de %.0f s)" % n._acordar_em)
		n._acordar_em = 0.05
		set_meta("t2", t); step = 2
	if step == 2 and t - get_meta("t2") > 1.0:
		ok(get_nodes_in_group("jaulas").size() == 4, "4 jaulas na casa")
		var js := get_nodes_in_group("players")
		ok(js.size() == 1, "um jogador")
		g = get_first_node_in_group("ghost")
		js[0].call("server_handle_caught")
		set_meta("t3", t); step = 3
	if step == 3 and t - get_meta("t3") > 45.0:
		var js2 := get_nodes_in_group("players")
		ok(js2.size() == 1, "jogador vivo após 1ª captura")
		if js2.size() == 1:
			var p: Node3D = js2[0]
			var dmin := 999.0
			for j in get_nodes_in_group("jaulas"):
				dmin = minf(dmin, p.global_position.distance_to((j as Node3D).global_position))
			ok(dmin < 3.0 and p.global_position.y < -1.0, "capturado vai para jaula do porão (a %.1f m, %v)" % [dmin, p.global_position])
		print("NOITE CAPTURA: ", "OK" if falhas == 0 else "%d falhas" % falhas)
		quit(falhas)
	return false

extends SceneTree
var main: Node
var t0 := 0.0
var step := 0
var eu: Node
var g: Node
var h: Node
var carregou := 0
var perto := 0
var visto_alcapao := false
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	t0 = Time.get_ticks_msec() / 1000.0
func agora() -> float: return Time.get_ticks_msec() / 1000.0 - t0
func _process(_d: float) -> bool:
	var t := agora()
	if not is_instance_valid(main):   # o host fechou: a cena recarregou para o menu
		print("CLIENTE: host saiu, fim"); quit(); return false
	if step == 0 and t > 6.0:
		main._on_join_requested("127.0.0.1", "Cliente"); step = 1
	if step == 1:
		for p in get_nodes_in_group("players"):
			if p.is_multiplayer_authority(): eu = p
		g = get_first_node_in_group("ghost")
		if eu and g:
			h = main.get_node_or_null("Historia")
			print("CLIENTE: entrou. players=", get_nodes_in_group("players").size(), " fantasma_visual=", g.get("_visual") != null)
			print("CLIENTE nome_eu=", eu.player_name, " nome_host=", [get_nodes_in_group("players").filter(func(x): return x != eu)[0].player_name])
			print("CLIENTE OK padre visivel no cliente" if g.get("_visual") != null else "CLIENTE FALHA padre sem visual")
			step = 2; set_meta("t2", t)
	if step == 2 and t - get_meta("t2") > 2.0:
		step = 3
	if step >= 3 and is_instance_valid(eu):
		var al = main.find_child("AlcapaoFerro", true, false)
		if al and not visto_alcapao:
			for c in al.get_children():
				if c.get("id") == "corda_descer": visto_alcapao = true; print("CLIENTE OK alçapão aberto sincronizou (corda criada)")
		if eu.get("_carregado_por") != null:
			carregou += 1
			if eu.global_position.distance_to(g.global_position) < 2.5: perto += 1
		if step == 3 and carregou > 20:
			print("CLIENTE: carregado, amostras=", carregou, " perto=", perto); step = 4
		if step == 4 and eu.get("_carregado_por") == null:
			print("CLIENTE OK carregado e solto, cutscene_lock=", eu.cutscene_lock, " pos=", eu.global_position)
			print("CLIENTE OK" if perto > carregou * 0.7 and not eu.cutscene_lock else "CLIENTE FALHA carga")
			step = 6
		if step == 6 and not eu.cutscene_lock:
			h.ler_nota("n_banco", Vector3.ZERO)
			var travou: bool = eu.cutscene_lock
			h._leitura_t -= 1.0
			var ev := InputEventAction.new(); ev.action = "interact"; ev.pressed = true
			h._unhandled_input(ev)
			print("CLIENTE OK leitor trava/destrava" if travou and not eu.cutscene_lock else "CLIENTE FALHA leitor travou=%s depois=%s" % [travou, eu.cutscene_lock])
			step = 5
		if step == 5 and t - get_meta("t2") > 45.0:
			print("CLIENTE nome_final=", eu.player_name)
			quit()
	if t > 150: print("CLIENTE timeout step=", step, " visto_alcapao=", visto_alcapao, " carregou=", carregou); quit()
	return false

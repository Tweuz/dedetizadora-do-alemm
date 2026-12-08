extends SceneTree
# Par com tests/mp_client.gd (2 terminais): o cliente vê o padre, a grade do subsolo aberta chega a ele, o padre pega o
# cliente e o leva à jaula (o host vê ele carregado perto do padre), o leitor de bilhete trava e destrava.
var main: Node
var t0 := 0.0
var step := 0
var cliente: Node
var g: Node
var h: Node
var carga_visto := 0
var carga_amostras := 0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	t0 = Time.get_ticks_msec() / 1000.0
func agora() -> float: return Time.get_ticks_msec() / 1000.0 - t0
func _process(_d: float) -> bool:
	var t := agora()
	if step == 0 and t > 1.0:
		main._on_host_requested("Host", 1); step = 1
	var ps := get_nodes_in_group("players")
	if step == 1 and ps.size() >= 2:
		print("HOST: 2 jogadores conectados em ", snappedf(t, 0.1), "s")
		g = get_first_node_in_group("ghost"); h = main.get_node("Historia")
		main._on_gate_slammed()
		g.current_phase = g.Phase.ACTIVE
		step = 2; set_meta("t2", t)
	if step == 2 and t - get_meta("t2") > 4.0:
		h._definir("porta_subsolo_aberta", true); step = 3; set_meta("t3", t)
	if step == 3 and t - get_meta("t3") > 1.0:
		for p in ps:
			if str(p.name).to_int() != 1: cliente = p
		cliente.rpc_teleport.rpc(Vector3(0, 0.5, 5)); step = 35; set_meta("t35", t)
	if step == 35 and t - get_meta("t35") > 1.5:
		# se ainda não pegou, põe o padre de frente para o cliente e manda perseguir
		if cliente.lives >= 3 and not g._script_lock:
			g.global_position = cliente.global_position + Vector3(0.8, -0.3, 0)
			g._enter_chase(cliente)
		step = 4; set_meta("t4", t)
	# conta a carga desde o teleporte: a captura vem logo e a jaula fica perto (a carga dura poucos segundos)
	if step in [35, 4] and is_instance_valid(cliente):
		var cb = cliente.get("_carregado_por")
		if cb != null:
			carga_amostras += 1
			if cliente.global_position.distance_to(g.global_position) < 2.5: carga_visto += 1
	if step == 4 and t - get_meta("t4") > 30.0:
		print("HOST: cliente vidas=", cliente.lives, " amostras de carga=", carga_amostras, " perto_do_padre=", carga_visto)
		print("HOST OK vê cliente carregado" if cliente.lives < 3 and carga_amostras > 10 and carga_visto > carga_amostras * 0.7 else "HOST FALHA carga cliente")
		step = 5; set_meta("t5", t)
	if step == 5 and t - get_meta("t5") > 6.0:
		quit()
	if t > 150: print("HOST timeout step=", step); quit()
	return false

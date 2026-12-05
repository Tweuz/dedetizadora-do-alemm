extends SceneTree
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
		g.global_position = cliente.global_position + Vector3(0.8, -0.3, 0)
		g._enter_chase(cliente)
		step = 4; set_meta("t4", t)
	if step == 4:
		var cb = cliente.get("_carregado_por")
		if (cb != null) != has_meta("cb"):
			print("HOST dbg t=", snappedf(Time.get_ticks_msec() / 1000.0, 0.1), " carregado mudou -> ", cb, " t=", snappedf(t - get_meta("t4"), 0.2), " lock=", g._script_lock)
			if cb != null: set_meta("cb", true)
			else: remove_meta("cb")
		if int(t * 2) % 4 == 0 and not has_meta("p%d" % int(t)):
			set_meta("p%d" % int(t), true)
			print("HOST dbg t=", snappedf(t - get_meta("t4"), 0.1), " carregado=", cliente.get("_carregado_por"), " d=", snappedf(cliente.global_position.distance_to(g.global_position), 0.1), " vidas=", cliente.lives, " lock=", g._script_lock)
		if is_instance_valid(cliente) and cliente.get("_carregado_por") != null and cliente.lives < 3:
			carga_amostras += 1
			var d: float = cliente.global_position.distance_to(g.global_position)
			if d < 2.5: carga_visto += 1
		if t - get_meta("t4") > 30.0:
			print("HOST: cliente vidas=", cliente.lives, " amostras de carga=", carga_amostras, " perto_do_padre=", carga_visto)
			print("HOST OK vê cliente carregado" if carga_amostras > 10 and carga_visto > carga_amostras * 0.7 else "HOST FALHA carga cliente")
			step = 5; set_meta("t5", t)
	if step == 5 and t - get_meta("t5") > 6.0:
		quit()
	if t > 150: print("HOST timeout step=", step); quit()
	return false

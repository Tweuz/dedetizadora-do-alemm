extends SceneTree
var main: Node
var n: Node
var t0 := 0.0
var step := 0
var falhas := 0
func ok(c: bool, m: String) -> void:
	if not c:
		falhas += 1
		print("CLIENTE FALHA: ", m)
	else:
		print("CLIENTE OK   ", m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	t0 = Time.get_ticks_msec() / 1000.0
func agora() -> float: return Time.get_ticks_msec() / 1000.0 - t0
func no_do(id: String) -> Node3D:
	for x in n.get_children():
		if x is Node3D and x.get("id") == id:
			return x
	return null
func _process(_d: float) -> bool:
	var t := agora()
	if not is_instance_valid(main):
		print("CLIENTE CASA: ", "OK" if falhas == 0 and step >= 5 else "terminou cedo (falhas=%d step=%d)" % [falhas, step]); quit(); return false
	if step == 0 and t > 10.0:
		n = main.get_node("Noite")
		main._on_join_requested("127.0.0.1", "Cliente"); step = 1
	if step == 1 and n.ativa and n.mundo_pronto:
		var eu: Node3D = null
		for p in get_nodes_in_group("players"):
			if p.is_multiplayer_authority(): eu = p
		if eu != null and get_first_node_in_group("ghost") != null:
			ok(main.get_node_or_null("Cemiterio") == null and main.get_node_or_null("CasaVelorio") != null, "cliente trocou o cemitério pela casa")
			ok(n.regra != "", "cliente sabe a regra (%s)" % n.regra)
			set_meta("t1", t); step = 2
	if step == 2 and t - get_meta("t1") > 2.0 and no_do("ch_vela_0") != null:
		for p in get_nodes_in_group("players"):
			if p.is_multiplayer_authority():
				var perto := false
				for s in get_nodes_in_group("spawn_jogador"):
					if p.global_position.distance_to((s as Node3D).global_position) < 1.5:
						perto = true
				ok(perto, "cliente nasceu no hall (%v)" % p.global_position)
		set_meta("t2", t); step = 3
	if step == 3 and t - get_meta("t2") > 2.0:
		for p in get_nodes_in_group("players"):
			if p.is_multiplayer_authority():
				p.global_position = no_do("ch_vela_1").global_position + Vector3(0, 0.2, 1.0)
		set_meta("t2b", t); step = 31
	if step == 31 and t - get_meta("t2b") > 1.0:
		var h2: Node = main.get_node("Historia")
		for i in 3:
			h2.pedir.rpc_id(1, "ch_vela_%d" % i)
		set_meta("t3", t); step = 4
	if step == 4 and t - get_meta("t3") > 2.0:
		ok(no_do("ch_vela_0") == null or no_do("ch_vela_0").is_queued_for_deletion(), "velas somem no cliente depois de cumprido")
		step = 5
	return false

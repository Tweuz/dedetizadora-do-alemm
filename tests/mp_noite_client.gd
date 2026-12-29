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
		print("CLIENTE NOITE: ", "OK" if falhas == 0 and step >= 5 else "terminou cedo (falhas=%d step=%d)" % [falhas, step]); quit(); return false
	if step == 0 and t > 6.0:
		main._on_join_requested("127.0.0.1", "Cliente"); step = 1
		n = main.get_node("Noite")
	if step == 1 and n.ativa:
		ok(n.regra != "" and n.semente == 777, "cliente recebeu a noite (regra=%s semente=%d)" % [n.regra, n.semente])
		set_meta("t1", t); step = 2
	if step == 2 and no_do("ch_vela_0") != null:
		print("CLIENTE: as velas apareceram no cliente também")
		set_meta("t2", t); step = 3
	if step == 3 and t - get_meta("t2") > 3.0:
		var h: Node = main.get_node("Historia")
		for p in get_nodes_in_group("players"):
			if p.is_multiplayer_authority():
				p.global_position = no_do("ch_vela_1").global_position + Vector3(0, 0, 1.0)
		set_meta("t2b", t); step = 31
	if step == 31 and t - get_meta("t2b") > 1.0:
		var h2: Node = main.get_node("Historia")
		for i in 3:
			h2.pedir.rpc_id(1, "ch_vela_%d" % i)
		set_meta("t3", t); step = 4
	if step == 4 and t - get_meta("t3") > 1.5:
		ok(no_do("ch_vela_0") == null or no_do("ch_vela_0").is_queued_for_deletion(), "velas somem no cliente depois de cumprido")
		ok(n._hud_hora >= 1, "cliente viu a badalada (hora=%d)" % n._hud_hora)
		step = 5
	return false

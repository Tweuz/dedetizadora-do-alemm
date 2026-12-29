extends SceneTree
# Par com tests/mp_noite_client.gd (2 terminais, host primeiro). A noite chega ao cliente: regra, horas,
# chamado montado nos dois PCs e o pedido do cliente ("ch_*") é decidido pelo host.
var main: Node
var n: Node
var t0 := 0.0
var step := 0
var falhas := 0
func ok(c: bool, m: String) -> void:
	if not c:
		falhas += 1
		print("HOST FALHA: ", m)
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
	if step == 0 and t > 1.0:
		main._on_host_requested("Host", 1)
		n = main.get_node("Noite")
		n.iniciar(777, 1, false)
		step = 1
	if step == 1 and get_nodes_in_group("players").size() >= 2:
		print("HOST: 2 jogadores, regra=", n.regra)
		set_meta("t1", t); step = 2
	if step == 2 and t - get_meta("t1") > 2.0:
		n._novo_chamado("velas")
		n._badalada()
		set_meta("t2", t); step = 3
	if step == 3 and t - get_meta("t2") > 2.0:
		ok(no_do("ch_vela_0") != null, "velas existem no host")
		# o cliente se leva até a vela e pede; aqui o host só confere o resultado
		set_meta("t3", t); step = 4
	if step == 4 and t - get_meta("t3") > 9.0:
		ok(not n.chamados.has("velas") or int(n.chamados["velas"].get("acesas", -1)) == 3, "cliente acendeu as velas pelo pedido de rede")
		print("HOST NOITE: ", "OK" if falhas == 0 else "%d falhas" % falhas)
		quit(falhas)
	return false

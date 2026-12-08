extends SceneTree
# Vela do ritual com vários jogadores (rede de verdade, um processo por jogador):
#   Godot --headless --path . --script tests/mp_vela.gd -- --host 3     (espera 3 jogadores: host + 2 clientes)
#   Godot --headless --path . --script tests/mp_vela.gd -- --cli        (um por cliente; com tela e CAPTURA=1 salva print)
# O host comanda pelas fases (`teste_fase` no Historia, que chega a todos):
#   1 host pega a vela      -> todos veem a vela: no host presa na câmera, nos clientes no corpo do jogador "1"
#   2 host apaga             -> some de todos, volta ao castiçal, fumaça em todos
#   3 1º cliente pega a vela -> host e os outros clientes veem no corpo dele; ele vê na própria câmera
#   4 fim
var main: Node
var h; var v
var host := false
var n_esperado := 2
var t0 := 0.0
var fase_vista := 0
var t_fase := 0.0
var passo := 0
var falhas := 0
var tag := "HOST"
var cap := OS.get_environment("CAPTURA") == "1"

func ok(c: bool, m: String) -> void:
	print("%s %s %s" % [tag, "OK   " if c else "FALHA", m])
	if not c: falhas += 1

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	host = a.has("--host")
	var i := a.find("--host")
	if host and i + 1 < a.size():
		n_esperado = a[i + 1].to_int()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	t0 = _t()

func _t() -> float:
	return Time.get_ticks_msec() / 1000.0

func _eu() -> int:
	return root.multiplayer.get_unique_id() if root.multiplayer.has_multiplayer_peer() else 0

func _jogador(peer: int) -> Node3D:
	for p in get_nodes_in_group("players"):
		if str(p.name) == str(peer):
			return p
	return null

func _clientes() -> Array:
	var ids: Array = []
	for p in get_nodes_in_group("players"):
		var id := str(p.name).to_int()
		if id != 1:
			ids.append(id)
	ids.sort()
	return ids

# onde a vela está presa (no corpo de quem leva / na câmera de quem leva)
func _checa_portador(peer: int) -> void:
	var p := _jogador(peer)
	ok(p != null, "jogador %d existe aqui" % peer)
	if p == null:
		return
	ok(is_instance_valid(v._mao), "a vela levada existe aqui")
	if not is_instance_valid(v._mao):
		return
	if peer == _eu():
		ok(v._mao.get_parent() == p.camera, "vela presa na MINHA câmera")
	else:
		ok(v._mao.get_parent() == p, "vela presa no corpo do jogador %d" % peer)
		ok(v._mao.is_visible_in_tree(), "vela visível")
		var d: float = v._mao.global_position.distance_to(p.global_position + Vector3(0, 1.0, 0))
		ok(d < 0.8, "vela na altura da mão dele (%.2f m)" % d)
	ok(not v._vela_altar.visible, "castiçal vazio")

func _olhar_para(alvo: Node3D) -> void:
	var eu := _jogador(_eu())
	if eu == null or alvo == null:
		return
	var de: Vector3 = alvo.global_position + alvo.global_transform.basis.z * -2.2 + alvo.global_transform.basis.x * 0.6
	eu.global_position = de
	var d: Vector3 = alvo.global_position + Vector3(0, 1.1, 0) - (de + Vector3(0, 1.6, 0))
	eu.rotation.y = atan2(-d.x, -d.z)
	(eu.camera.get_parent() as Node3D).rotation.x = atan2(d.y, Vector2(d.x, d.z).length())

func _process(_d: float) -> bool:
	var t := _t() - t0
	if t > 120.0:
		print(tag, " FALHA tempo esgotado"); quit(1)
	if host:
		_host(t)
	else:
		_cli(t)
	return false

func _host(t: float) -> void:
	if passo == 0 and t > 1.0:
		main._on_host_requested("Host", 1); passo = 1
	if passo == 1 and get_nodes_in_group("players").size() >= n_esperado:
		passo = 2; t_fase = t
		print("HOST: %d jogadores" % n_esperado)
	if passo == 2 and t - t_fase > 14.0:   # deixa a abertura acabar
		h = main.get_node("Historia"); v = main.find_child("VelaRitual", true, false)
		var g: Node3D = get_first_node_in_group("ghost")
		if g:
			g.global_position = Vector3(300, 0, 300); g.set_physics_process(false)
		h._definir("pentagrama_cheio", true)
		var eu := _jogador(1)
		eu.global_position = Vector3(4.0, 0.2, -39.8)
		eu.rotation.y = 0.0
		h._servidor_processa("ritual_vela", 1)
		ok(int(h.estado.get("ritual_vela", 0)) == 1, "host pegou a vela")
		h._definir("teste_fase", 1)
		passo = 3; t_fase = t
	if passo == 3 and t - t_fase > 0.5:
		_checa_portador(1); passo = 4
	if passo == 4 and t - t_fase > 6.0:
		h._apagar_ritual("teste")
		h._definir("teste_fase", 2)
		passo = 5; t_fase = t
	if passo == 5 and t - t_fase > 1.0:
		ok(v._mao == null and v._vela_altar.visible, "apagou: voltou ao castiçal")
		passo = 6
	if passo == 6 and t - t_fase > 3.0:
		h._definir("teste_fase", 3)   # o 1º cliente pega
		passo = 7; t_fase = t
	if passo == 7 and t - t_fase > 4.0:
		var c: Array = _clientes()
		var pc := _jogador(int(c[0]))
		print("HOST vê o cliente %d em %s (castiçal a %.1f m); ritual_vela=%s" % [int(c[0]), pc.global_position, pc.global_position.distance_to(Vector3(4.0, 1.0, -40.8)), h.estado.get("ritual_vela")])
		ok(int(h.estado.get("ritual_vela", 0)) == int(c[0]), "o cliente %d pegou a vela" % int(c[0]))
		_checa_portador(int(c[0]))
		passo = 8; t_fase = t
	if passo == 8 and t - t_fase > 6.0:
		h._definir("teste_fase", 4)
		passo = 9; t_fase = t
	if passo == 9 and t - t_fase > 2.0:
		print("MP_VELA HOST: ", "OK" if falhas == 0 else "%d falhas" % falhas)
		quit(falhas)

func _cli(t: float) -> void:
	if passo == 0 and t > 4.0:
		main._on_join_requested("127.0.0.1", "Cli"); passo = 1
	if passo == 1 and root.multiplayer.has_multiplayer_peer() and _eu() > 1:
		tag = "CLI%d" % _eu()
		h = main.get_node_or_null("Historia"); v = main.find_child("VelaRitual", true, false)
		if h and v:
			passo = 2
	if passo < 2:
		return
	var fase: int = int(h.estado.get("teste_fase", 0))
	if fase != fase_vista:
		fase_vista = fase; t_fase = t
		var c: Array = _clientes()
		var sou_o_primeiro: bool = c.size() > 0 and int(c[0]) == _eu()
		if fase == 3 and sou_o_primeiro:
			var eu := _jogador(_eu())
			eu.global_position = Vector3(4.0, 0.2, -39.8)
			set_meta("pedir_em", t + 1.0)   # a posição nova chega ao host pelo sincronizador; o pedido espera
	if has_meta("pedir_em") and t >= float(get_meta("pedir_em")):
		remove_meta("pedir_em")
		h.pedir.rpc_id(1, "ritual_vela")
	if fase_vista in [1, 2, 3] and t - t_fase > 2.5 and not has_meta("feito_%d" % fase_vista):
		set_meta("feito_%d" % fase_vista, true)
		var c: Array = _clientes()
		match fase_vista:
			1:
				_checa_portador(1)
				_olhar_para(_jogador(1))
			2:
				ok(v._mao == null, "apagou: a vela sumiu da mão")
				ok(v._vela_altar.visible and v._chama_altar.visible, "voltou acesa ao castiçal")
				ok(v.find_children("*", "CPUParticles3D", false, false).size() >= 1, "vi a fumaça")
			3:
				_checa_portador(int(c[0]))
				if int(c[0]) != _eu():
					_olhar_para(_jogador(int(c[0])))
	# print depois de olhar (1,5 s)
	if cap and fase_vista in [1, 3] and t - t_fase > 4.5 and not has_meta("print_%d" % fase_vista):
		set_meta("print_%d" % fase_vista, true)
		root.get_viewport().get_texture().get_image().save_png("user://mp_vela_%d_fase%d.png" % [_eu(), fase_vista])
	if fase_vista == 4:
		print("MP_VELA %s: " % tag, "OK" if falhas == 0 else "%d falhas" % falhas)
		quit(falhas)

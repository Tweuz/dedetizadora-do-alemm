extends SceneTree
# Lanterna com pilha: gasta, recarrega, apaga no zero; pilhas no mapa; luz no padre o atordoa.
var main: Node
var frames := 0
func ok(c: bool, m: String) -> void: print(("OK   " if c else "FALHA ") + m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1)
	if frames == 240: root.find_child("Historia", true, false).spawn_fixos()
	if frames == 250: _roda()
	return false
func _roda() -> void:
	var g = get_first_node_in_group("ghost")
	var p = get_first_node_in_group("players")
	var h: Node = root.find_child("Historia", true, false)
	ok(p != null and g != null and h != null, "jogador, padre e historia existem")
	ok(p.bateria > 90.0, "começa com a pilha quase cheia (%.1f)" % p.bateria)
	p.bateria = 100.0
	# pilhas no mapa
	var n_pilhas := 0
	for it in get_nodes_in_group("items"):
		if it.item_id == "pilha": n_pilhas += 1
	ok(n_pilhas == h.PILHAS_POR_DIF[h.dificuldade()], "pilhas no mapa: %d (dif %d)" % [n_pilhas, h.dificuldade()])
	# gasta ligada, não gasta desligada
	p.flashlight.visible = false
	p._bateria_servidor(10.0)
	ok(is_equal_approx(p.bateria, 100.0), "desligada não gasta")
	p.flashlight.visible = true
	p._bateria_servidor(10.0)
	ok(p.bateria < 99.0 and p.bateria > 95.0, "ligada gasta (%.1f)" % p.bateria)
	# recarregar
	ok(p.server_recarregar() == false or p.bateria > 99.0, "cheia (ou quase) não aceita pilha")
	p.server_gastar_bateria(60.0)
	var antes: float = p.bateria
	ok(p.server_recarregar() == true and p.bateria > antes + 49.0, "pilha recarrega +50 (%.1f -> %.1f)" % [antes, p.bateria])
	p.bateria = 100.0
	ok(p.server_recarregar() == false, "pilha cheia: o item não é gasto")
	# zera: apaga e não liga
	p.bateria = 0.05
	p._bateria_servidor(1.0)
	ok(p.bateria == 0.0 and not p.flashlight.visible, "pilha zerada apaga a lanterna")
	p.toggle_flashlight()
	ok(not p.flashlight.visible, "sem pilha não liga")
	p.bateria = 100.0
	# pilha fraca enfraquece a luz (fator na luz)
	p.rpc_bateria(5.0)
	ok(float(p.flashlight.get_meta("bateria_fator", 1.0)) < 0.6, "pilha fraca: fator de luz %.2f" % float(p.flashlight.get_meta("bateria_fator", 1.0)))
	p.rpc_bateria(100.0)
	ok(float(p.flashlight.get_meta("bateria_fator", 1.0)) == 1.0, "pilha cheia: luz normal")
	# atordoar
	p.flashlight.visible = true
	g.current_phase = g.Phase.ACTIVE
	var antes_b: float = p.bateria
	g._atordoar_com_luz(p)
	ok(g.atordoado() and p.bateria < antes_b - 19.0, "atordoar gasta %.0f de pilha e para o padre" % (antes_b - p.bateria))
	var t0: float = g._stun_t
	g._physics_process(0.5)
	ok(g._stun_t < t0 and g.velocity == Vector3.ZERO, "atordoado fica parado e o tempo corre")
	g._stun_t = 0.0
	g._stun_cd = 0.0
	# luz firme no padre: ele no meio do caminho do olhar do jogador
	var cam: Camera3D = p.get_node("Head/Camera3D")
	var frente: Vector3 = -cam.global_transform.basis.z
	frente.y = 0.0
	g.global_position = cam.global_position + frente.normalized() * 5.0 - Vector3(0, 1.4, 0)
	g.velocity = Vector3.ZERO
	var apontando: bool = g._luz_no_padre(p)
	print("INFO luz_no_padre=", apontando, " (depende de linha de visão livre no ponto de nascimento)")
	if apontando:
		for i in range(70):
			g._vigiar_lanterna(0.016)
		ok(g.atordoado(), "1 s de luz firme atordoa o padre")
		g._stun_t = 0.0
		for i in range(70):
			g._vigiar_lanterna(0.016)
		ok(not g.atordoado(), "tempo de recarga: não atordoa de novo seguido")
	# luz apagada não atordoa
	g._stun_cd = 0.0
	g._stun_t = 0.0
	p.flashlight.visible = false
	for i in range(100):
		g._vigiar_lanterna(0.016)
	ok(not g.atordoado(), "lanterna apagada não atordoa")
	quit()

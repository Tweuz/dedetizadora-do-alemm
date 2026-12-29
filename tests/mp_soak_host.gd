extends SceneTree
# Teste longo em grupo: 30 min simulados (escala 10 = 3 min de relógio) com clientes de tests/mp_grupo_client.gd.
# Uso: ... --script tests/mp_soak_host.gd -- <total de jogadores>
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	var total := int(OS.get_cmdline_user_args()[0])
	Engine.set_meta("modo_noite", true)
	var cmd: Node = load("res://tests/grupo_cmd.gd").new()
	cmd.name = "Cmd"
	root.add_child(cmd)
	var resp := {}
	cmd.resposta.connect(func(q, k, v): resp[[q, k]] = v)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(1.0).timeout
	main.debug_seed = 99
	main._on_host_requested("Mateus", 1, false)
	var n: Node = main.get_node("Noite")
	while get_nodes_in_group("players").size() < total:
		await create_timer(0.3).timeout
	await create_timer(2.0).timeout
	for p in get_nodes_in_group("players"):
		p._em_captura = true
	n.escala_tempo = 10.0
	var pontos := get_nodes_in_group("rota_cacador")
	var medidas: Array = []
	var erros := 0
	for k in 7:
		for it in get_nodes_in_group("items"):
			it.queue_free()
		await create_timer(0.3).timeout
		medidas.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
		print("min %d: nós=%d objetos=%d memória=%d MB jogadores=%d" % [k * 5, medidas[-1], int(Performance.get_monitor(Performance.OBJECT_COUNT)),
			int(OS.get_static_memory_usage() / 1048576.0), get_nodes_in_group("players").size()])
		if k == 6:
			break
		for volta in 10:
			if n.hora >= 5:
				n.hora = 1
			for id in root.multiplayer.get_peers():
				var p: Node3D = main.get_node_or_null("Players/%d" % id)
				var alvo: Vector3 = (pontos.pick_random() as Node3D).global_position
				cmd.faz.rpc_id(id, "ir", [NavigationServer3D.map_get_path(root.world_3d.navigation_map, p.global_position, alvo, true), alvo, false])
			await create_timer(3.0).timeout
	# no fim os clientes veem a mesma noite que o anfitrião?
	for id in root.multiplayer.get_peers():
		cmd.faz.rpc_id(id, "estado", [])
		await create_timer(1.0).timeout
		var e: Dictionary = resp.get([id, "estado"], {})
		if e.get("hora", -1) != n.hora or (e.get("ids", []).size() > 0) != (n.chamados.size() > 0):
			erros += 1
			print("FALHOU cliente %d dessincronizado: %s x hora %d chamados %s" % [id, e, n.hora, n.chamados.keys()])
	if root.multiplayer.get_peers().size() != total - 1:
		erros += 1
	print("SOAK GRUPO: %s (nós +%d)" % ["OK" if erros == 0 and medidas[-1] - medidas[1] < 60 else "FALHOU", medidas[-1] - medidas[1]])
	quit(erros)

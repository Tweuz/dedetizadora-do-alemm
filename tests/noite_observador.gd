extends SceneTree
# Observador na casa: de vários lugares e direções, ele aparece no chão, inteiro, fora de parede e à vista.
# Depois: some quando olham e SÓ ENTÃO as luzes piscam.
var falhas := 0
func _init() -> void:
	_run.call_deferred()
func ok(c: bool, t: String) -> void:
	if not c:
		falhas += 1
	print(("OK   " if c else "FALHOU ") + t)
func _run() -> void:
	Engine.set_meta("modo_noite", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(1.0).timeout
	main.debug_seed = 4242
	main._on_host_requested("Robo", 1, true)
	var p: CharacterBody3D = null
	while p == null:
		await process_frame
		p = get_first_node_in_group("players")
	var n: Node = main.get_node("Noite")
	await create_timer(1.0).timeout
	p.set_physics_process(false)
	p._em_captura = true
	n.set_process(false)
	var espaco := p.get_world_3d().direct_space_state
	var forma := CapsuleShape3D.new()
	forma.radius = 0.25
	forma.height = 1.6
	var total := 0
	var sem := 0
	var ruins: Array = []
	for m in get_nodes_in_group("rota_cacador") + get_nodes_in_group("chamado_altar") + get_nodes_in_group("chamado_velas") + get_nodes_in_group("chamado_poco"):
		for k in 8:
			p.global_position = m.global_position
			p.rotation.y = k * TAU / 8.0
			await physics_frame
			for atras in [true, false]:
				total += 1
				var pos: Vector3 = n._pos_observador(p, atras)
				if pos == Vector3.INF:
					sem += 1
					continue
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = forma
				q.collision_mask = 1
				q.exclude = [p.get_rid()]
				q.transform = Transform3D(Basis.IDENTITY, pos + Vector3(0, 0.95, 0))
				var dentro := not espaco.intersect_shape(q, 1).is_empty()
				var chao: Dictionary = n._raio(pos + Vector3(0, 0.5, 0), pos + Vector3(0, -0.5, 0), p)
				if dentro or chao.is_empty():
					var t := "%s atras=%s -> %v %s" % [m.name, atras, pos, "dentro de algo" if dentro else "sem chão"]
					if t not in ruins:
						ruins.append(t)
	print("casos=%d sem lugar=%d ruins=%d" % [total, sem, ruins.size()])
	for r in ruins.slice(0, 25):
		print("  ", r)
	ok(ruins.is_empty(), "Observador sempre em lugar possível")
	ok(sem < total / 5, "quase sempre acha lugar")
	# olhar -> some devagar -> luzes piscam
	n.set_process(true)
	p.global_position = Vector3(0, 0.05, 4.0)
	p.rotation.y = 0.0
	p.get_node("Head").rotation.x = 0.0
	await physics_frame
	n._spawn_observador(1, true)
	ok(n._obs_no != null, "apareceu no hall")
	var piscou := [-1.0]
	n.luzes_piscaram.connect(func(): piscou[0] = n.t_noite)
	await create_timer(1.0).timeout
	ok(piscou[0] < 0.0, "luzes quietas enquanto ele encara")
	var d: Vector3 = n._obs_pos - p.global_position
	p.rotation.y = atan2(-d.x, -d.z)
	var t0: float = n.t_noite
	await create_timer(3.5).timeout
	ok(piscou[0] < 0.0 and n._obs_no != null, "olhou: está sumindo, luz ainda não piscou")
	await create_timer(3.0).timeout
	ok(piscou[0] > t0 + 3.4 and n._obs_no == null, "sumiu e só então piscou (%.1f s depois de olhar)" % (piscou[0] - t0))
	print("NOITE OBSERVADOR: %s" % ("OK" if falhas == 0 else "%d FALHAS" % falhas))
	quit(0 if falhas == 0 else 1)

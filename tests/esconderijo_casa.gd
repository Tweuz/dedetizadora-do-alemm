extends SceneTree
# Os 9 esconderijos da casa: da saída, em pé, a mira acerta; entra (olho na altura do móvel, boneco some), sai em chão
# livre e o padre tem caminho até lá. Com tela e FOTOS=<pasta>, salva o que o escondido enxerga.
var falhas := 0
func _init() -> void:
	_run.call_deferred()
func ok(c: bool, t: String) -> void:
	print(("OK   " if c else "FALHOU ") + t)
	if not c: falhas += 1
func _run() -> void:
	Engine.set_meta("modo_noite", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(1.0).timeout
	main.debug_seed = 4242
	main._on_host_requested("Robo", 1, true)
	while get_nodes_in_group("players").is_empty():
		await process_frame
	var p: CharacterBody3D = get_first_node_in_group("players")
	main.get_node("Noite").t_prox = 9999.0
	await create_timer(3.0).timeout
	var em: Node = main.find_child("EsconderijosMundo", true, false)
	ok(em.lugares.size() == 9, "9 esconderijos")
	var mapa: RID = root.world_3d.navigation_map
	var caps := CapsuleShape3D.new()
	caps.radius = 0.32
	caps.height = 1.7
	for l: Dictionary in em.lugares:
		var no: Node3D = null
		for x in get_nodes_in_group("interactables"):
			if str(x.get("id")) == l.id: no = x
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = caps
		q.collision_mask = 1
		q.transform.origin = l.saida + Vector3(0, 0.95, 0)
		ok(root.world_3d.direct_space_state.intersect_shape(q, 1).is_empty(), "%s: saída em chão livre %v" % [l.id, l.saida])
		var c := NavigationServer3D.map_get_path(mapa, Vector3(0, 0, 3), l.saida, true)
		ok(c.size() > 0 and c[-1].distance_to(l.saida) < 0.4, "%s: o padre chega na saída" % l.id)
		p.global_position = l.saida
		p.velocity = Vector3.ZERO
		var d: Vector3 = (l.pos + Vector3(0, 0.9, 0)) - (l.saida + Vector3(0, 1.6, 0))
		p.rotation.y = atan2(-d.x, -d.z)
		p.get_node("Head").rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
		await create_timer(0.3).timeout
		ok(p._current_target_item == no, "%s: a mira pega 'Esconder-se'" % l.id)
		p._try_interact()
		await create_timer(0.5).timeout
		var olho: Vector3 = p.get_node("Head").global_position
		ok(p.escondido_em == l.id.get_slice("_", 1).to_int() and olho.distance_to(l.dentro + Vector3(0, 1.6, 0)) < 0.1 and not p.get_node("Corpo").visible,
			"%s: escondido, olho a %.2f m do chão, boneco some" % [l.id, olho.y - l.pos.y])
		var pasta := OS.get_environment("FOTOS")
		if pasta != "":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/h_%s.png" % [pasta, l.id])
		await create_timer(0.7).timeout
		main.get_node("Historia").pedir.rpc_id(1, "esc_sair")
		await create_timer(0.5).timeout
		ok(p.escondido_em == -1 and p.global_position.distance_to(l.saida) < 0.4 and p.get_node("Corpo").visible and not em._fresta.visible, "%s: saiu" % l.id)
		await create_timer(0.7).timeout
	print("ESCONDERIJO CASA: %s" % ("OK" if falhas == 0 else "%d FALHAS" % falhas))
	quit(0 if falhas == 0 else 1)

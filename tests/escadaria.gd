extends SceneTree
# Escadaria do subsolo: fecha antes, abre depois; jogador e padre chegam embaixo
var main: Node
var frames := 0
var _gy0 := 0.0
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _chao(x: float, z: float, y0: float = 3.0) -> float:
	var sp := root.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y0, z), Vector3(x, -6, z))
	var r := sp.intersect_ray(q)
	return r.position.y if r else -99.0
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1)
	if frames == 300:
		var h = main.get_node("Historia")
		var g = get_first_node_in_group("ghost")
		var map: RID = g.get_world_3d().navigation_map
		# alturas ao longo da escada (chão sólido)
		for z in [-11.0, -12.6, -14.0, -17.0, -20.0, -21.4, -23.0, -25.0]:
			print("  z=%s chao y=%.2f" % [z, _chao(8.75, z)])
		ok(absf(_chao(8.75, -14.0) + 0.7) < 0.35, "rampa a meio caminho perto de -0.7")
		ok(absf(_chao(8.75, -23.0) + 3.5) < 0.1, "patamar em -3.5")
		ok(absf(_chao(15.0, -24.0, -1.5) + 3.5) < 0.1, "piso do subsolo em -3.5")
		ok(absf(_chao(8.75, -9.0) - 0.0) < 0.1, "chao normal ao sul da grade")
		# antes de abrir: sem caminho
		var fim_antes := Vector3.ZERO
		var p0: PackedVector3Array = NavigationServer3D.map_get_path(map, Vector3(8.8, 0, -5), Vector3(15, -3.5, -24), true)
		if p0.size() > 0: fim_antes = p0[p0.size() - 1]
		ok(Vector2(fim_antes.x - 15, fim_antes.z + 24).length() > 2.0 or fim_antes.y > -1.0, "fechada: padre nao chega no subsolo (fim=%s)" % str(fim_antes))
		h._definir("porta_subsolo_aberta", true)
	if frames == 900:
		var g2 = get_first_node_in_group("ghost")
		var map2: RID = g2.get_world_3d().navigation_map
		var p1: PackedVector3Array = NavigationServer3D.map_get_path(map2, Vector3(8.8, 0, -5), Vector3(15, -3.5, -24), true)
		var fim := p1[p1.size() - 1] if p1.size() > 0 else Vector3.ZERO
		ok(Vector2(fim.x - 15, fim.z + 24).length() < 1.5 and fim.y < -2.5, "aberta: padre chega no subsolo (fim=%s, pontos=%d)" % [str(fim), p1.size()])
		var pl: Node3D = get_first_node_in_group("players")
		pl.global_position = Vector3(8.75, 0.3, -9.0)
		pl.velocity = Vector3.ZERO
		var _t := 0
	if false:
		var pl2: CharacterBody3D = get_first_node_in_group("players")
		if frames == 421:
			pl2.global_position = Vector3(8.75, 0.3, -9.0)
	
	if frames == 905:
		var pl: Node3D = get_first_node_in_group("players")
		pl.global_position = Vector3(8.75, 0.3, -9.0)
		pl.rotation.y = 0.0
		Input.action_press("move_forward")
	if frames > 905 and frames % 60 == 0 and frames < 1500:
		var pp: Node3D = get_first_node_in_group("players")
		print("  jogador y=%.2f z=%.2f x=%.2f" % [pp.global_position.y, pp.global_position.z, pp.global_position.x])
	if frames == 1500:
		var pp2: Node3D = get_first_node_in_group("players")
		ok(pp2.global_position.y < -3.0, "jogador desceu a escada andando (y=%.2f)" % pp2.global_position.y)
		Input.action_release("move_forward")
		var g3 = get_first_node_in_group("ghost")
		g3.set_physics_process(false)
		g3.global_position = Vector3(8.8, g3.global_position.y, -5.0)
		g3.nav_agent.target_position = Vector3(15, -3.5, -24)
		_gy0 = g3.global_position.y
	if frames > 1500 and frames < 2600:
		var g4 = get_first_node_in_group("ghost")
		g4._move_along_path(3.5, 1.0 / 60.0)
		if frames % 100 == 0:
			print("  padre pos=%s" % str(g4.global_position))
	if frames == 2600:
		var g5 = get_first_node_in_group("ghost")
		ok(g5.global_position.y < -2.5 and g5.global_position.x > 12.0, "padre andou ate o subsolo (pos=%s, y0=%.2f)" % [str(g5.global_position), _gy0])
		quit()
	return false

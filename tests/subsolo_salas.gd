extends SceneTree
# Subsolo com varias salas: o padre alcanca todas (com a grade aberta) e os puzzles estao em salas diferentes
var main: Node
var frames := 0
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1)
	if frames == 300:
		main.get_node("Historia")._definir("porta_subsolo_aberta", true)
	if frames == 900:
		var g = get_first_node_in_group("ghost")
		var map: RID = g.get_world_3d().navigation_map
		var salas := {"salao": Vector3(15, -3.5, -24), "sala_sul": Vector3(15, -3.5, -16), "sala_leste": Vector3(24.5, -3.5, -24), "sala_pentagrama": Vector3(25, -3.5, -33), "fundo_sul_caixa": Vector3(15, -3.5, -14.5), "alavanca_b": Vector3(27.5, -3.5, -21.5)}
		for k in salas:
			var p: PackedVector3Array = NavigationServer3D.map_get_path(map, Vector3(8.8, 0, -5), salas[k], true)
			var fim: Vector3 = p[p.size() - 1] if p.size() > 0 else Vector3.ZERO
			var d: float = Vector2(fim.x - salas[k].x, fim.z - salas[k].z).length()
			ok(d < 1.0 and fim.y < -2.5, "padre alcanca %s (fim=%s)" % [k, str(fim)])
		var onde := {}
		for n in get_nodes_in_group("interactables"):
			var id: String = str(n.get("id"))
			if n.global_position.y < -1.0 and (id.begins_with("alavanca") or id.begins_with("caixa_d") or id == "pentagrama" or id.begins_with("retrato_0")):
				onde[id] = n.global_position
		for k in onde: print("  ", k, " ", onde[k])
	if frames == 905:
		var pl: Node3D = get_first_node_in_group("players")
		pl.global_position = Vector3(16.0, -3.4, -24.0)
		pl.rotation.y = -PI / 2.0
		Input.action_press("move_forward")
	if frames == 1300:
		var pl2: Node3D = get_first_node_in_group("players")
		ok(pl2.global_position.x > 24.0, "jogador andou do salao para a sala leste (x=%.1f)" % pl2.global_position.x)
		pl2.global_position = Vector3(25.0, -3.4, -23.0)
		pl2.rotation.y = 0.0
	if frames == 1700:
		var pl3: Node3D = get_first_node_in_group("players")
		ok(pl3.global_position.z < -31.0, "jogador andou da sala leste para a sala do pentagrama (z=%.1f)" % pl3.global_position.z)
		pl3.global_position = Vector3(15.0, -3.4, -22.0)
		pl3.rotation.y = PI
	if frames == 2100:
		var pl4: Node3D = get_first_node_in_group("players")
		ok(pl4.global_position.z > -15.5, "jogador andou do salao para a sala sul (z=%.1f)" % pl4.global_position.z)
		Input.action_release("move_forward")
		quit()
	return false

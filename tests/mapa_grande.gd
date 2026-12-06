extends SceneTree
# Cemitério maior: o padre alcança as pontas do mapa novo e há pontos de patrulha lá.
var main: Node
var frames := 0
func ok(c: bool, m: String) -> void: print(("OK   " if c else "FALHA ") + m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1)
	if frames == 300:
		var g = get_first_node_in_group("ghost")
		var map: RID = g.get_world_3d().navigation_map
		var origem := Vector3(0, 0, 20)
		for alvo in [Vector3(-70, 0, 10), Vector3(70, 0, 10), Vector3(-65, 0, -140), Vector3(65, 0, -140), Vector3(0, 0, -145), Vector3(60, 0, -80), Vector3(-60, 0, -80)]:
			var pn: Vector3 = NavigationServer3D.map_get_closest_point(map, alvo)
			var path: PackedVector3Array = NavigationServer3D.map_get_path(map, origem, pn, true)
			var fim: Vector3 = path[path.size() - 1] if path.size() > 0 else origem
			ok(Vector2(pn.x - alvo.x, pn.z - alvo.z).length() < 3.0 and Vector2(fim.x - pn.x, fim.z - pn.z).length() < 1.5, "alcança %s" % alvo)
		var novos := 0
		for m in get_nodes_in_group("patrol_points"):
			if str(m.name).begins_with("PatrulhaNova"): novos += 1
		ok(novos >= 15, "pontos de patrulha novos: %d" % novos)
		quit()
	return false

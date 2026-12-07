extends SceneTree
# As 3 casas ficam longe da entrada: alcançáveis pelo navmesh e com itens/puzzles junto delas.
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
		var casas := {"coveiro": Vector3(-58, 0, -16), "galpao": Vector3(58, 0, -29), "cripta": Vector3(-32, 0, -100)}
		for n in casas:
			var alvo: Vector3 = casas[n]
			var pn: Vector3 = NavigationServer3D.map_get_closest_point(map, alvo)
			var path: PackedVector3Array = NavigationServer3D.map_get_path(map, origem, pn, true)
			var fim: Vector3 = path[path.size() - 1] if path.size() > 0 else origem
			ok(Vector2(pn.x - alvo.x, pn.z - alvo.z).length() < 2.5 and Vector2(fim.x - pn.x, fim.z - pn.z).length() < 1.5, "porta da casa %s alcançável" % n)
		var b = main.find_child("Buildings", true, false)
		ok(b.get_node("Crypt").position.z < -60, "cripta foi movida")
		ok(b.get_node("Gravedigger").position.x < -30, "coveiro foi movido")
		ok(b.get_node("Shed").position.x > 30, "galpão foi movido")
		# nenhum item de spawn ficou na posição antiga
		var velhos := 0
		for m in main.find_child("ItemSpawnPoints", true, false).get_children():
			var p: Vector3 = m.global_position
			if Rect2(-26, -30, 16, 13).has_point(Vector2(p.x, p.z)) or Rect2(-26, 8, 16, 15).has_point(Vector2(p.x, p.z)) or Rect2(10, 8, 16, 15).has_point(Vector2(p.x, p.z)):
				velhos += 1
		ok(velhos == 0, "itens de spawn saíram das posições antigas (%d)" % velhos)
		quit()
	return false

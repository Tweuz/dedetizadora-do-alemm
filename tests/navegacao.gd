extends SceneTree
var main: Node
var frames := 0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1)
	if frames == 400:
		var g = get_first_node_in_group("ghost")
		var map: RID = g.get_world_3d().navigation_map
		var inicio := Vector3(0, 0, 25)
		var alvos := {
			"casa_coveiro_centro": Vector3(-18, 0, 16), "casa_coveiro_canto_O": Vector3(-22, 0, 14.5), "casa_coveiro_canto_S": Vector3(-14, 0, 18),
			"galpao_centro": Vector3(18, 0, 16), "galpao_canto_L": Vector3(22, 0, 14.5), "galpao_canto_S": Vector3(14, 0, 18),
			"capela_nave": Vector3(0, 0, -30), "capela_canto_oeste": Vector3(-7.5, 0, -44), "capela_canto_leste": Vector3(6, 0, -23),
			"corredor_alcapao": Vector3(0, 0, -37), "ruinas": Vector3(0, 0, -78),
		}
		for k in alvos:
			var path: PackedVector3Array = NavigationServer3D.map_get_path(map, inicio, alvos[k], true)
			var fim: Vector3 = path[path.size() - 1] if path.size() > 0 else Vector3.ZERO
			var d: float = Vector2(fim.x - alvos[k].x, fim.z - alvos[k].z).length()
			print(("NAV OK    " if d < 1.2 else "NAV FALHA ") + k + " fim=" + str(fim) + " dist=" + str(snappedf(d, 0.1)))
		quit()
	return false

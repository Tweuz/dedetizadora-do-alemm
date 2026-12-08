extends SceneTree
# Pilhas da lanterna: em TODOS os lugares possíveis (os 25 SPOTS), a pilha fica no chão, fora de
# parede/caixa/poste e perto da malha de navegação (dá para chegar a pé e pegar com E).
var main: Node
var frames := 0
var falhas := 0
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
	if not c: falhas += 1
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1, true)
	if frames == 400: _roda()
	return false
func _roda() -> void:
	var h: Node = root.find_child("Historia", true, false)
	var mundo := root.world_3d
	var esp := mundo.direct_space_state
	var mapa: RID = mundo.navigation_map
	var ruins: Array = []
	for spot in h.SPOTS.keys():
		var p: Vector3 = h.pos_pilha(spot)
		# chão logo abaixo (até 1 m)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.25, 0), p + Vector3(0, -1.0, 0), 1)
		var r := esp.intersect_ray(q)
		var motivo := ""
		if r.is_empty():
			motivo = "sem chão"
		else:
			var chao: Vector3 = r["position"]
			# dentro de algo: esfera de 0,15 m um pouco acima do chão
			var forma := SphereShape3D.new(); forma.radius = 0.15
			var qs := PhysicsShapeQueryParameters3D.new()
			qs.shape = forma
			qs.collision_mask = 1
			qs.transform = Transform3D(Basis(), chao + Vector3(0, 0.2, 0))
			if not esp.intersect_shape(qs, 4).is_empty():
				motivo = "dentro de colisor"
			else:
				var nav: Vector3 = NavigationServer3D.map_get_closest_point(mapa, chao)
				var dist := Vector2(nav.x - chao.x, nav.z - chao.z).length()
				if dist > 1.2 or absf(nav.y - chao.y) > 0.8:
					motivo = "longe do caminho (%.1f m)" % dist
		if motivo != "":
			ruins.append("%s %s: %s" % [spot, p.snapped(Vector3.ONE * 0.1), motivo])
	ok(ruins.is_empty(), "pilhas em %d lugares: %s" % [h.SPOTS.size(), "todas boas" if ruins.is_empty() else str(ruins)])
	print("FALHAS: %d" % falhas)
	quit()

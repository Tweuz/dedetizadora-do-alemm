extends SceneTree
# Ambientação do 2º subsolo (scripts/subsolo_ambiente.gd, rodada 10): as 4 salas montadas,
# poucas malhas (uma por material), camada 2 (sem lua), nenhum colisor perto dos bilhetes
# s_sub_6..8 nem das passagens, e o padre ainda chega em todas as salas e na cela.
var main: Node
var f := 0
var falhas := 0
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
	if not c: falhas += 1
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	f += 1
	if f == 5: main._on_host_requested("T", 1, true)
	if f == 300:
		main.find_child("Historia", true, false)._definir("porta_subsolo_aberta", true)
	if f == 900:
		var amb: Node = main.find_child("SubsoloAmbiente", true, false)
		ok(amb != null, "nó SubsoloAmbiente existe")
		var malhas := 0
		var camada := true
		for n in ["AmbienteA", "AmbienteB", "AmbienteC", "AmbienteD"]:
			var r: Node = amb.get_node_or_null(n) if amb else null
			ok(r != null and r.get_child_count() >= 4, "%s montada (%d malhas)" % [n, r.get_child_count() if r else 0])
			if r:
				malhas += r.get_child_count()
				for mi in r.get_children():
					if (mi as GeometryInstance3D).layers != 2: camada = false
		ok(malhas <= 48, "poucas malhas no total (%d)" % malhas)
		ok(camada, "tudo na camada 2 (a lua não entra)")
		# colisores longe dos bilhetes e das passagens
		var livres := [Vector3(33.5, -7, -50), Vector3(4, -7, -60), Vector3(46, -7, -51),    # s_sub_6..8
			Vector3(25, -7, -48.2), Vector3(25, -7, -58.2), Vector3(13.8, -7, -52), Vector3(36.2, -7, -52)]   # escada, D, B, C
		var perto := 0
		for c in amb.get_children():
			if c is StaticBody3D:
				var p: Vector3 = (c as Node3D).global_position
				var sh := ((c as Node).get_child(0) as CollisionShape3D).shape as BoxShape3D
				for l in livres:
					var d := Vector2(maxf(absf(p.x - l.x) - sh.size.x / 2.0, 0.0), maxf(absf(p.z - l.z) - sh.size.z / 2.0, 0.0)).length()
					if d < 1.2:
						perto += 1
						print("  perto: ", p, " de ", l)
		ok(perto == 0, "nenhum móvel a menos de 1,2 m dos bilhetes e passagens (%d)" % perto)
		# caminho a pé até as salas e a cela
		var map: RID = get_first_node_in_group("ghost").get_world_3d().navigation_map
		for a in [Vector3(25, -7, -53), Vector3(7, -7, -56), Vector3(43, -7, -56), Vector3(25, -7, -66), Vector3(25, -7, -70)]:
			var pn := NavigationServer3D.map_get_closest_point(map, a)
			var path := NavigationServer3D.map_get_path(map, Vector3(25, -3.5, -31), pn, true)
			var fim: Vector3 = path[path.size() - 1] if path.size() else Vector3.ZERO
			ok(fim.distance_to(pn) < 1.0 and absf(pn.y - a.y) < 1.0, "caminho até %s" % a)
		print("FALHAS: %d" % falhas)
		quit()
	return false

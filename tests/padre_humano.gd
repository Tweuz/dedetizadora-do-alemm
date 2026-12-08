extends SceneTree
# Padre humano (rodada 10, assets/padre_humano): sentado no banco, levanta ao acordar com as brasas
# do capuz acendendo e depois vira o queimado. O corpo antigo (caixas e cilindros) fica escondido.
var main: Node
var f := 0
var g
var falhas := 0
var t0 := 0
var fase := 0
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
	if not c: falhas += 1
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _anim() -> String:
	var ap: AnimationPlayer = g._humano.get_meta("anim")
	return ap.current_animation
func _process(_d: float) -> bool:
	f += 1
	if f == 5: main._on_host_requested("T", 1, true)
	if f == 200:
		g = get_first_node_in_group("ghost")
		ok(g._humano != null, "modelo do padre humano carregado")
		ok(g._humano.find_children("*", "Skeleton3D", true, false).size() == 1, "tem esqueleto")
		var ap: AnimationPlayer = g._humano.get_meta("anim", null)
		ok(ap != null and ap.has_animation("sentado") and ap.has_animation("levantar") and ap.has_animation("em_pe"), "clipes sentado/levantar/em_pe")
		var tris := 0
		for mi in g._humano.find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).mesh is ArrayMesh:
				var a: Array = (mi as MeshInstance3D).mesh.surface_get_arrays(0)
				tris += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else 0
		ok(tris > 5000 and tris < 40000, "malha leve (%d triângulos)" % tris)
		g._start_vigil()
		t0 = Time.get_ticks_msec(); fase = 1
	if fase == 1 and Time.get_ticks_msec() - t0 > 1500:
		ok(g._humano.visible, "sentado: modelo visível")
		ok(_anim() == "sentado", "sentado: clipe sentado (%s)" % _anim())
		ok(not g._sit_root.visible, "corpo antigo sentado escondido")
		ok(g._humano.position.y < -0.15, "sentado: desce até o banco (%.2f)" % g._humano.position.y)
		var cab: Node3D = g._humano.get_meta("cabeca")
		ok(g._head.global_position.distance_to(cab.global_position) < 0.2, "cabeça do jogo segue o osso")
		ok(float(g._humano.get_meta("brasa_k", 0.0)) < 0.05, "brasas apagadas sentado")
		g.provoke(get_first_node_in_group("players"), "teste")
		g._wake_effects.rpc()
		t0 = Time.get_ticks_msec(); fase = 2
	if fase == 2 and Time.get_ticks_msec() - t0 > 600:
		ok(_anim() == "levantar", "acordou: clipe levantar (%s)" % _anim())
		ok(absf(g._humano.position.y) < 0.12, "em pé: pé no chão (%.2f)" % g._humano.position.y)
		fase = 3
	if fase == 3 and Time.get_ticks_msec() - t0 > 3000:
		ok(_anim() == "em_pe" or _anim() == "levantar", "depois de levantar: em_pe (%s)" % _anim())
		ok(float(g._humano.get_meta("brasa_k", 0.0)) > 0.5, "brasas acesas (%.2f)" % float(g._humano.get_meta("brasa_k", 0.0)))
		ok(not g._stand_parts.any(func(p): return p.visible), "corpo antigo em pé escondido")
		fase = 4
	if fase == 4 and Time.get_ticks_msec() - t0 > 6500:
		ok(g._creature_root.visible and not g._humano.visible, "virou o queimado (humano escondido)")
		print("FALHAS: %d" % falhas)
		quit()
	return false

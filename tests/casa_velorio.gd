extends SceneTree
## Casa de velório (Vigília): monta, conta portas e móveis e abre/fecha uma porta.
## godot --headless --path . --script tests/casa_velorio.gd

var falhas := 0
var casa: Node3D
var passo := 0
var t_porta := 0


func _ok(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
	else:
		falhas += 1
		print("  FALHA ", msg)


func _initialize() -> void:
	casa = load("res://scenes/casa_velorio.tscn").instantiate()
	root.add_child(casa)


func _process(_d: float) -> bool:
	passo += 1
	if passo == 2:
		_ok(get_nodes_in_group("porta_casa").size() >= 15, "portas: %d" % get_nodes_in_group("porta_casa").size())
		_ok(casa.get_node("Moveis").get_child_count() >= 100, "móveis: %d" % casa.get_node("Moveis").get_child_count())
		_ok(casa.velas.size() >= 6, "velas: %d" % casa.velas.size())
		_ok(casa.get_node("Malhas").get_child_count() <= 60, "malhas por material: %d" % casa.get_node("Malhas").get_child_count())
		var p: Node = get_nodes_in_group("porta_casa")[0]
		_ok(p.is_in_group("interactables") and p.get_node_or_null("InteractionArea") != null, "porta interagível (área filha direta)")
		_ok((p.get_node("InteractionArea") as Area3D).collision_layer == 8, "área na camada 8")
		p.usar(null)
		_marcadores()
		t_porta = Time.get_ticks_msec()   # conta depois das checagens (elas levam tempo e seguram os quadros)
	if passo > 2 and passo < 100000 and t_porta > 0 and Time.get_ticks_msec() - t_porta > 1300:
		t_porta = 0
		passo = 100000
		var p: Node = get_nodes_in_group("porta_casa")[0]
		_ok(p.aberta, "porta abriu com usar()")
		_ok(absf((p.get_node("Folha") as Node3D).rotation.y) > 1.5, "folha girou (%.2f)" % (p.get_node("Folha") as Node3D).rotation.y)
		p.trancada = true
		p.usar(null)
	if passo == 100010:
		var p: Node = get_nodes_in_group("porta_casa")[0]
		_ok(p.aberta, "trancada não muda")
		print("FALHAS: ", falhas)
		quit(1 if falhas > 0 else 0)
		return true
	return false


func _marcadores() -> void:
	var minimo := {"spawn_jogador": 4, "chamado_velas": 1, "chamado_sino": 1, "chamado_espelhos": 1,
		"chamado_fusiveis": 1, "chamado_radio": 1, "chamado_altar": 1, "chamado_pocos": 1,
		"ponto_observador": 12, "esconderijo": 8, "ponto_item": 15, "rota_cacador": 20}
	for g in minimo:
		var n := get_nodes_in_group(g).size()
		_ok(n >= minimo[g], "%s: %d (mínimo %d)" % [g, n, minimo[g]])
	# rota: cada ponto ligado ao próximo pela navegação
	var mapa: RID = casa.get_world_3d().navigation_map
	NavigationServer3D.map_force_update(mapa)
	var rota: Array = get_nodes_in_group("rota_cacador")
	rota.sort_custom(func(a, b): return a.get_meta("ordem") < b.get_meta("ordem"))
	var ruins := []
	for i in rota.size():
		var a: Vector3 = rota[i].global_position
		var b: Vector3 = rota[(i + 1) % rota.size()].global_position
		var pa := NavigationServer3D.map_get_closest_point(mapa, a)
		var pb := NavigationServer3D.map_get_closest_point(mapa, b)
		var cam := NavigationServer3D.map_get_path(mapa, pa, pb, true)
		var ok := pa.distance_to(a) < 0.6 and pb.distance_to(b) < 0.6 and cam.size() > 0 and cam[cam.size() - 1].distance_to(pb) < 0.3
		if not ok:
			ruins.append("%d->%d (%.2f, %.2f, fim %s)" % [i, (i + 1) % rota.size(), pa.distance_to(a), pb.distance_to(b), str(cam[cam.size() - 1]) if cam.size() > 0 else "-"])
	_ok(ruins.is_empty(), "rota do caçador ligada pela navegação " + str(ruins))
	# luzes principais de cada cômodo (a lógica pisca essas)
	var piscar := get_nodes_in_group("luz_piscar")
	_ok(piscar.size() >= 8, "luz_piscar: %d" % piscar.size())
	var com_sombra := 0
	for l in casa.get_node("Luzes").luzes:
		if l.get_meta("sombra_base"):
			com_sombra += 1
	_ok(com_sombra <= 7, "luzes com sombra (qualidade atual): %d" % com_sombra)
	# som de ambiente em 3D
	var som := casa.get_node_or_null("Som")
	_ok(som != null and som.find_children("*", "AudioStreamPlayer3D", false, false).size() >= 9, "som em 3D")
	var tocando := 0
	for p in som.find_children("*", "AudioStreamPlayer3D", false, false):
		if p.playing:
			tocando += 1
	_ok(tocando >= 5, "vento e relógio tocando (%d)" % tocando)
	for i in range(1, 7):
		_ok(ResourceLoader.exists("res://audio/casa/badalada_%d.ogg" % i), "badalada %d" % i)
	_ok(som.has_method("tocar_horas"), "tocar_horas()")
	_ok(get_nodes_in_group("chamado_poco").size() == 1, "chamado_poco (nome do noite.gd)")
	var l0: OmniLight3D = casa.get_node("Luzes").luzes[0]
	var twn := l0.create_tween()
	l0.set_meta("noite_tw", twn)
	twn.tween_interval(5.0)
	l0.light_energy = 0.123
	casa.get_node("Luzes")._process(0.016)
	_ok(is_equal_approx(l0.light_energy, 0.123), "tremor da vela não briga com o piscar da noite")
	twn.kill()
	# observador, chamados e esconderijos alcançáveis (perto da malha)
	var longe := []
	for g in ["ponto_observador", "chamado_velas", "chamado_sino", "chamado_espelhos", "chamado_fusiveis",
			"chamado_radio", "chamado_altar", "chamado_pocos", "spawn_jogador"]:
		for m in get_nodes_in_group(g):
			var p: Vector3 = m.global_position
			if NavigationServer3D.map_get_closest_point(mapa, p).distance_to(p) > 0.6:
				longe.append(m.name)
	_ok(longe.is_empty(), "marcadores perto da navegação " + str(longe))
	# pontos de item têm superfície embaixo (até 25 cm)
	var espaco := casa.get_world_3d().direct_space_state
	var soltos := []
	for m in get_nodes_in_group("ponto_item"):
		var p: Vector3 = m.global_position
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.15, 0), p - Vector3(0, 0.25, 0), 1)
		q.hit_from_inside = true
		var r := espaco.intersect_ray(q)
		if r.is_empty():
			soltos.append("%s %s" % [m.name, str(p)])
	_ok(soltos.is_empty(), "pontos de item apoiados " + str(soltos))

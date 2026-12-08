extends SceneTree
# Dica da lanterna: longe do padre não aparece; perto (padre caçando, lanterna ligada) aparece uma vez.
var f := 0
var fase := 0
var falhas := 0
var t0 := 0
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
	if not c: falhas += 1
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	f += 1
	var p = get_nodes_in_group("players")[0] if not get_nodes_in_group("players").is_empty() else null
	var g = get_first_node_in_group("ghost")
	if fase == 0 and f == 5:
		current_scene._on_host_requested("A", 1, true); fase = 1; f = 0
	elif fase == 1 and f == 200:
		g.current_phase = 2
		g._wake_timer_visual = 0.0
		g.set_physics_process(false)
		g.global_position = p.global_position + Vector3(0, 0, -40)
		p.set_flashlight_state(true)
		fase = 2; t0 = Time.get_ticks_msec()
	elif fase == 2 and Time.get_ticks_msec() - t0 > 800:
		ok(not p.dica_lanterna_vista, "longe: sem dica")
		g.global_position = p.global_position + Vector3(0, 0, -8)
		fase = 3; t0 = Time.get_ticks_msec()
	elif fase == 3 and Time.get_ticks_msec() - t0 > 800:
		var h = current_scene.get_node("Historia")
		ok(p.dica_lanterna_vista, "perto com luz: dica marcada")
		ok(h._aviso.visible and h._aviso.text.begins_with("Aponte a luz"), "texto na tela: " + h._aviso.text.get_slice("\n", 0))
		print("DICA_LANTERNA: ", "OK" if falhas == 0 else "%d falhas" % falhas)
		quit(falhas)
	return false

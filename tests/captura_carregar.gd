extends SceneTree
var main: Node
var frames := 0
var g: Node
var p: Node
var t0 := 0.0
var pegou := false
var seguiu := 0
var amostras := 0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	var now := Time.get_ticks_msec() / 1000.0
	if frames == 5: main._on_host_requested("T", 1)
	if frames == 300:
		g = get_first_node_in_group("ghost"); p = get_first_node_in_group("players")
		g.current_phase = g.Phase.ACTIVE
		p.global_position = Vector3(0, 0.3, 5); g.global_position = Vector3(0.8, 0, 5)
		g._enter_chase(p)
		t0 = now
	if frames > 300:
		if p.lives < 3 and not pegou:
			pegou = true; print("pegou em ", snappedf(now - t0, 0.1), " s")
		if pegou and p._carregado_por != null:
			amostras += 1
			var d: float = p.global_position.distance_to(g.global_position)
			if d < 1.5: seguiu += 1
			if amostras % 60 == 1: print("carregando: dist=", snappedf(d, 0.1), " ghost=", g.global_position)
		if pegou and amostras > 0 and p._carregado_por == null:
			print("solto em ", p.global_position, " ghost_lock=", g._script_lock, " cutscene_lock=", p.cutscene_lock)
			print("OK carregou (seguiu %d/%d quadros)" % [seguiu, amostras] if seguiu > amostras * 0.9 else "FALHA nao seguiu")
			quit()
		if now - t0 > 80.0:
			print("FALHA timeout pegou=", pegou, " amostras=", amostras); quit()
	return false

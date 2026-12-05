extends SceneTree
var main: Node
var frames := 0
var g: Node
var p: Node
var t0 := 0.0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _find(n: Node) -> Node:
	if n.get_script() and str(n.get_script().resource_path).ends_with("portao.gd"): return n
	for c in n.get_children():
		var r := _find(c)
		if r: return r
	return null
func _process(_d: float) -> bool:
	frames += 1
	var now := Time.get_ticks_msec() / 1000.0
	if frames == 5: main._on_host_requested("T", 1)
	if frames == 20:
		g = _find(main); p = get_first_node_in_group("players")
		print("gate z=", g.global_position.z, " pos=", g.global_position)
		p.global_position = g.global_position + Vector3(0, 0.3, 2.0)  # fora, perto
	if frames == 60:
		print("aberto=", g.is_opened)
		p.global_position = g.global_position + Vector3(0, 0.3, -3.0)  # dentro
		t0 = now
	if frames == 62:
		# durante a espera de fechar, volta pra fora
		p.global_position = g.global_position + Vector3(0, 0.3, 1.0)
	if frames == 200:
		print("locked=", g.is_locked, " closing=", g._is_closing_sequence, " aberto=", g.is_opened)
		print("OK nao trancou com jogador fora" if not g.is_locked else "FALHA trancou fora")
		p.global_position = g.global_position + Vector3(0, 0.3, -3.0)
		t0 = now
	# espera pelo relogio (nao por frames): o portao usa segundos reais
	if frames > 200 and (g.is_locked or now - t0 > 20.0):
		print("OK trancou com todos dentro" if g.is_locked else "FALHA nao trancou")
		quit()
	return false

extends SceneTree
# Modo solo e atraso do padre depois das velas
var main: Node
var frames := 0
func ok(c: bool, m: String) -> void: print(("OK   " if c else "FALHA ") + m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("Mateus", 0, true)
	if frames == 200: _roda()
	return false
func _roda() -> void:
	var h: Node = root.find_child("Historia", true, false)
	var g = get_first_node_in_group("ghost"); var p = get_first_node_in_group("players")
	ok(h.solo() and h.dificuldade() == 0, "solo + casual gravados")
	g.current_phase = g.Phase.PRESENCE
	p.global_position = Vector3(0, 0.3, -42)
	h._resolver_altar(p)
	await create_timer(5.0).timeout
	ok(g.current_phase == g.Phase.PRESENCE, "padre ainda sentado 5 s depois das velas")
	quit()

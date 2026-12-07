extends SceneTree
var main: Node
var t0 := 0.0
var step := 0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	t0 = Time.get_ticks_msec() / 1000.0
func _process(_d: float) -> bool:
	var t := Time.get_ticks_msec() / 1000.0 - t0
	if step == 0 and t > 4.0:
		main._on_join_requested("127.0.0.1", "Cliente"); step = 1; set_meta("t1", t)
	if step == 1 and t - get_meta("t1") > 3.5:
		for p in get_nodes_in_group("players"):
			if p.is_multiplayer_authority():
				print(("CLIENTE OK nasceu na estrada " if p.global_position.z > 60.0 else "CLIENTE FALHA nasceu em ") + str(p.global_position))
		quit()
	if t > 40.0:
		print("CLIENTE FALHA tempo esgotado"); quit()
	return false

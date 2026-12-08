extends SceneTree
# Par com mp_spawn_client.gd: o cliente tem que nascer na estrada (z ~ 85), não em (0,0,0).
var main: Node
var t0 := 0.0
var step := 0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	t0 = Time.get_ticks_msec() / 1000.0
func _process(_d: float) -> bool:
	var t := Time.get_ticks_msec() / 1000.0 - t0
	if step == 0 and t > 1.0:
		main._on_host_requested("Host", 1); step = 1
	var ps := get_nodes_in_group("players")
	if step == 1 and ps.size() >= int(OS.get_environment("MP_N") if OS.get_environment("MP_N") != "" else "2"):
		step = 2; set_meta("t2", t)
	if step == 2 and t - get_meta("t2") > 5.0:
		for p in ps:
			if str(p.name).to_int() != 1:
				print(("HOST OK cliente na estrada " if p.global_position.z > 60.0 else "HOST FALHA cliente em ") + str(p.global_position))
		quit()
	if t > 40.0:
		print("HOST FALHA tempo esgotado"); quit()
	return false

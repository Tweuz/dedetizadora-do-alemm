extends SceneTree
# Os pertences dos armários do subsolo ficam EM CIMA da prateleira (antes o item descia até o chão, embaixo dela).
var main: Node
var frames := 0
func ok(c: bool, m: String) -> void: print(("OK   " if c else "FALHA ") + m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1)
	if frames == 200:
		var h: Node = root.find_child("Historia", true, false)
		h._spawn_pertence(2, Vector3(10.8, -3.1, -26.5))
		h._spawn_pertence(3, Vector3(28.3, -3.1, -24.0))
	if frames == 260:
		var achados := 0
		for it in get_nodes_in_group("items"):
			if it.item_id == "pertence_2" or it.item_id == "pertence_3":
				achados += 1
				var y: float = it._modelo.global_position.y
				ok(y > -3.40 and y < -3.2, "%s assentado na prateleira (y=%.2f; prateleira em -3,33, chão em -3,50)" % [it.item_id, y])
		ok(achados == 2, "os dois pertences existem")
		quit()
	return false

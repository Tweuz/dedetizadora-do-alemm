extends SceneTree
var main: Node
var frames := 0
var g: Node
var p: Node
var visto := false
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("Mateus", 1)
	if frames == 300:
		g = get_first_node_in_group("ghost"); p = get_first_node_in_group("players")
		g.current_phase = g.Phase.PRESENCE
		g.global_position = Vector3(0, 0, -44)
		g.rotation.y = 0
		p.global_position = Vector3(0, 0.3, -30)
		var d: Vector3 = g.global_position - p.global_position
		p.rotation.y = atan2(-d.x, -d.z)
		p.get_node("Head").rotation.x = 0.0
		g._fala_cd = 0.0
		print("encara=", g._jogador_encara_padre(p))
	if frames > 300 and frames % 120 == 0:
		print("olhado_t=", snappedf(float(g._olhado_t.get(p, 0.0)), 0.1), " cd=", snappedf(g._fala_cd, 0.1))
	if frames == 1500:
		print("OK cumprimentou" if g._fala_cd > 20.0 else "FALHA nao cumprimentou")
		quit()
	return false

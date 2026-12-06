extends SceneTree
# Rodar junto com tests/mp_cliente_host_cai.gd (2 terminais): hospeda e fecha 3 s depois do cliente entrar.
var t := 0.0
var fase := 0
var main: Node
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(d: float) -> bool:
	t += d
	if fase == 0 and t > 1.0:
		main._on_host_requested("Host", 1); fase = 1
	if fase == 1 and get_nodes_in_group("players").size() >= 2:
		print("HOST: cliente entrou, fechando em 3 s"); fase = 2; t = 0
	if fase == 2 and t > 3.0:
		print("HOST: saindo"); quit()
	if t > 60: quit()
	return false

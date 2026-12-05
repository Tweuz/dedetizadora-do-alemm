extends SceneTree
# Quem entra depois recebe o estado atual do portão (aberto / trancado) sem animação.
var main: Node
var frames := 0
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
	if frames == 5: main._on_host_requested("T", 1)
	if frames == 20:
		var g := _find(main)
		g.rpc_sync_estado(true, false)
		var aberto: bool = g.is_opened and g.col_left.disabled and absf(g.hinge_right.rotation.y) > 1.0
		print("OK   estado aberto aplicado" if aberto else "FALHA estado aberto")
		g.rpc_sync_estado(false, true)
		var trancado: bool = g.is_locked and not g.is_opened and not g.col_left.disabled and absf(g.hinge_right.rotation.y) < 0.01
		print("OK   estado trancado aplicado" if trancado else "FALHA estado trancado")
		quit()
	return false

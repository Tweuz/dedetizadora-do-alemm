extends SceneTree
# Menu de pausa: abre, trava o jogador, fecha e destrava; não abre com o menu inicial visível.
var main: Node
var frames := 0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	var pausa: Node = main.get_node_or_null("Pausa")
	if pausa == null:
		for c in main.get_children():
			if c.get_script() and str(c.get_script().resource_path).ends_with("pausa.gd"): pausa = c
	if frames == 3:
		print("OK   pausa existe" if pausa != null else "FALHA pausa nao existe")
		print("OK   nao abre sem partida" if not pausa._pode_abrir() else "FALHA abriu sem partida")
	if frames == 5: main._on_host_requested("T", 1)
	if frames == 60:
		var p := get_first_node_in_group("players")
		print("OK   pode abrir na partida" if pausa._pode_abrir() else "FALHA nao pode abrir na partida")
		pausa.abrir()
		print("OK   abriu e travou" if pausa.aberta and p.cutscene_lock else "FALHA abrir")
		pausa.fechar()
		print("OK   fechou e destravou" if not pausa.aberta and not p.cutscene_lock else "FALHA fechar")
		# item solto mantém a cor
		var it = main.spawn_item_in_world("chave_cela", "Chave da cela", Vector3(0, 1, 5), Color(0.85, 0.5, 0.1))
		print("OK   item solto com cor" if it != null and it.item_color == Color(0.85, 0.5, 0.1) else "FALHA cor do item")
		quit()
	return false

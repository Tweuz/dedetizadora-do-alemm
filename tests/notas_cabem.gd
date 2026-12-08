extends SceneTree
# Todo bilhete aberto cabe na tela e o inventário some enquanto ele está aberto (o dos fusíveis passava de 720p e cortava em cima/embaixo).
var main: Node
var frames := 0
var falhas := 0
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
	if not c: falhas += 1
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1, true)
	if frames == 240: _roda()
	return false
func _roda() -> void:
	root.size = Vector2i(1280, 720)
	var h: Node = root.find_child("Historia", true, false)
	var ids: Array = ["diario"]
	for n in get_nodes_in_group("interactables"):
		var id := str(n.get("id"))
		if id.begins_with("n_") and not ids.has(id): ids.append(id)
	ok(ids.size() > 10, "achou %d bilhetes" % ids.size())
	var alt: float = root.get_visible_rect().size.y
	var piores := 0.0
	var fora: Array = []
	var inv_aberta := true
	var inv_fechada := true
	for id in ids:
		h.ler_nota(id, Vector3.ZERO)
		var a: float = h._painel.get_combined_minimum_size().y
		piores = maxf(piores, a)
		if a > alt * 0.92: fora.append("%s (%d px)" % [id, int(a)])
		var inv: CanvasItem = h._meu_jogador().get_node("HUD/InventoryMargin")
		if inv.visible: inv_aberta = false
		h.fechar_nota()
		if not inv.visible: inv_fechada = false
	ok(inv_aberta and inv_fechada, "inventário some com o bilhete aberto e volta ao fechar")
	ok(fora.is_empty(), "todos cabem em %d px de altura (maior: %d px) %s" % [int(alt), int(piores), str(fora)])
	print("FALHAS: %d" % falhas)
	quit()

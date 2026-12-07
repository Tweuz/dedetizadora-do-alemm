extends SceneTree
# 2º subsolo: o padre/jogador alcança as 4 salas e a cela; fusíveis (ordem certa/errada); porta; pertence 5.
var main: Node
var frames := 0
const Sub2 := preload("res://scripts/subsolo2.gd")
func ok(c: bool, m: String) -> void: print(("OK   " if c else "FALHA ") + m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1)
	if frames == 300: _roda()
	return false
func _tem_item(id: String) -> bool:
	for n in main.find_children("*", "", true, false):
		if n.get("item_id") == id:
			return true
	return false
func _roda() -> void:
	var g = get_first_node_in_group("ghost")
	var map: RID = g.get_world_3d().navigation_map
	# da sala do pentagrama (subsolo 1) até cada sala do subsolo 2 e a cela do cofre
	var origem := Vector3(25, -3.5, -31)
	var alvos := {"A": Vector3(25, -7, -53), "B": Vector3(7, -7, -56), "C": Vector3(43, -7, -56), "D": Vector3(25, -7, -66), "cela": Vector3(25, -7, -75.5)}
	for n in alvos:
		var a: Vector3 = alvos[n]
		var pn: Vector3 = NavigationServer3D.map_get_closest_point(map, a)
		var path: PackedVector3Array = NavigationServer3D.map_get_path(map, origem, pn, true)
		var fim: Vector3 = path[path.size() - 1] if path.size() > 0 else origem
		ok(Vector2(pn.x - a.x, pn.z - a.z).length() < 2.0 and absf(pn.y - a.y) < 1.0 and Vector3(fim.x - pn.x, 0, fim.z - pn.z).length() < 1.5 and absf(fim.y - pn.y) < 0.6, "sala %s alcançável a pé (y %.1f)" % [n, pn.y])
	var h: Node = root.find_child("Historia", true, false)
	var fus: Array = h.dados.get("fusiveis", [])
	ok(fus.size() == 5, "fusíveis sorteados")
	var ligados := 0
	for v in fus:
		if v: ligados += 1
	ok(ligados >= 2 and ligados <= 3, "2 ou 3 ligados (%d)" % ligados)
	var t: String = h.texto_nota("n_h_fusiveis")
	ok(t.contains("LIGADO") and t.contains("1:") and t.contains("5:"), "bilhete dos fusíveis lista os 5")
	ok(not h._id_valido("fus_5") and not h._id_valido("fus_x") and h._id_valido("fus_4"), "ids de fusível validados")
	# o bilhete está entre os sorteados do subsolo
	var achou := false
	for s in h.dados.get("notas", {}):
		if h.dados["notas"][s] == "n_h_fusiveis": achou = true
	ok(achou, "bilhete dos fusíveis foi espalhado")
	# tudo desligado nunca é solução; liga errado e confere que não abre
	h._pedido_fusivel("fus_0" if not fus[0] else "fus_1" if not fus[1] else "fus_2")
	ok(not h.tem("fusiveis_ok"), "combinação errada não abre")
	# desfaz e põe a certa
	for i in range(5):
		if h.tem("fus_%d" % i): h._pedido_fusivel("fus_%d" % i)
	for i in range(5):
		if fus[i]: h._pedido_fusivel("fus_%d" % i)
	ok(h.tem("fusiveis_ok"), "combinação certa religa a energia")
	ok(not _tem_item("pertence_5"), "sem selos o pertence 5 não aparece")
	for k in range(4): h._definir("selo_%d" % k, true)
	h._checar_selos()
	await create_timer(0.5).timeout
	ok(_tem_item("pertence_5"), "com selos + fusíveis o pertence 5 aparece")
	var pu: Node = root.find_child("PuzzlesMundo", true, false)
	await create_timer(3.0).timeout
	ok(pu._porta_fundo.position.y > -3.0, "porta da cela subiu")
	# 7 bilhetes embaixo, todos distintos
	var vistos := {}
	for s in h.dados["notas"]:
		if String(s).begins_with("s_sub_"): vistos[h.dados["notas"][s]] = true
	ok(vistos.size() >= 7, "bilhetes do subsolo: %d" % vistos.size())
	quit()

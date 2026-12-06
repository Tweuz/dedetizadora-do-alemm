extends SceneTree
# Árvores do início (estrada e entrada do cemitério): todas em pé, fora da pista, do corredor
# andável, do portão e dos postes; nenhum tronco atravessando outro.
# Rodar COM janela (sem --headless): no headless o MultiMesh não guarda as posições.
var main: Node
var f := 0
var ok := 0
var falhas := 0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _checa(c: bool, t: String) -> void:
	if c: ok += 1; print("OK   ", t)
	else: falhas += 1; print("FALHA ", t)
func _process(_d: float) -> bool:
	f += 1
	if f != 10:
		return false
	var ab := main.find_child("Abertura", true, false)
	var troncos: Array = []   # [Vector2 xz, tipo]
	var em_pe := true
	for mmi in ab.get_node("Forest").get_children():
		var mm: MultiMesh = (mmi as MultiMeshInstance3D).multimesh
		for i in range(mm.instance_count):
			var t := mm.get_instance_transform(i)
			if t.basis.y.normalized().dot(Vector3.UP) < 0.999: em_pe = false
			troncos.append([Vector2(t.origin.x, t.origin.z), "floresta"])
	var ent := ab.get_node("EntradaDetalhes")
	for c in ent.get_children():
		if c is MeshInstance3D and str(c.name).begins_with("ArvoreMorta"):
			troncos.append([Vector2(c.position.x, c.position.z), "morta"])
			if (c as Node3D).basis.y.normalized().dot(Vector3.UP) < 0.999: em_pe = false
	_checa(troncos.size() >= 80, "árvores encontradas: %d" % troncos.size())
	_checa(em_pe, "todas em pé (sem inclinação na base)")
	var no_corredor := 0
	var no_portao := 0
	for t in troncos:
		var p: Vector2 = t[0]
		if absf(p.x) < 5.3 and p.y > 35.0 and p.y < 93.0: no_corredor += 1
		if p.y < 37.5 and absf(p.x) < 20.0: no_portao += 1
	_checa(no_corredor == 0, "nenhuma árvore no corredor andável / pista (%d)" % no_corredor)
	_checa(no_portao == 0, "nenhuma árvore no muro / portão (%d)" % no_portao)
	var perto := 0
	var pior := 99.0
	for i in range(troncos.size()):
		for j in range(i + 1, troncos.size()):
			var d: float = (troncos[i][0] as Vector2).distance_to(troncos[j][0])
			var minimo := 2.6 if (troncos[i][1] == "morta" or troncos[j][1] == "morta") else 1.5
			pior = minf(pior, d)
			if d < minimo: perto += 1
	_checa(perto == 0, "nenhum tronco atravessando outro (menor distância %.2f m)" % pior)
	var postes := 0
	for l in ab.find_children("*", "Node3D", true, false):
		if str(l.scene_file_path).ends_with("lamp_post.tscn"):
			for t in troncos:
				if t[1] == "morta" and Vector2(l.global_position.x, l.global_position.z).distance_to(t[0]) < 2.4:
					postes += 1
	_checa(postes == 0, "árvores mortas longe dos postes")
	print("arvores_entrada: ok=%d falhas=%d" % [ok, falhas])
	quit()
	return false

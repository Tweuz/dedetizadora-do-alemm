extends SceneTree
# Os 4 selos: ordem errada reseta, ordem certa acende, 4 selos com os fusíveis liberam o 5º pertence.
var main: Node
var frames := 0
func ok(c: bool, m: String) -> void: print(("OK   " if c else "FALHA ") + m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("Mateus", 1)
	if frames == 200: _roda()
	return false
func _tem_item(id: String) -> bool:
	for n in main.find_children("*", "", true, false):
		if n.get("item_id") == id:
			return true
	return false
func _roda() -> void:
	var h: Node = root.find_child("Historia", true, false)
	var seqs: Array = h.dados.get("ordem_seq", [])
	ok(seqs.size() == 4, "4 sequências sorteadas")
	ok(not _tem_item("pertence_5"), "pertence 5 não existe antes dos selos")
	for k in range(4):
		var ordem: Array = seqs[k]
		var t: String = h.texto_nota("n_h_seq_%d" % k)
		ok(t.contains(h.SEQ_NOMES[k][ordem[0]]) and t.contains(h.SEQ_NOMES[k][ordem[3]]), "bilhete %d cita a ordem" % k)
		# erra de propósito (peça fora da ordem) e confere o reset
		var errada: int = ordem[1]
		h._pedido_seq("seq_%d_%d" % [k, errada])
		await create_timer(1.2).timeout
		ok(not h.tem("seq_%d_%d" % [k, errada]) and (h._prog_seq.get(k, []) as Array).is_empty(), "selo %d: erro reseta" % k)
		for i in ordem:
			h._pedido_seq("seq_%d_%d" % [k, i])
		ok(h.tem("selo_%d" % k), "selo %d aceso" % k)
	ok(h.tem("selos_ok"), "os 4 selos ok")
	await create_timer(0.5).timeout
	ok(not _tem_item("pertence_5"), "pertence 5 ainda não: faltam os fusíveis")
	var fus: Array = h.dados.get("fusiveis", [])
	for i in range(5):
		if bool(fus[i]) != h.tem("fus_%d" % i) and not (not bool(fus[i]) and not h.tem("fus_%d" % i)):
			h._pedido_fusivel("fus_%d" % i)
	await create_timer(0.5).timeout
	ok(h.tem("fusiveis_ok") and _tem_item("pertence_5"), "pertence 5 apareceu (selos + fusíveis)")
	# ids inválidos são ignorados
	ok(not h._id_valido("seq_9_0") and not h._id_valido("seq_1_7") and h._id_valido("seq_3_3"), "ids de peça validados")
	# bilhetes sorteados: todos os 4 selos aparecem entre os spots
	var notas: Dictionary = h.dados.get("notas", {})
	var achados := 0
	for s in notas:
		if str(notas[s]).begins_with("n_h_seq_"): achados += 1
	ok(achados == 4, "4 bilhetes dos selos espalhados (%d)" % achados)
	quit()

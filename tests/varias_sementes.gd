extends SceneTree
# 600 sementes: todo bilhete essencial aparece 1x, em lugar permitido; ordens são permutações; fusíveis 2-3; nada repetido.
var main: Node
var frames := 0
func ok(c: bool, m: String) -> void: print(("OK   " if c else "FALHA ") + m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1)
	if frames == 100: _roda()
	return false
func _perm(a: Array, n: int) -> bool:
	var v: Array = a.duplicate()
	v.sort()
	for i in range(n):
		if i >= v.size() or int(v[i]) != i: return false
	return v.size() == n
func _roda() -> void:
	var h: Node = root.find_child("Historia", true, false)
	var esperados: Array = []
	esperados.append_array(h.NOTAS_CIMA); esperados.append_array(h.NOTAS_BAIXO); esperados.append_array(h.SPOTS_FIXOS.values())
	var ruins := {"notas_faltando": 0, "notas_repetidas": 0, "spot_repetido": 0, "proibido": 0, "perm": 0, "fus": 0, "fallback": 0, "zona_errada": 0}
	for s in range(1, 601):
		h._gerar_dados(s * 7919)
		var notas: Dictionary = h.dados["notas"]
		var vistos := {}
		for k in notas:
			var n: String = notas[k]
			if vistos.has(n): ruins["notas_repetidas"] += 1
			vistos[n] = k
			if String(k).begins_with("s_cima_") and not h.NOTAS_CIMA.has(n): ruins["zona_errada"] += 1
			if String(k).begins_with("s_sub_") and not (h.NOTAS_BAIXO.has(n) or h.SPOTS_FIXOS.values().has(n)): ruins["zona_errada"] += 1
			if h.PROIBIDO.has(n) and (h.PROIBIDO[n] as Array).has(h.SPOTS[k][0]): ruins["proibido"] += 1
		for n in esperados:
			if not vistos.has(n): ruins["notas_faltando"] += 1
		if notas.size() == h.SPOTS_FIXOS.size(): ruins["fallback"] += 1
		if not (_perm(h.dados["ordem_velas"], 5) and _perm(h.dados["ordem_retratos"], 4)): ruins["perm"] += 1
		for o in h.dados["ordem_seq"]:
			if not _perm(o, 4): ruins["perm"] += 1
		var lig := 0
		for v in h.dados["fusiveis"]:
			if v: lig += 1
		if lig < 2 or lig > 3: ruins["fus"] += 1
	for k in ruins:
		ok(ruins[k] == 0, "%s: %d em 600 sementes" % [k, ruins[k]])
	quit()
